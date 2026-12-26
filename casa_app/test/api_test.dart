// Controlli dell'app senza server: le risposte sono quelle vere di casa-server
// (test/fixtures, generate dal server). Si lanciano con:  flutter test
import 'dart:convert';
import 'dart:io';

import 'package:casa_app/api.dart';
import 'package:casa_app/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Object fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Object;

http.Response jsonResponse(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

CasaApi api(Future<http.Response> Function(http.Request request) handler) => CasaApi(
      base: Uri.parse('https://casa.test/casa/api/'),
      token: () async => 'token-di-prova',
      client: MockClient(handler),
    );

void main() {
  test('legge stanze e Shelly come le manda il server', () async {
    final a = api((r) async => jsonResponse(fixture(r.url.path.endsWith('/rooms') ? 'rooms.json' : 'devices.json')));
    final rooms = await a.rooms();
    final devices = await a.devices();
    expect(rooms.length, 15); // le stanze, la scala, il giardino e l'albero di Natale
    expect(rooms.first.floor, 'Piano terra');
    expect(devices.length, 5);
    final plus2pm = devices.firstWhere((d) => d.id == 'c4dd57000002');
    expect(plus2pm.channels.map((c) => c.label), ['Lampadario', 'Faretti']);
    expect(plus2pm.channels[1].room, 'soggiorno');
    expect(plus2pm.channels[1].power, 42.5);
    final dimmer = devices.firstWhere((d) => d.id == 'c4dd57000003').channels.single;
    expect((dimmer.kind, dimmer.brightness, dimmer.label), ('light', 60, 'Lampada'));
    final roller = devices.firstWhere((d) => d.id == 'a4cf12000004').channels.single;
    expect((roller.kind, roller.position, roller.on), ('cover', 50, null));
    final locked = devices.firstWhere((d) => d.id == 'c4dd57000005');
    expect((locked.online, locked.channels.isEmpty, locked.title), (false, true, 'Portico'));

    // la tapparella della cucina il server la legge, ma non è automatizzata: la cucina non entra tra le stanze
    final groups = groupByRoom(rooms, devices);
    expect(groups.map((g) => g.room.id), ['autorimessa', 'soggiorno', 'camera-retro']);
  });

  test('invia il token e i comandi nel formato giusto', () async {
    late http.Request sent;
    final a = api((r) async {
      sent = r;
      return jsonResponse(fixture('command_faretti_off.json'));
    });
    final device = await a.command('c4dd57000002', 1, {'on': false});
    expect(sent.method, 'POST');
    expect(sent.url.toString(), 'https://casa.test/casa/api/devices/c4dd57000002/channels/1');
    expect(sent.headers['Authorization'], 'Bearer token-di-prova');
    expect(sent.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(sent.body), {'on': false});
    expect(device.channels[1].on, false);

    await a.assign('a4cf12000001', 0, room: null, label: '');
    expect(sent.method, 'PATCH');
    expect(jsonDecode(sent.body), {'room': '', 'label': ''});
  });

  test('trasforma gli errori in messaggi leggibili', () async {
    Future<String> failure(http.Response response) async {
      try {
        await api((_) async => response).devices();
        return 'nessun errore';
      } on ApiException catch (e) {
        return '${e.status} ${e.isAuth} ${e.message}';
      }
    }

    expect(await failure(jsonResponse(fixture('error_shelly_offline.json'), 503)), '503 false La Shelly «Garage» non risponde. Controlla che abbia corrente e che sia sul Wi-Fi di casa.');
    expect(await failure(http.Response('<html>502 Bad Gateway</html>', 502)), '502 false casa-server non risponde sul Raspberry');
    expect(await failure(jsonResponse({'detail': 'Sessione scaduta o chiusa: entra di nuovo'}, 401)),
        '401 true Sessione scaduta o chiusa: entra di nuovo');
    expect(await failure(jsonResponse({'detail': [{'msg': 'x'}]}, 422)), '422 false Richiesta non valida');

    final offline = api((_) async => throw http.ClientException('XMLHttpRequest error.'));
    await expectLater(offline.devices(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 0)));

    final noUser = CasaApi(base: Uri.parse('https://casa.test/casa/api/'), token: () async => null, client: MockClient((_) async => jsonResponse({})));
    await expectLater(noUser.devices(), throwsA(isA<ApiException>().having((e) => e.isAuth, 'isAuth', true)));
  });

  test('withChannel cambia solo l\'uscita indicata', () {
    final devices = devicesFromJson((fixture('devices.json') as Map<String, dynamic>)['devices']);
    final d = devices.firstWhere((x) => x.id == 'c4dd57000002').withChannel(0, on: true);
    expect(d.channels.map((c) => c.isOn), [true, true]);
    expect(d.channels[0].label, 'Lampadario');
  });
}

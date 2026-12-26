// Gli errori, dal server allo schermo: ogni tipo che casa-server sa dire si legge dove si vede il dispositivo, la
// carta «Stato» guarda tutta la casa, e una risposta che non si capisce non ferma la schermata sul caricamento.
import 'dart:convert';

import 'package:casa_app/api.dart';
import 'package:casa_app/errors.dart';
import 'package:casa_app/house.dart';
import 'package:casa_app/models.dart';
import 'package:casa_app/state/home.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

Map<String, dynamic> problem(String who, String kind, String text, {String remedy = 'Riprova tra poco.', bool warning = false}) =>
    {'chi': who, 'quale': '', 'tipo': kind, 'testo': text, 'rimedio': remedy, 'avviso': warning, 'dal': 1797238800.0, 'ultimo': 1797238800.0, 'volte': 1};

CasaApi answering(Object? body, [int status = 200]) => CasaApi(
      base: Uri.parse('https://casa.test/casa/api/'),
      token: () async => 'prova',
      client: MockClient((_) async => jsonResponse(body, status)),
    );

void main() {
  test('l\'errore di un dispositivo: la frase, il tipo e cosa si può fare', () async {
    try {
      await answering(fixture('error_shelly_offline.json'), 503).command('a4cf12000001', 0, {'on': true});
      fail('doveva fallire');
    } on ApiException catch (e) {
      expect((e.status, e.isAuth, e.problem!.who, e.problem!.kind), (503, false, 'luce', 'non_risponde'));
      expect(e.message, 'La Shelly «Garage» non risponde. Controlla che abbia corrente e che sia sul Wi-Fi di casa.');
      expect(e.problem!.full, e.message);
    }
    // un server di prima del file degli errori: la sola frase
    final old = ApiException.response(503, {'detail': 'La TV non risponde'});
    expect((old.message, old.problem), ('La TV non risponde', null));
  });

  test('una risposta di forma sconosciuta è un errore che si legge, per ogni chiamata', () async {
    final odd = answering({
      'rooms': [7], 'devices': 'x', 'device': [], 'found': 'tre', 'thermostats': 3, 'scenari': 'x', 'scene': 4, 'mesi': 9, 'giorni': 1, 'volume': 'forte', 'apps': 2,
      'riscaldamento': 'x', 'configured': 1, 'error': 5, 'app': 4,
    });
    final calls = <String, Future<Object?> Function()>{
      'rooms': odd.rooms, 'devices': odd.devices, 'home': odd.home, 'discover': odd.discover, 'allOff': odd.allOff, 'heating': odd.heating, 'gas': odd.gas,
      'gasRefresh': odd.gasRefresh, 'tv': odd.tv, 'scenes': odd.scenes, 'heatingBack': odd.heatingBack, 'command': () => odd.command('a', 0, const {}),
      'tvCommand': () => odd.tvCommand(const {}), 'heatingCommand': () => odd.heatingCommand(const {}), 'sceneRun': () => odd.sceneRun('sera'),
    };
    for (final MapEntry(key: name, value: call) in calls.entries) {
      await expectLater(call(), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('non conosco'))), reason: name);
    }
  });

  test('un server senza TV, gas, scene o termostato (404) non è un errore: l\'app non li mostra', () async {
    final old = answering({'detail': 'Not Found'}, 404);
    expect([(await old.tv()).configured, (await old.gas()).configured, (await old.heating()).configured], [false, false, false]);
    expect((await old.scenes()).loaded, isTrue);
    await expectLater(old.rooms(), throwsA(isA<ApiException>())); // le stanze invece ci devono essere
  });

  test('la schermata esce dal caricamento anche se i dati non si capiscono', () async {
    final container = ProviderContainer(overrides: fakes(FakeServer(home: {'devices': 'x'})));
    addTearDown(container.dispose);
    final sub = container.listen(homeProvider, (_, _) {});
    await container.read(homeProvider.notifier).refresh();
    expect(sub.read().loading, isFalse);
    expect(sub.read().error?.message, contains('non conosco'));
  });

  test('in due parole, per la riga di una luce', () {
    DeviceChannel light({bool online = true, String? device, String? channel}) => DeviceChannel(
          Device.fromJson({'id': 'a', 'online': online, 'channels': <dynamic>[], 'errore': device == null ? null : problem('luce', device, 'x')}),
          Channel.fromJson({'id': 0, 'kind': 'switch', 'label': 'Luce', 'on': true, 'power': 12.0, 'errore': channel == null ? null : problem('luce', channel, 'x')}),
        );
    expect([
      for (final kind in ['non_risponde', 'accesso', 'scambiata', 'risposta', 'un_tipo_nuovo']) rowState(light(online: false, device: kind)),
    ], ['Non risponde', 'Vuole la password', 'La sto cercando', 'Risposta strana', 'Non risponde']);
    expect([for (final kind in ['calore', 'carico', 'tensione', 'guasto']) rowState(light(channel: kind))],
        ['Troppo calda', 'Troppo carico', 'Tensione anomala', 'Guasto']);
    expect((rowState(light()), rowState(light(online: false))), ('12 W', 'Non risponde')); // sta bene; un server di prima
  });

  test('«Stato» guarda tutta la casa', () {
    (String, bool) status(List<Map<String, dynamic>> problems, {bool lost = false, int offline = 0}) => homeStatus(
          lost: lost,
          lights: HomeSummary(lightsOn: 0, lights: 3, online: 3 - offline, total: 3),
          problems: DeviceProblem.listFromJson(problems),
        );
    final garage = problem('luce', 'non_risponde', 'La Shelly «Garage» non risponde');
    final finder = problem('termostato', 'accesso', 'Finder rifiuta email o password');
    final tv = problem('tv', 'non_risponde', 'La TV non risponde', warning: true);
    expect(status([]), ('Tutto bene', false));
    expect(status([tv]), ('Tutto bene', false)); // la TV staccata non è un guasto
    expect(status([finder]), ('Finder rifiuta email o password', true)); // prima diceva «Tutto bene»
    expect(status([garage, tv], offline: 1), ('La Shelly «Garage» non risponde', true));
    expect(status([garage, finder], offline: 1), ('2 problemi in casa', true));
    expect(status([garage, garage], offline: 2), ('2 Shelly non rispondono', true));
    expect(status([finder], lost: true), ('Il server non risponde', true));
    expect(status([], offline: 1), ('1 Shelly non risponde', true)); // un server che non dice ancora i problemi
  });

  testWidgets('la carta «Stato» e la pagina di una luce dicono la causa vera', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final data = jsonDecode(jsonEncode(fixture('devices.json'))) as Map<String, dynamic>;
    final lamp = (data['devices'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere((d) => d['id'] == 'c4dd57000003');
    const text = 'La Shelly «Lampada» ha staccato per troppo carico', remedy = 'Togli un po\' di carico, poi riaccendila.';
    ((lamp['channels'] as List<dynamic>).single as Map<String, dynamic>)['errore'] = problem('luce', 'carico', text, remedy: remedy);
    data['problemi'] = [problem('luce', 'carico', text, remedy: remedy)];
    await tester.pumpWidget(app(FakeServer(home: data), const HomePage()));
    await tester.pumpAndSettle();
    expect(find.text(text), findsOneWidget);
    await tester.tap(find.text(text)); // nella carta ci sta solo l'inizio: toccandola si legge anche il rimedio
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('$text. $remedy'), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      await tester.pump(const Duration(seconds: 1)); // il messaggio se ne va, e lascia libera la barra delle schede
    }
    await tester.pumpAndSettle();
    await tester.tap(find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == 'Secondo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Troppo carico', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Lampada'));
    await tester.pumpAndSettle();
    expect(find.text('$text. $remedy'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  test('i messaggi del viaggio fino al server', () async {
    String message(int status, Object? body) => ApiException.response(status, body).message;
    expect(message(502, null), 'casa-server non risponde sul Raspberry');
    expect(message(500, null), 'Errore del server (500)');
    expect(message(422, {'detail': [1]}), 'Richiesta non valida');
    final lost = CasaApi(base: Uri.parse('https://casa.test/'), token: () async => 'x', client: MockClient((_) async => throw http.ClientException('rete')));
    await expectLater(lost.devices(), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('controlla la connessione'))));
  });
}

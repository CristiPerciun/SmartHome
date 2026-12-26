// L'app di prova, senza Raspberry: un accesso finto (va bene qualsiasi email e password; il
// saluto prende il nome dall'email) e una casa in memoria che risponde come casa-server. Le luci
// si accendono davvero, «Cerca», «Esco di casa» ed «Entro in casa» funzionano.
//   flutter run -d chrome -t lib/main_demo.dart
//   flutter build web -t lib/main_demo.dart -o build/demo
// La build vera parte sempre da lib/main.dart.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'api.dart';
import 'main.dart' show CasaApp, sistemFonts;
import 'state/auth.dart';
import 'state/home.dart';

void main() {
  final house = DemoHouse();
  runApp(ProviderScope(
    overrides: [
      authServiceProvider.overrideWithValue(DemoAuth()),
      apiProvider.overrideWithValue(CasaApi(
        base: Uri.parse('https://casa.prova/casa/api/'),
        client: MockClient(house.handle),
        token: () async => 'prova',
      )),
    ],
    child: const CasaApp(font: sistemFonts),
  ));
}

class DemoAuth implements AuthService {
  String? _user;

  /// Il nome scelto in Impostazioni; se no quello preso dall'email.
  String? _name;
  final _changes = StreamController<String?>.broadcast();

  @override
  Stream<String?> userIds() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn(String email, String password, {bool remember = true}) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _name = null;
    _changes.add(_user = email.trim());
  }

  @override
  Future<void> signOut() async {
    _name = null;
    _changes.add(_user = null);
  }

  @override
  Future<String?> token() async => _user == null ? null : 'prova';

  /// «cristian.rossi@…» → «Cristian», finché non lo si cambia in Impostazioni.
  @override
  String? get userName {
    if (_name case final name?) return name.isEmpty ? null : name;
    final first = (_user ?? '').split('@').first.split(RegExp(r'[._+-]')).first;
    return first.isEmpty ? null : first[0].toUpperCase() + first.substring(1);
  }

  @override
  Future<String?> refreshName() async => userName;

  @override
  Future<void> changeName(String name) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _name = name.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).join(' ');
  }

  /// Nella prova ogni password attuale va bene: conta solo la regola degli 8 caratteri.
  @override
  Future<int> changePassword(String current, String next) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (next.length < 8) throw const AuthFailure('La password deve avere almeno 8 caratteri');
    return 0;
  }
}

/// La casa di prova: le stanze vere del modello 3D e nove Shelly, una delle quali spenta.
class DemoHouse {
  final _rooms = [
    for (final (id, name, floor) in const [
      ('autorimessa', 'Autorimessa', 'Piano terra'),
      ('bagno-pt', 'Bagno', 'Piano terra'),
      ('cantina', 'Cantina', 'Piano terra'),
      ('scala', 'Scala', 'Piano terra'),
      ('cucina', 'Cucina', 'Primo piano'),
      ('soggiorno', 'Soggiorno', 'Primo piano'),
      ('albero', 'Albero di Natale', 'Primo piano'),
      ('portico', 'Portico', 'Primo piano'),
      ('camera-fronte', 'Camera sul fronte', 'Secondo piano'),
      ('bagno-p2', 'Bagno', 'Secondo piano'),
      ('disimpegno', 'Disimpegno', 'Secondo piano'),
      ('camera-retro', 'Camera sul retro', 'Secondo piano'),
      ('cabina-armadio', 'Cabina armadio', 'Secondo piano'),
      ('terrazzo', 'Terrazzo', 'Secondo piano'),
      ('giardino', 'Giardino', 'Esterno'),
    ])
      {'id': id, 'name': name, 'floor': floor},
  ];

  final _devices = <Map<String, dynamic>>[
    _device('c4dd57000002', 'Soggiorno', 'SNSW-102P16EU', 2, 22, [
      _channel(0, 'switch', 'Lampadario', null),
      _channel(1, 'switch', 'Faretti', 'soggiorno', on: true, power: 42.5),
    ]),
    _device('c4dd57000010', 'Presa albero', 'SNSW-102P16EU', 2, 31, [
      _channel(0, 'switch', 'Albero di Natale', 'albero', on: true, power: 6.9),
    ]),
    _device('c4dd57000006', 'Cucina', 'SNSW-001P16EU', 2, 26, [_channel(0, 'switch', 'Luce cucina', 'cucina')]),
    _device('c4dd57000003', 'Camera retro', 'SNDM-0013US', 2, 23, [
      _channel(0, 'light', 'Lampada', 'camera-retro', on: true, brightness: 60),
    ]),
    _device('c4dd57000007', 'Camera fronte', 'SNDM-0013US', 2, 27, [
      _channel(0, 'light', 'Abat-jour', 'camera-fronte', brightness: 40),
    ]),
    _device('a4cf12000008', 'Bagno sopra', 'SHSW-1', 1, 29, [_channel(0, 'switch', 'Specchio', 'bagno-p2')]),
    _device('a4cf12000001', 'Garage', 'SHSW-PM', 1, 21, [_channel(0, 'switch', 'Luce garage', 'autorimessa')]),
    _device('c4dd57000009', 'Giardino', 'SNSW-001X16EU', 2, 30, [_channel(0, 'switch', 'Luci giardino', 'giardino')]),
    {..._device('c4dd57000005', 'Portico', 'SNSW-001X16EU', 2, 25, const []), 'online': false},
  ];

  // la TV della sala, già abbinata
  var _tvOn = false, _tvMuted = false;
  var _tvVolume = 18;
  String? _tvApp;
  static const _tvApps = {'netflix': 'Netflix', 'youtube': 'YouTube', 'prime': 'Prime Video', 'disney': 'Disney+'};

  Map<String, dynamic> _tv() => {
        'configured': true,
        'paired': true,
        'available': true,
        'on': _tvOn,
        'app': _tvOn ? _tvApp : null,
        'volume': {'level': _tvVolume, 'max': 100, 'muted': _tvMuted},
        'apps': [for (final e in _tvApps.entries) {'id': e.key, 'name': e.value}],
      };

  void _tvCommand(Map<String, dynamic> body) {
    if (body['on'] case final bool on) _tvOn = on;
    switch (body['volume']) {
      case 'su':
        _tvVolume = (_tvVolume + 1).clamp(0, 100);
        _tvMuted = false;
      case 'giu':
        _tvVolume = (_tvVolume - 1).clamp(0, 100);
      case 'muto':
        _tvMuted = !_tvMuted;
    }
    if (body['app'] case final String app) {
      _tvOn = true;
      _tvApp = _tvApps[app];
    }
    if (body['tasto'] == 'home') _tvApp = null;
  }

  static Map<String, dynamic> _device(String id, String name, String model, int gen, int ip, List<Map<String, dynamic>> channels) =>
      {'id': id, 'ip': '192.168.1.$ip', 'gen': gen, 'model': model, 'name': name, 'online': true, 'channels': channels};

  static Map<String, dynamic> _channel(int id, String kind, String label, String? room,
          {bool on = false, int? brightness, double? power}) =>
      {
        'id': id,
        'kind': kind,
        'name': label,
        'on': on,
        'brightness': brightness,
        'power': kind == 'switch' ? (on ? (power ?? 18.0) : 0.0) : power,
        'label': label,
        'room': room,
      };

  Future<http.Response> handle(http.Request r) async {
    await Future<void>.delayed(const Duration(milliseconds: 180)); // la rete di casa
    final path = r.url.path.replaceFirst('/casa/api/', '').split('/');
    final body = r.body.isEmpty ? const <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;

    switch ((r.method, path)) {
      case ('GET', ['rooms']):
        return _json({'rooms': _rooms});
      case ('GET', ['tv']):
        return _json(_tv());
      case ('POST', ['tv']):
        _tvCommand(body);
        return _json(_tv());
      case ('POST', ['tv', 'abbina']):
        return _json({'ok': true});
      case ('POST', ['tv', 'abbina', 'codice']):
        return _json(_tv());
      case ('GET', ['devices']):
        return _json({'devices': _devices, 'discovering': false, 'last_discovery': null});
      case ('POST', ['discover']):
        await Future<void>.delayed(const Duration(milliseconds: 1400));
        return _json({'found': _devices.length, 'devices': _devices});
      case ('POST', ['scenes', 'all-off']):
        var off = 0;
        for (final d in _devices.where((d) => d['online'] == true)) {
          for (final ch in d['channels'] as List<Map<String, dynamic>>) {
            if (ch['on'] == true && ch['room'] != null) {
              _set(ch, on: false);
              off++;
            }
          }
        }
        return _json({'turned_off': off, 'failed': 0, 'devices': _devices});
      case (final method, ['devices', final id, 'channels', final n]):
        final device = _devices.where((d) => d['id'] == id).firstOrNull;
        final ch = (device?['channels'] as List<Map<String, dynamic>>?)?.where((c) => '${c['id']}' == n).firstOrNull;
        if (device == null || ch == null) return _json({'detail': 'Uscita non trovata'}, 404);
        if (method == 'PATCH') {
          if (body.containsKey('room')) ch['room'] = body['room'];
          if (body['label'] case final String label when label.isNotEmpty) ch['label'] = label;
          return _json({'device': device});
        }
        if (device['online'] != true) return _json({'detail': 'La Shelly «${device['name']}» non risponde'}, 503);
        _set(ch, on: body['on'] as bool?, brightness: body['brightness'] as int?);
        return _json({'device': device});
    }
    return _json({'detail': 'Not Found'}, 404);
  }

  void _set(Map<String, dynamic> ch, {bool? on, int? brightness}) {
    if (on != null) ch['on'] = on;
    if (brightness != null) ch['brightness'] = brightness;
    if (ch['kind'] == 'switch') ch['power'] = ch['on'] == true ? (ch['label'] == 'Faretti' ? 42.5 : 18.0) : 0.0;
  }

  static http.Response _json(Object body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json'});
}

// Pezzi comuni dei test: un casa-server finto che risponde con le risposte vere di
// test/fixtures (generate dal server) e un accesso finto al posto di quello del server.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:casa_app/api.dart';
import 'package:casa_app/state/auth.dart';
import 'package:casa_app/state/home.dart';
import 'package:casa_app/state/notices.dart';
import 'package:casa_app/state/phone_push.dart';
import 'package:casa_app/state/phone_push_stub.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/state/settings.dart';
import 'package:casa_app/state/view.dart';
import 'package:casa_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Object fixture(String name) => jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Object;

http.Response jsonResponse(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

class FakeServer {
  FakeServer({this.down = false, this.tv, this.heating, this.scenes, this.gas, this.home});

  /// Le Shelly e i problemi della casa come li direbbe GET devices; null: quelli di test/fixtures/devices.json.
  Map<String, dynamic>? home;

  /// Il gas come lo direbbe GET gas; null: un server senza l'account di NeN.
  Map<String, dynamic>? gas;

  /// Il gas di test/fixtures/gas.json, un contratto inventato: 520 Smc dal 1° maggio, sette mesi di NeN e due
  /// settimane di ore di caldaia con gli scenari di [calore], fino a lunedì 14 dicembre alle 10.
  static Map<String, dynamic> consumi() => fixture('gas.json') as Map<String, dynamic>;

  /// Se non è null, rileggere NeN risponde con questo errore (503).
  String? gasError;

  /// Gli Smc per scenario ricevuti da POST gas/simulazione.
  final simulated = <Map<String, dynamic>>[];

  /// Gli avvisi come li direbbe GET avvisi; null: un server di prima degli avvisi (404).
  Map<String, dynamic>? notices;

  static Map<String, dynamic> phoneNotices() => fixture('avvisi.json') as Map<String, dynamic>;

  /// Se non è null, segnare il telefono e la prova rispondono con questo errore (503).
  String? noticesError;

  /// Il dito sul touchpad: quello che riceve POST tv/puntatore.
  final pointer = <Map<String, dynamic>>[];

  /// Le scene come le direbbe GET scenes; null: un server di prima delle scene (404).
  Map<String, dynamic>? scenes;

  /// Le scene di test/fixtures/scene.json: «Entro in casa» (Luce garage e Faretti), «Sera» (la Lampada
  /// al 35%, i Faretti spenti, la TV; da sola dal lunedì al venerdì alle 19:30) e «Notte» (al tramonto).
  static Map<String, dynamic> casaScenes() => fixture('scene.json') as Map<String, dynamic>;

  /// Il riscaldamento come lo direbbe GET termostato; null: un server senza termostato (404).
  Map<String, dynamic>? heating;

  /// Il termostato «Calore» di test/fixtures/termostato.json: a mano a 21°, con la settimana di tre
  /// scenari a orario (Mattina, Sera, Weekend), la base a 17° e «Fuori casa» per «Esco di casa».
  static Map<String, dynamic> calore() => fixture('termostato.json') as Map<String, dynamic>;

  /// Se non è null, salvare scenari e temperatura di base risponde con questo errore (503).
  String? heatingError;

  /// La TV come la direbbe GET tv; null: un server senza TV, di prima della TV (404).
  Map<String, dynamic>? tv;

  /// Una TV come quella della sala: abbinata, raggiungibile, spenta; [paired] false per l'abbinamento.
  static Map<String, dynamic> livingRoomTv({bool paired = true}) => {
        'configured': true,
        'paired': paired,
        'available': paired,
        'on': false,
        'app': null,
        'volume': {'level': 12, 'max': 100, 'muted': false},
        'apps': [
          {'id': 'netflix', 'name': 'Netflix'},
          {'id': 'youtube', 'name': 'YouTube'},
        ],
      };

  /// Il server non risponde: 502 da nginx, come quando casa-server è spento.
  bool down;

  /// Una TV che ci mette un po': dopo «accendi» il server risponde con la richiesta in corso
  /// (target), e la TV risulta accesa solo alla lettura dopo.
  bool tvSlow = false;

  /// Se non è null, i comandi alle uscite rispondono con questo errore.
  int? commandError;

  /// Se non è null, ogni risposta aspetta che si completi: una rete lenta, con le richieste ancora in viaggio.
  Completer<void>? hold;

  /// La sessione è stata chiusa sul Raspberry (scaduta, password cambiata, «scollega»): 401.
  bool sessionClosed = false;

  /// «METODO percorso» di ogni richiesta, nell'ordine.
  final calls = <String>[];

  /// Il corpo JSON dell'ultima richiesta per «METODO percorso».
  final bodies = <String, Object?>{};

  /// I comandi mandati alla TV, nell'ordine.
  final tvCommands = <Object?>[];

  CasaApi api() => CasaApi(
        base: Uri.parse('https://casa.test/casa/api/'),
        token: () async => 'token-di-prova',
        client: MockClient(_handle),
      );

  /// La TV finta: accende e spegne, apre le app, si abbina con il codice A1B2C3.
  http.Response _tv(String call, Map<String, dynamic>? body) {
    final tv = this.tv;
    if (tv == null) return jsonResponse({'detail': 'Not Found'}, 404);
    switch (call) {
      case 'GET tv':
        if (tv['target'] case final bool target) {
          tv['on'] = target;
          tv['target'] = null;
        }
        return jsonResponse(tv);
      case 'POST tv':
        if (tv['paired'] != true) return jsonResponse({'detail': 'La TV va abbinata: Impostazioni → TV'}, 503);
        tvCommands.add(body);
        if (body?['on'] case final bool on) {
          if (tvSlow) {
            tv['target'] = on;
          } else {
            tv['on'] = on;
          }
        }
        if (body?['app'] case final String app) {
          tv['on'] = true;
          tv['app'] = {'netflix': 'Netflix', 'youtube': 'YouTube'}[app];
        }
        return jsonResponse(tv);
      case 'POST tv/puntatore':
        pointer.add(body!);
        return jsonResponse({'ok': true});
      case 'POST tv/abbina':
        return jsonResponse({'ok': true});
      case 'POST tv/abbina/codice':
        if ('${body?['code']}'.toUpperCase() != 'A1B2C3') {
          return jsonResponse({'detail': 'Codice sbagliato: scrivi i 6 caratteri che vedi sulla TV'}, 400);
        }
        tv['paired'] = true;
        tv['available'] = true;
        return jsonResponse(tv);
    }
    return jsonResponse({'detail': 'Not Found'}, 404);
  }

  /// Il riscaldamento finto: i comandi cambiano temperatura e modo (e chiudono la pausa di «Esco di
  /// casa»), gli scenari si aggiungono, si cambiano (e vanno in fondo, come sul server) e si tolgono.
  http.Response _heating(String call, Map<String, dynamic>? body) {
    final h = heating;
    if (h == null) return jsonResponse({'detail': 'Not Found'}, 404);
    final t = (h['thermostats'] as List<dynamic>).first as Map<String, dynamic>;
    final scenari = h['scenari'] as List<dynamic>;
    Map<String, dynamic>? scenario(String id) => scenari.cast<Map<String, dynamic>>().where((s) => s['id'] == id).firstOrNull;
    final id = call.split('/').length > 2 ? call.split('/')[2] : '';
    final error = heatingError;
    if (error != null && call != 'GET termostato' && call != 'POST termostato/aggiorna') {
      return jsonResponse({'detail': error}, 503);
    }
    switch (call) {
      case 'GET termostato':
      case 'POST termostato/aggiorna':
        return jsonResponse(h);
      case 'POST termostato':
        if (body?['temperatura'] case final num v) {
          t['setpoint'] = v;
          t['mode'] = 'manual';
        }
        if (body?['modo'] case final String m) t['mode'] = {'auto': 'auto', 'manuale': 'manual', 'spento': 'off'}[m];
        t['pending'] = true;
        h['fuori'] = null;
        return jsonResponse(h);
      case 'POST termostato/scenari':
        final leave = body?['quando'] == 'esco';
        if (leave) scenari.removeWhere((s) => (s as Map)['quando'] == 'esco');
        scenari.add({'id': 'nuovo', 'colore': leave ? null : 3, 'giorni': <int>[], 'dalle': null, 'alle': null, ...?body});
        return jsonResponse({...h, 'creato': 'nuovo'});
      case 'POST termostato/base':
        h['base'] = body?['temperatura'];
        return jsonResponse(h);
      case 'POST termostato/rientro':
        final ended = (h['fuori'] as Map<String, dynamic>?)?['nome'];
        if (ended != null) {
          h['fuori'] = null;
          t['mode'] = 'auto';
          t['pending'] = true;
        }
        return jsonResponse({...h, 'ripreso': ended});
    }
    final s = scenario(id);
    if (s == null) return jsonResponse({'detail': 'Scenario non trovato'}, 404);
    if (call.endsWith('/attivo')) {
      s['attivo'] = body?['attivo'];
      return jsonResponse(h);
    }
    if (call.startsWith('PATCH termostato/scenari/')) {
      s.addAll(body ?? const {});
      scenari
        ..remove(s)
        ..add(s);
      return jsonResponse(h);
    }
    if (call.startsWith('DELETE termostato/scenari/')) {
      scenari.remove(s);
      return jsonResponse(h);
    }
    return jsonResponse({'detail': 'Not Found'}, 404);
  }

  /// Le scene finte: si aggiungono («nuova»), si cambiano («Entro in casa» solo nelle luci), si tolgono
  /// e si fanno: il risultato è quello vero di «Sera» con il nome della scena.
  http.Response _scenes(String call, Map<String, dynamic>? body) {
    final s = scenes;
    if (s == null) return jsonResponse({'detail': 'Not Found'}, 404);
    final list = s['scene'] as List<dynamic>;
    Map<String, dynamic>? scene(String id) => list.cast<Map<String, dynamic>>().where((x) => x['id'] == id).firstOrNull;
    Map<String, dynamic> ran(String name) => {...fixture('scena_sera_avviata.json') as Map<String, dynamic>, 'scena': name};
    switch (call) {
      case 'GET scenes':
        return jsonResponse(s);
      case 'POST scenes':
        list.add({'id': 'nuova', ...?body});
        return jsonResponse({...s, 'creata': 'nuova'});
      case 'POST scenes/prova':
        return jsonResponse(ran('${body?['nome']}'));
    }
    final parts = call.split(' ').last.split('/');
    final found = parts.length > 1 ? scene(parts[1]) : null;
    if (found == null) return jsonResponse({'detail': 'Scena non trovata'}, 404);
    if (call.startsWith('PATCH ')) {
      found.addAll(found['fissa'] == true ? {'luci': body?['luci']} : body ?? const {});
      return jsonResponse(s);
    }
    if (call.startsWith('DELETE ')) {
      if (found['fissa'] == true) return jsonResponse({'detail': '«${found['nome']}» non si toglie: puoi cambiarne le luci'}, 422);
      list.remove(found);
      return jsonResponse(s);
    }
    if (call.endsWith('/avvia')) return jsonResponse(ran('${found['nome']}'));
    return jsonResponse({'detail': 'Not Found'}, 404);
  }

  /// «Esco di casa» sul riscaldamento: la settimana in pausa con lo scenario per uscire, se c'è e se
  /// il termostato non è spento.
  Map<String, dynamic>? _leave() {
    final h = heating;
    final s = (h?['scenari'] as List<dynamic>?)?.cast<Map<String, dynamic>>().where((s) => s['quando'] == 'esco').firstOrNull;
    if (h == null || s == null) return null;
    final t = (h['thermostats'] as List<dynamic>).first as Map<String, dynamic>;
    if (t['mode'] == 'off') return null;
    h['fuori'] = {'scenario': s['id'], 'nome': s['nome'], 'dal': 1765702800};
    t['mode'] = s['temperatura'] == null ? 'off' : 'manual';
    t['setpoint'] = s['temperatura'] ?? t['setpoint'];
    t['pending'] = true;
    return {'scenario': s['nome'], 'error': null};
  }

  Future<http.Response> _handle(http.Request r) async {
    final path = r.url.path.replaceFirst('/casa/api/', '');
    final call = '${r.method} $path';
    calls.add(call);
    if (r.body.isNotEmpty) bodies[call] = jsonDecode(r.body);
    await hold?.future;
    if (down) return http.Response('<html>502 Bad Gateway</html>', 502);
    if (sessionClosed) return jsonResponse({'detail': 'Sessione scaduta o chiusa: entra di nuovo'}, 401);
    final devices = (home ?? fixture('devices.json') as Map<String, dynamic>)['devices'];
    if (path == 'tv' || path.startsWith('tv/')) return _tv(call, r.body.isEmpty ? null : jsonDecode(r.body) as Map<String, dynamic>);
    if (path == 'termostato' || path.startsWith('termostato/')) {
      return _heating(call, r.body.isEmpty ? null : jsonDecode(r.body) as Map<String, dynamic>);
    }
    if (path == 'scenes' || (path.startsWith('scenes/') && path != 'scenes/all-off')) {
      return _scenes(call, r.body.isEmpty ? null : jsonDecode(r.body) as Map<String, dynamic>);
    }
    if (path == 'avvisi' || path.startsWith('avvisi/')) {
      if (notices == null) return jsonResponse({'detail': 'Not Found'}, 404);
      if (call == 'GET avvisi') return jsonResponse(notices);
      final error = noticesError;
      if (error != null) return jsonResponse({'detail': error}, 503);
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      return jsonResponse(path == 'avvisi/prova' ? {'ok': true} : {'attivo': path == 'avvisi/telefono', 'tipi': body['tipi'] ?? <String>[]});
    }
    switch (call) {
      case 'GET rooms':
        return jsonResponse(fixture('rooms.json'));
      case 'GET devices':
        return jsonResponse(home ?? fixture('devices.json'));
      case 'POST scenes/all-off':
        return jsonResponse({'turned_off': 2, 'failed': 0, 'devices': devices, 'riscaldamento': ?_leave()});
      case 'POST discover':
        return jsonResponse({'found': 5, 'devices': devices});
      case 'GET gas':
        return jsonResponse(gas ?? {'configured': false});
      case 'POST gas/simulazione':
        final error = gasError;
        if (error != null) return jsonResponse({'detail': error}, 503);
        final smc = (jsonDecode(r.body) as Map<String, dynamic>)['smc'] as Map<String, dynamic>;
        simulated.add(smc);
        final proposed = {for (final s in consumi()['simulazione'] as List<dynamic>) (s as Map<String, dynamic>)['id']: s};
        gas = {
          ...gas!,
          'simulazione': [
            for (final s in gas!['simulazione'] as List<dynamic>)
              if (!smc.containsKey((s as Map<String, dynamic>)['id'])) s else {...s, 'smc': smc[s['id']] ?? proposed[s['id']]!['smc'], 'scelto': smc[s['id']] != null},
          ],
        };
        return jsonResponse(gas);
      case 'POST gas/aggiorna':
        final error = gasError;
        return error != null ? jsonResponse({'detail': error}, 503) : jsonResponse(gas);
    }
    if (r.method == 'POST' && path.startsWith('devices/')) {
      final error = commandError;
      if (error != null) return jsonResponse(fixture('error_shelly_offline.json'), error);
      if (path == 'devices/c4dd57000002/channels/1') return jsonResponse(fixture('command_faretti_off.json'));
      final id = path.split('/')[1];
      return jsonResponse({'device': (devices as List<dynamic>).firstWhere((d) => (d as Map)['id'] == id)});
    }
    if (r.method == 'PATCH' && path.startsWith('devices/')) return jsonResponse({'ok': true});
    return jsonResponse({'detail': 'Not Found'}, 404);
  }
}

/// Un account solo: la password giusta è «giusta». [name] è il nome del saluto; [freshName], se c'è,
/// quello che il server darebbe rileggendolo (cambiato con utenti.py).
class FakeAuth implements AuthService {
  FakeAuth({String? user = 'utente-di-prova', this.name, this.freshName}) : _user = user;

  String? _user;
  String? name;
  String? freshName;

  /// L'ultimo «Ricordami» dato all'accesso.
  bool? remembered;

  /// Quante sessioni di altri telefoni chiude il cambio di password.
  int closedOthers = 1;
  final _changes = StreamController<String?>.broadcast();

  @override
  String? get userName => _user == null ? null : name;

  @override
  Future<String?> refreshName() async {
    if (freshName != null) name = freshName;
    return userName;
  }

  @override
  Stream<String?> userIds() async* {
    yield _user;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn(String email, String password, {bool remember = true}) async {
    if (password != 'giusta') throw const AuthFailure('Email o password non corrette');
    remembered = remember;
    _user = email;
    _changes.add(email);
  }

  @override
  Future<void> changeName(String value) async {
    final clean = value.trim();
    if (clean.length > 40) throw const AuthFailure('Il nome può avere al massimo 40 caratteri');
    name = clean.isEmpty ? null : clean;
  }

  @override
  Future<int> changePassword(String current, String next) async {
    if (current != 'giusta') throw const AuthFailure('La password attuale non è giusta');
    return closedOthers;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    _changes.add(null);
  }

  @override
  Future<String?> token() async => _user == null ? null : 'token-di-prova';
}

/// Il giorno dei test: lunedì 14 dicembre 2026, alle 10.
DateTime testNow() => DateTime(2026, 12, 14, 10);

/// Il server e l'accesso finti, preferenze in memoria, l'orologio fermo e niente aggiornamento ogni 4 secondi.
List<Override> fakes(FakeServer server, {AuthService? auth, PrefsStore? prefs, PhonePush? push}) => [
      authServiceProvider.overrideWithValue(auth ?? FakeAuth()),
      apiProvider.overrideWithValue(server.api()),
      pollIntervalProvider.overrideWithValue(null),
      prefsStoreProvider.overrideWithValue(prefs ?? MemoryPrefsStore()),
      clockProvider.overrideWithValue(testNow),
      phonePushProvider.overrideWithValue(push ?? MemoryPhonePush()),
    ];

/// Una schermata con il tema chiaro dell'app e il carattere di sistema.
Widget app(FakeServer server, Widget home, {AuthService? auth, PrefsStore? prefs, PhonePush? push}) => ProviderScope(
      overrides: fakes(server, auth: auth, prefs: prefs, push: push),
      child: MaterialApp(theme: casaTheme(Casa.light()), home: home),
    );

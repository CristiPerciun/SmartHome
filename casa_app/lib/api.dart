import 'dart:convert';

import 'package:http/http.dart' as http;

import 'errors.dart';
import 'models.dart';
import 'state/phone_push.dart' show PhoneKeys;

export 'errors.dart' show ApiException;

/// L'app è servita da casa-server su `https://<dominio>/casa/` e le API sono in `/casa/api/`,
/// quindi l'indirizzo si ricava dalla pagina stessa. Per provarla con `flutter run`:
/// `flutter run -d chrome --dart-define=CASA_API=https://<dominio>/casa/api/`
/// (e CASA_DEV_CORS=1 nel .env del server).
const String _apiFromBuild = String.fromEnvironment('CASA_API');

Uri defaultApiBase() {
  if (_apiFromBuild.isNotEmpty) {
    return Uri.parse(_apiFromBuild.endsWith('/') ? _apiFromBuild : '$_apiFromBuild/');
  }
  return Uri.base.resolve('api/');
}

class DiscoverResult {
  const DiscoverResult(this.found, this.devices);

  final int found;
  final List<Device> devices;
}

class AllOffResult {
  const AllOffResult(this.turnedOff, this.failed, this.devices, {this.heatingScenario, this.heatingError});

  final int turnedOff;
  final int failed;
  final List<Device> devices;

  /// Lo scenario del riscaldamento che «Esco di casa» ha usato, e l'errore se non è partito.
  final String? heatingScenario, heatingError;
}

class CasaApi {
  /// [token] dà il token della sessione, quello che casa-server ha dato al login:
  /// il server lo controlla a ogni richiesta.
  CasaApi({Uri? base, http.Client? client, required Future<String?> Function() token})
      : base = base ?? defaultApiBase(),
        _client = client ?? http.Client(),
        _token = token;

  final Uri base;
  final http.Client _client;
  final Future<String?> Function() _token;

  Future<List<Room>> rooms() async {
    return _read('GET', 'rooms', (data) => [
          for (final r in (data['rooms'] as List<dynamic>?) ?? const <dynamic>[]) Room.fromJson(r as Map<String, dynamic>),
        ]);
  }

  Future<List<Device>> devices() async => (await home()).devices;

  /// Le Shelly, e i problemi di tutti i dispositivi di casa (nessuno, da un server che non li dice ancora).
  Future<({List<Device> devices, List<DeviceProblem> problems})> home() =>
      _read('GET', 'devices', (data) => (devices: devicesFromJson(data['devices']), problems: DeviceProblem.listFromJson(data['problemi'])));

  /// Fa cercare subito le Shelly sulla rete di casa (il server lo fa anche da solo ogni 30 minuti).
  Future<DiscoverResult> discover() =>
      _read('POST', 'discover', (data) => DiscoverResult((data['found'] as num?)?.toInt() ?? 0, devicesFromJson(data['devices'])));

  /// body: {'on': true|false}, {'brightness': 1-100}, {'action': 'open'|'close'|'stop'} o {'position': 0-100}.
  Future<Device> command(String deviceId, int channelId, Map<String, dynamic> body) =>
      _read('POST', 'devices/$deviceId/channels/$channelId', (data) => Device.fromJson(data['device'] as Map<String, dynamic>), body);

  /// Stanza (null = nessuna) e nome dell'uscita; un nome vuoto torna a quello della Shelly.
  Future<void> assign(String deviceId, int channelId, {required String? room, required String label}) async {
    await _send('PATCH', 'devices/$deviceId/channels/$channelId', {'room': room ?? '', 'label': label});
  }

  /// Spegne le luci accese che sono collegate a una stanza.
  Future<AllOffResult> allOff() => _read('POST', 'scenes/all-off', (data) {
        final heating = data['riscaldamento'] as Map<String, dynamic>?;
        return AllOffResult(
          (data['turned_off'] as num?)?.toInt() ?? 0,
          (data['failed'] as num?)?.toInt() ?? 0,
          devicesFromJson(data['devices']),
          heatingScenario: heating?['scenario'] as String?,
          heatingError: heating?['error'] as String?,
        );
      });

  /// Le scene. Un server di prima delle scene (404) risponde «non le sa fare»: l'app fa come prima.
  Future<ScenesState> scenes() async {
    try {
      return await _read('GET', 'scenes', ScenesState.fromJson);
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 405) return const ScenesState(loaded: true);
      rethrow;
    }
  }

  /// Una nuova scena: le scene, e l'id che il server le ha dato.
  Future<(ScenesState, String?)> sceneAdd(HomeScene s) async {
    return _read('POST', 'scenes', (data) => (ScenesState.fromJson(data), data['creata'] as String?), s.toJson());
  }

  Future<ScenesState> sceneUpdate(String id, HomeScene s) async =>
      _read('PATCH', 'scenes/${Uri.encodeComponent(id)}', ScenesState.fromJson, s.toJson());

  Future<ScenesState> sceneRemove(String id) async => _read('DELETE', 'scenes/${Uri.encodeComponent(id)}', ScenesState.fromJson);

  /// Fa una scena salvata.
  Future<SceneRun> sceneRun(String id) async => _read('POST', 'scenes/${Uri.encodeComponent(id)}/avvia', SceneRun.fromJson);

  /// «Prova adesso»: fa una scena non ancora salvata.
  Future<SceneRun> sceneTry(HomeScene s) async => _read('POST', 'scenes/prova', SceneRun.fromJson, s.toJson());

  /// La TV della sala. Un server senza TV, o di prima della TV (404), risponde «non configurata».
  Future<TvState> tv() async {
    try {
      return await _read('GET', 'tv', TvState.fromJson);
    } on ApiException catch (e) {
      if (e.status == 404) return const TvState();
      rethrow;
    }
  }

  /// body: {'on': true|false}, {'volume': 'su'|'giu'|'muto'}, {'app': 'netflix'|'youtube'|'prime'|'disney'},
  /// {'tasto': 'su'|'giu'|'sinistra'|'destra'|'ok'|'home'|'indietro'|'play'|'invio'}, o la tastiera:
  /// {'cancella': 2, 'testo': 'ni'} (prima cancella, poi scrive nel campo attivo della TV).
  Future<TvState> tvCommand(Map<String, dynamic> body) async => _read('POST', 'tv', TvState.fromJson, body);

  /// Il puntatore del browser della TV: {'x': 12.5, 'y': -3} lo sposta, {'clic': true} clicca dov'è.
  Future<void> tvPointer(Map<String, dynamic> body) async {
    await _send('POST', 'tv/puntatore', body);
  }

  /// Il gas: i mesi di NeN, la stima e la previsione. 404 vuol dire un server senza gas: allora
  /// l'app non lo mostra.
  Future<GasState> gas() async {
    try {
      return await _read('GET', 'gas', GasState.fromJson);
    } on ApiException catch (e) {
      if (e.status == 404) return const GasState();
      rethrow;
    }
  }

  /// Fa rileggere subito NeN al server.
  Future<GasState> gasRefresh() async => _read('POST', 'gas/aggiorna', GasState.fromJson);

  /// La simulazione: quanti Smc al mese dare agli scenari indicati; null torna alla proposta.
  Future<GasState> gasSimulate(Map<String, double?> smc) async => _read('POST', 'gas/simulazione', GasState.fromJson, {'smc': smc});

  /// La TV mostra sullo schermo il codice per abbinarla.
  Future<void> tvPairStart() async {
    await _send('POST', 'tv/abbina');
  }

  /// Il codice di 6 caratteri che si legge sulla TV.
  Future<TvState> tvPairFinish(String code) async => _read('POST', 'tv/abbina/codice', TvState.fromJson, {'code': code});

  /// Il riscaldamento. Un server senza termostato, o di prima del termostato (404), risponde «non configurato».
  Future<HeatingState> heating() async {
    try {
      return await _read('GET', 'termostato', HeatingState.fromJson);
    } on ApiException catch (e) {
      if (e.status == 404) return const HeatingState();
      rethrow;
    }
  }

  /// body: {'temperatura': 21.5} (finché non si cambia), con 'ore': 2 o 'fino_a': '07:00' a tempo;
  /// {'modo': 'auto'} la settimana, {'modo': 'spento'} solo l'antigelo.
  Future<HeatingState> heatingCommand(Map<String, dynamic> body) async => _read('POST', 'termostato', HeatingState.fromJson, body);

  /// Fa rileggere subito il termostato dal cloud.
  Future<HeatingState> heatingRefresh() async => _read('POST', 'termostato/aggiorna', HeatingState.fromJson);

  /// Un nuovo scenario: lo stato, e l'id che il server gli ha dato. Uno scenario a orario riscrive la
  /// settimana del termostato: se il cloud di Finder non la prende, non si salva (503).
  Future<(HeatingState, String?)> scenarioAdd(HeatingScenario s) async {
    return _read('POST', 'termostato/scenari', (data) => (HeatingState.fromJson(data), data['creato'] as String?), s.toJson());
  }

  Future<HeatingState> scenarioUpdate(String id, HeatingScenario s) async =>
      _read('PATCH', 'termostato/scenari/${Uri.encodeComponent(id)}', HeatingState.fromJson, s.toJson());

  /// L'interruttore di uno scenario: spento resta nell'elenco, ma il termostato non lo fa.
  Future<HeatingState> scenarioEnabled(String id, bool enabled) =>
      _read('POST', 'termostato/scenari/${Uri.encodeComponent(id)}/attivo', HeatingState.fromJson, {'attivo': enabled});

  Future<HeatingState> scenarioRemove(String id) async =>
      _read('DELETE', 'termostato/scenari/${Uri.encodeComponent(id)}', HeatingState.fromJson);

  /// La temperatura di base: quella delle ore della settimana senza scenari.
  Future<HeatingState> heatingBase(double temperature) async =>
      _read('POST', 'termostato/base', HeatingState.fromJson, {'temperatura': temperature});

  /// «Entro in casa»: finisce la pausa di «Esco di casa». Lo stato, e lo scenario che è finito (null: non
  /// si era fuori).
  Future<(HeatingState, String?)> heatingBack() async {
    return _read('POST', 'termostato/rientro', (data) => (HeatingState.fromJson(data), data['ripreso'] as String?));
  }

  /// Gli avvisi sul telefono: la chiave per abbonarsi e i gruppi. Un server di prima (404) non li manda.
  Future<NoticesInfo> notices() async {
    try {
      return await _read('GET', 'avvisi', NoticesInfo.fromJson);
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 405) return const NoticesInfo();
      rethrow;
    }
  }

  /// Segna questo telefono, o ne cambia i gruppi: quelli che il server tiene. [page] è l'app che un avviso apre.
  Future<Set<String>> noticesOn(PhoneKeys phone, {required String page, required Set<String> kinds}) => _read(
      'POST', 'avvisi/telefono', (data) => {for (final k in (data['tipi'] as List<dynamic>?) ?? const <dynamic>[]) k as String},
      {...phone.toJson(), 'pagina': page, 'tipi': kinds.toList()});

  Future<void> noticesOff(String endpoint) async {
    await _send('POST', 'avvisi/telefono/togli', {'endpoint': endpoint});
  }

  /// Un avviso di prova, solo a questo telefono.
  Future<void> noticesTest(String endpoint) async {
    await _send('POST', 'avvisi/prova', {'endpoint': endpoint});
  }

  /// Una richiesta e la lettura della sua risposta: se i dati non hanno la forma attesa è un [ApiException].
  Future<T> _read<T>(String method, String path, T Function(Map<String, dynamic> data) read, [Map<String, dynamic>? body]) async {
    final data = await _send(method, path, body);
    return understood(() => read(data));
  }

  Future<Map<String, dynamic>> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final token = await _token();
    if (token == null) {
      throw ApiException('Login richiesto', status: 401);
    }
    return sendJson(_client, method, base.resolve(path), token: token, body: body);
  }
}

/// Una richiesta JSON a casa-server, con il token della sessione se c'è: la risposta,
/// oppure [ApiException] con il messaggio da mostrare.
Future<Map<String, dynamic>> sendJson(http.Client client, String method, Uri url,
    {String? token, Map<String, dynamic>? body}) async {
  final request = http.Request(method, url);
  if (token != null) request.headers['Authorization'] = 'Bearer $token';
  request.headers['Accept'] = 'application/json';
  if (body != null) {
    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode(body);
  }
  final response = await _exchange(client, request);
  final text = utf8.decode(response.bodyBytes, allowMalformed: true);
  Object? data;
  try {
    data = text.isEmpty ? null : jsonDecode(text);
  } on FormatException {
    data = null;
  }
  final status = response.statusCode;
  if (status >= 400) throw ApiException.response(status, data);
  if (data is! Map<String, dynamic>) throw ApiException.unknown();
  return data;
}

Future<http.Response> _exchange(http.Client client, http.Request request) async {
  try {
    final streamed = await client.send(request).timeout(const Duration(seconds: 25));
    return await http.Response.fromStream(streamed).timeout(const Duration(seconds: 25));
  } catch (_) {
    throw ApiException.noAnswer();
  }
}

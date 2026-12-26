import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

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

class ApiException implements Exception {
  ApiException(this.message, {this.status = 0});

  final String message;
  final int status;

  /// Accesso da rifare: sessione scaduta o chiusa (401), o rifiutato (403).
  bool get isAuth => status == 401 || status == 403;

  @override
  String toString() => message;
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
    final data = await _send('GET', 'rooms');
    return [
      for (final r in (data['rooms'] as List<dynamic>?) ?? const <dynamic>[]) Room.fromJson(r as Map<String, dynamic>),
    ];
  }

  Future<List<Device>> devices() async {
    final data = await _send('GET', 'devices');
    return devicesFromJson(data['devices']);
  }

  /// Fa cercare subito le Shelly sulla rete di casa (il server lo fa anche da solo ogni 30 minuti).
  Future<DiscoverResult> discover() async {
    final data = await _send('POST', 'discover');
    return DiscoverResult((data['found'] as num?)?.toInt() ?? 0, devicesFromJson(data['devices']));
  }

  /// body: {'on': true|false}, {'brightness': 1-100}, {'action': 'open'|'close'|'stop'} o {'position': 0-100}.
  Future<Device> command(String deviceId, int channelId, Map<String, dynamic> body) async {
    final data = await _send('POST', 'devices/$deviceId/channels/$channelId', body);
    return Device.fromJson(data['device'] as Map<String, dynamic>);
  }

  /// Stanza (null = nessuna) e nome dell'uscita; un nome vuoto torna a quello della Shelly.
  Future<void> assign(String deviceId, int channelId, {required String? room, required String label}) async {
    await _send('PATCH', 'devices/$deviceId/channels/$channelId', {'room': room ?? '', 'label': label});
  }

  /// Spegne le luci accese che sono collegate a una stanza.
  Future<AllOffResult> allOff() async {
    final data = await _send('POST', 'scenes/all-off');
    final heating = data['riscaldamento'] as Map<String, dynamic>?;
    return AllOffResult(
      (data['turned_off'] as num?)?.toInt() ?? 0,
      (data['failed'] as num?)?.toInt() ?? 0,
      devicesFromJson(data['devices']),
      heatingScenario: heating?['scenario'] as String?,
      heatingError: heating?['error'] as String?,
    );
  }

  /// Le scene. Un server di prima delle scene (404) risponde «non le sa fare»: l'app fa come prima.
  Future<ScenesState> scenes() async {
    try {
      return ScenesState.fromJson(await _send('GET', 'scenes'));
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 405) return const ScenesState(loaded: true);
      rethrow;
    }
  }

  /// Una nuova scena: le scene, e l'id che il server le ha dato.
  Future<(ScenesState, String?)> sceneAdd(HomeScene s) async {
    final data = await _send('POST', 'scenes', s.toJson());
    return (ScenesState.fromJson(data), data['creata'] as String?);
  }

  Future<ScenesState> sceneUpdate(String id, HomeScene s) async =>
      ScenesState.fromJson(await _send('PATCH', 'scenes/${Uri.encodeComponent(id)}', s.toJson()));

  Future<ScenesState> sceneRemove(String id) async => ScenesState.fromJson(await _send('DELETE', 'scenes/${Uri.encodeComponent(id)}'));

  /// Fa una scena salvata.
  Future<SceneRun> sceneRun(String id) async => SceneRun.fromJson(await _send('POST', 'scenes/${Uri.encodeComponent(id)}/avvia'));

  /// «Prova adesso»: fa una scena non ancora salvata.
  Future<SceneRun> sceneTry(HomeScene s) async => SceneRun.fromJson(await _send('POST', 'scenes/prova', s.toJson()));

  /// La TV della sala. Un server senza TV, o di prima della TV (404), risponde «non configurata».
  Future<TvState> tv() async {
    try {
      return TvState.fromJson(await _send('GET', 'tv'));
    } on ApiException catch (e) {
      if (e.status == 404) return const TvState();
      rethrow;
    }
  }

  /// body: {'on': true|false}, {'volume': 'su'|'giu'|'muto'}, {'app': 'netflix'|'youtube'|'prime'|'disney'},
  /// {'tasto': 'su'|'giu'|'sinistra'|'destra'|'ok'|'home'|'indietro'|'play'|'invio'}, o la tastiera:
  /// {'cancella': 2, 'testo': 'ni'} (prima cancella, poi scrive nel campo attivo della TV).
  Future<TvState> tvCommand(Map<String, dynamic> body) async => TvState.fromJson(await _send('POST', 'tv', body));

  /// Il gas: i mesi di NeN, la stima e la previsione. 404 vuol dire un server senza gas: allora
  /// l'app non lo mostra.
  Future<GasState> gas() async {
    try {
      return GasState.fromJson(await _send('GET', 'gas'));
    } on ApiException catch (e) {
      if (e.status == 404) return const GasState();
      rethrow;
    }
  }

  /// Fa rileggere subito NeN al server.
  Future<GasState> gasRefresh() async => GasState.fromJson(await _send('POST', 'gas/aggiorna'));

  /// La TV mostra sullo schermo il codice per abbinarla.
  Future<void> tvPairStart() async {
    await _send('POST', 'tv/abbina');
  }

  /// Il codice di 6 caratteri che si legge sulla TV.
  Future<TvState> tvPairFinish(String code) async => TvState.fromJson(await _send('POST', 'tv/abbina/codice', {'code': code}));

  /// Il riscaldamento. Un server senza termostato, o di prima del termostato (404), risponde «non configurato».
  Future<HeatingState> heating() async {
    try {
      return HeatingState.fromJson(await _send('GET', 'termostato'));
    } on ApiException catch (e) {
      if (e.status == 404) return const HeatingState();
      rethrow;
    }
  }

  /// body: {'temperatura': 21.5} (finché non si cambia), con 'ore': 2 o 'fino_a': '07:00' a tempo;
  /// {'modo': 'auto'} la settimana, {'modo': 'spento'} solo l'antigelo.
  Future<HeatingState> heatingCommand(Map<String, dynamic> body) async => HeatingState.fromJson(await _send('POST', 'termostato', body));

  /// Fa rileggere subito il termostato dal cloud.
  Future<HeatingState> heatingRefresh() async => HeatingState.fromJson(await _send('POST', 'termostato/aggiorna'));

  /// Un nuovo scenario: lo stato, e l'id che il server gli ha dato. Uno scenario a orario riscrive la
  /// settimana del termostato: se il cloud di Finder non la prende, non si salva (503).
  Future<(HeatingState, String?)> scenarioAdd(HeatingScenario s) async {
    final data = await _send('POST', 'termostato/scenari', s.toJson());
    return (HeatingState.fromJson(data), data['creato'] as String?);
  }

  Future<HeatingState> scenarioUpdate(String id, HeatingScenario s) async =>
      HeatingState.fromJson(await _send('PATCH', 'termostato/scenari/${Uri.encodeComponent(id)}', s.toJson()));

  Future<HeatingState> scenarioRemove(String id) async =>
      HeatingState.fromJson(await _send('DELETE', 'termostato/scenari/${Uri.encodeComponent(id)}'));

  /// La temperatura di base: quella delle ore della settimana senza scenari.
  Future<HeatingState> heatingBase(double temperature) async =>
      HeatingState.fromJson(await _send('POST', 'termostato/base', {'temperatura': temperature}));

  /// «Entro in casa»: finisce la pausa di «Esco di casa». Lo stato, e lo scenario che è finito (null: non
  /// si era fuori).
  Future<(HeatingState, String?)> heatingBack() async {
    final data = await _send('POST', 'termostato/rientro');
    return (HeatingState.fromJson(data), data['ripreso'] as String?);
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
  if (status >= 400) {
    final detail = data is Map<String, dynamic> ? data['detail'] : null;
    String message;
    if (detail is String) {
      message = detail;
    } else if (status == 502 || status == 503 || status == 504) {
      message = 'casa-server non risponde sul Raspberry';
    } else if (status == 422) {
      message = 'Richiesta non valida';
    } else {
      message = 'Errore del server ($status)';
    }
    throw ApiException(message, status: status);
  }
  if (data is! Map<String, dynamic>) {
    throw ApiException('Risposta inattesa dal server');
  }
  return data;
}

Future<http.Response> _exchange(http.Client client, http.Request request) async {
  try {
    final streamed = await client.send(request).timeout(const Duration(seconds: 25));
    return await http.Response.fromStream(streamed).timeout(const Duration(seconds: 25));
  } catch (_) {
    throw ApiException('Il server di casa non risponde: controlla la connessione');
  }
}

// Il riscaldamento: il termostato e gli scenari da casa-server, riletti come le Shelly mentre l'app
// si vede, e i comandi. casa-server rilegge il cloud di Finder ogni 2 minuti: qui si legge la sua
// copia, che costa poco. Se il server non ha un termostato smette di chiedere.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../house.dart';
import '../models.dart';
import 'home.dart';

final heatingProvider = NotifierProvider<HeatingNotifier, HeatingState>(HeatingNotifier.new);

/// La scheda del piano dove sta il termostato: è al primo piano.
const heatingTab = FloorFilter.primo;

class HeatingNotifier extends Notifier<HeatingState> {
  Timer? _timer;
  bool _fetching = false;

  /// Cresce a ogni comando: una lettura partita prima non rimette a posto quello che si è appena toccato.
  int _version = 0;

  /// L'ultima cosa detta dal server: è quella che si vede quando non c'è più niente in viaggio.
  HeatingState _known = const HeatingState();

  /// I comandi in viaggio: finché ce n'è uno, sullo schermo resta quello che si è chiesto.
  int _travelling = 0;

  @override
  HeatingState build() {
    ref.watch(apiProvider);
    ref.onDispose(_stop);
    ref.listen<bool>(appVisibleProvider, (_, visible) {
      if (visible) {
        _start();
        refresh();
      } else {
        _stop();
      }
    });
    _version++;
    _fetching = false;
    if (ref.read(appVisibleProvider)) _start();
    Future.microtask(refresh);
    return const HeatingState();
  }

  void _start() {
    final every = ref.read(pollIntervalProvider);
    if (every == null || _timer != null) return;
    _timer = Timer.periodic(every, (_) => refresh());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    final version = _version;
    try {
      final h = await ref.read(apiProvider).heating();
      if (!ref.mounted || version != _version) return;
      _known = h;
      if (_travelling == 0) state = h;
      if (!h.configured) _stop();
    } on ApiException catch (e) {
      if (e.isAuth) _stop();
    } finally {
      _fetching = false;
    }
  }

  /// Fa rileggere subito il cloud di Finder, per esempio aprendo la pagina del riscaldamento.
  Future<void> refreshNow() => _run((api) => api.heatingRefresh());

  /// Un comando al termostato: il messaggio d'errore, o null se il cloud l'ha preso. La temperatura e
  /// il modo cambiano subito sullo schermo; il termostato li prende al suo prossimo collegamento. Una
  /// scelta a mano chiude la pausa di «Esco di casa».
  Future<String?> command(Map<String, dynamic> body) {
    final t = state.main;
    if (t != null) {
      final temperature = (body['temperatura'] as num?)?.toDouble();
      final mode = switch (body['modo']) { 'auto' => 'auto', 'spento' => 'off', _ => temperature != null ? 'manual' : null };
      state = state.copyWith(thermostats: [t.copyWith(setpoint: temperature, mode: mode, pending: true), ...state.thermostats.skip(1)], home: true);
    }
    return _run((api) => api.heatingCommand(body));
  }

  /// Salva uno scenario, nuovo ([id] null) o cambiato: uno a orario riscrive la settimana del termostato.
  Future<String?> saveScenario(HeatingScenario s, {String? id}) =>
      _run((api) async => id != null ? api.scenarioUpdate(id, s) : (await api.scenarioAdd(s)).$1);

  /// L'interruttore di uno scenario: si muove subito, e torna indietro se il termostato non lo prende.
  Future<String?> enableScenario(String id, bool enabled) {
    state = state.copyWith(scenarios: [for (final s in state.scenarios) s.id == id ? s.withEnabled(enabled) : s]);
    return _run((api) => api.scenarioEnabled(id, enabled));
  }

  Future<String?> removeScenario(String id) => _run((api) => api.scenarioRemove(id));

  /// La temperatura di base: si vede subito, il server riscrive la settimana.
  Future<String?> setBase(double temperature) {
    state = state.copyWith(base: temperature);
    return _run((api) => api.heatingBase(temperature));
  }

  /// «Entro in casa»: finisce la pausa di «Esco di casa», se c'è. L'errore, o null; [ended] dice se c'era
  /// una pausa da finire. Lo chiede sempre al server: «Esco di casa» può averla messa da un altro
  /// telefono, e questo può non averla ancora riletta.
  Future<({String? error, bool ended})> back() async {
    if (!state.configured) return (error: null, ended: false);
    var ended = false;
    final error = await _run((api) async {
      final (h, name) = await api.heatingBack();
      ended = name != null;
      return h;
    });
    return (error: error, ended: ended);
  }

  /// Una richiesta al server: il messaggio d'errore, o null. Quello che si è chiesto si vede già; quando sono tornate
  /// tutte, si vede quello che dice il server: se una non è riuscita, lì torna com'era.
  Future<String?> _run(Future<HeatingState> Function(CasaApi api) call) async {
    String? error;
    _version++;
    _travelling++;
    try {
      _known = await call(ref.read(apiProvider));
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      _version++;
      _travelling--;
    }
    if (ref.mounted && _travelling == 0) state = _known;
    return error;
  }
}

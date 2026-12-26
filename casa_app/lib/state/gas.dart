// Il gas: i mesi di NeN, la stima giorno per giorno e la previsione, da casa-server. Il server rilegge
// NeN ogni qualche ora e conta le ore di caldaia a ogni giro del termostato: qui basta rileggere la sua
// copia ogni due minuti mentre l'app si vede. Se il server non ha il gas smette di chiedere.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../models.dart';
import 'home.dart';

final gasProvider = NotifierProvider<GasNotifier, GasState>(GasNotifier.new);

class GasNotifier extends Notifier<GasState> {
  static const every = Duration(minutes: 2);

  Timer? _timer;
  bool _fetching = false;

  @override
  GasState build() {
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
    _fetching = false;
    if (ref.read(appVisibleProvider)) _start();
    Future.microtask(refresh);
    return const GasState();
  }

  void _start() {
    // pollIntervalProvider null (nei test) vuol dire niente letture da sole.
    if (ref.read(pollIntervalProvider) == null || _timer != null) return;
    _timer = Timer.periodic(every, (_) => refresh());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    try {
      final g = await ref.read(apiProvider).gas();
      if (!ref.mounted) return;
      state = g;
      if (!g.configured) _stop();
    } on ApiException catch (e) {
      if (e.isAuth) _stop();
    } finally {
      _fetching = false;
    }
  }

  /// Tiene sul server gli Smc al mese scelti per gli scenari (null: la proposta): il messaggio d'errore, o null.
  Future<String?> simulate(Map<String, double?> smc) async {
    try {
      final g = await ref.read(apiProvider).gasSimulate(smc);
      if (ref.mounted) state = g;
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Fa rileggere subito NeN, tirando giù la pagina del gas: il messaggio d'errore, o null.
  Future<String?> refreshNow() async {
    try {
      final g = await ref.read(apiProvider).gasRefresh();
      if (ref.mounted) state = g;
      return null;
    } on ApiException catch (e) {
      await refresh();
      return e.message;
    }
  }
}

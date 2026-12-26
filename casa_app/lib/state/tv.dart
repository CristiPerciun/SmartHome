// La TV della sala: lo stato da casa-server, riletto come le Shelly mentre l'app si vede, e i comandi.
// Se il server non ha una TV smette di chiedere.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../house.dart';
import '../models.dart';
import 'home.dart';

final tvProvider = NotifierProvider<TvNotifier, TvState>(TvNotifier.new);

/// La scheda del piano dove sta la TV, insieme alle sue luci: la TV è al secondo piano. casa-server
/// non dice ancora dove si trova.
const tvTab = FloorFilter.secondo;

class TvNotifier extends Notifier<TvState> {
  Timer? _timer;
  bool _fetching = false;

  /// Cresce a ogni comando: una lettura partita prima non rimette a posto l'interruttore appena toccato.
  int _version = 0;

  @override
  TvState build() {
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
    return const TvState();
  }

  void _start() {
    final every = ref.read(pollIntervalProvider);
    if (every == null || _timer != null) return;
    _timer = Timer.periodic(every, (_) => refresh());
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    _quick?.cancel();
    _quick = null;
  }

  /// Mentre la TV si accende o si spegne, rilegge ogni secondo invece che ogni 4: così «Si accende…»
  /// lascia il posto ad «Accesa» appena la TV lo dice.
  Timer? _quick;

  void _followPower() {
    _quick?.cancel();
    if (state.target == null || !ref.mounted) return;
    _quick = Timer(const Duration(seconds: 1), () async {
      await refresh();
      _followPower();
    });
  }

  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    final version = _version;
    try {
      final tv = await ref.read(apiProvider).tv();
      if (!ref.mounted || version != _version) return;
      state = tv;
      if (!tv.configured) _stop();
    } on ApiException catch (e) {
      // la Casa mostra già gli errori del server; qui basta non insistere se la sessione è chiusa
      if (e.isAuth) _stop();
    } finally {
      _fetching = false;
    }
  }

  /// Un comando alla TV: il messaggio d'errore, o null se è arrivato. Accesa e spenta: lo switch va
  /// subito dove si è chiesto e lì resta, con «Si accende…», finché la TV non dice di esserci arrivata
  /// (il server manda POWER uno alla volta e vale l'ultimo tocco); intanto lo stato si rilegge spesso.
  Future<String?> command(Map<String, dynamic> body) async {
    final before = state;
    _version++;
    if (body['on'] case final bool on) state = state.copyWith(target: on);
    try {
      final tv = await ref.read(apiProvider).tvCommand(body);
      if (ref.mounted) {
        state = tv;
        _followPower();
      }
      return null;
    } on ApiException catch (e) {
      if (ref.mounted) state = before;
      return e.message;
    } finally {
      _version++;
    }
  }

  /// Il puntatore del browser: uno spostamento o un clic (tv_pointer.dart). Il messaggio d'errore, o null. Lo stato
  /// della TV non cambia, e la pagina non si ridisegna a ogni passo del dito.
  Future<String?> pointer(Map<String, dynamic> body) async {
    try {
      await ref.read(apiProvider).tvPointer(body);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Fa comparire sulla TV il codice per abbinarla: il messaggio d'errore, o null.
  Future<String?> pairStart() async {
    try {
      await ref.read(apiProvider).tvPairStart();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Il codice letto sulla TV: il messaggio d'errore, o null se ora è abbinata.
  Future<String?> pairFinish(String code) async {
    try {
      final tv = await ref.read(apiProvider).tvPairFinish(code);
      if (ref.mounted) state = tv;
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}

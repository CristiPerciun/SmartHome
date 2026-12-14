// La stanza su cui la casa 3D si avvicina mentre si cambia una luce: accendendo, spegnendo o regolando una luce
// che ha una stanza, la casa va su quella stanza con lo stesso movimento dei piani. Resta lì finché si continua a
// cambiarla; dopo qualche secondo senza cambi, o toccando una scheda dei piani, torna alla vista di prima.
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Quanto la casa resta sulla stanza dopo l'ultimo cambio (nei test più corto).
final focusHoldProvider = Provider<Duration>((ref) => const Duration(seconds: 6));

class FocusRoomNotifier extends Notifier<String?> {
  Timer? _timer;

  @override
  String? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  /// Una luce di [room] è appena cambiata: la casa va lì e ci resta mentre si continua a cambiarla.
  void touch(String? room) {
    if (room == null || room.isEmpty) return;
    _timer?.cancel();
    _timer = Timer(ref.read(focusHoldProvider), clear);
    if (state != room) state = room;
  }

  /// Di nuovo la vista della scheda: dopo l'attesa, o toccando una scheda dei piani.
  void clear() {
    _timer?.cancel();
    _timer = null;
    if (state != null) state = null;
  }
}

final focusRoomProvider = NotifierProvider<FocusRoomNotifier, String?>(FocusRoomNotifier.new);

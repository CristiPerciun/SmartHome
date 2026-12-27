// Stato dell'interfaccia: la scheda del piano nella Casa e le righe che mostra, l'orologio della
// data in alto e la bozza del foglio «nome e stanza», che non va al server finché non si tocca Salva.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import 'focus.dart';
import 'home.dart';
import 'scenes.dart';
import 'settings.dart';

/// La scheda del piano scelta con le schede o toccando una finestra della casa 3D. Torna a «Casa»
/// a ogni accesso: vive quanto la schermata principale.
class FloorFilterNotifier extends Notifier<FloorFilter> {
  @override
  FloorFilter build() => FloorFilter.casa;

  /// Una scheda toccata (o una stanza nella casa 3D): la casa lascia la stanza della luce cambiata e va sul piano.
  void show(FloorFilter filter) {
    ref.read(focusRoomProvider.notifier).clear();
    state = filter;
  }
}

final floorFilterProvider = NotifierProvider.autoDispose<FloorFilterNotifier, FloorFilter>(FloorFilterNotifier.new);

/// Il menu laterale della Casa (impostazioni e tema), aperto toccando il profilo in alto. Chiuso a ogni
/// accesso: vive quanto la schermata principale.
class SideMenuNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;

  void close() => state = false;
}

final sideMenuProvider = NotifierProvider.autoDispose<SideMenuNotifier, bool>(SideMenuNotifier.new);

/// Le uscite che la Casa mostra per la scheda scelta (vedi [homeRows]).
final homeRowsProvider = Provider.autoDispose<List<DeviceChannel>>(
  (ref) => homeRows(ref.watch(roomGroupsProvider), ref.watch(floorFilterProvider)),
);

/// Le luci di «Entro in casa» che il server vede ancora, nell'ordine della scelta: una luce tolta da
/// una stanza (o una Shelly sparita) esce da sola.
final arrivalLightsProvider = Provider.autoDispose<List<DeviceChannel>>((ref) {
  final keys = ref.watch(arrivalProvider);
  final all = {
    for (final g in ref.watch(roomGroupsProvider))
      for (final i in g.items)
        if (i.channel.isLight) i.key: i,
  };
  return [for (final k in keys) ?all[k]];
});

/// I nomi delle luci che «Entro in casa» accende: quelle della scena del server o, con un server di prima delle scene,
/// quelle scelte su questo telefono.
final arrivalNamesProvider = Provider.autoDispose<List<String>>((ref) {
  final shared = ref.watch(scenesProvider.select((s) => s.supported ? s.arrival : null));
  if (shared == null) return [for (final i in ref.watch(arrivalLightsProvider)) i.channel.label];
  final labels = {for (final g in ref.watch(roomGroupsProvider)) for (final i in g.items) i.key: i.channel.label};
  return [for (final l in shared.lights) if (l.on) ?labels[l.key]];
});

/// Le schede da mostrare: «Fuori» solo se in giardino c'è qualcosa.
final floorTabsProvider = Provider.autoDispose<List<FloorFilter>>((ref) {
  final outside = ref.watch(roomGroupsProvider.select((g) => g.any((x) => FloorFilter.of(x.room) == FloorFilter.fuori)));
  return [FloorFilter.casa, FloorFilter.terra, FloorFilter.primo, FloorFilter.secondo, if (outside) FloorFilter.fuori];
});

/// L'ora, per la data sopra il saluto; nei test si ferma su un giorno.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

@immutable
class AssignDraft {
  const AssignDraft({required this.label, required this.room, required this.floor});

  final String label;

  /// La stanza scelta, o null per «Nessuna stanza».
  final String? room;

  /// Il piano che mostra il modello 3D del foglio.
  final int floor;

  AssignDraft copyWith({String? label, String? room, bool noRoom = false, int? floor}) => AssignDraft(
        label: label ?? this.label,
        room: noRoom ? null : (room ?? this.room),
        floor: floor ?? this.floor,
      );
}

/// La bozza di un'uscita, indicata dalla sua chiave «deviceId/channelId».
class AssignDraftNotifier extends Notifier<AssignDraft> {
  AssignDraftNotifier(this.key);

  final String key;

  @override
  AssignDraft build() {
    final channel = ref.read(homeProvider).channel(key)?.channel;
    final room = channel?.room;
    return AssignDraft(label: channel?.label ?? '', room: room, floor: _floor(room) ?? 1);
  }

  int? _floor(String? room) {
    final r = ref.read(homeProvider).room(room);
    return r == null ? null : floorOf(r);
  }

  void setLabel(String label) => state = state.copyWith(label: label);

  void showFloor(int floor) => state = state.copyWith(floor: floor);

  /// Una stanza toccata sul modello 3D o con un pulsante; null = nessuna stanza.
  void pickRoom(String? room) => state = room == null
      ? state.copyWith(noRoom: true)
      : state.copyWith(room: room, floor: _floor(room) ?? state.floor);
}

final assignDraftProvider =
    NotifierProvider.autoDispose.family<AssignDraftNotifier, AssignDraft, String>(AssignDraftNotifier.new);

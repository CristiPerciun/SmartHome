// Le Shelly e le stanze di casa-server: un solo stato per la schermata Casa e per
// «Shelly e stanze», aggiornato ogni 4 secondi mentre l'app si vede.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../errors.dart';
import '../house.dart';
import '../models.dart';
import 'auth.dart';
import 'focus.dart';

/// Il client di casa-server con il token dell'utente collegato. Se cambia l'utente
/// cambia il client, e lo stato della casa riparte da capo.
final apiProvider = Provider<CasaApi>((ref) {
  ref.watch(userIdProvider.select((user) => user.value));
  return CasaApi(token: ref.watch(authServiceProvider).token);
});

/// Ogni quanto rileggere le Shelly mentre l'app si vede; null: solo a mano (nei test).
final pollIntervalProvider = Provider<Duration?>((ref) => const Duration(seconds: 4));

/// true mentre l'app si vede: solo allora la casa si aggiorna da sola.
final appVisibleProvider = NotifierProvider<AppVisibleNotifier, bool>(AppVisibleNotifier.new);

class AppVisibleNotifier extends Notifier<bool> {
  @override
  bool build() {
    final listener = AppLifecycleListener(onStateChange: (s) => state = _visible(s));
    ref.onDispose(listener.dispose);
    return _visible(WidgetsBinding.instance.lifecycleState);
  }

  static bool _visible(AppLifecycleState? s) =>
      s != AppLifecycleState.hidden && s != AppLifecycleState.paused && s != AppLifecycleState.detached;
}

class HomeState {
  const HomeState({
    this.rooms = const [],
    this.devices = const [],
    this.problems = const [],
    this.loading = true,
    this.error,
    this.busy = const {},
    this.allOffBusy = false,
    this.arriveBusy = false,
    this.searching = false,
  });

  final List<Room> rooms;
  final List<Device> devices;

  /// I problemi di tutti i dispositivi di casa, non solo delle Shelly.
  final List<DeviceProblem> problems;

  /// La prima lettura non è ancora arrivata.
  final bool loading;

  /// L'ultimo errore. Con [devices] già pieno vuol dire che la connessione si è persa dopo.
  final ApiException? error;

  /// Uscite con un comando in viaggio ([DeviceChannel.key]).
  final Set<String> busy;

  /// «Esco di casa» ed «Entro in casa» in corso.
  final bool allOffBusy, arriveBusy;

  /// «Cerca» in «Shelly e stanze».
  final bool searching;

  static const Object _keep = Object();

  HomeState copyWith({
    List<Room>? rooms,
    List<Device>? devices,
    List<DeviceProblem>? problems,
    bool? loading,
    Object? error = _keep,
    Set<String>? busy,
    bool? allOffBusy,
    bool? arriveBusy,
    bool? searching,
  }) =>
      HomeState(
        rooms: rooms ?? this.rooms,
        devices: devices ?? this.devices,
        problems: problems ?? this.problems,
        loading: loading ?? this.loading,
        error: identical(error, _keep) ? this.error : error as ApiException?,
        busy: busy ?? this.busy,
        allOffBusy: allOffBusy ?? this.allOffBusy,
        arriveBusy: arriveBusy ?? this.arriveBusy,
        searching: searching ?? this.searching,
      );

  Room? room(String? id) {
    for (final r in rooms) {
      if (r.id == id) return r;
    }
    return null;
  }

  DeviceChannel? channel(String key) {
    for (final d in devices) {
      for (final c in d.channels) {
        if ('${d.id}/${c.id}' == key) return DeviceChannel(d, c);
      }
    }
    return null;
  }
}

/// Il messaggio da mostrare dopo un'azione, e se è andata male (il colore del messaggio).
@immutable
class Notice {
  const Notice(this.message, {this.error = false});

  final String message;
  final bool error;

  @override
  bool operator ==(Object other) => other is Notice && other.message == message && other.error == error;

  @override
  int get hashCode => Object.hash(message, error);

  @override
  String toString() => message;
}

/// I comandi alle uscite ritornano solo l'errore da mostrare (null: è andato); le altre azioni un [Notice].
class HomeNotifier extends Notifier<HomeState> {
  Timer? _timer;
  bool _fetching = false;

  /// Cresce a ogni comando: le letture partite prima vengono scartate,
  /// così un aggiornamento vecchio non rimette a posto un interruttore appena toccato.
  int _version = 0;

  @override
  HomeState build() {
    ref.watch(apiProvider);
    ref.onDispose(_stopPolling);
    ref.listen<bool>(appVisibleProvider, (_, visible) {
      if (visible) {
        _startPolling();
        refresh();
      } else {
        _stopPolling();
      }
    });
    _version++;
    _fetching = false;
    if (ref.read(appVisibleProvider)) _startPolling();
    Future.microtask(refresh);
    return const HomeState();
  }

  void _startPolling() {
    final every = ref.read(pollIntervalProvider);
    if (every == null || _timer != null) return;
    _timer = Timer.periodic(every, (_) => refresh());
  }

  void _stopPolling() {
    _timer?.cancel();
    _timer = null;
  }

  /// Rilegge le Shelly (e le stanze, la prima volta).
  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    final version = _version;
    final api = ref.read(apiProvider);
    try {
      final rooms = state.rooms.isEmpty ? await api.rooms() : state.rooms;
      final home = await api.home();
      if (!ref.mounted || version != _version) return;
      state = state.copyWith(rooms: rooms, devices: home.devices, problems: home.problems, loading: false, error: null);
    } on ApiException catch (e) {
      if (!ref.mounted) return;
      if (e.isAuth) _stopPolling();
      state = state.copyWith(loading: false, error: e);
    } finally {
      _fetching = false;
    }
  }

  /// «Riprova» dopo un errore.
  void retry() {
    state = state.copyWith(loading: true, error: null);
    _startPolling();
    refresh();
  }

  /// Un comando a un'uscita. [on] e [brightness] muovono subito l'interruttore e il cursore;
  /// se il comando non va, l'uscita torna com'era.
  Future<String?> command(DeviceChannel item, Map<String, dynamic> body, {bool? on, int? brightness}) async {
    // la casa 3D si avvicina alla stanza della luce che cambia (focus.dart)
    if (item.channel.isLight) ref.read(focusRoomProvider.notifier).touch(item.channel.room);
    final api = ref.read(apiProvider);
    final key = item.key;
    final deviceId = item.device.id;
    Device? before;
    for (final d in state.devices) {
      if (d.id == deviceId) before = d;
    }
    _version++;
    state = state.copyWith(
      busy: {...state.busy, key},
      devices: on == null && brightness == null
          ? null
          : [
              for (final d in state.devices)
                d.id == deviceId ? d.withChannel(item.channel.id, on: on, brightness: brightness) : d,
            ],
    );
    try {
      final updated = await api.command(deviceId, item.channel.id, body);
      if (ref.mounted) _putDevice(updated);
      return null;
    } on ApiException catch (e) {
      if (ref.mounted && before != null) _putDevice(before);
      return e.message;
    } finally {
      _version++;
      if (ref.mounted) state = state.copyWith(busy: {...state.busy}..remove(key));
    }
  }

  void _putDevice(Device device) {
    state = state.copyWith(devices: [for (final d in state.devices) d.id == device.id ? device : d]);
  }

  /// Le Shelly come le ha lasciate un'azione del server (una scena): una lettura partita prima non le
  /// rimette com'erano.
  void applyDevices(List<Device> devices) {
    _version++;
    state = state.copyWith(devices: devices, error: null);
  }

  /// Spegne le luci accese che hanno una stanza («Esco di casa»).
  Future<Notice> allOff() async {
    final api = ref.read(apiProvider);
    _version++;
    state = state.copyWith(allOffBusy: true);
    try {
      final result = await api.allOff();
      if (ref.mounted) state = state.copyWith(devices: result.devices);
      final n = result.turnedOff;
      var message = n == 0 ? 'Era già tutto spento' : (n == 1 ? 'Spenta 1 luce' : 'Spente $n luci');
      if (result.failed > 0) {
        message += result.failed == 1 ? ' (1 non risponde)' : ' (${result.failed} non rispondono)';
      }
      // il server usa anche lo scenario del riscaldamento scelto per «Esco di casa»
      if (result.heatingScenario case final name?) {
        message += result.heatingError == null ? ' · riscaldamento «$name»' : ' · riscaldamento: ${result.heatingError}';
      }
      return Notice(message, error: result.failed > 0 || result.heatingError != null);
    } on ApiException catch (e) {
      return Notice(e.message, error: true);
    } finally {
      _version++;
      if (ref.mounted) state = state.copyWith(allOffBusy: false);
    }
  }

  /// Accende le luci date, una dopo l'altra («Entro in casa»): il server non ha ancora scene.
  Future<Notice> turnOn(List<DeviceChannel> items) async {
    final api = ref.read(apiProvider);
    _version++;
    state = state.copyWith(arriveBusy: true);
    var on = 0;
    var failed = 0;
    try {
      for (final item in items) {
        if (!item.device.online) {
          failed++;
          continue;
        }
        try {
          final updated = await api.command(item.device.id, item.channel.id, {'on': true});
          if (ref.mounted) _putDevice(updated);
          on++;
        } on ApiException {
          failed++;
        }
      }
    } finally {
      _version++;
      if (ref.mounted) state = state.copyWith(arriveBusy: false);
    }
    var message = switch (on) {
      0 => 'Nessuna luce accesa',
      1 => 'Accesa 1 luce',
      _ => 'Accese $on luci',
    };
    if (failed > 0) message += failed == 1 ? ' (1 non risponde)' : ' ($failed non rispondono)';
    return Notice(message, error: failed > 0);
  }

  /// Fa cercare subito le Shelly sulla rete di casa; null se la ricerca è già in corso.
  Future<Notice?> discover() async {
    if (state.searching) return null;
    final api = ref.read(apiProvider);
    _version++;
    state = state.copyWith(searching: true);
    try {
      final result = await api.discover();
      if (ref.mounted) state = state.copyWith(devices: result.devices);
      return switch (result.found) {
        0 => const Notice('Nessuna Shelly sulla rete di casa', error: true),
        1 => const Notice('Trovata 1 Shelly'),
        final n => Notice('Trovate $n Shelly'),
      };
    } on ApiException catch (e) {
      return Notice(e.message, error: true);
    } finally {
      _version++;
      if (ref.mounted) state = state.copyWith(searching: false);
    }
  }

  /// Stanza (null: nessuna) e nome di un'uscita, poi rilegge le Shelly.
  Future<Notice> assign(DeviceChannel item, {required String? room, required String label}) async {
    final api = ref.read(apiProvider);
    _version++;
    try {
      await api.assign(item.device.id, item.channel.id, room: room, label: label);
      final devices = await api.devices();
      if (ref.mounted) state = state.copyWith(devices: devices, error: null);
      final name = label.isNotEmpty ? label : item.channel.label;
      final where = ref.mounted ? state.room(room)?.name : null;
      return Notice(where == null ? '$name: senza stanza' : '$name: $where');
    } on ApiException catch (e) {
      return Notice(e.message, error: true);
    } finally {
      _version++;
    }
  }
}

final homeProvider = NotifierProvider.autoDispose<HomeNotifier, HomeState>(HomeNotifier.new);

/// Le stanze con almeno un'uscita collegata, nell'ordine della casa.
final roomGroupsProvider = Provider.autoDispose<List<RoomGroup>>((ref) {
  final (rooms, devices) = ref.watch(homeProvider.select((s) => (s.rooms, s.devices)));
  return groupByRoom(rooms, devices);
});

/// Quanto è accesa ogni stanza, per le finestre e i pavimenti del modello 3D.
final roomLevelsProvider = Provider.autoDispose<Map<String, double>>(
  (ref) => roomLevels(ref.watch(homeProvider.select((s) => s.devices))),
);

/// I riquadri in alto nella Casa: le luci accese delle stanze su quante sono, e le Shelly in rete.
@immutable
class HomeSummary {
  const HomeSummary({required this.lightsOn, required this.lights, required this.online, required this.total});

  final int lightsOn;

  /// Le luci delle stanze, accese o no.
  final int lights;

  /// Le Shelly che rispondono, su tutte quelle trovate.
  final int online;
  final int total;

  int get offline => total - online;

  /// «2 luci accese · Shelly 4 su 5»
  String get text => total == 0 ? lightsOnText(lightsOn) : '${lightsOnText(lightsOn)} · Shelly $online su $total';

  @override
  bool operator ==(Object other) =>
      other is HomeSummary && other.lightsOn == lightsOn && other.lights == lights && other.online == online && other.total == total;

  @override
  int get hashCode => Object.hash(lightsOn, lights, online, total);
}

/// Come sta la casa, in una riga: «Tutto bene», il problema se è uno solo, o quanti sono. Guarda tutti i
/// dispositivi: con il termostato fermo non va «tutto bene». Gli avvisi (la TV staccata) non contano.
(String, bool) homeStatus({required bool lost, required HomeSummary lights, required List<DeviceProblem> problems}) {
  final real = [for (final p in problems) if (!p.warning) p];
  if (lost) return ('Il server non risponde', true);
  if (real.length == 1) return (real.single.text, true);
  if (real.any((p) => p.who != 'luce' || p.kind != 'non_risponde')) return ('${real.length} problemi in casa', true);
  return switch (lights) {
    HomeSummary(total: 0) => ('Nessuna Shelly trovata', false),
    HomeSummary(offline: 0) => ('Tutto bene', false),
    HomeSummary(offline: 1) => ('1 Shelly non risponde', true),
    HomeSummary(:final offline) => ('$offline Shelly non rispondono', true),
  };
}

final homeSummaryProvider = Provider.autoDispose<HomeSummary>((ref) {
  final devices = ref.watch(homeProvider.select((s) => s.devices));
  return HomeSummary(
    lightsOn: lightsOn(devices),
    lights: lightsInRooms(devices),
    online: devices.where((d) => d.online).length,
    total: devices.length,
  );
});

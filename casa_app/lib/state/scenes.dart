// Le scene della casa (la carta «Scene» e «Entro in casa»), da casa-server: uguali per tutti i
// telefoni. Si rileggono quando l'app torna in vista; fare una scena aggiorna subito le luci della Casa.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../models.dart';
import 'heating.dart';
import 'home.dart';
import 'settings.dart';
import 'tv.dart';

final scenesProvider = NotifierProvider<ScenesNotifier, ScenesState>(ScenesNotifier.new);

/// Una scena vale adesso: ogni sua luce è come la vuole (accesa o spenta, e la luminosità di un dimmer
/// a un punto di distanza). Una scena senza luci non vale mai.
bool sceneActive(HomeScene s, List<Device> devices) {
  if (s.lights.isEmpty) return false;
  final byId = {for (final d in devices) d.id: d};
  for (final l in s.lights) {
    final ch = byId[l.deviceId]?.channels.where((c) => c.id == l.channelId).firstOrNull;
    if (ch == null || ch.isOn != l.on) return false;
    if (l.on && ch.isDimmer && l.brightness != null && ((ch.brightness ?? 0) - l.brightness!).abs() > 1) return false;
  }
  return true;
}

/// Cosa ha fatto una scena, in una riga: «Sera: 1 luce accesa, 1 spenta, TV accesa».
String sceneMessage(HomeScene s, SceneRun r) {
  final on = s.lights.where((l) => l.on).length;
  final off = s.lights.length - on;
  final parts = [
    if (on > 0) on == 1 ? '1 luce accesa' : '$on luci accese',
    if (off > 0) off == 1 ? (on > 0 ? '1 spenta' : '1 luce spenta') : (on > 0 ? '$off spente' : '$off luci spente'),
    if (s.tv == true) 'TV accesa',
    if (s.tv == false) 'TV spenta',
    if (r.heatingDone && s.heating != null) 'riscaldamento ${s.heating!.text}',
  ];
  var text = parts.isEmpty ? s.name : '${s.name}: ${parts.join(', ')}';
  if (r.failed > 0) text += r.failed == 1 ? ' (1 non risponde)' : ' (${r.failed} non rispondono)';
  if (r.tvError != null) text += ' · TV: ${r.tvError}';
  if (r.heatingError != null) {
    text += ' · riscaldamento: ${r.heatingError}';
  } else if (r.heatingScenario != null) {
    text += ' · riscaldamento ripreso';
  }
  return text;
}

class ScenesNotifier extends Notifier<ScenesState> {
  bool _fetching = false;

  @override
  ScenesState build() {
    ref.watch(apiProvider);
    ref.listen<bool>(appVisibleProvider, (_, visible) {
      if (visible) refresh();
    });
    _fetching = false;
    Future.microtask(refresh);
    return const ScenesState();
  }

  Future<void> refresh() async {
    if (_fetching || !ref.mounted) return;
    _fetching = true;
    try {
      final s = await ref.read(apiProvider).scenes();
      if (!ref.mounted) return;
      state = s.copyWith(running: state.running);
      await _bringArrival();
    } on ApiException {
      // la carta resta com'era: riprova quando l'app torna in vista
    } finally {
      _fetching = false;
    }
  }

  /// La prima volta: le luci di «Entro in casa» scelte su questo telefono, quando il server non ne ha
  /// ancora, vanno sul server per tutti; qui non servono più.
  Future<void> _bringArrival() async {
    final arrival = state.arrival;
    final local = ref.read(arrivalProvider);
    if (arrival == null || arrival.lights.isNotEmpty || local.isEmpty) return;
    final lights = [
      for (final k in local)
        if (k.split('/') case [final device, final channel]) SceneLight(deviceId: device, channelId: int.tryParse(channel) ?? 0, on: true),
    ];
    try {
      final s = await ref.read(apiProvider).sceneUpdate(arrival.id, HomeScene(id: arrival.id, name: arrival.name, icon: arrival.icon, lights: lights));
      if (!ref.mounted) return;
      state = s;
      ref.read(arrivalProvider.notifier).choose(const []);
    } on ApiException {
      // la prossima volta
    }
  }

  /// Salva una scena, nuova ([id] null) o cambiata: il messaggio d'errore, o null.
  Future<String?> save(HomeScene s, {String? id}) =>
      _change((api) async => id != null ? api.sceneUpdate(id, s) : (await api.sceneAdd(s)).$1);

  Future<String?> remove(String id) => _change((api) => api.sceneRemove(id));

  Future<String?> _change(Future<ScenesState> Function(CasaApi api) call) async {
    try {
      final s = await call(ref.read(apiProvider));
      if (ref.mounted) state = s;
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Fa una scena salvata; con [draft] una non ancora salvata («Prova adesso»). Le luci tornano subito
  /// nella Casa; il messaggio dice cosa ha fatto.
  Future<Notice> run(HomeScene s, {bool draft = false}) async {
    state = state.copyWith(running: draft ? '' : s.id);
    try {
      final api = ref.read(apiProvider);
      final r = draft ? await api.sceneTry(s) : await api.sceneRun(s.id);
      if (!ref.mounted) return Notice(sceneMessage(s, r));
      ref.read(homeProvider.notifier).applyDevices(r.devices);
      if (s.tv != null) ref.read(tvProvider.notifier).refresh();
      if (r.heatingScenario != null || r.heatingError != null || r.heatingDone) ref.read(heatingProvider.notifier).refresh();
      return Notice(sceneMessage(s, r), error: r.failed > 0 || r.tvError != null || r.heatingError != null);
    } on ApiException catch (e) {
      return Notice(e.message, error: true);
    } finally {
      if (ref.mounted) state = state.copyWith(clearRunning: true);
    }
  }
}

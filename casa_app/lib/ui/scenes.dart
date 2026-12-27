// Le scene della casa, dalle bozze «Scene e automazioni» (canvas «Scene e automazioni — bozze»):
// - la carta «Scene» nella scheda Casa (proposta C): le scene a quadretti, un tocco le fa partire,
//   tenendole premute si cambiano;
// - il foglio della scena (tavola S1): nome e icona, cosa fa ogni luce (la lascia, la spegne o la
//   accende, con la luminosità per un dimmer), la TV, il riscaldamento (bozza R1: una riga come le luci, con la
//   temperatura e l'ora di fine), e se parte anche da sola (proposta X: nei giorni scelti a un'ora, o al tramonto);
// - «Entro in casa» (tavola S2): le luci che accende, uguali su tutti i telefoni.
// Le scene stanno su casa-server, che le fa partire anche da sole, a telefono spento.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/heating.dart';
import '../state/home.dart';
import '../state/scenes.dart';
import '../state/tv.dart';
import '../theme.dart';
import 'heating.dart';
import 'widgets.dart';

/// Le icone delle scene: il nome sul server → l'icona.
const sceneIcons = <String, IconData>{
  'divano': Icons.weekend_outlined,
  'cena': Icons.restaurant_rounded,
  'film': Icons.movie_outlined,
  'luna': Icons.bedtime_outlined,
  'sole': Icons.wb_sunny_outlined,
  'letto': Icons.bed_outlined,
  'casa': Icons.home_outlined,
  'caffe': Icons.coffee_outlined,
  'entro': Icons.login_rounded,
  'esco': Icons.logout_rounded,
};

/// Le icone da scegliere per una scena, come nella bozza: sei, in una riga.
const scenePicks = ['divano', 'cena', 'film', 'luna', 'sole', 'letto'];

IconData sceneIcon(String key) => sceneIcons[key] ?? Icons.auto_awesome_outlined;

/// Apre il foglio di una scena (nuova se [scene] è null); true se è stata salvata.
Future<bool> openScene(BuildContext context, {HomeScene? scene}) async =>
    await Navigator.of(context).push<bool>(riseRoute<bool>((_) => ScenePage(scene: scene))) ?? false;

/// «Scene», larga nella scheda Casa sopra il riscaldamento: le scene a quadretti, piene quando la casa
/// è già così. Un tocco fa partire la scena; tenendola premuta si cambia.
class ScenesCard extends ConsumerWidget {
  const ScenesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final scenes = ref.watch(scenesProvider);
    final devices = ref.watch(homeProvider.select((s) => s.devices));
    final list = scenes.others;
    return Material(
      color: c.surfaceKpi,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Scene', style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01))),
                CasaButton(label: 'Nuova scena', icon: Icons.add_rounded, kind: ButtonKind.ghost, size: ButtonSize.sm, onPressed: () => openScene(context)),
              ],
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  "Nessuna scena, per ora: una scena accende e spegne più luci con un tocco, anche da sola a un'ora.",
                  style: c.text(TextScale.sm, leading: 1.45, color: c.caption),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  const gap = 8.0;
                  final w = (box.maxWidth - 6 - 3 * gap) / 4;
                  return Wrap(
                    spacing: gap,
                    runSpacing: 10,
                    children: [
                      for (final s in list)
                        SizedBox(
                          width: w,
                          child: _SceneButton(
                            scene: s,
                            active: sceneActive(s, devices),
                            busy: scenes.running == s.id,
                            onTap: scenes.running != null
                                ? null
                                : () async {
                                    final notice = await ref.read(scenesProvider.notifier).run(s);
                                    if (context.mounted) showToast(context, notice.message, error: notice.error);
                                  },
                            onLongPress: () => openScene(context, scene: s),
                          ),
                        ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Una scena nella carta: il quadretto con l'icona, pieno quando la casa è già così, e il nome sotto.
class _SceneButton extends StatelessWidget {
  const _SceneButton({required this.scene, required this.active, required this.busy, this.onTap, this.onLongPress});

  final HomeScene scene;
  final bool active, busy;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final ink = active ? c.onPrimary : c.textStrong;
    return Semantics(
      button: true,
      selected: active,
      label: scene.name,
      hint: 'Tieni premuto per cambiarla',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: active ? c.primary : c.bgApp,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: active ? c.primary : c.border),
                ),
                child: Center(
                  child: busy
                      ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                      : Icon(sceneIcon(scene.icon), size: 22, color: ink),
                ),
              ),
              const SizedBox(height: 6),
              Text(scene.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: c.text(TextScale.xs, color: c.textBody)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cosa fa una luce nella scena: la lascia com'è (null), la spegne, o la accende ([level] per un dimmer).
typedef _Pick = ({bool on, int? level});

/// Una riga del foglio: una luce della casa, la TV, o il riscaldamento.
class _Row {
  const _Row({required this.key, required this.name, required this.where, this.dimmer = false, this.level, this.tv = false, this.tree = false, this.heating = false});

  final String key, name, where;
  final bool dimmer, tv, tree, heating;

  /// La luminosità di adesso, da proporre accendendola.
  final int? level;
}

class ScenePage extends ConsumerStatefulWidget {
  const ScenePage({super.key, this.scene});

  /// La scena da cambiare; null: una nuova.
  final HomeScene? scene;

  @override
  ConsumerState<ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends ConsumerState<ScenePage> {
  HomeScene? get _old => widget.scene;
  bool get _arrival => widget.scene?.isArrival ?? false;

  late final _name = TextEditingController(text: _old?.name ?? '');
  late String _icon = _old?.icon ?? 'divano';
  late final Map<String, _Pick> _picks = {for (final l in _old?.lights ?? const <SceneLight>[]) l.key: (on: l.on, level: l.brightness)};
  late bool? _tv = _old?.tv;
  late SceneHeating? _heat = _old?.heating;
  late bool _auto = _old?.start != null;
  late bool _sunset = _old?.start?.sunset ?? false;
  late final Set<int> _days = {...?_old?.start?.days};
  late int _at = _old?.start?.at ?? 19 * 60 + 30;
  bool _busy = false, _trying = false, _confirmRemove = false;
  Timer? _confirmTimer;

  @override
  void initState() {
    super.initState();
    if (_days.isEmpty) _days.addAll(const [1, 2, 3, 4, 5]);
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _confirmTimer?.cancel();
    super.dispose();
  }

  /// Le righe del foglio per piano: le luci delle stanze, il riscaldamento nel primo piano e la TV nel secondo.
  List<(String, List<_Row>)> _floors() {
    final groups = ref.watch(roomGroupsProvider);
    final hasTv = !_arrival && ref.watch(tvProvider.select((t) => t.configured));
    final hasHeating = !_arrival && ref.watch(heatingProvider.select((h) => h.configured));
    final out = <String, List<_Row>>{};
    for (final g in groups) {
      for (final i in g.items) {
        if (!i.channel.isLight) continue;
        out.putIfAbsent(FloorFilter.of(g.room).title, () => []).add(_Row(
              key: i.key,
              name: i.channel.label,
              where: g.room.name,
              dimmer: i.channel.isDimmer,
              level: i.channel.isOn ? i.channel.brightness : null,
              tree: g.room.id == treeRoom,
            ));
      }
    }
    if (hasHeating) {
      out.putIfAbsent(FloorFilter.primo.title, () => []).add(const _Row(key: 'riscaldamento', name: 'Riscaldamento', where: 'Il termostato', heating: true));
    }
    if (hasTv) out.putIfAbsent(FloorFilter.secondo.title, () => []).add(const _Row(key: 'tv', name: 'TV', where: 'La TV della sala', tv: true));
    return [for (final e in out.entries) (e.key, e.value)];
  }

  List<SceneLight> _lights() => [
        for (final e in _picks.entries)
          if (e.key.split('/') case [final device, final channel])
            SceneLight(deviceId: device, channelId: int.tryParse(channel) ?? 0, on: e.value.on, brightness: e.value.level),
      ];

  HomeScene _draft() => HomeScene(
        id: _old?.id ?? '',
        name: _arrival ? _old!.name : _name.text.trim(),
        icon: _icon,
        lights: _lights(),
        tv: _arrival ? null : _tv,
        heating: _arrival ? null : _heat,
        start: _arrival || !_auto ? null : SceneStart(days: _days.toList()..sort(), at: _sunset ? null : _at, sunset: _sunset),
      );

  /// Da dove si parte scegliendo i gradi: per la notte 17° fino alle 7, se no la temperatura voluta adesso fino alle 23.
  /// L'ora di fine c'è sempre: senza, la settimana del riscaldamento resterebbe ferma.
  SceneHeating _proposedHeat() {
    if (const {'luna', 'letto'}.contains(_icon)) return const SceneHeating(temperature: 17, until: 7 * 60);
    final now = ref.read(heatingProvider).main?.setpoint;
    return SceneHeating(temperature: now == null || now < 5 || now > 30 ? 20 : (now * 2).round() / 2, until: 23 * 60);
  }

  String? _problem() {
    if (!_arrival && _name.text.trim().isEmpty) return 'Dai un nome alla scena';
    if (_picks.isEmpty && _tv == null && _heat == null) return _arrival ? 'Scegli almeno una luce da accendere' : 'Scegli almeno una cosa che la scena deve fare';
    if (!_arrival && _auto && _days.isEmpty) return 'Scegli almeno un giorno';
    return null;
  }

  Future<void> _save() async {
    final problem = _problem();
    if (problem != null) {
      showToast(context, problem, error: true);
      return;
    }
    setState(() => _busy = true);
    final draft = _draft();
    final error = await ref.read(scenesProvider.notifier).save(draft, id: _old?.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).pop(true);
    showToast(context, _arrival ? '«Entro in casa» salvata per tutti i telefoni' : '«${draft.name}» salvata');
  }

  Future<void> _try() async {
    final problem = _problem();
    if (problem != null && problem != 'Dai un nome alla scena') {
      showToast(context, problem, error: true);
      return;
    }
    setState(() => _trying = true);
    final d = _draft();
    final notice = await ref.read(scenesProvider.notifier).run(HomeScene(id: '', name: d.name.isEmpty ? 'Prova' : d.name, lights: d.lights, tv: d.tv, heating: d.heating), draft: true);
    if (!mounted) return;
    setState(() => _trying = false);
    showToast(context, notice.message, error: notice.error);
  }

  /// Il primo tocco chiede conferma, il secondo (entro 4 secondi) toglie la scena.
  Future<void> _remove() async {
    final s = _old!;
    if (!_confirmRemove) {
      setState(() => _confirmRemove = true);
      _confirmTimer?.cancel();
      _confirmTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _confirmRemove = false);
      });
      return;
    }
    setState(() => _busy = true);
    final error = await ref.read(scenesProvider.notifier).remove(s.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).pop(true);
    showToast(context, '«${s.name}» tolta');
  }

  /// Cosa farà la scena, in una frase che cambia mentre la si sceglie.
  String _summary(List<(String, List<_Row>)> floors, int? sunset) {
    final on = <String>[], off = <String>[];
    for (final (_, rows) in floors) {
      for (final r in rows) {
        if (r.tv || r.heating) continue;
        final p = _picks[r.key];
        if (p == null) continue;
        if (p.on) {
          on.add(r.dimmer && p.level != null ? '${r.name} al ${p.level}%' : r.name);
        } else {
          off.add(r.name);
        }
      }
    }
    if (_tv == true) on.add('la TV');
    if (_tv == false) off.add('la TV');
    String list(List<String> xs) => xs.length < 2 ? xs.join() : '${xs.sublist(0, xs.length - 1).join(', ')} e ${xs.last}';
    final who = _arrival ? 'Entro in casa' : (_name.text.trim().isEmpty ? 'La scena' : _name.text.trim());
    final heat = _arrival ? null : _heat;
    if (on.isEmpty && off.isEmpty && heat == null) return _arrival ? 'Scegli le luci che accende quando entri.' : 'Scegli cosa fa: tocca «Accesa» o «Spenta» accanto alle luci.';
    final warm = switch (heat?.mode) {
      null => null,
      HeatMode.week => 'rimette il riscaldamento sulla settimana',
      HeatMode.off => 'mette il riscaldamento ${heat!.text}',
      HeatMode.warm => 'porta il riscaldamento ${heat!.text}',
    };
    final does = [if (on.isNotEmpty) 'accende ${list(on)}', if (off.isNotEmpty) 'spegne ${list(off)}', ?warm].join(', ');
    var text = '$who $does.';
    if (heat != null && heat.mode != HeatMode.week) {
      // il termostato, finito il tempo, torna sempre alla settimana: chi lo tiene in manuale o spento deve saperlo prima
      final heating = ref.watch(heatingProvider);
      final now = heating.main;
      final instead = now == null || heating.away != null
          ? ''
          : now.off
              ? ', anche se adesso è spento'
              : (now.mode == 'manual' && now.until == null ? ', anche se adesso è in manuale' : '');
      text += heat.until == null && heat.hours == null ? ' Il riscaldamento resta così finché non lo cambi.' : ' Poi riprende la settimana$instead.';
    }
    if (on.isNotEmpty || off.isNotEmpty) text += ' Le altre luci restano come sono.';
    if (!_arrival && _auto && _days.isNotEmpty) {
      final days = daysSentence(_days);
      final when = days[0].toLowerCase() + days.substring(1);
      text += _sunset
          ? ' Parte anche da sola $when al tramonto${sunset == null ? '' : ' (oggi alle ${hhmm(sunset)})'}.'
          : ' Parte anche da sola $when alle ${hhmm(_at)}.';
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final scenes = ref.watch(scenesProvider);
    final floors = _floors();
    final editing = _old != null;
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
        );

    final children = <Widget>[
      Row(
        children: [
          CasaIconButton(
            icon: _arrival ? Icons.arrow_back_rounded : Icons.close_rounded,
            tooltip: _arrival ? 'Torna alla Casa' : 'Chiudi senza salvare',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_arrival ? 'Entro in casa' : (editing ? 'Modifica scena' : 'Nuova scena'), style: c.display(TextScale.xl)),
                if (_arrival) Text('Scena di casa · uguale su tutti i telefoni', style: c.text(TextScale.sm, color: c.caption)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
    ];

    if (_arrival) {
      children.addAll([
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.login_rounded, size: 20, color: c.textStrong),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'La scelta sta sul server di casa: la vedono e la usano tutti i telefoni. Prima ogni telefono aveva la sua.',
                  style: c.text(TextScale.base, leading: 1.45, color: c.textStrong),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Le luci che accende', style: c.text(TextScale.md, weight: FontWeight.w600, color: c.textStrong)),
        const SizedBox(height: 4),
        for (final (_, rows) in floors)
          for (final r in rows) _ArrivalLine(row: r, pick: _picks[r.key], onChanged: (p) => setState(() => p == null ? _picks.remove(r.key) : _picks[r.key] = p)),
        if (floors.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Nessuna luce in una stanza: le stanze si scelgono in Impostazioni.', style: c.text(TextScale.sm, color: c.caption))),
        if (ref.watch(heatingProvider.select((h) => h.configured))) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.local_fire_department_outlined, size: 18, color: heatWarm),
              const SizedBox(width: 10),
              Expanded(child: Text("E il riscaldamento riprende la settimana, se «Esco di casa» l'aveva messa in pausa.", style: c.text(TextScale.sm, leading: 1.45, color: c.caption))),
            ],
          ),
        ],
      ]);
    } else {
      children.addAll([
        label('Nome'),
        TextField(
          controller: _name,
          maxLength: 30,
          textCapitalization: TextCapitalization.sentences,
          style: c.text(TextScale.md, color: c.textBody),
          decoration: const InputDecoration(hintText: 'Es. Sera', counterText: ''),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final key in [...scenePicks, if (!scenePicks.contains(_icon)) _icon])
              _IconChoice(icon: sceneIcon(key), label: 'Icona $key', selected: key == _icon, onTap: () => setState(() => _icon = key)),
          ],
        ),
        const SizedBox(height: 22),
        Text('Cosa fa', style: c.text(TextScale.md, weight: FontWeight.w600, color: c.textStrong)),
        const SizedBox(height: 4),
        Text("Per ogni cosa: la lascia com'è, la spegne o la accende. Quello che non tocca resta come è.", style: c.text(TextScale.sm, leading: 1.45, color: c.caption)),
        for (final (floor, rows) in floors) ...[
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Text(floor.toUpperCase(), style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption).copyWith(letterSpacing: 0.9)),
          ),
          for (final r in rows)
            if (r.heating)
              _HeatLine(row: r, heating: _heat, proposed: _proposedHeat, onChanged: (h) => setState(() => _heat = h))
            else
              _SceneLine(
                row: r,
                pick: r.tv ? (_tv == null ? null : (on: _tv!, level: null)) : _picks[r.key],
                onChanged: (p) => setState(() {
                  if (r.tv) {
                    _tv = p?.on;
                  } else if (p == null) {
                    _picks.remove(r.key);
                  } else {
                    _picks[r.key] = p;
                  }
                }),
              ),
        ],
        if (floors.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('Nessuna luce in una stanza: le stanze si scelgono in Impostazioni.', style: c.text(TextScale.sm, color: c.caption))),
        const SizedBox(height: 18),
        InkWell(
          onTap: () => setState(() => _auto = !_auto),
          borderRadius: BorderRadius.circular(6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Expanded(child: Text('Parte anche da sola', style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong))),
                CasaSwitch(value: _auto, label: 'Parte anche da sola', onChanged: (v) => setState(() => _auto = v)),
              ],
            ),
          ),
        ),
        if (_auto)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (scenes.sunset != null) ...[
                  PillTabs(labels: const ["A un'ora", 'Al tramonto'], selected: _sunset ? 1 : 0, onSelect: (i) => setState(() => _sunset = i == 1)),
                  const SizedBox(height: 12),
                ],
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var d = 1; d <= 7; d++)
                      _DayChip(
                        letter: const ['L', 'M', 'M', 'G', 'V', 'S', 'D'][d - 1],
                        name: const ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'][d - 1],
                        selected: _days.contains(d),
                        onTap: () => setState(() => _days.contains(d) ? _days.remove(d) : _days.add(d)),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_sunset && scenes.sunset != null)
                  Text('Oggi il tramonto è alle ${hhmm(scenes.sunset!)}: il server lo calcola ogni giorno.', style: c.text(TextScale.sm, leading: 1.45, color: c.caption))
                else
                  Row(
                    children: [
                      Expanded(child: Text('Alle', style: c.text(TextScale.sm, color: c.caption))),
                      CasaIconButton(icon: Icons.remove_rounded, tooltip: '30 minuti prima', size: 40, onPressed: () => setState(() => _at = (_at - 30) % 1440)),
                      SizedBox(width: 72, child: Text(hhmm(_at), textAlign: TextAlign.center, style: c.mono(TextScale.lg, color: c.textStrong))),
                      CasaIconButton(icon: Icons.add_rounded, tooltip: '30 minuti dopo', size: 40, onPressed: () => setState(() => _at = (_at + 30) % 1440)),
                    ],
                  ),
                if (scenes.sunset == null) ...[
                  const SizedBox(height: 8),
                  Text('Per farla partire al tramonto, il server deve sapere dov\'è la casa (CASA_LAT e CASA_LON).', style: c.text(TextScale.xs, leading: 1.45, color: c.caption)),
                ],
              ],
            ),
          ),
      ]);
    }

    children.addAll([
      const SizedBox(height: 20),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
        child: Text(_summary(floors, scenes.sunset), style: c.text(TextScale.base, leading: 1.45, color: c.textStrong)),
      ),
      const SizedBox(height: 24),
      if (_arrival)
        CasaButton(label: 'Salva per tutti', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : _save)
      else ...[
        Row(
          children: [
            Expanded(child: CasaButton(label: 'Prova adesso', size: ButtonSize.lg, busy: _trying, expand: true, onPressed: _busy || _trying ? null : _try)),
            const SizedBox(width: 10),
            Expanded(
              child: CasaButton(
                label: editing ? 'Salva modifiche' : 'Salva scena',
                kind: ButtonKind.primary,
                size: ButtonSize.lg,
                busy: _busy,
                expand: true,
                onPressed: _busy ? null : _save,
              ),
            ),
          ],
        ),
        if (editing) ...[
          const SizedBox(height: 8),
          CasaButton(
            label: _confirmRemove ? 'Tocca di nuovo per togliere' : 'Togli la scena',
            icon: Icons.delete_outline_rounded,
            kind: ButtonKind.ghost,
            expand: true,
            onPressed: _busy ? null : _remove,
          ),
        ],
      ],
    ]);

    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 20, 32), children: children),
          ),
        ),
      ),
    );
  }
}

/// Una luce (o la TV) nel foglio della scena: il nome e la stanza, e tre scelte: la lascia («—»), la
/// spegne o la accende; un dimmer acceso ha sotto la luminosità con − e +.
class _SceneLine extends StatelessWidget {
  const _SceneLine({required this.row, required this.pick, required this.onChanged});

  final _Row row;
  final _Pick? pick;
  final ValueChanged<_Pick?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final p = pick;
    final level = p?.level ?? row.level ?? 50;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(row.tv ? Icons.tv_rounded : (row.tree ? Icons.park_outlined : Icons.lightbulb_outline_rounded), size: 18, color: c.textStrong),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, color: c.textStrong)),
                    Text(row.where, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Tri(
                label: row.name,
                value: p == null ? 0 : (p.on ? 2 : 1),
                onChanged: (v) => onChanged(switch (v) { 1 => (on: false, level: null), 2 => (on: true, level: row.dimmer ? level : null), _ => null }),
              ),
            ],
          ),
          if (row.dimmer && p != null && p.on)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Luminosità', style: c.text(TextScale.xs, color: c.caption)),
                  const SizedBox(width: 6),
                  CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Meno luce: ${row.name}', outline: true, size: 36, iconSize: 18, onPressed: level > 5 ? () => onChanged((on: true, level: level - 5)) : null),
                  SizedBox(width: 52, child: Text('$level%', textAlign: TextAlign.center, style: c.mono(TextScale.base, color: c.textStrong))),
                  CasaIconButton(icon: Icons.add_rounded, tooltip: 'Più luce: ${row.name}', outline: true, size: 36, iconSize: 18, onPressed: level < 100 ? () => onChanged((on: true, level: level + 5)) : null),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Il riscaldamento nel foglio della scena, una riga come le luci: lo lascia, lo spegne o lo porta a una temperatura, con
/// l'ora in cui riprende la settimana.
class _HeatLine extends StatelessWidget {
  const _HeatLine({required this.row, required this.heating, required this.onChanged, required this.proposed});

  final _Row row;
  final SceneHeating? heating;
  final ValueChanged<SceneHeating?> onChanged;

  /// Da dove si parte quando lo si accende.
  final SceneHeating Function() proposed;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = heating;
    SceneHeating with_({HeatMode? mode, double? temperature, int? until, int? hours}) =>
        SceneHeating(mode: mode ?? h!.mode, temperature: temperature ?? h!.temperature, until: until, hours: hours);
    Widget step(IconData icon, String tooltip, VoidCallback? onPressed) =>
        CasaIconButton(icon: icon, tooltip: tooltip, outline: true, size: 36, iconSize: 18, onPressed: onPressed);
    Widget value(String text) => SizedBox(width: 60, child: Text(text, textAlign: TextAlign.center, style: c.mono(TextScale.base, color: c.textStrong)));
    Widget link(String text, VoidCallback onTap) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Center(
              widthFactor: 1,
              child: Text(text, style: c.text(TextScale.sm, color: c.textBody).copyWith(decoration: TextDecoration.underline, decorationColor: c.textMuted)),
            ),
          ),
        );
    final t = h?.temperature ?? 0;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_outlined, size: 18, color: c.textStrong),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, color: c.textStrong)),
                    Text(row.where, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Tri(
                label: row.name,
                options: const [('—', "lo lascia com'è"), ('Spento', 'lo spegne'), ('Gradi', 'lo porta a una temperatura')],
                value: switch (h?.mode) { null => 0, HeatMode.off => 1, HeatMode.warm => 2, HeatMode.week => -1 },
                onChanged: (v) {
                  if (v == 0) return onChanged(null);
                  final mode = v == 1 ? HeatMode.off : HeatMode.warm;
                  final from = h == null || h.mode == HeatMode.week ? proposed() : h;
                  onChanged(SceneHeating(mode: mode, temperature: from.temperature, until: from.until, hours: from.hours));
                },
              ),
            ],
          ),
          if (h?.mode == HeatMode.warm)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Temperatura', style: c.text(TextScale.xs, color: c.caption)),
                  const SizedBox(width: 6),
                  step(Icons.remove_rounded, 'Mezzo grado in meno', t > 5 ? () => onChanged(with_(temperature: t - 0.5, until: h!.until, hours: h.hours)) : null),
                  value(deg(t)),
                  step(Icons.add_rounded, 'Mezzo grado in più', t < 30 ? () => onChanged(with_(temperature: t + 0.5, until: h!.until, hours: h.hours)) : null),
                ],
              ),
            ),
          if (h != null && h.mode != HeatMode.week)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  if (h.until case final until?) ...[
                    link('Senza fine', () => onChanged(with_())),
                    const Spacer(),
                    Text('Fino alle', style: c.text(TextScale.xs, color: c.caption)),
                    const SizedBox(width: 6),
                    step(Icons.remove_rounded, "Mezz'ora prima", () => onChanged(with_(until: (until - 30) % 1440))),
                    value(hhmm(until)),
                    step(Icons.add_rounded, "Mezz'ora dopo", () => onChanged(with_(until: (until + 30) % 1440))),
                  ] else ...[
                    const Spacer(),
                    Flexible(
                      flex: 8,
                      child: Text(h.hours == null ? 'Finché non lo cambi' : 'Per ${h.hours} ore', style: c.text(TextScale.sm, color: c.caption)),
                    ),
                    const SizedBox(width: 10),
                    link("Metti un'ora di fine", () => onChanged(with_(until: proposed().until))),
                  ],
                ],
              ),
            ),
          if (h?.mode == HeatMode.week)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('Riprende la settimana del riscaldamento.', textAlign: TextAlign.right, style: c.text(TextScale.sm, color: c.caption)),
            ),
        ],
      ),
    );
  }
}

/// Le tre scelte di una riga: «—» (la lascia), «Spenta», «Accesa»; piena quella scelta.
class _Tri extends StatelessWidget {
  const _Tri({required this.label, required this.value, required this.onChanged, this.options = lightOptions});

  static const lightOptions = [('—', "la lascia com'è"), ('Spenta', 'la spegne'), ('Accesa', 'la accende')];

  /// La parola sul pulsante e quella per chi non vede lo schermo.
  final List<(String, String)> options;
  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      decoration: BoxDecoration(border: Border.all(color: c.borderStrong), borderRadius: BorderRadius.circular(8)),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < options.length; i++)
            Semantics(
              button: true,
              selected: value == i,
              label: '$label: ${options[i].$2}',
              excludeSemantics: true,
              child: Material(
                color: value == i ? c.primary : Colors.transparent,
                child: InkWell(
                  onTap: () => onChanged(i),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36, minWidth: 36),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Center(child: Text(options[i].$1, style: c.text(TextScale.sm, weight: FontWeight.w500, color: value == i ? c.onPrimary : c.textBody))),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Una luce di «Entro in casa»: accesa o no, con la luminosità per un dimmer.
class _ArrivalLine extends StatelessWidget {
  const _ArrivalLine({required this.row, required this.pick, required this.onChanged});

  final _Row row;
  final _Pick? pick;
  final ValueChanged<_Pick?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final on = pick?.on ?? false;
    final level = pick?.level ?? row.level ?? 80;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, color: c.textStrong)),
                    Text(row.where, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              CasaSwitch(value: on, label: 'Accende ${row.name}', onChanged: (v) => onChanged(v ? (on: true, level: row.dimmer ? level : null) : null)),
            ],
          ),
          if (row.dimmer && on)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('Luminosità', style: c.text(TextScale.xs, color: c.caption)),
                  const SizedBox(width: 6),
                  CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Meno luce: ${row.name}', outline: true, size: 36, iconSize: 18, onPressed: level > 5 ? () => onChanged((on: true, level: level - 5)) : null),
                  SizedBox(width: 52, child: Text('$level%', textAlign: TextAlign.center, style: c.mono(TextScale.base, color: c.textStrong))),
                  CasaIconButton(icon: Icons.add_rounded, tooltip: 'Più luce: ${row.name}', outline: true, size: 36, iconSize: 18, onPressed: level < 100 ? () => onChanged((on: true, level: level + 5)) : null),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Un'icona da scegliere: piena quando è quella scelta.
class _IconChoice extends StatelessWidget {
  const _IconChoice({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primary : c.surfaceKpi,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: 44, child: Icon(icon, size: 20, color: selected ? c.onPrimary : c.textStrong)),
        ),
      ),
    );
  }
}

/// Un giorno da toccare: pieno quando è scelto.
class _DayChip extends StatelessWidget {
  const _DayChip({required this.letter, required this.name, required this.selected, required this.onTap});

  final String letter, name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primary : c.bgApp,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 36,
            child: Center(child: Text(letter, style: c.text(TextScale.base, weight: FontWeight.w600, color: selected ? c.onPrimary : c.textMuted))),
          ),
        ),
      ),
    );
  }
}

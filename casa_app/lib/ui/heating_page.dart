// La pagina del riscaldamento, che si apre toccando l'icona del termostato. Due versioni dalle bozze
// «Scenari più chiari» del canvas «Termostato — la carta nell'app Casa», da provare sul telefono finché
// l'utente non sceglie (la scelta resta su questo telefono, casa.riscaldamento.pagina):
// - A · Tutto in vista: com'è adesso, i tre modi spiegati (Automatico, Manuale, Spento), gli scenari
//   in righe con «Attiva», «Termina» e la matita, «Crea uno scenario», il programma dell'automatico;
// - B · Una scelta sola: una griglia di scelte (Automatico, gli scenari, Spento) che partono con un
//   tocco, e sotto la temperatura a mano con «Usa».
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/heating.dart';
import '../state/settings.dart';
import '../state/view.dart';
import '../theme.dart';
import 'heating.dart';
import 'scenario_page.dart';
import 'widgets.dart';

/// La versione della pagina: 'a' (tutto in vista) o 'b' (una scelta sola).
class HeatingLayoutNotifier extends Notifier<String> {
  static const key = 'casa.riscaldamento.pagina';

  @override
  String build() => ref.watch(prefsStoreProvider).read(key) == 'b' ? 'b' : 'a';

  void choose(String layout) {
    ref.read(prefsStoreProvider).write(key, layout);
    state = layout;
  }
}

final heatingLayoutProvider = NotifierProvider<HeatingLayoutNotifier, String>(HeatingLayoutNotifier.new);

/// Com'è il riscaldamento adesso, in una frase: «Automatico: segue il programma. Ora 21,0° fino alle
/// 22:30.», «Scenario «Notte»: 18,0° fino alle 07:00, poi torna in automatico.», «Inviato al termostato…».
String heatingStatus(HeatingState h, DateTime now, {bool sending = false}) {
  final t = h.main;
  if (t == null) return heatingLine(h, now).$1;
  if (t.stale) return 'Il termostato non si collega ${since(t.lastUpdate, now)}: sono i dati del suo ultimo collegamento.';
  if (sending || t.pending) return 'Inviato al termostato: lo riceve entro ${t.updateMinutes ?? 15} minuti.';
  final until = t.until != null ? ' ${untilText(t.until!, now)}, poi torna in automatico' : '';
  if (h.activeScenario case final name?) {
    if (t.off) return 'Scenario «$name»: spento, resta solo l\'antigelo.';
    return 'Scenario «$name»: ${deg(t.setpoint)}${until.isEmpty ? ' finché non scegli altro' : until}.';
  }
  if (t.off) return 'Spento: resta solo l\'antigelo a ${deg(t.antifreeze)}.';
  if (t.mode == 'auto') {
    final end = _programEnd(t, now);
    return 'Automatico: segue il programma. Ora ${deg(t.setpoint)}${end == null ? '' : ' fino alle $end'}.';
  }
  return 'Manuale: ${deg(t.setpoint)}${until.isEmpty ? ' finché non cambi' : until}.';
}

/// Quando finisce la fascia del programma di adesso, «22:30»; null se il programma non lo dice.
String? _programEnd(Thermostat t, DateTime now) {
  final day = t.program.where((d) => d.day == now.weekday).firstOrNull;
  final minute = now.hour * 60 + now.minute;
  final seg = day?.segments.where((s) => s.from <= minute && minute < s.to).firstOrNull;
  if (seg == null || seg.to >= 1440) return null;
  return '${(seg.to ~/ 60).toString().padLeft(2, '0')}:${(seg.to % 60).toString().padLeft(2, '0')}';
}

class HeatingPage extends ConsumerStatefulWidget {
  const HeatingPage({super.key});

  @override
  ConsumerState<HeatingPage> createState() => _HeatingPageState();
}

class _HeatingPageState extends ConsumerState<HeatingPage> {
  /// La temperatura a mano che si sta scegliendo con − e +, non ancora mandata.
  double? _manual;
  Timer? _timer;

  /// La scelta che sta partendo: l'id di uno scenario, 'auto', 'manual' o 'off'.
  String? _sending;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(heatingProvider.notifier).refreshNow());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _do(String what, Future<String?> Function() call, {String? done}) async {
    setState(() => _sending = what);
    final error = await call();
    if (!mounted) return;
    setState(() => _sending = null);
    showToast(context, error ?? done, error: error != null);
  }

  void _mode(String mode) {
    if (mode == 'manual') {
      _do('manual', () => ref.read(heatingProvider.notifier).command({'modo': 'manuale'}));
    } else {
      _do(mode, () => ref.read(heatingProvider.notifier).command({'modo': mode == 'auto' ? 'auto' : 'spento'}));
    }
  }

  void _use(HeatingScenario s, Thermostat? t) =>
      _do(s.id, () => ref.read(heatingProvider.notifier).useScenario(s.id), done: '«${s.name}» attivato: il termostato lo riceve entro ${t?.updateMinutes ?? 15} min');

  /// − e + nella versione A: la temperatura parte da sola poco dopo l'ultimo tocco.
  void _bumpNow(Thermostat t, double delta) {
    final base = _manual ?? (t.off ? 20.0 : (t.setpoint ?? 20.0));
    setState(() => _manual = (base + delta).clamp(5.0, 30.0));
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), () async {
      final v = _manual;
      if (v == null) return;
      await _do('manual', () => ref.read(heatingProvider.notifier).command({'temperatura': v}));
      if (mounted && _manual == v) setState(() => _manual = null);
    });
  }

  /// − e + nella versione B: si sceglie, poi «Usa».
  void _bumpDraft(Thermostat t, double delta) {
    final base = _manual ?? (t.setpoint ?? 20.0);
    setState(() => _manual = (base + delta).clamp(5.0, 30.0));
  }

  Future<void> _useDraft(Thermostat t) async {
    final v = _manual ?? t.setpoint ?? 20.0;
    await _do('manual', () => ref.read(heatingProvider.notifier).command({'temperatura': v}), done: 'Temperatura a mano: ${deg(v)}');
    if (mounted) setState(() => _manual = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    final layout = ref.watch(heatingLayoutProvider);
    final t = h.main;
    final now = ref.watch(clockProvider)();
    final usable = t != null && !t.stale && _sending == null;
    final subtitle = t == null
        ? 'Primo piano'
        : 'Primo piano · ${t.name}${t.ageMinutes != null && !t.stale ? ' · aggiornato ${t.ageMinutes! < 1 ? 'ora' : '${t.ageMinutes} min fa'}' : ''}';

    final children = <Widget>[
      Row(
        children: [
          CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna alla casa', onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Riscaldamento', style: c.display(TextScale.xl)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, color: c.caption)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      // da togliere quando l'utente ha scelto la versione che tiene
      PillTabs(
        labels: const ['A · Tutto in vista', 'B · Una scelta sola'],
        selected: layout == 'b' ? 1 : 0,
        onSelect: (i) => ref.read(heatingLayoutProvider.notifier).choose(i == 1 ? 'b' : 'a'),
      ),
      const SizedBox(height: 4),
      Text('Due versioni da provare: tieni quella che ti è più chiara.', style: c.text(TextScale.xs, color: c.caption)),
      const SizedBox(height: 20),
      _StatusCard(
        h: h,
        now: now,
        sending: _sending != null,
        onBackToAuto: layout == 'a' && usable && h.main != null && (h.main!.mode != 'auto' || h.activeScenario != null)
            ? () => _mode('auto')
            : null,
      ),
    ];

    if (t != null) {
      children.add(const SizedBox(height: 24));
      children.addAll(layout == 'b' ? _pageB(c, h, t, usable) : _pageA(c, h, t, usable, now));
      children.addAll([
        const SizedBox(height: 24),
        Text(
          [
            if (t.battery != null) 'Pile ${t.battery}%',
            if (t.updateMinutes != null) 'si collega ogni ${t.updateMinutes} min',
          ].join(' · '),
          style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption),
        ),
      ]);
    }

    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: RefreshIndicator(
              color: c.primary,
              backgroundColor: c.surfaceRaised,
              onRefresh: () => ref.read(heatingProvider.notifier).refreshNow(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 20, 32),
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ A · tutto in vista
  List<Widget> _pageA(Casa c, HeatingState h, Thermostat t, bool usable, DateTime now) {
    final scenario = h.activeScenarioId;
    final chosen = scenario != null ? null : (t.off ? 'off' : t.mode);
    const modes = [
      ('auto', 'Automatico', 'Segue il programma della settimana', Icons.event_repeat_rounded),
      ('manual', 'Manuale', 'Una temperatura fissa, finché non cambi', Icons.pan_tool_outlined),
      ('off', 'Spento', "Resta solo l'antigelo", Icons.power_settings_new_rounded),
    ];
    final manualShown = _manual ?? t.setpoint;
    return [
      const SectionTitle('Come deve scaldare'),
      const SizedBox(height: 8),
      for (final (id, name, hint, icon) in modes) ...[
        _ModeCard(
          name: name,
          hint: id == 'off' ? '$hint, ${deg(t.antifreeze)}' : hint,
          icon: icon,
          selected: chosen == id,
          busy: _sending == id,
          onTap: usable && chosen != id ? () => _mode(id) : null,
        ),
        const SizedBox(height: 8),
      ],
      if (chosen == 'manual' || _manual != null)
        Opacity(
          opacity: usable || _sending == 'manual' ? 1 : 0.45,
          child: Row(
            children: [
              CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpNow(t, -0.5) : null),
              Expanded(
                child: Column(
                  children: [
                    Text(deg(manualShown), style: c.mono(TextScale.x2l, color: c.textStrong)),
                    Text(_manual != null ? 'parte tra un attimo' : 'finché non cambi', style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpNow(t, 0.5) : null),
            ],
          ),
        ),
      const SizedBox(height: 20),
      const SectionTitle('Scenari'),
      const SizedBox(height: 4),
      Text(
        'Uno scenario è una temperatura per un certo tempo. Lo attivi quando serve; finito il tempo, il termostato torna in automatico.',
        style: c.text(TextScale.sm, leading: 1.45, color: c.caption),
      ),
      const SizedBox(height: 10),
      for (final s in h.scenarios) ...[
        ScenarioRow(
          scenario: s,
          active: s.id == scenario,
          pending: s.id == scenario && t.pending,
          sending: _sending == s.id,
          onStart: usable ? () => _use(s, t) : null,
          onStop: usable ? () => _mode('auto') : null,
        ),
        const SizedBox(height: 8),
      ],
      CreateScenarioButton(onPressed: () => openScenario(context)),
      const SizedBox(height: 28),
      const SectionTitle("Il programma dell'automatico"),
      const SizedBox(height: 10),
      _Week(program: t.program),
    ];
  }

  // ------------------------------------------------------------ B · una scelta sola
  List<Widget> _pageB(Casa c, HeatingState h, Thermostat t, bool usable) {
    final scenario = h.activeScenarioId;
    final chosen = scenario ?? (t.off ? 'off' : (t.mode == 'auto' ? 'auto' : 'manual'));
    final choices = <(String, String, String, IconData, VoidCallback)>[
      ('auto', 'Automatico', 'Segue il programma', Icons.event_repeat_rounded, () => _mode('auto')),
      for (final s in h.scenarios)
        (s.id, s.name, '${s.temperature == null ? 'Antigelo' : deg(s.temperature)} · ${durationText(s.duration)}', scenarioIcon(s.icon), () => _use(s, t)),
      ('off', 'Spento', "Solo antigelo, ${deg(t.antifreeze)}", Icons.power_settings_new_rounded, () => _mode('off')),
    ];
    final draft = _manual ?? t.setpoint ?? 20.0;
    return [
      const SectionTitle('Cosa deve fare il riscaldamento'),
      const SizedBox(height: 4),
      Text('Tocca una scelta: parte subito, e il termostato la riceve entro ${t.updateMinutes ?? 15} minuti.', style: c.text(TextScale.sm, leading: 1.45, color: c.caption)),
      const SizedBox(height: 10),
      LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (id, name, line, icon, onTap) in choices)
                SizedBox(
                  width: w,
                  child: _ChoiceTile(
                    name: name,
                    line: line,
                    icon: icon,
                    selected: chosen == id && _sending == null,
                    busy: _sending == id,
                    onTap: usable && (chosen != id || id == scenario) ? onTap : null,
                  ),
                ),
              SizedBox(width: w, child: _NewTile(onTap: () => openScenario(context))),
            ],
          );
        },
      ),
      const SizedBox(height: 24),
      const SectionTitle('Oppure una temperatura a mano'),
      const SizedBox(height: 10),
      Opacity(
        opacity: usable ? 1 : 0.45,
        child: Row(
          children: [
            CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura a mano', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpDraft(t, -0.5) : null),
            Expanded(child: Text(deg(draft), textAlign: TextAlign.center, style: c.mono(TextScale.x2l, color: c.textStrong))),
            CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura a mano', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpDraft(t, 0.5) : null),
            const SizedBox(width: 10),
            CasaButton(label: 'Usa', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _sending == 'manual', onPressed: usable ? () => _useDraft(t) : null),
          ],
        ),
      ),
      const SizedBox(height: 6),
      Text('Resta finché non tocchi un\'altra scelta.', style: c.text(TextScale.xs, color: c.caption)),
      const SizedBox(height: 20),
      Align(
        alignment: Alignment.centerLeft,
        child: CasaButton(label: 'Modifica o togli gli scenari', icon: Icons.edit_outlined, kind: ButtonKind.ghost, size: ButtonSize.sm, onPressed: () => openScenarioList(context)),
      ),
    ];
  }
}

/// La temperatura di adesso, grande, cosa fa la caldaia, e la frase che dice come sta scaldando.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.h, required this.now, required this.sending, this.onBackToAuto});

  final HeatingState h;
  final DateTime now;
  final bool sending;
  final VoidCallback? onBackToAuto;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final t = h.main;
    final stale = t == null || t.stale;
    final alert = t == null ? h.error != null : t.stale;
    final warm = t != null && t.heating && !t.stale && !t.off;
    final (label, icon) = t == null || t.off
        ? ('Spento', Icons.power_settings_new_rounded)
        : (warm ? ('Riscalda', Icons.local_fire_department_rounded) : ('In pausa', Icons.pause_rounded));
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: alert ? c.danger.soft : c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (t != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.stale ? 'Ultima temperatura ricevuta' : 'Adesso', style: c.text(TextScale.xs, color: c.caption)),
                      Text(deg(t.temperature), style: c.mono(48, leading: 1, color: t.stale ? c.textMuted : c.textStrong)),
                    ],
                  ),
                ),
                if (!stale)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: warm ? heatWarm.withValues(alpha: 0.16) : c.surfaceCard, borderRadius: BorderRadius.circular(999)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: warm ? heatWarm : c.textBody),
                        const SizedBox(width: 6),
                        Text(label, style: c.text(TextScale.sm, weight: FontWeight.w500, color: warm ? heatWarm : c.textBody)),
                      ],
                    ),
                  ),
              ],
            ),
          if (t != null) const SizedBox(height: 12),
          Text(
            heatingStatus(h, now, sending: sending),
            style: c.text(TextScale.base, leading: 1.45, color: alert ? c.danger.strong : c.textStrong),
          ),
          if (t != null && t.stale) ...[
            const SizedBox(height: 8),
            Text(
              "Sul termostato, a display spento, tieni premuto il logo Finder per 3 secondi: se compare ER1 non trova il Wi-Fi e va abbinato di nuovo dall'app Finder YOU.",
              style: c.text(TextScale.sm, leading: 1.45, color: c.danger.strong),
            ),
          ],
          if (onBackToAuto != null) ...[
            const SizedBox(height: 12),
            CasaButton(label: 'Torna in automatico', icon: Icons.event_repeat_rounded, size: ButtonSize.sm, onPressed: onBackToAuto),
          ],
        ],
      ),
    );
  }
}

/// Un modo della versione A: l'icona, il nome, cosa fa, e il cerchio pieno quando è quello di adesso.
class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.name, required this.hint, required this.icon, required this.selected, required this.busy, this.onTap});

  final String name, hint;
  final IconData icon;
  final bool selected, busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$name: $hint',
      excludeSemantics: true,
      child: Material(
        color: c.surfaceKpi,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: selected ? c.primary : c.border, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 22, color: c.textStrong),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: c.text(TextScale.md, weight: FontWeight.w600, leading: 1.35, color: c.textStrong)),
                      Text(hint, style: c.text(TextScale.xs, color: c.caption)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (busy)
                  SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.textMuted))
                else
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: selected ? c.primary : c.borderStrong, width: selected ? 7 : 1.5),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uno scenario in riga (versione A e l'elenco della B): icona, nome, cosa fa o se è attivo, e i
/// pulsanti espliciti: «Attiva», o «Termina» per quello attivo, e la matita per cambiarlo.
class ScenarioRow extends StatelessWidget {
  const ScenarioRow({
    super.key,
    required this.scenario,
    this.active = false,
    this.pending = false,
    this.sending = false,
    this.onStart,
    this.onStop,
    this.showActions = true,
  });

  final HeatingScenario scenario;
  final bool active, pending, sending, showActions;
  final VoidCallback? onStart, onStop;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = scenario;
    final what = '${s.temperature == null ? 'solo antigelo' : deg(s.temperature)} · ${durationText(s.duration)}';
    final line = sending
        ? 'Invio al termostato…'
        : active
            ? (pending ? 'Attivo · in attesa' : 'Attivo · $what')
            : what;
    return Material(
      color: c.surfaceKpi,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: active ? BorderSide(color: c.primary, width: 2) : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        child: Row(
          children: [
            Icon(scenarioIcon(s.icon), size: 22, color: c.textStrong),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.md, weight: FontWeight.w600, leading: 1.35, color: c.textStrong)),
                  Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: active ? c.textStrong : c.caption)),
                ],
              ),
            ),
            if (showActions) ...[
              const SizedBox(width: 8),
              if (sending)
                SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: c.textMuted))
              else if (active)
                CasaButton(label: 'Termina', size: ButtonSize.sm, onPressed: onStop)
              else
                CasaButton(label: 'Attiva', kind: ButtonKind.primary, size: ButtonSize.sm, onPressed: onStart),
            ],
            CasaIconButton(icon: Icons.edit_outlined, tooltip: 'Modifica «${s.name}»', iconSize: 18, onPressed: () => openScenario(context, scenario: s)),
          ],
        ),
      ),
    );
  }
}

/// «Crea uno scenario», largo e tratteggiato: il posto dove nasce uno scenario nuovo.
class CreateScenarioButton extends StatelessWidget {
  const CreateScenarioButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      label: 'Crea uno scenario',
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(10),
        child: CustomPaint(
          painter: _Dashed(c.borderStrong, 10),
          child: SizedBox(
            height: 56,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 20, color: c.textStrong),
                const SizedBox(width: 8),
                Text('Crea uno scenario', style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Una scelta della versione B: piena quando è quella di adesso, con la rotellina mentre parte.
class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.name, required this.line, required this.icon, required this.selected, required this.busy, this.onTap});

  final String name, line;
  final IconData icon;
  final bool selected, busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final ink = selected ? c.onPrimary : c.textStrong;
    return Semantics(
      button: true,
      selected: selected,
      label: '$name: $line',
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primary : c.surfaceKpi,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(icon, size: 22, color: ink),
                      const Spacer(),
                      if (busy)
                        SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                      else if (selected)
                        Icon(Icons.check_rounded, size: 18, color: ink),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w600, color: ink)),
                  Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: selected ? c.onPrimary.withValues(alpha: 0.8) : c.caption)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NewTile extends StatelessWidget {
  const _NewTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      label: 'Nuovo scenario',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: CustomPaint(
          painter: _Dashed(c.borderStrong, 10),
          child: SizedBox(
            height: 96,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 22, color: c.textStrong),
                const SizedBox(height: 6),
                Text('Nuovo scenario', style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Il bordo tratteggiato dei posti dove si crea qualcosa di nuovo.
class _Dashed extends CustomPainter {
  _Dashed(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(0.75));
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

/// Il programma della settimana: una barra per giorno, più arancio dove è più caldo.
class _Week extends StatelessWidget {
  const _Week({required this.program});

  final List<ProgramDay> program;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    if (program.isEmpty) {
      return Text('Il programma non è ancora arrivato dal termostato.', style: c.text(TextScale.sm, color: c.caption));
    }
    final temps = {for (final d in program) for (final s in d.segments) ?s.temperature}.toList()..sort();
    final low = temps.isEmpty ? 0.0 : temps.first;
    final high = temps.isEmpty ? 0.0 : temps.last;
    double warmth(double? t) => t == null || high <= low ? 1 : (t - low) / (high - low);
    final byDay = {for (final d in program) d.day: d};
    const letters = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];
    final note = switch (temps.length) {
      0 => '',
      1 => 'Tutta la settimana ${deg(high)}.',
      2 => 'In arancio ${deg(high)}, il resto ${deg(low)}.',
      _ => 'Più arancio, più caldo: da ${deg(low)} a ${deg(high)}.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < 7; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(width: 18, child: Text(letters[i], style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption))),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => Container(
                      height: 10,
                      decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(5)),
                      child: Stack(
                        children: [
                          for (final s in byDay[i + 1]?.segments ?? const <ProgramSegment>[])
                            Positioned(
                              left: box.maxWidth * s.from / 1440,
                              width: math.max(2, box.maxWidth * (s.to - s.from) / 1440),
                              top: 0,
                              bottom: 0,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: heatWarm.withValues(alpha: 0.25 + 0.75 * warmth(s.temperature)),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        Text(note, style: c.text(TextScale.xs, color: c.caption)),
      ],
    );
  }
}

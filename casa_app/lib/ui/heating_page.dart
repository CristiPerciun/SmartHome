// La pagina del riscaldamento, che si apre toccando l'icona del termostato: la tavola O5 delle bozze
// «Scenari con giorni e orari» (proposta B, «disegnato sulla settimana») del canvas «Termostato — la
// carta nell'app Casa». Dall'alto: com'è adesso, come deve scaldare (Automatico, Manuale, Spento), la
// settimana con gli scenari a colori, cosa fa «Esco di casa», la temperatura di base delle ore libere.
// Gli scenari e la temperatura di base sono il programma della settimana del termostato: lo segue da
// solo, anche a telefono e Raspberry spenti.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/heating.dart';
import '../state/view.dart';
import '../theme.dart';
import 'heating.dart';
import 'scenario_page.dart';
import 'week_chart.dart';
import 'widgets.dart';

/// Com'è il riscaldamento adesso, in una frase: «Automatico: segue la settimana. Ora «Sera», 21,0° fino
/// alle 22:30.», «Sei fuori casa: …», «Manuale: 21,0° finché non cambi. La settimana è in pausa.».
String heatingStatus(HeatingState h, DateTime now, {bool sending = false}) {
  final t = h.main;
  if (t == null) return h.problem?.full ?? heatingLine(h, now).$1;
  if (t.stale) return 'Il termostato non si collega ${since(t.lastUpdate, now)}: sono i dati del suo ultimo collegamento.';
  if (h.away case final away?) {
    final what = t.off ? "spento, resta solo l'antigelo" : deg(t.setpoint);
    final then = sending || t.pending ? 'Il termostato lo riceve entro ${t.updateMinutes ?? 15} minuti.' : 'La settimana è in pausa.';
    return 'Sei fuori casa: «${away.name}», $what, finché non tocchi «Entro in casa». $then';
  }
  if (sending || t.pending) return 'Inviato al termostato: lo riceve entro ${t.updateMinutes ?? 15} minuti.';
  if (t.off) return "Spento: resta solo l'antigelo a ${deg(t.antifreeze)}.";
  if (t.mode == 'auto') return 'Automatico: segue la settimana. ${weekNow(h, now)}';
  if (t.until != null) return 'Manuale: ${deg(t.setpoint)} ${untilText(t.until!, now)}, poi torna alla settimana.';
  return 'Manuale: ${deg(t.setpoint)} finché non cambi. La settimana è in pausa.';
}

/// Cosa dice la settimana adesso: «Ora «Sera», 21,0° fino alle 22:30.», «Ora la temperatura di base,
/// 17,0°; alle 17:30 parte «Sera».».
String weekNow(HeatingState h, DateTime now) {
  final minute = now.hour * 60 + now.minute;
  final s = h.scheduledAt(now.weekday, minute);
  final next = h.nextChange(now.weekday, minute);
  if (s != null) {
    final what = s.temperature == null ? "spento (resta l'antigelo)" : deg(s.temperature);
    return 'Ora «${s.name}», $what${next == null ? '' : ' fino alle ${hhmm(next.$1)}'}.';
  }
  final base = 'Ora la temperatura di base, ${deg(h.base)}';
  if (next case (final at, final HeatingScenario starts)) return '$base; alle ${hhmm(at)} parte «${starts.name}».';
  return '$base.';
}

/// Gli scenari a orario come si leggono: per primo giorno, poi per ora d'inizio.
List<HeatingScenario> byWeek(List<HeatingScenario> timed) => [...timed]
  ..sort((a, b) {
    final day = (a.days.firstOrNull ?? 8).compareTo(b.days.firstOrNull ?? 8);
    return day != 0 ? day : a.from.compareTo(b.from);
  });

class HeatingPage extends ConsumerStatefulWidget {
  const HeatingPage({super.key});

  @override
  ConsumerState<HeatingPage> createState() => _HeatingPageState();
}

class _HeatingPageState extends ConsumerState<HeatingPage> {
  /// La temperatura a mano che si sta scegliendo con − e +, non ancora mandata.
  double? _manual;
  Timer? _timer;

  /// La temperatura di base che si sta scegliendo, non ancora mandata.
  double? _base;
  Timer? _baseTimer;

  /// Il modo che sta partendo: 'auto', 'manual' o 'off'.
  String? _sending;

  /// Lo scenario toccato nell'elenco: nella settimana gli altri si fanno tenui.
  String? _focus;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(heatingProvider.notifier).refreshNow());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _baseTimer?.cancel();
    super.dispose();
  }

  Future<void> _do(String what, Future<String?> Function() call) async {
    setState(() => _sending = what);
    final error = await call();
    if (!mounted) return;
    setState(() => _sending = null);
    showToast(context, error, error: true);
  }

  void _mode(String mode) =>
      _do(mode, () => ref.read(heatingProvider.notifier).command({'modo': switch (mode) { 'auto' => 'auto', 'off' => 'spento', _ => 'manuale' }}));

  /// − e + del manuale: la temperatura parte da sola poco dopo l'ultimo tocco.
  void _bumpManual(Thermostat t, double delta) {
    setState(() => _manual = halfStep(_manual ?? (t.off ? 20.0 : (t.setpoint ?? 20.0)), delta));
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), () async {
      final v = _manual;
      if (v == null) return;
      await _do('manual', () => ref.read(heatingProvider.notifier).command({'temperatura': v}));
      if (mounted && _manual == v) setState(() => _manual = null);
    });
  }

  /// L'interruttore di uno scenario: si muove subito; se il termostato non lo prende torna com'era, e dice perché.
  Future<void> _enable(HeatingScenario s, bool on) async {
    final error = await ref.read(heatingProvider.notifier).enableScenario(s.id, on);
    if (mounted) showToast(context, error, error: true);
  }

  /// − e + della temperatura di base: parte poco dopo l'ultimo tocco, e riscrive la settimana.
  void _bumpBase(HeatingState h, double delta) {
    setState(() => _base = halfStep(_base ?? h.base, delta));
    _baseTimer?.cancel();
    _baseTimer = Timer(const Duration(milliseconds: 900), () async {
      final v = _base;
      if (v == null) return;
      final error = await ref.read(heatingProvider.notifier).setBase(v);
      if (!mounted) return;
      if (_base == v) setState(() => _base = null);
      showToast(context, error, error: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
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
      const SizedBox(height: 20),
      _StatusCard(
        h: h,
        now: now,
        sending: _sending != null,
        onBackToAuto: t != null && !t.stale && _sending == null && h.away == null && t.mode != 'auto' ? () => _mode('auto') : null,
      ),
    ];

    if (t != null) {
      children.addAll([
        const SizedBox(height: 24),
        ..._modes(c, h, t, usable),
        const SizedBox(height: 28),
        ..._week(c, h, t, now),
        const SizedBox(height: 28),
        ..._leave(c, h),
        const SizedBox(height: 24),
        _BaseRow(value: _base ?? h.base, onDown: () => _bumpBase(h, -0.5), onUp: () => _bumpBase(h, 0.5)),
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

  /// «Come deve scaldare»: i tre modi spiegati; sotto il manuale, la sua temperatura con − e +.
  List<Widget> _modes(Casa c, HeatingState h, Thermostat t, bool usable) {
    // fuori casa non vale nessuno dei tre: toccarne uno chiude la pausa
    final chosen = h.away != null ? null : (t.off ? 'off' : (t.mode == 'auto' ? 'auto' : 'manual'));
    final modes = [
      ('auto', 'Automatico', 'Segue la settimana qui sotto', Icons.event_repeat_rounded),
      ('manual', 'Manuale', 'Una temperatura fissa, finché non cambi', Icons.pan_tool_outlined),
      ('off', 'Spento', "Resta solo l'antigelo, ${deg(t.antifreeze)}", Icons.power_settings_new_rounded),
    ];
    return [
      const SectionTitle('Come deve scaldare'),
      const SizedBox(height: 8),
      for (final (id, name, hint, icon) in modes) ...[
        _ModeCard(
          name: name,
          hint: hint,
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
              CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpManual(t, -0.5) : null),
              Expanded(
                child: Column(
                  children: [
                    Text(deg(_manual ?? t.setpoint), style: c.mono(TextScale.x2l, color: c.textStrong)),
                    Text(_manual != null ? 'parte tra un attimo' : 'finché non cambi', style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bumpManual(t, 0.5) : null),
            ],
          ),
        ),
    ];
  }

  /// «La settimana»: le barre dei giorni con gli scenari a colori, l'elenco e «Nuovo scenario».
  List<Widget> _week(Casa c, HeatingState h, Thermostat t, DateTime now) {
    final paused = h.away != null || t.mode != 'auto';
    final timed = h.timed;
    final active = [for (final s in timed) if (s.enabled) s];
    Color color(HeatingScenario s) => scenarioColor(s, timed.indexOf(s));
    return [
      const SectionTitle('La settimana'),
      const SizedBox(height: 4),
      Text(
        paused
            ? 'In pausa: riparte con «Automatico»${h.away != null ? ' o con «Entro in casa»' : ''}.'
            : 'Ogni colore è uno scenario. Il termostato la segue da solo, anche a telefono spento.',
        style: c.text(TextScale.sm, leading: 1.45, color: c.caption),
      ),
      const SizedBox(height: 10),
      AnimatedOpacity(
        opacity: paused ? 0.5 : 1,
        duration: const Duration(milliseconds: 200),
        child: WeekChart(
          bands: [
            for (final s in timed)
              if (s.enabled) WeekBand(s.days, s.from, s.to, _focus == null || _focus == s.id ? color(s) : color(s).withValues(alpha: 0.25)),
          ],
          today: now.weekday,
          nowMinute: now.hour * 60 + now.minute,
          label: 'La settimana del riscaldamento: ${active.isEmpty ? 'nessuno scenario' : active.map((s) => s.name).join(', ')}',
        ),
      ),
      const SizedBox(height: 6),
      if (active.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            '${timed.isEmpty ? 'Nessuno scenario' : 'Scenari tutti spenti'}: tutta la settimana vale la temperatura di base, ${deg(h.base)}.',
            style: c.text(TextScale.sm, leading: 1.45, color: c.caption),
          ),
        ),
      for (final s in byWeek(timed))
        _ScenarioLine(
          scenario: s,
          color: color(s),
          focused: _focus == s.id,
          onTap: () => setState(() => _focus = _focus == s.id ? null : s.id),
          onEnabled: (v) => _enable(s, v),
        ),
      const SizedBox(height: 12),
      CreateScenarioButton(onPressed: () => openScenario(context)),
    ];
  }

  /// «Quando esco di casa»: lo scenario che «Esco di casa» mette al posto della settimana.
  List<Widget> _leave(Casa c, HeatingState h) {
    final s = h.leaveScenario;
    return [
      const SectionTitle('Quando esco di casa'),
      const SizedBox(height: 8),
      if (s == null)
        CreateScenarioButton(label: 'Scegli cosa fa «Esco di casa»', onPressed: () => openScenario(context, leave: true))
      else
        _LeaveCard(scenario: s, active: h.away != null, onEnabled: (v) => _enable(s, v)),
      const SizedBox(height: 8),
      Text(
        s == null || !s.enabled
            ? '${s == null ? 'Senza uno scenario' : 'Con lo scenario spento'}, uscendo il riscaldamento non cambia.'
            : 'Con «Esco di casa» la settimana va in pausa e vale questo scenario; con «Entro in casa» la settimana riparte.',
        style: c.text(TextScale.xs, leading: 1.45, color: c.caption),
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

/// Un modo: l'icona, il nome, cosa fa, e il cerchio pieno quando è quello di adesso.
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

/// Uno scenario della settimana: il suo colore, l'icona, il nome, giorni e ore, la temperatura, la matita per
/// cambiarlo e l'interruttore per accenderlo o spegnerlo. Toccandolo, nella settimana gli altri si fanno tenui.
class _ScenarioLine extends StatelessWidget {
  const _ScenarioLine({required this.scenario, required this.color, required this.focused, required this.onTap, required this.onEnabled});

  final HeatingScenario scenario;
  final Color color;
  final bool focused;
  final VoidCallback onTap;
  final ValueChanged<bool> onEnabled;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = scenario;
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              selected: focused,
              label: '${s.name}: ${whenText(s)}, ${s.temperature == null ? 'solo antigelo' : deg(s.temperature)}${s.enabled ? '' : ', spento'}',
              excludeSemantics: true,
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(6),
                child: AnimatedOpacity(
                  opacity: s.enabled ? 1 : 0.45,
                  duration: const Duration(milliseconds: 180),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
                        const SizedBox(width: 10),
                        Icon(scenarioIcon(s.icon), size: 18, color: c.textStrong),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong)),
                              Text(whenText(s), maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.caption)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(shortDeg(s.temperature), style: c.mono(TextScale.base, color: c.textStrong)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          CasaIconButton(icon: Icons.edit_outlined, tooltip: 'Modifica «${s.name}»', iconSize: 18, onPressed: () => openScenario(context, scenario: s)),
          CasaSwitch(value: s.enabled, label: 'Scenario «${s.name}»', onChanged: onEnabled),
        ],
      ),
    );
  }
}

/// Lo scenario di «Esco di casa»: nome e temperatura, se vale adesso (con il bordo pieno) e il suo interruttore.
class _LeaveCard extends StatelessWidget {
  const _LeaveCard({required this.scenario, required this.active, required this.onEnabled});

  final HeatingScenario scenario;
  final bool active;
  final ValueChanged<bool> onEnabled;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = scenario;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      decoration: BoxDecoration(
        color: c.surfaceKpi,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: active ? c.primary : Colors.transparent, width: 2),
      ),
      child: Row(
        children: [
          Icon(scenarioIcon(s.icon), size: 20, color: s.enabled ? c.textStrong : c.textFaint),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '${s.name} · '),
                    TextSpan(text: s.temperature == null ? 'spento' : shortDeg(s.temperature), style: c.mono(TextScale.base, color: c.textStrong)),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong),
                ),
                Text(
                  active ? 'Attivo adesso · finché non tocchi «Entro in casa»' : (s.enabled ? 'Parte con «Esco di casa» · finché non rientri' : 'Spento'),
                  style: c.text(TextScale.xs, color: active ? c.textStrong : c.caption),
                ),
              ],
            ),
          ),
          CasaIconButton(icon: Icons.edit_outlined, tooltip: 'Modifica «${s.name}»', iconSize: 18, onPressed: () => openScenario(context, scenario: s)),
          CasaSwitch(value: s.enabled, label: 'Scenario «${s.name}»', onChanged: onEnabled),
        ],
      ),
    );
  }
}

/// «Temperatura di base», con − e +: vale nelle ore della settimana senza scenari.
class _BaseRow extends StatelessWidget {
  const _BaseRow({required this.value, required this.onDown, required this.onUp});

  final double value;
  final VoidCallback onDown, onUp;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Temperatura di base', style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong)),
                Text('Nelle ore grigie della settimana', style: c.text(TextScale.xs, color: c.caption)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura di base', outline: true, size: 40, onPressed: onDown),
          SizedBox(width: 64, child: Text(deg(value), textAlign: TextAlign.center, style: c.mono(TextScale.md, color: c.textStrong))),
          CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura di base', outline: true, size: 40, onPressed: onUp),
        ],
      ),
    );
  }
}

/// Un pulsante largo e tratteggiato: il posto dove nasce uno scenario nuovo.
class CreateScenarioButton extends StatelessWidget {
  const CreateScenarioButton({super.key, required this.onPressed, this.label = 'Nuovo scenario'});

  final VoidCallback onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: CustomPaint(
          painter: _Dashed(c.borderStrong, 12),
          child: SizedBox(
            height: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, size: 20, color: c.textStrong),
                const SizedBox(width: 8),
                Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong))),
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

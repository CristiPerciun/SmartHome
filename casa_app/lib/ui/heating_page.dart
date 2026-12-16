// La pagina del riscaldamento, che si apre toccando l'icona del termostato (tavola «Riscaldamento ·
// la pagina che apre l'icona» delle bozze): la temperatura di adesso, quella voluta con − e +, il
// modo, gli scenari (toccandone uno lo usi, tenendolo premuto lo cambi) e il programma della settimana.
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
import 'widgets.dart';

const _modes = ['auto', 'manual', 'off'];
const _modeCommands = ['auto', 'manuale', 'spento'];

class HeatingPage extends ConsumerStatefulWidget {
  const HeatingPage({super.key});

  @override
  ConsumerState<HeatingPage> createState() => _HeatingPageState();
}

class _HeatingPageState extends ConsumerState<HeatingPage> {
  double? _target;
  Timer? _timer;
  String? _using; // lo scenario che sta partendo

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

  void _bump(Thermostat t, double delta) {
    final base = _target ?? (t.off ? 20.0 : (t.setpoint ?? 20.0));
    setState(() => _target = (base + delta).clamp(5.0, 30.0));
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), _sendTarget);
  }

  Future<void> _sendTarget() async {
    final target = _target;
    if (target == null) return;
    final error = await ref.read(heatingProvider.notifier).command({'temperatura': target});
    if (!mounted) return;
    if (_target == target) setState(() => _target = null);
    showToast(context, error, error: true);
  }

  Future<void> _mode(int i) async {
    final error = await ref.read(heatingProvider.notifier).command({'modo': _modeCommands[i]});
    if (mounted) showToast(context, error, error: true);
  }

  Future<void> _use(HeatingScenario s, Thermostat? t) async {
    setState(() => _using = s.id);
    final error = await ref.read(heatingProvider.notifier).useScenario(s.id);
    if (!mounted) return;
    setState(() => _using = null);
    showToast(context, error ?? '«${s.name}»: il termostato lo riceve entro ${t?.updateMinutes ?? 15} min', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    final t = h.main;
    final now = ref.watch(clockProvider)();
    final usable = t != null && !t.stale;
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
    ];

    if (t == null) {
      final (line, alert) = heatingLine(h, now);
      children.add(_Note(line, alert: alert));
    } else {
      if (t.stale) {
        children.addAll([
          _Note(
            'Il termostato non si collega ${since(t.lastUpdate, now)}: qui ci sono i dati del suo ultimo collegamento. '
            'Sul termostato, a display spento, tieni premuto il logo Finder per 3 secondi: se compare ER1 non trova '
            "il Wi-Fi e va abbinato di nuovo dall'app Finder YOU.",
            alert: true,
          ),
          const SizedBox(height: 20),
        ]);
      }
      children.addAll([
        _Hero(t: t),
        const SizedBox(height: 20),
        Opacity(
          opacity: usable ? 1 : 0.45,
          child: Row(
            children: [
              CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura voluta', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bump(t, -0.5) : null),
              Expanded(child: _Target(t: t, target: _target, now: now)),
              CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura voluta', outline: true, size: 48, iconSize: 22, onPressed: usable ? () => _bump(t, 0.5) : null),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IgnorePointer(
          ignoring: !usable,
          child: Opacity(
            opacity: usable ? 1 : 0.45,
            child: PillTabs(labels: const ['Programma', 'Manuale', 'Spento'], selected: _modes.indexOf(t.mode), onSelect: _mode),
          ),
        ),
      ]);
    }

    children.addAll([
      const SizedBox(height: 28),
      SectionTitle(
        'Scenari',
        trailing: CasaButton(label: 'Nuovo scenario', icon: Icons.add_rounded, size: ButtonSize.sm, onPressed: () => openScenario(context)),
      ),
      const SizedBox(height: 10),
      if (h.scenarios.isEmpty)
        Text('Nessuno scenario: creane uno con «Nuovo scenario».', style: c.text(TextScale.sm, color: c.caption))
      else
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final s in h.scenarios)
                  SizedBox(
                    width: w,
                    child: _ScenarioTile(
                      scenario: s,
                      active: s.id == h.activeScenarioId,
                      busy: _using == s.id,
                      onTap: usable && _using == null ? () => _use(s, t) : null,
                      onLongPress: () => openScenario(context, scenario: s),
                    ),
                  ),
              ],
            );
          },
        ),
      if (h.scenarios.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Tieni premuto uno scenario per cambiarlo o toglierlo.', style: c.text(TextScale.xs, color: c.caption)),
      ],
      if (t != null) ...[
        const SizedBox(height: 28),
        const SectionTitle('Programma della settimana'),
        const SizedBox(height: 10),
        _Week(program: t.program),
        const SizedBox(height: 24),
        Text(
          [
            if (t.battery != null) 'Pile ${t.battery}%',
            if (t.updateMinutes != null) 'si collega ogni ${t.updateMinutes} min',
          ].join(' · '),
          style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption),
        ),
      ],
    ]);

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
}

/// La temperatura di adesso, grande, e cosa fa la caldaia.
class _Hero extends StatelessWidget {
  const _Hero({required this.t});

  final Thermostat t;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final warm = t.heating && !t.stale && !t.off;
    final (label, icon) = t.off
        ? ('Spento', Icons.power_settings_new_rounded)
        : (warm ? ('Riscalda', Icons.local_fire_department_rounded) : ('In pausa', Icons.pause_rounded));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.stale ? 'Ultima temperatura ricevuta' : 'Adesso', style: c.text(TextScale.xs, color: c.caption)),
              Text(deg(t.temperature), style: c.mono(56, leading: 1, color: t.stale ? c.textMuted : c.textStrong)),
            ],
          ),
        ),
        if (!t.stale)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: warm ? heatWarm.withValues(alpha: 0.16) : c.surfaceKpi, borderRadius: BorderRadius.circular(999)),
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
    );
  }
}

/// La temperatura voluta tra − e +, e da dove viene.
class _Target extends StatelessWidget {
  const _Target({required this.t, required this.target, required this.now});

  final Thermostat t;
  final double? target;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final String value, label;
    if (target != null) {
      (value, label) = (deg(target), 'Voluta · parte tra un attimo');
    } else if (t.off) {
      (value, label) = (deg(t.antifreeze), 'Antigelo');
    } else if (t.mode == 'auto') {
      (value, label) = (deg(t.setpoint), 'Dal programma');
    } else {
      (value, label) = (deg(t.setpoint), t.until != null ? 'Voluta, ${untilText(t.until!, now)}, poi il programma' : 'Voluta');
    }
    return Column(
      children: [
        Text(value, style: c.mono(TextScale.x2l, color: c.textStrong)),
        const SizedBox(height: 2),
        Text(label, textAlign: TextAlign.center, maxLines: 2, style: c.text(TextScale.xs, color: c.caption)),
      ],
    );
  }
}

class _ScenarioTile extends StatelessWidget {
  const _ScenarioTile({required this.scenario, required this.active, required this.busy, this.onTap, this.onLongPress});

  final HeatingScenario scenario;
  final bool active, busy;
  final VoidCallback? onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = scenario;
    final ink = active ? c.onPrimary : c.textStrong;
    final temp = s.temperature == null ? 'spento' : deg(s.temperature);
    return Semantics(
      button: true,
      selected: active,
      label: 'Scenario ${s.name}: $temp, ${durationText(s.duration)}',
      hint: 'Tieni premuto per cambiarlo',
      excludeSemantics: true,
      child: Material(
        color: active ? c.primary : c.surfaceKpi,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 96),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 22,
                    child: busy
                        ? SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: ink))
                        : Icon(scenarioIcon(s.icon), size: 22, color: ink),
                  ),
                  const SizedBox(height: 10),
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w600, color: ink)),
                  Text(
                    '$temp · ${durationText(s.duration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: c.text(TextScale.xs, color: active ? c.onPrimary.withValues(alpha: 0.8) : c.caption),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
      1 => 'Tutta la settimana ${deg(high)}. Vale nel modo Programma.',
      2 => 'In arancio ${deg(high)}, il resto ${deg(low)}. Vale nel modo Programma.',
      _ => 'Più arancio, più caldo: da ${deg(low)} a ${deg(high)}. Vale nel modo Programma.',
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

class _Note extends StatelessWidget {
  const _Note(this.text, {this.alert = false});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: alert ? c.danger.soft : c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: c.text(TextScale.sm, leading: 1.45, color: alert ? c.danger.strong : c.textBody)),
    );
  }
}

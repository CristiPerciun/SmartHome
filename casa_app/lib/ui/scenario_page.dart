// Uno scenario del riscaldamento, nuovo o da cambiare: la tavola O6 delle bozze «Scenari con giorni e
// orari» (proposta B), con l'avviso delle sovrapposizioni della O3. In alto si sceglie quando parte:
// «Nei giorni e orari» (la settimana, dove lo scenario nuovo si colora mentre si scelgono giorni e
// ore accanto agli altri) o «Con «Esco di casa»». Poi la temperatura (o spento), nome e icona, e una
// frase che dice cosa farà. Gli scenari stanno su casa-server, uguali per tutti i telefoni di casa:
// quelli a orario sono il programma della settimana del termostato.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/heating.dart';
import '../theme.dart';
import 'heating.dart';
import 'week_chart.dart';
import 'widgets.dart';

Future<void> openScenario(BuildContext context, {HeatingScenario? scenario, bool leave = false}) =>
    Navigator.of(context).push(riseRoute<void>((_) => ScenarioPage(scenario: scenario, leave: leave)));

/// Cosa farà lo scenario, in una frase: «Dal lunedì al venerdì, dalle 12:30 alle 14:00, il termostato
/// scalda a 20,0°. Fuori dagli scenari vale la temperatura di base, 17,0°.».
String scenarioSummary({
  required bool leave,
  required Iterable<int> days,
  required int from,
  required int to,
  required double? temperature,
  required double base,
}) {
  final does = temperature == null ? "resta spento (solo l'antigelo)" : 'scalda a ${deg(temperature)}';
  if (leave) return 'Quando tocchi «Esco di casa», la settimana va in pausa e il termostato $does, finché non tocchi «Entro in casa».';
  if (days.isEmpty) return 'Scegli almeno un giorno.';
  return '${daysSentence(days)}, dalle ${hhmm(from)} alle ${hhmm(to)}, il termostato $does. Fuori dagli scenari vale la temperatura di base, ${deg(base)}.';
}

/// Il primo scenario a orario (che non sia [id]) che ha ore in comune con quelle scelte.
HeatingScenario? overlapping(HeatingState h, {String? id, required Iterable<int> days, required int from, required int to}) =>
    h.timed.where((s) => s.enabled && s.id != id && s.days.any(days.contains) && from < s.to && to > s.from).firstOrNull;

class ScenarioPage extends ConsumerStatefulWidget {
  const ScenarioPage({super.key, this.scenario, this.leave = false});

  /// Lo scenario da cambiare; null: uno nuovo.
  final HeatingScenario? scenario;

  /// Uno nuovo per «Esco di casa».
  final bool leave;

  @override
  ConsumerState<ScenarioPage> createState() => _ScenarioPageState();
}

class _ScenarioPageState extends ConsumerState<ScenarioPage> {
  /// Lo scenario da cambiare; null: uno nuovo.
  HeatingScenario? get _old => widget.scenario;

  /// Lo scenario da cambiare, se è a orario: i suoi giorni e le sue ore.
  HeatingScenario? get _oldTimed => widget.scenario?.leave == false ? widget.scenario : null;

  late final _name = TextEditingController(text: _old?.name ?? '');
  late bool _leave = _old?.leave ?? widget.leave;
  late final Set<int> _days = _oldTimed?.days.toSet() ?? {1, 2, 3, 4, 5};
  late int _from = _oldTimed?.from ?? 7 * 60;
  late int _to = _oldTimed?.to ?? 9 * 60;
  late double _temp = _old?.temperature ?? (_leave ? 16.0 : 20.0);
  late bool _off = widget.scenario != null && widget.scenario!.temperature == null;
  late String _icon = _old?.icon ?? (_leave ? 'esco' : 'sole');

  /// Temperatura e icona toccate: cambiando «Quando parte» non si rimettono quelle di partenza.
  bool _touchedTemp = false, _touchedIcon = false;
  bool _busy = false;
  bool _confirmRemove = false;
  Timer? _confirmTimer;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _confirmTimer?.cancel();
    super.dispose();
  }

  void _kind(bool leave) => setState(() {
        _leave = leave;
        if (_old != null) return;
        if (!_touchedTemp) _temp = leave ? 16.0 : 20.0;
        if (!_touchedIcon) _icon = leave ? 'esco' : 'sole';
      });

  void _bumpTemp(double delta) => setState(() {
        _touchedTemp = true;
        _temp = halfStep(_temp, delta);
      });

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'Dai un nome allo scenario', error: true);
      return;
    }
    if (!_leave && _days.isEmpty) {
      showToast(context, 'Scegli almeno un giorno', error: true);
      return;
    }
    setState(() => _busy = true);
    final s = HeatingScenario(
      id: _old?.id ?? '',
      name: name,
      icon: _icon,
      temperature: _off ? null : _temp,
      leave: _leave,
      days: _leave ? const [] : (_days.toList()..sort()),
      from: _from,
      to: _to,
    );
    final error = await ref.read(heatingProvider.notifier).saveScenario(s, id: _old?.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).maybePop();
    final t = ref.read(heatingProvider).main;
    showToast(
      context,
      _old?.enabled == false
          ? '«$name» salvato: è spento, vale quando lo riaccendi'
          : (_leave ? '«$name» vale quando tocchi «Esco di casa»' : '«$name» è nella settimana: il termostato la riceve entro ${t?.updateMinutes ?? 15} min'),
    );
  }

  /// Il primo tocco chiede conferma, il secondo (entro 4 secondi) toglie lo scenario.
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
    final error = await ref.read(heatingProvider.notifier).removeScenario(s.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).maybePop();
    showToast(context, '«${s.name}» tolto');
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
        );
    final clash = _leave ? null : overlapping(h, id: _old?.id, days: _days, from: _from, to: _to);
    final otherLeave = h.leaveScenario;
    final icons = [...scenarioPicks, if (!scenarioPicks.contains(_icon)) _icon];
    final others = c.dark ? Neutral.n600 : Neutral.n300;

    final children = <Widget>[
      Row(
        children: [
          CasaIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi senza salvare', onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 8),
          Expanded(child: Text(_old != null ? 'Modifica scenario' : 'Nuovo scenario', style: c.display(TextScale.xl))),
        ],
      ),
      const SizedBox(height: 18),
      label('Quando parte'),
      PillTabs(labels: const ['Nei giorni e orari', 'Con «Esco di casa»'], selected: _leave ? 1 : 0, onSelect: (i) => _kind(i == 1)),
      const SizedBox(height: 18),
      if (!_leave) ...[
        WeekChart(
          bands: [
            for (final s in h.timed)
              if (s.enabled && s.id != _old?.id) WeekBand(s.days, s.from, s.to, others),
            WeekBand(_days.toList(), _from, _to, heatWarm),
          ],
          strongDays: _days,
          barHeight: 14,
          gap: 6,
          label: 'La settimana con questo scenario',
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _Legend(color: heatWarm, text: 'Questo scenario'),
            const SizedBox(width: 14),
            _Legend(color: others, text: 'Gli altri'),
          ],
        ),
        const SizedBox(height: 18),
        label('Giorni'),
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
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (text, days) in const [('Lun–Ven', [1, 2, 3, 4, 5]), ('Sab e Dom', [6, 7]), ('Tutti i giorni', [1, 2, 3, 4, 5, 6, 7])])
              _Preset(
                label: text,
                onTap: () => setState(() => _days
                  ..clear()
                  ..addAll(days)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        label('Orario'),
        Row(
          children: [
            Expanded(
              child: _TimeStepper(
                label: 'Dalle',
                value: _from,
                what: 'Inizio',
                onDown: _from > 0 ? () => setState(() => _from = math.max(0, _from - 30)) : null,
                onUp: _from + 30 < _to ? () => setState(() => _from += 30) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TimeStepper(
                label: 'Alle',
                value: _to,
                what: 'Fine',
                onDown: _to - 30 > _from ? () => setState(() => _to -= 30) : null,
                onUp: _to < 1440 ? () => setState(() => _to = math.min(1440, _to + 30)) : null,
              ),
            ),
          ],
        ),
      ] else
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(14)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 2), child: Icon(Icons.logout_rounded, size: 22, color: c.textStrong)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parte quando tocchi «Esco di casa» nella scheda Casa: la settimana va in pausa e il termostato tiene questa temperatura.',
                      style: c.text(TextScale.base, leading: 1.45, color: c.textStrong),
                    ),
                    const SizedBox(height: 6),
                    Text('Finisce quando tocchi «Entro in casa»: la settimana riparte.', style: c.text(TextScale.base, leading: 1.45, color: c.textStrong)),
                    if (otherLeave != null && otherLeave.id != _old?.id) ...[
                      const SizedBox(height: 6),
                      Text(
                        "C'è un solo scenario per «Esco di casa»: questo prende il posto di «${otherLeave.name}».",
                        style: c.text(TextScale.xs, leading: 1.45, color: c.caption),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 22),
      label('Temperatura'),
      Opacity(
        opacity: _off ? 0.45 : 1,
        child: Row(
          children: [
            CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura dello scenario', outline: true, size: 48, iconSize: 22, onPressed: _off ? null : () => _bumpTemp(-0.5)),
            Expanded(child: Text(_off ? 'Antigelo' : deg(_temp), textAlign: TextAlign.center, style: c.mono(TextScale.x2l, color: c.textStrong))),
            CasaIconButton(icon: Icons.add_rounded, tooltip: "Alza la temperatura dello scenario", outline: true, size: 48, iconSize: 22, onPressed: _off ? null : () => _bumpTemp(0.5)),
          ],
        ),
      ),
      const SizedBox(height: 4),
      _CheckRow(
        label: _leave ? "Spento (solo l'antigelo)" : "Spento in queste ore (solo l'antigelo)",
        trailing: CasaSwitch(value: _off, label: 'Spento, resta solo l\'antigelo', onChanged: (v) => setState(() => _off = v)),
        onTap: () => setState(() => _off = !_off),
      ),
      const SizedBox(height: 18),
      label('Nome'),
      TextField(
        controller: _name,
        maxLength: 30,
        textCapitalization: TextCapitalization.sentences,
        style: c.text(TextScale.md, color: c.textBody),
        decoration: InputDecoration(hintText: _leave ? 'Es. Fuori casa' : 'Es. Pranzo', counterText: ''),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final key in icons)
            _Choice(
              selected: key == _icon,
              label: 'Icona $key',
              onTap: () => setState(() {
                _touchedIcon = true;
                _icon = key;
              }),
              child: Icon(scenarioIcon(key), size: 20),
            ),
        ],
      ),
      const SizedBox(height: 20),
      // cosa farà, in una frase che cambia mentre lo si sceglie
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
        child: Text(
          scenarioSummary(leave: _leave, days: _days, from: _from, to: _to, temperature: _off ? null : _temp, base: h.base),
          style: c.text(TextScale.base, leading: 1.45, color: c.textStrong),
        ),
      ),
      if (clash != null) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(color: c.warn.soft, borderRadius: BorderRadius.circular(10)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: c.warn.strong),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Si sovrappone a «${clash.name}» (${hhmm(clash.from)}–${hhmm(clash.to)}): nelle ore in comune vale questo scenario.',
                  style: c.text(TextScale.sm, leading: 1.45, color: c.warn.strong),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 24),
      if (_old != null) ...[
        CasaButton(label: 'Salva modifiche', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : _save),
        const SizedBox(height: 8),
        CasaButton(
          label: _confirmRemove ? 'Tocca di nuovo per togliere' : 'Togli lo scenario',
          icon: Icons.delete_outline_rounded,
          kind: ButtonKind.ghost,
          expand: true,
          onPressed: _busy ? null : _remove,
        ),
      ] else
        CasaButton(label: 'Salva scenario', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : _save),
    ];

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

/// Un quadratino colorato e cosa vuol dire, sotto la settimana.
class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(text, style: c.text(TextScale.xs, color: c.caption)),
      ],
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
        color: selected ? c.primary : c.surfaceKpi,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 36,
            child: Center(
              child: Text(letter, style: c.text(TextScale.base, weight: FontWeight.w600, color: selected ? c.onPrimary : c.textMuted)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una scelta veloce dei giorni: «Lun–Ven», «Sab e Dom», «Tutti i giorni».
class _Preset extends StatelessWidget {
  const _Preset({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Material(
      color: Colors.transparent,
      shape: StadiumBorder(side: BorderSide(color: c.borderStrong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(label, style: c.text(TextScale.sm, color: c.textBody)),
        ),
      ),
    );
  }
}

/// «Dalle» o «Alle»: l'ora, con − e + di mezz'ora.
class _TimeStepper extends StatelessWidget {
  const _TimeStepper({required this.label, required this.value, required this.what, this.onDown, this.onUp});

  final String label, what;
  final int value;
  final VoidCallback? onDown, onUp;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: c.text(TextScale.xs, color: c.caption)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CasaIconButton(icon: Icons.remove_rounded, tooltip: '$what 30 minuti prima', size: 40, onPressed: onDown),
              Text(hhmm(value), style: c.mono(TextScale.lg, color: c.textStrong)),
              CasaIconButton(icon: Icons.add_rounded, tooltip: '$what 30 minuti dopo', size: 40, onPressed: onUp),
            ],
          ),
        ),
      ],
    );
  }
}

/// Un'icona da scegliere: piena quando è quella scelta.
class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.label, required this.onTap, required this.child});

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;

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
          child: IconTheme.merge(
            data: IconThemeData(color: selected ? c.onPrimary : c.textStrong),
            child: SizedBox.square(dimension: 44, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}

/// Una riga da toccare con il comando a destra.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.onTap, required this.trailing});

  final String label;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          children: [
            Expanded(child: Text(label, style: c.text(TextScale.base, color: c.textBody))),
            trailing,
          ],
        ),
      ),
    );
  }
}

// Uno scenario del riscaldamento, nuovo o da cambiare (tavola «Nuovo scenario» delle bozze): nome,
// icona, temperatura o spento, quanto dura, e se usarlo anche con «Esco di casa» ed «Entro in casa».
// Gli scenari stanno su casa-server: uguali per tutti i telefoni di casa.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/heating.dart';
import '../theme.dart';
import 'heating.dart';
import 'widgets.dart';

Future<void> openScenario(BuildContext context, {HeatingScenario? scenario}) =>
    Navigator.of(context).push(riseRoute<void>((_) => ScenarioPage(scenario: scenario)));

/// Le durate da scegliere: finché non si cambia, o a tempo e poi il termostato torna al programma.
const _durations = [
  ('Finché non cambio', ScenarioDuration('sempre')),
  ('Per 2 ore, poi torna al programma', ScenarioDuration('ore', hours: 2)),
  ('Fino alle 7:00, poi torna al programma', ScenarioDuration('fino_a', at: '07:00')),
  ('Per 7 giorni, poi torna al programma', ScenarioDuration('ore', hours: 168)),
];

class ScenarioPage extends ConsumerStatefulWidget {
  const ScenarioPage({super.key, this.scenario});

  /// Lo scenario da cambiare; null: uno nuovo.
  final HeatingScenario? scenario;

  @override
  ConsumerState<ScenarioPage> createState() => _ScenarioPageState();
}

class _ScenarioPageState extends ConsumerState<ScenarioPage> {
  late final _name = TextEditingController(text: widget.scenario?.name ?? '');
  late String _icon = widget.scenario?.icon ?? 'sole';
  late double _temp = widget.scenario?.temperature ?? 20.0;
  late bool _off = widget.scenario != null && widget.scenario!.temperature == null;
  late ScenarioDuration _duration = widget.scenario?.duration ?? const ScenarioDuration('sempre');
  late bool _withLeave = widget.scenario?.withLeave ?? false;
  late bool _withArrive = widget.scenario?.withArrive ?? false;
  bool _busy = false;
  bool _confirmRemove = false;
  Timer? _confirmTimer;

  @override
  void dispose() {
    _name.dispose();
    _confirmTimer?.cancel();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      showToast(context, 'Dai un nome allo scenario', error: true);
      return;
    }
    setState(() => _busy = true);
    final s = HeatingScenario(
      id: widget.scenario?.id ?? '',
      name: name,
      icon: _icon,
      temperature: _off ? null : _temp,
      duration: _duration,
      withLeave: _withLeave,
      withArrive: _withArrive,
    );
    final error = await ref.read(heatingProvider.notifier).saveScenario(s, id: widget.scenario?.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).maybePop();
    showToast(context, 'Scenario «$name» salvato');
  }

  /// Il primo tocco chiede conferma, il secondo (entro 4 secondi) toglie lo scenario.
  Future<void> _remove() async {
    final s = widget.scenario!;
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
    showToast(context, 'Scenario «${s.name}» tolto');
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
        );
    final durations = [
      ..._durations,
      if (!_durations.any((d) => d.$2 == _duration)) (durationText(_duration), _duration),
    ];
    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 20, 32),
              children: [
                Row(
                  children: [
                    CasaIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi senza salvare', onPressed: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 8),
                    Expanded(child: Text(widget.scenario == null ? 'Nuovo scenario' : 'Cambia scenario', style: c.display(TextScale.xl))),
                  ],
                ),
                const SizedBox(height: 22),
                label('Nome'),
                TextField(
                  controller: _name,
                  maxLength: 30,
                  textCapitalization: TextCapitalization.sentences,
                  style: c.text(TextScale.md, color: c.textBody),
                  decoration: const InputDecoration(hintText: 'Es. Cena con amici', counterText: ''),
                ),
                const SizedBox(height: 22),
                label('Icona'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in scenarioIcons.entries)
                      _IconChoice(icon: e.value, name: e.key, selected: e.key == _icon, onTap: () => setState(() => _icon = e.key)),
                  ],
                ),
                const SizedBox(height: 22),
                label('Temperatura'),
                Opacity(
                  opacity: _off ? 0.45 : 1,
                  child: Row(
                    children: [
                      CasaIconButton(
                        icon: Icons.remove_rounded,
                        tooltip: 'Abbassa la temperatura dello scenario',
                        outline: true,
                        size: 48,
                        onPressed: _off ? null : () => setState(() => _temp = (_temp - 0.5).clamp(5.0, 30.0)),
                      ),
                      Expanded(child: Text(_off ? 'Antigelo' : deg(_temp), textAlign: TextAlign.center, style: c.mono(TextScale.x2l, color: c.textStrong))),
                      CasaIconButton(
                        icon: Icons.add_rounded,
                        tooltip: 'Alza la temperatura dello scenario',
                        outline: true,
                        size: 48,
                        onPressed: _off ? null : () => setState(() => _temp = (_temp + 0.5).clamp(5.0, 30.0)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                _ChoiceRow(
                  label: "Spegni il riscaldamento, resta l'antigelo",
                  trailing: CasaSwitch(value: _off, label: "Spegni il riscaldamento, resta l'antigelo", onChanged: (v) => setState(() => _off = v)),
                  onTap: () => setState(() => _off = !_off),
                ),
                const SizedBox(height: 18),
                label('Quanto dura'),
                for (final (text, d) in durations)
                  _ChoiceRow(label: text, leading: _Radio(selected: d == _duration), selected: d == _duration, onTap: () => setState(() => _duration = d)),
                const SizedBox(height: 18),
                label('Anche con le azioni della scheda Casa'),
                _ChoiceRow(
                  label: 'Quando tocco «Esco di casa»',
                  leading: CasaCheck(value: _withLeave),
                  selected: _withLeave,
                  onTap: () => setState(() => _withLeave = !_withLeave),
                ),
                _ChoiceRow(
                  label: 'Quando tocco «Entro in casa»',
                  leading: CasaCheck(value: _withArrive),
                  selected: _withArrive,
                  onTap: () => setState(() => _withArrive = !_withArrive),
                ),
                const SizedBox(height: 24),
                CasaButton(label: 'Salva scenario', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : _save),
                if (widget.scenario != null) ...[
                  const SizedBox(height: 8),
                  CasaButton(
                    label: _confirmRemove ? 'Tocca di nuovo per togliere' : 'Togli lo scenario',
                    icon: Icons.delete_outline_rounded,
                    kind: ButtonKind.ghost,
                    expand: true,
                    onPressed: _busy ? null : _remove,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({required this.icon, required this.name, required this.selected, required this.onTap});

  final IconData icon;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Icona $name',
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primary : c.surfaceKpi,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(dimension: 48, child: Icon(icon, size: 22, color: selected ? c.onPrimary : c.textStrong)),
        ),
      ),
    );
  }
}

/// Una riga da toccare: il segno a sinistra (cerchio o casella) o il comando a destra, e il testo.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.label, required this.onTap, this.leading, this.trailing, this.selected});

  final String label;
  final VoidCallback onTap;
  final Widget? leading, trailing;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      checked: selected,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(child: Text(label, style: c.text(TextScale.base, color: c.textBody))),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.surfaceRaised,
        border: Border.all(color: selected ? c.primary : c.borderStrong, width: selected ? 6 : 1.5),
      ),
    );
  }
}

// Uno scenario del riscaldamento, nuovo o da cambiare: la tavola «Crea · un foglio con il riepilogo»
// delle bozze «Scenari più chiari». In alto una frase dice cosa farà («Quando lo attivi, il termostato
// scalda fino a 21,5° per 2 ore, poi torna in automatico»); in fondo «Salva e attiva adesso» o «Salva,
// lo attivo dopo». Gli scenari stanno su casa-server: uguali per tutti i telefoni di casa.
// Qui anche l'elenco «Modifica o togli gli scenari» della versione B della pagina.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/heating.dart';
import '../theme.dart';
import 'heating.dart';
import 'heating_page.dart';
import 'widgets.dart';

Future<void> openScenario(BuildContext context, {HeatingScenario? scenario}) =>
    Navigator.of(context).push(riseRoute<void>((_) => ScenarioPage(scenario: scenario)));

Future<void> openScenarioList(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const ScenarioListPage()));

/// Le durate da scegliere: il testo del pulsante e come la dice il riepilogo.
const _durations = [
  ('Finché non cambio', ScenarioDuration('sempre')),
  ('Per 2 ore', ScenarioDuration('ore', hours: 2)),
  ('Fino alle 7:00', ScenarioDuration('fino_a', at: '07:00')),
  ('Per 7 giorni', ScenarioDuration('ore', hours: 168)),
];

/// Quanto dura, come lo dice il riepilogo: «per 2 ore, poi torna in automatico».
String _durationSentence(ScenarioDuration d) => switch (d.kind) {
      'sempre' => 'finché non scegli altro',
      'fino_a' => 'fino alle ${d.at}, poi torna in automatico',
      _ => '${durationText(d) == '1 ora' ? 'per 1 ora' : 'per ${durationText(d)}'}, poi torna in automatico',
    };

/// Cosa farà lo scenario, in una frase.
String scenarioSummary({required double? temperature, required ScenarioDuration duration, bool withLeave = false, bool withArrive = false}) {
  final what = temperature == null ? "spegne il riscaldamento (resta solo l'antigelo)" : 'scalda fino a ${deg(temperature)}';
  var text = 'Quando lo attivi, il termostato $what ${_durationSentence(duration)}.';
  if (withLeave && withArrive) {
    text += ' Si attiva da solo anche con «Esco di casa» ed «Entro in casa».';
  } else if (withLeave) {
    text += ' Si attiva da solo anche con «Esco di casa».';
  } else if (withArrive) {
    text += ' Si attiva da solo anche con «Entro in casa».';
  }
  return text;
}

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

  Future<void> _save({required bool activate}) async {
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
    final error = await ref.read(heatingProvider.notifier).saveScenario(s, id: widget.scenario?.id, activate: activate);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    Navigator.of(context).maybePop();
    final t = ref.read(heatingProvider).main;
    showToast(context, activate ? '«$name» salvato e attivato: il termostato lo riceve entro ${t?.updateMinutes ?? 15} min' : '«$name» salvato: lo attivi quando vuoi');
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
    showToast(context, '«${s.name}» tolto');
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final editing = widget.scenario != null;
    Widget label(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(text, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
        );
    final durations = [
      ..._durations,
      if (!_durations.any((d) => d.$2 == _duration)) (durationText(_duration), _duration),
    ];
    final title = _name.text.trim().isEmpty ? 'Il tuo scenario' : _name.text.trim();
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
                    Expanded(child: Text(editing ? 'Modifica scenario' : 'Nuovo scenario', style: c.display(TextScale.xl))),
                  ],
                ),
                const SizedBox(height: 20),
                // il riepilogo: cosa farà lo scenario, aggiornato mentre lo si sceglie
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                  decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 1), child: Icon(scenarioIcon(_icon), size: 22, color: heatWarm)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: c.text(TextScale.md, weight: FontWeight.w600, leading: 1.35, color: c.textStrong)),
                            const SizedBox(height: 2),
                            Text(
                              scenarioSummary(temperature: _off ? null : _temp, duration: _duration, withLeave: _withLeave, withArrive: _withArrive),
                              style: c.text(TextScale.base, leading: 1.45, color: c.textBody),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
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
                      _Choice(selected: e.key == _icon, label: 'Icona ${e.key}', onTap: () => setState(() => _icon = e.key), size: 48, child: Icon(e.value, size: 22)),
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
                _CheckRow(
                  label: "Spegni il riscaldamento (resta l'antigelo)",
                  trailing: CasaSwitch(value: _off, label: "Spegni il riscaldamento (resta l'antigelo)", onChanged: (v) => setState(() => _off = v)),
                  onTap: () => setState(() => _off = !_off),
                ),
                const SizedBox(height: 18),
                label('Quanto dura'),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 8) / 2;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (text, d) in durations)
                          _Choice(
                            selected: d == _duration,
                            label: text,
                            onTap: () => setState(() => _duration = d),
                            width: w,
                            child: Text(
                              text,
                              textAlign: TextAlign.center,
                              style: c.text(TextScale.base, weight: FontWeight.w500, color: d == _duration ? c.onPrimary : c.textStrong),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 22),
                label('Usalo anche con le azioni della scheda Casa'),
                _CheckRow(label: 'Quando tocco «Esco di casa»', leading: CasaCheck(value: _withLeave), selected: _withLeave, onTap: () => setState(() => _withLeave = !_withLeave)),
                _CheckRow(label: 'Quando tocco «Entro in casa»', leading: CasaCheck(value: _withArrive), selected: _withArrive, onTap: () => setState(() => _withArrive = !_withArrive)),
                const SizedBox(height: 24),
                if (editing) ...[
                  CasaButton(label: 'Salva modifiche', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : () => _save(activate: false)),
                  const SizedBox(height: 8),
                  CasaButton(
                    label: _confirmRemove ? 'Tocca di nuovo per togliere' : 'Togli lo scenario',
                    icon: Icons.delete_outline_rounded,
                    kind: ButtonKind.ghost,
                    expand: true,
                    onPressed: _busy ? null : _remove,
                  ),
                ] else ...[
                  CasaButton(label: 'Salva e attiva adesso', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy ? null : () => _save(activate: true)),
                  const SizedBox(height: 8),
                  CasaButton(label: 'Salva, lo attivo dopo', size: ButtonSize.lg, expand: true, onPressed: _busy ? null : () => _save(activate: false)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Una scelta da toccare (icona, durata): piena quando è quella scelta.
class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.label, required this.onTap, required this.child, this.size, this.width});

  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget child;
  final double? size, width;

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
            child: DefaultTextStyle.merge(
              style: TextStyle(color: selected ? c.onPrimary : c.textStrong),
              child: SizedBox(
                width: width ?? size,
                height: size ?? 44,
                child: Center(child: Padding(padding: EdgeInsets.symmetric(horizontal: size == null ? 8 : 0), child: child)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una riga da toccare: la casella a sinistra o il comando a destra, e il testo.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.onTap, this.leading, this.trailing, this.selected});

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

/// «Modifica o togli gli scenari» (versione B della pagina): gli scenari in righe con la matita, e
/// «Crea uno scenario».
class ScenarioListPage extends ConsumerWidget {
  const ScenarioListPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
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
                    CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna al riscaldamento', onPressed: () => Navigator.of(context).maybePop()),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Scenari', style: c.display(TextScale.xl))),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Tocca la matita per cambiare o togliere uno scenario.', style: c.text(TextScale.sm, color: c.caption)),
                const SizedBox(height: 16),
                for (final s in h.scenarios) ...[
                  ScenarioRow(scenario: s, active: s.id == h.activeScenarioId, showActions: false),
                  const SizedBox(height: 8),
                ],
                CreateScenarioButton(onPressed: () => openScenario(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

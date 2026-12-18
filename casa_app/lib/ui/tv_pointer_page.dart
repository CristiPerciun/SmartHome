// Il puntatore del browser della TV: un touchpad a tutto schermo. Il telecomando non ha il mouse e il
// puntatore si muove solo con le frecce: il dito diventa frecce, una per ogni tratto percorso (più corto
// con «Veloce»), mandate a raffiche mentre il dito si muove. Un tocco breve è il clic (OK); «Tastiera»
// apre il foglio per scrivere senza lasciare il touchpad.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../state/tv.dart';
import '../theme.dart';
import 'tv_page.dart';
import 'widgets.dart';

void openTvPointer(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const TvPointerPage()));

/// Al più tante frecce per comando: il server ne accetta 60.
const _burst = 60;

class TvPointerPage extends ConsumerStatefulWidget {
  const TvPointerPage({super.key});

  @override
  ConsumerState<TvPointerPage> createState() => _TvPointerPageState();
}

class _TvPointerPageState extends ConsumerState<TvPointerPage> {
  late final TvNotifier _tv;

  /// I comandi partono uno dopo l'altro, nell'ordine: un clic arriva dopo le frecce che lo precedono.
  Future<void> _queue = Future.value();

  /// La raffica di frecce che non è ancora partita: le frecce nuove si aggiungono a questa, così mentre
  /// un comando viaggia il dito non ne mette in fila cento.
  List<String>? _open;

  @override
  void initState() {
    super.initState();
    _tv = ref.read(tvProvider.notifier);
  }

  void _enqueue(Map<String, dynamic> Function() body) {
    _queue = _queue.then((_) async {
      final error = await _tv.command(body());
      if (error != null && mounted) showToast(context, error, error: true);
    });
  }

  void _arrow(String key) {
    final open = _open;
    if (open != null && open.length < _burst) {
      open.add(key);
      return;
    }
    final batch = [key];
    _open = batch;
    _enqueue(() {
      if (identical(_open, batch)) _open = null; // partita: le prossime frecce in una raffica nuova
      return {'tasti': batch};
    });
  }

  void _press(String key) => _enqueue(() => {'tasto': key});

  Future<void> _openKeyboard() => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _KeyboardSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final tv = ref.watch(tvProvider);
    final speed = ref.watch(pointerSpeedProvider);
    final ready = tv.ready;
    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna alla TV', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Puntatore', style: c.display(TextScale.xl)),
                        const SizedBox(height: 2),
                        Text(
                          'Sala · ${tvStateText(tv)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: c.text(TextScale.sm, color: tvAlert(tv) ? c.danger.strong : c.caption),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(child: _Touchpad(enabled: ready, step: speed.step, onArrow: _arrow, onTap: () => _press('ok'))),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text('Velocità', style: c.text(TextScale.sm, color: c.caption)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PillTabs(
                      labels: [for (final s in PointerSpeed.values) s.label],
                      selected: speed.index,
                      onSelect: (i) => ref.read(pointerSpeedProvider.notifier).choose(PointerSpeed.values[i]),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: CasaButton(label: 'Indietro', size: ButtonSize.lg, expand: true, onPressed: ready ? () => _press('indietro') : null)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CasaButton(label: 'Clic', kind: ButtonKind.primary, size: ButtonSize.lg, expand: true, onPressed: ready ? () => _press('ok') : null),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: CasaButton(label: 'Tastiera', size: ButtonSize.lg, expand: true, onPressed: ready ? _openKeyboard : null)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return Scaffold(backgroundColor: c.bgApp, body: SafeArea(child: body));
  }
}

/// La zona dove il dito muove il puntatore. Il dito che si sposta di [step] punti in orizzontale o in
/// verticale fa una freccia (prima l'asse dove si è mosso di più, così in diagonale si alternano); un
/// tocco breve, senza frecce, è il clic.
class _Touchpad extends StatefulWidget {
  const _Touchpad({required this.enabled, required this.step, required this.onArrow, required this.onTap});

  final bool enabled;
  final double step;
  final ValueChanged<String> onArrow;
  final VoidCallback onTap;

  @override
  State<_Touchpad> createState() => _TouchpadState();
}

class _TouchpadState extends State<_Touchpad> {
  static const _tapSlop = 10.0;
  static const _tapTime = Duration(milliseconds: 350);

  /// Il dito che muove il puntatore: un dito solo, gli altri non contano.
  int? _pointer;
  Offset? _finger;

  /// Il tratto non ancora diventato una freccia.
  Offset _carry = Offset.zero;
  double _travel = 0;
  bool _arrows = false;
  Duration _downAt = Duration.zero;

  void _down(PointerDownEvent e) {
    if (!widget.enabled || _pointer != null) return;
    _pointer = e.pointer;
    _carry = Offset.zero;
    _travel = 0;
    _arrows = false;
    _downAt = e.timeStamp;
    setState(() => _finger = e.localPosition);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    _travel += e.delta.distance;
    _carry += e.delta;
    final step = widget.step;
    while (true) {
      final ax = _carry.dx.abs(), ay = _carry.dy.abs();
      if (math.max(ax, ay) < step) break;
      _arrows = true;
      if (ax >= ay) {
        widget.onArrow(_carry.dx > 0 ? 'destra' : 'sinistra');
        _carry = Offset(_carry.dx - step * _carry.dx.sign, _carry.dy);
      } else {
        widget.onArrow(_carry.dy > 0 ? 'giu' : 'su');
        _carry = Offset(_carry.dx, _carry.dy - step * _carry.dy.sign);
      }
    }
    setState(() => _finger = e.localPosition);
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    final tap = !_arrows && _travel < _tapSlop && e.timeStamp - _downAt < _tapTime;
    _end();
    if (tap) widget.onTap();
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer == _pointer) _end();
  }

  void _end() {
    _pointer = null;
    setState(() => _finger = null);
  }

  @override
  void didUpdateWidget(_Touchpad old) {
    super.didUpdateWidget(old);
    if (!widget.enabled && _pointer != null) {
      // la TV non risponde più: il dito che c'era non muove più niente
      _pointer = null;
      _finger = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final hint = c.text(TextScale.base, leading: 1.3, color: c.textMuted);
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: 'Touchpad: trascina per muovere il puntatore, tocca per cliccare',
      onTap: widget.enabled ? widget.onTap : null,
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: Opacity(
          opacity: widget.enabled ? 1 : 0.45,
          child: Container(
            decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.border)),
            child: Stack(
              children: [
                Center(
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pan_tool_outlined, size: 24, color: c.textMuted),
                        const SizedBox(height: 6),
                        Text('Trascina per muovere il puntatore', textAlign: TextAlign.center, style: hint),
                        const SizedBox(height: 6),
                        Text('Tocca per cliccare', textAlign: TextAlign.center, style: hint),
                      ],
                    ),
                  ),
                ),
                if (_finger case final f?)
                  Positioned(
                    left: f.dx - 20,
                    top: f.dy - 20,
                    child: IgnorePointer(
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.textStrong.withValues(alpha: 0.18),
                          border: Border.all(color: c.textStrong.withValues(alpha: 0.5)),
                        ),
                      ),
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

/// «Tastiera»: il foglio per scrivere sulla TV senza lasciare il touchpad. «Invio» lo richiude.
class _KeyboardSheet extends ConsumerWidget {
  const _KeyboardSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final ready = ref.watch(tvProvider.select((tv) => tv.ready));
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('Scrivi sulla TV', style: c.display(TextScale.lg))),
              CasaIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Prima fai clic sulla TV nel campo dove scrivere, come la barra del browser. $tvKeyboardLimits',
            style: c.text(TextScale.sm, leading: 1.4, color: c.caption),
          ),
          const SizedBox(height: 12),
          TvKeyboard(enabled: ready, inSheet: true, onEntered: () => Navigator.of(context).maybePop()),
        ],
      ),
    );
  }
}

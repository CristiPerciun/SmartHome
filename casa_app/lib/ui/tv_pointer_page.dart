// Il puntatore del browser della TV: un touchpad a tutto schermo. Il dito manda i suoi spostamenti a casa-server
// (state/tv_pointer.dart), che li fa fare al puntatore tenendo premute le frecce. Un tocco breve è il clic;
// «Tastiera» apre il foglio per scrivere senza lasciare il touchpad.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../state/tv.dart';
import '../state/tv_pointer.dart';
import '../theme.dart';
import 'tv_page.dart';
import 'widgets.dart';

void openTvPointer(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const TvPointerPage()));

class TvPointerPage extends ConsumerStatefulWidget {
  const TvPointerPage({super.key});

  @override
  ConsumerState<TvPointerPage> createState() => _TvPointerPageState();
}

class _TvPointerPageState extends ConsumerState<TvPointerPage> {
  late final TvNotifier _tv;
  late final PointerLink _link;

  @override
  void initState() {
    super.initState();
    _tv = ref.read(tvProvider.notifier);
    _link = PointerLink(_tv.pointer, onError: _say);
  }

  @override
  void dispose() {
    _link.close();
    super.dispose();
  }

  void _say(String error) {
    if (mounted) showToast(context, error, error: true);
  }

  Future<void> _press(String key) async {
    final error = await _tv.command({'tasto': key});
    if (error != null) _say(error);
  }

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
              Expanded(
                child: _Touchpad(enabled: ready, gain: speed.gain, onMove: _link.move, onTap: _link.click),
              ),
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
                    child: CasaButton(label: 'Clic', kind: ButtonKind.primary, size: ButtonSize.lg, expand: true, onPressed: ready ? _link.click : null),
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

/// La zona dove il dito muove il puntatore: [onMove] riceve quanto si deve spostare sulla TV, più del dito quando il
/// dito corre ([pointerGain] con [gain]). Un tocco breve, senza spostamenti, è il clic; conta un dito alla volta.
class _Touchpad extends StatefulWidget {
  const _Touchpad({required this.enabled, required this.gain, required this.onMove, required this.onTap});

  final bool enabled;
  final double gain;
  final ValueChanged<Offset> onMove;
  final VoidCallback onTap;

  @override
  State<_Touchpad> createState() => _TouchpadState();
}

class _TouchpadState extends State<_Touchpad> {
  /// Fin qui il dito sta solo toccando: il puntatore resta dov'è, così un clic non lo sposta.
  static const _tapSlop = 6.0;
  static const _tapTime = Duration(milliseconds: 350);

  /// Il dito che muove il puntatore, e dov'è.
  int? _finger;
  Offset _at = Offset.zero;
  bool _moving = false;

  /// Il tratto fatto prima di muoversi davvero.
  Offset _start = Offset.zero;
  double _velocity = 0;
  Duration _downAt = Duration.zero, _movedAt = Duration.zero;

  void _down(PointerDownEvent e) {
    if (!widget.enabled || _finger != null) return;
    _moving = false;
    _start = Offset.zero;
    _velocity = 0;
    _downAt = _movedAt = e.timeStamp;
    setState(() {
      _finger = e.pointer;
      _at = e.localPosition;
    });
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _finger) return;
    setState(() => _at = e.localPosition);
    var by = e.delta;
    final seconds = (e.timeStamp - _movedAt).inMicroseconds / 1e6;
    _movedAt = e.timeStamp;
    if (seconds > 0) _velocity += (by.distance / seconds - _velocity) * (seconds > 0.08 ? 1 : 0.35);
    if (!_moving) {
      _start += by;
      if (_start.distance < _tapSlop) return;
      _moving = true;
      by = _start; // non si perde il primo tratto: il puntatore parte subito
    }
    widget.onMove(by * pointerGain(widget.gain, _velocity));
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _finger) return;
    setState(() => _finger = null);
    if (!_moving && e.timeStamp - _downAt < _tapTime) widget.onTap();
  }

  void _cancel(PointerCancelEvent e) {
    if (e.pointer == _finger) setState(() => _finger = null);
  }

  @override
  void didUpdateWidget(_Touchpad old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _finger = null; // la TV non risponde più: il dito che c'era non muove più niente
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
                        Text('Tocca per cliccare', style: hint),
                      ],
                    ),
                  ),
                ),
                if (_finger != null)
                  Positioned(
                    left: _at.dx - 20,
                    top: _at.dy - 20,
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

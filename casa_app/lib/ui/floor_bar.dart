// Le schede dei piani in basso, come la barra dell'app di Claude: solo icone sottili e grigie, senza
// bordo né fondo; quella scelta è chiara e piena, su una pillola che scivola da una scheda all'altra.
// «Casa» è la casetta, il primo e il secondo piano la casetta con il loro numero, il piano terra l'auto
// nel garage, «Fuori» un albero. Il nome per esteso si legge tenendo premuta una scheda, o passandoci
// sopra col mouse.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../state/view.dart';
import '../theme.dart';

class FloorBar extends ConsumerWidget {
  const FloorBar({super.key});

  /// L'altezza della barra, senza lo spazio dell'indicatore Home sotto.
  static const double height = 64;

  static const _pill = Size(64, 40);
  static const _motion = Duration(milliseconds: 240);
  static const _curve = Cubic(0.2, 0.6, 0.2, 1);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final tabs = ref.watch(floorTabsProvider);
    final selected = tabs.indexOf(ref.watch(floorFilterProvider));
    return ColoredBox(
      color: c.bgApp,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          // sullo schermo largo le schede restano vicine, al centro
          constraints: const BoxConstraints(maxWidth: 560),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / tabs.length;
                final pill = _pill.width.clamp(0.0, slot - 8).toDouble();
                return Stack(
                  children: [
                    // la pillola della scheda scelta: scivola da dov'è a dove va
                    AnimatedPositioned(
                      duration: _motion,
                      curve: _curve,
                      left: slot * (selected < 0 ? 0 : selected) + (slot - pill) / 2,
                      top: (height - _pill.height) / 2,
                      width: pill,
                      height: _pill.height,
                      child: AnimatedOpacity(
                        opacity: selected < 0 ? 0 : 1,
                        duration: _motion,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(_pill.height / 2)),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, tab) in tabs.indexed)
                          Expanded(
                            child: FloorTabButton(
                              filter: tab,
                              selected: i == selected,
                              onTap: () => ref.read(floorFilterProvider.notifier).show(tab),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Una scheda della barra: tutta la sua parte si tocca, l'icona sta al centro. Il colore passa con un
/// movimento breve dal grigio al chiaro, e l'icona a tratto lascia il posto a quella piena.
class FloorTabButton extends StatelessWidget {
  const FloorTabButton({super.key, required this.filter, required this.selected, required this.onTap});

  final FloorFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Tooltip(
      message: filter.title,
      child: Semantics(
        button: true,
        selected: selected,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Center(
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: selected ? c.textStrong : c.textMuted),
                duration: FloorBar._motion,
                curve: Curves.easeOut,
                builder: (context, color, _) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: FloorTabIcon(key: ValueKey(selected), filter: filter, filled: selected, color: color!),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'icona di una scheda, a tratto o piena ([filled], la scheda scelta), come nella barra dell'app di
/// Claude. È la proposta A del canvas «Icone dei piani — barra in basso»: la casetta per «Casa» e, con
/// il numero del piano dentro, per il primo e il secondo piano; l'auto nel garage per il piano terra,
/// dove c'è l'autorimessa; l'albero per «Fuori».
class FloorTabIcon extends StatelessWidget {
  const FloorTabIcon({super.key, required this.filter, required this.filled, required this.color});

  final FloorFilter filter;
  final bool filled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final material = switch (filter) {
      FloorFilter.terra => filled ? Icons.garage_rounded : Icons.garage_outlined,
      FloorFilter.fuori => filled ? Icons.park_rounded : Icons.park_outlined,
      _ => null,
    };
    if (material != null) return Icon(material, size: 24, color: color);
    final c = Casa.of(context);
    return CustomPaint(
      size: const Size.square(24),
      painter: _HousePainter(
        color: color,
        filled: filled,
        number: switch (filter) { FloorFilter.primo => '1', FloorFilter.secondo => '2', _ => null },
        // piena, il numero è ritagliato nel colore della pillola
        numberStyle: c.text(8.8, weight: FontWeight.w700, leading: 1, color: filled ? c.surfaceKpi : color),
      ),
    );
  }
}

/// La casetta, a tratto come le icone di Material: con la porta per «Casa», o con il [number] del piano
/// dentro. Piena quando la scheda è scelta.
class _HousePainter extends CustomPainter {
  _HousePainter({required this.color, required this.filled, required this.number, required this.numberStyle});

  final Color color;
  final bool filled;
  final String? number;
  final TextStyle numberStyle;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final house = Path()
      ..moveTo(4, 10.2)
      ..lineTo(12, 3.8)
      ..lineTo(20, 10.2)
      ..lineTo(20, 20.2);
    if (number == null) {
      // la porta
      house
        ..lineTo(14.6, 20.2)
        ..lineTo(14.6, 14.6)
        ..lineTo(9.4, 14.6)
        ..lineTo(9.4, 20.2);
    }
    house
      ..lineTo(4, 20.2)
      ..close();
    if (filled) canvas.drawPath(house, Paint()..color = color);
    canvas.drawPath(
      house,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
    if (number case final number?) {
      final text = TextPainter(text: TextSpan(text: number, style: numberStyle), textDirection: TextDirection.ltr)..layout();
      // al centro del corpo della casa, sotto il tetto
      text.paint(canvas, Offset(12 - text.width / 2, 15.2 - text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(_HousePainter old) =>
      old.color != color || old.filled != filled || old.number != number || old.numberStyle != numberStyle;
}

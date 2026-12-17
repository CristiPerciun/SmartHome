// La settimana del riscaldamento in barre, come nelle bozze «Scenari con giorni e orari» (proposta B,
// «disegnato sulla settimana»): le ore 0 6 12 18 24 in alto, poi una riga per giorno da lunedì a
// domenica, e ogni scenario come una fascia colorata. Dove due fasce si sovrappongono si vede quella
// disegnata dopo, come nel termostato vale lo scenario salvato dopo.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

/// Una fascia della settimana: nei giorni [days] (1 lunedì … 7 domenica), dal minuto [from] al [to].
class WeekBand {
  const WeekBand(this.days, this.from, this.to, this.color);

  final List<int> days;
  final int from, to;
  final Color color;
}

class WeekChart extends StatelessWidget {
  const WeekChart({
    super.key,
    required this.bands,
    this.strongDays = const {},
    this.today,
    this.nowMinute,
    this.barHeight = 18,
    this.gap = 7,
    this.label = 'La settimana del riscaldamento',
  });

  /// Le fasce, nell'ordine in cui si disegnano.
  final List<WeekBand> bands;

  /// I giorni con la lettera in evidenza (per esempio quelli scelti per uno scenario nuovo).
  final Set<int> strongDays;

  /// Oggi (1 lunedì … 7 domenica): la lettera in grassetto e, con [nowMinute], la linea dell'ora.
  final int? today;
  final int? nowMinute;
  final double barHeight, gap;
  final String label;

  static const _letters = ['L', 'M', 'M', 'G', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final ruler = c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption);
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SizedBox(width: 22),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) => SizedBox(
                        height: 16,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(left: 0, child: Text('0', style: ruler)),
                            for (final (hour, at) in const [(6, 0.25), (12, 0.5), (18, 0.75)])
                              Positioned(
                                left: box.maxWidth * at,
                                child: FractionalTranslation(translation: const Offset(-0.5, 0), child: Text('$hour', style: ruler)),
                              ),
                            Positioned(right: 0, child: Text('24', style: ruler)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              for (var day = 1; day <= 7; day++) ...[
                SizedBox(height: gap),
                Row(
                  children: [
                    SizedBox(
                      width: 22,
                      child: Text(
                        _letters[day - 1],
                        style: c.mono(
                          TextScale.xs,
                          weight: day == today ? FontWeight.w700 : FontWeight.w400,
                          color: day == today || strongDays.contains(day) ? c.textStrong : c.caption,
                        ),
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) {
                          final w = box.maxWidth;
                          return SizedBox(
                            height: barHeight,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: DecoratedBox(decoration: BoxDecoration(color: c.surfaceCard, borderRadius: BorderRadius.circular(5))),
                                ),
                                for (final b in bands)
                                  if (b.days.contains(day) && b.to > b.from)
                                    Positioned(
                                      left: w * b.from / 1440,
                                      width: math.max(2, w * (b.to - b.from) / 1440),
                                      top: 0,
                                      bottom: 0,
                                      child: DecoratedBox(decoration: BoxDecoration(color: b.color, borderRadius: BorderRadius.circular(5))),
                                    ),
                                if (day == today && nowMinute != null)
                                  Positioned(
                                    left: w * nowMinute! / 1440 - 1,
                                    width: 2,
                                    top: -3,
                                    bottom: -3,
                                    child: DecoratedBox(decoration: BoxDecoration(color: c.textStrong, borderRadius: BorderRadius.circular(1))),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

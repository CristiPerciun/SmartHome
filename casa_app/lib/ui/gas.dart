// Il gas di casa: la carta nella scheda del primo piano e la sua pagina. Prima per quanto si può ancora scaldare (oggi,
// la settimana, il mese, tutto il contratto e i prossimi giorni: bozze «Gas · il tempo che resta»), poi il verdetto contro
// la soglia del contratto NeN e il ritmo, la prova con gli Smc di ogni scenario, il mese giorno per giorno e l'anno.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/gas.dart';
import '../state/heating.dart';
import '../state/view.dart';
import '../theme.dart';
import 'heating.dart';
import 'widgets.dart';

void openGas(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const GasPage()));

const _monthNames = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];
const _letters = ['G', 'F', 'M', 'A', 'M', 'G', 'L', 'A', 'S', 'O', 'N', 'D'];

/// Un numero di Smc all'italiana: «37», «21,0».
String smcText(double v, {int digits = 0}) => v.toStringAsFixed(digits).replaceAll('.', ',');

/// «1° giugno», «31 maggio».
String dayMonth(DateTime d) => '${d.day == 1 ? '1°' : d.day} ${_monthNames[d.month - 1]}';

/// «2 h 55 min».
String hoursText(double hours) {
  final m = (hours * 60).round();
  return '${m ~/ 60} h ${(m % 60).toString().padLeft(2, '0')} min';
}

/// «a dicembre», «ad aprile».
String _at(String month) => month.startsWith('a') ? 'ad $month' : 'a $month';

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Il verdetto in parole e nel suo colore.
({String label, Color color}) gasVerdict(Casa c, String? verdict) => switch (verdict) {
      'ridurre' => (label: 'Da ridurre', color: c.warn.base),
      'margine' => (label: 'C’è margine', color: c.ok.base),
      'linea' => (label: 'In linea', color: c.ok.base),
      _ => (label: 'Senza soglia', color: c.textMuted),
    };

/// Cosa vuol dire il verdetto, con i numeri: «Al ritmo degli ultimi giorni a fine maggio arrivi a…».
String gasAdvice(GasState g) {
  final p = g.projected, t = g.threshold, used = g.used;
  if (p == null || t == null || used == null) return 'NeN non dice la soglia di questo contratto: qui ci sono solo i consumi.';
  final end = g.end != null ? 'a fine ${_monthNames[g.end!.month - 1]}' : 'a fine anno';
  final pr = p.round(), tr = t.round();
  if (g.rate == null) {
    // senza ore di caldaia contate la previsione viene da pochi mesi, a volte stimati: niente consigli
    final gap = pr > tr ? '${pr - tr} oltre la soglia' : (g.verdict == 'margine' ? '${tr - pr} sotto la soglia' : 'vicino alla soglia');
    return 'Al ritmo degli ultimi mesi $end arrivi a circa $pr Smc su $tr, $gap. È una prima stima, dai soli mesi di NeN.';
  }
  const basis = 'Al ritmo degli ultimi giorni';
  switch (g.verdict) {
    case 'ridurre':
      // ogni grado in meno vale circa il 7% del gas che resta da usare
      final degrees = (p - t) / math.max(1.0, p - used) / 0.07;
      final how = degrees <= 1.2
          ? 'un grado in meno su tutti gli scenari basta per rientrare'
          : 'per rientrare servono circa ${degrees.round()} gradi in meno su tutti gli scenari';
      return '$basis $end arriveresti a circa $pr Smc, ${pr - tr} oltre la soglia: $how.';
    case 'margine':
      return '$basis $end arrivi a circa $pr Smc: ne avanzano circa ${tr - pr}. Puoi permetterti un grado in più.';
    default:
      return '$basis $end arrivi a circa $pr Smc su $tr. Gli scenari vanno bene così.';
  }
}

/// La barra dei Smc dell'anno: usati, previsti fino a fine anno (più chiari) e il segno della soglia.
/// La scala va un po' oltre la soglia, così una previsione che la supera si vede.
class GasBar extends StatelessWidget {
  const GasBar({super.key, required this.used, required this.projected, required this.threshold, this.height = 8, this.label});

  final double used;
  final double? projected;
  final double threshold;
  final double height;

  /// Sotto la barra: il testo a sinistra; la soglia sotto il suo segno.
  final Widget? label;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final over = (projected ?? 0) > threshold;
    final scale = math.max(threshold * 1.2, math.max(projected ?? 0, used) * 1.05);
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        double x(double v) => (v / scale).clamp(0.0, 1.0) * w;
        final r = Radius.circular(height / 2);
        final bar = SizedBox(
          height: height + 8,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(left: 0, right: 0, top: 4, height: height, child: DecoratedBox(decoration: BoxDecoration(color: c.surfaceCard, borderRadius: BorderRadius.all(r)))),
              if (projected != null && projected! > used)
                Positioned(
                  left: x(used),
                  width: x(projected!) - x(used),
                  top: 4,
                  height: height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: over ? c.warn.base.withValues(alpha: 0.5) : c.info.base.withValues(alpha: 0.32),
                      borderRadius: BorderRadius.horizontal(right: r),
                    ),
                  ),
                ),
              Positioned(left: 0, width: x(used), top: 4, height: height, child: DecoratedBox(decoration: BoxDecoration(color: c.info.base, borderRadius: BorderRadius.horizontal(left: r)))),
              Positioned(left: x(threshold) - 1, width: 2, top: 0, bottom: 0, child: DecoratedBox(decoration: BoxDecoration(color: c.textStrong, borderRadius: BorderRadius.circular(1)))),
            ],
          ),
        );
        if (label == null) return bar;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            bar,
            const SizedBox(height: 4),
            SizedBox(
              height: 18,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(left: 0, top: 0, right: math.max(0, w - x(threshold) + 18), child: label!),
                  Positioned(
                    left: x(threshold),
                    top: 0,
                    child: FractionalTranslation(
                      translation: const Offset(-0.5, 0),
                      child: Text(smcText(threshold), style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// La carta «Gas» nella scheda del primo piano: quanto se ne è usato contro la soglia, il verdetto e la barra.
/// Si apre la pagina del gas.
class GasTile extends ConsumerWidget {
  const GasTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final g = ref.watch(gasProvider);
    if (!g.configured) return const SizedBox.shrink();
    final v = gasVerdict(c, g.verdict);
    final ready = g.read && g.used != null;
    final String line;
    var alert = false;
    if (!g.read) {
      (line, alert) = g.error != null ? (g.error!, true) : ('Leggo i consumi da NeN', false);
    } else {
      line = g.threshold == null ? 'NeN non dice la soglia' : v.label;
    }
    final start = g.start != null ? 'dal ${dayMonth(g.start!)}' : 'dall’inizio dell’anno';
    final endMonth = g.end != null ? _monthNames[g.end!.month - 1] : 'fine anno';
    return Semantics(
      button: true,
      label: ready
          ? 'Gas: ${smcText(g.used!)} Smc ${g.threshold != null ? 'su ${smcText(g.threshold!)}' : ''}, $line'
              '${g.projected != null ? ', ${_at(endMonth)} circa ${smcText(g.projected!)}' : ''}'
          : 'Gas: $line',
      child: Material(
        color: c.surfaceKpi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openGas(context),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(color: c.info.base.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.local_fire_department_rounded, size: 24, color: c.info.base),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Gas', style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
                            Row(
                              children: [
                                if (ready && g.verdict != null) ...[
                                  Container(width: 8, height: 8, decoration: BoxDecoration(color: v.color, shape: BoxShape.circle)),
                                  const SizedBox(width: 6),
                                ],
                                Expanded(
                                  child: Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.35, color: alert ? c.danger.strong : c.caption)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text.rich(
                        TextSpan(children: [
                          TextSpan(text: ready ? smcText(g.used!) : '—', style: c.mono(TextScale.x2l, leading: 1, color: ready ? c.textStrong : c.textFaint)),
                          if (g.threshold != null) TextSpan(text: ' / ${smcText(g.threshold!)}', style: c.mono(TextScale.sm, weight: FontWeight.w400, color: c.caption)),
                        ]),
                      ),
                    ],
                  ),
                  if (ready && g.threshold != null) ...[
                    const SizedBox(height: 12),
                    GasBar(used: g.used!, projected: g.projected, threshold: g.threshold!),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(child: Text('Smc $start', maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.caption))),
                        if (g.projected != null) Text('${_at(endMonth)} circa ${smcText(g.projected!)}', style: c.text(TextScale.xs, color: c.caption)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La pagina del gas.
class GasPage extends ConsumerWidget {
  const GasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final g = ref.watch(gasProvider);
    final subtitle = g.start != null && g.end != null ? 'Contratto NeN · dal ${dayMonth(g.start!)} al ${dayMonth(g.end!)}' : 'Contratto NeN';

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
                Text('Gas', style: c.display(TextScale.xl)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, color: c.caption)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
    ];

    if (!g.read || g.used == null) {
      children.add(_Note(
        text: g.problem?.full ?? g.error ?? 'Leggo i consumi da NeN…',
        alert: g.error != null,
      ));
    } else {
      final now = ref.watch(clockProvider)(), today = DateTime(now.year, now.month, now.day);
      children.addAll([
        if (g.time case final time?) ...[
          _TimeCard(time: time, today: today),
          if (time.days.length > 1) ...[const SizedBox(height: 28), _NextDays(time: time, today: today)],
          const SizedBox(height: 28),
        ],
        _VerdictCard(g: g),
        const SizedBox(height: 12),
        _RateCard(g: g),
        _Simulation(g: g),
        if (g.current != null) ...[const SizedBox(height: 28), _MonthSection(g: g, month: g.current!)],
        const SizedBox(height: 28),
        _YearSection(g: g),
        const SizedBox(height: 24),
        Text(_footer(g), style: c.text(TextScale.xs, leading: 1.45, color: c.caption)),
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
              onRefresh: () async {
                final error = await ref.read(gasProvider.notifier).refreshNow();
                if (error != null && context.mounted) showToast(context, error, error: true);
              },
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

  static String _footer(GasState g) {
    final parts = <String>[];
    if (g.readAt != null) {
      final t = DateTime.fromMillisecondsSinceEpoch((g.readAt! * 1000).round());
      parts.add('NeN letto il ${t.day}/${t.month} alle ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
    }
    if (g.kw != null) {
      parts.add('potenza media della caldaia ${smcText(g.kw!, digits: 1)} kW${g.calibrated ? ', tarata sui mesi di NeN' : ', da tarare su un mese di NeN'}');
    }
    if (g.time != null) parts.add('il tempo che resta è quello che manca alla soglia, tolte acqua calda e cucina, diviso fra i giorni secondo il freddo previsto');
    if (g.yearBefore) parts.add('la previsione segue per metà il clima medio e per metà il tuo anno scorso');
    return '${parts.join(' · ')}. Tira giù per rileggere NeN.';
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.alert = false});

  final String text;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: alert ? c.danger.soft : c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: c.text(TextScale.base, leading: 1.45, color: alert ? c.danger.strong : c.textStrong)),
    );
  }
}

/// Il verdetto: previsti a fine anno contro la soglia, cosa vuol dire e la barra.
class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.g});

  final GasState g;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final v = gasVerdict(c, g.verdict);
    final used = g.used!;
    final endMonth = g.end != null ? _monthNames[g.end!.month - 1] : 'fine anno';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: v.color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: v.color, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(v.label, style: c.text(TextScale.sm, weight: FontWeight.w600, color: v.color, leading: 1.2)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: g.projected == null
                    ? const SizedBox.shrink()
                    : Text('Previsti a fine $endMonth', textAlign: TextAlign.end, style: c.text(TextScale.xs, color: c.caption)),
              ),
            ],
          ),
          if (g.projected != null) ...[
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(smcText(g.projected!), style: c.mono(48, leading: 1)),
                  const SizedBox(width: 6),
                  Text('/ ${smcText(g.threshold!)} Smc', style: c.mono(15, weight: FontWeight.w400, color: c.caption)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(gasAdvice(g), style: c.text(TextScale.base, leading: 1.45, color: c.textStrong)),
          if (g.threshold != null) ...[
            const SizedBox(height: 12),
            GasBar(
              used: used,
              projected: g.projected,
              threshold: g.threshold!,
              height: 10,
              label: Text.rich(
                TextSpan(children: [
                  if (!g.usedComplete) const TextSpan(text: 'circa '),
                  TextSpan(text: smcText(used), style: c.mono(TextScale.xs, color: c.textStrong)),
                  const TextSpan(text: ' usati · '),
                  TextSpan(text: smcText(math.max(0, g.threshold! - used)), style: c.mono(TextScale.xs, color: c.textStrong)),
                  const TextSpan(text: ' restano'),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: c.text(TextScale.xs, color: c.caption),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Il ritmo del mese, in Smc al giorno, contro quello del percorso; o perché non c'è.
class _RateCard extends StatelessWidget {
  const _RateCard({required this.g});

  final GasState g;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final month = g.current != null ? _monthNames[int.parse(g.current!.month.substring(5)) - 1] : null;
    final plan = g.planRate != null && g.threshold != null && month != null
        ? 'Per stare in ${smcText(g.threshold!)}, ${_at(month)}: ${smcText(g.planRate!, digits: 1)} al giorno'
        : null;
    final why = switch (g.thermostat) {
      'fermo' => 'Il termostato non si legge: il giorno per giorno riparte quando si ricollega. Intanto vale il ritmo dei mesi di NeN.',
      'assente' => 'Senza termostato non si contano le ore di caldaia: vale il ritmo dei mesi di NeN.',
      _ => g.rate == null ? 'Il ritmo arriva dopo cinque giorni interi di ore di caldaia contate.' : null,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(month != null ? 'Il ritmo di $month' : 'Il ritmo', style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong, leading: 1.3)),
                    if (plan != null) Text(plan, style: c.text(TextScale.xs, color: c.caption, leading: 1.4)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(g.rate != null ? smcText(g.rate!, digits: 1) : '—', style: c.mono(24, color: g.rate != null ? c.textStrong : c.textFaint)),
              const SizedBox(width: 6),
              Text('Smc\nal giorno', style: c.text(TextScale.xs, leading: 1.25, color: c.caption)),
            ],
          ),
          if (why != null) ...[
            const SizedBox(height: 10),
            Text(why, style: c.text(TextScale.xs, leading: 1.45, color: g.thermostat == 'fermo' ? c.warn.strong : c.caption)),
          ],
        ],
      ),
    );
  }
}

String _sectionTitle(Casa c, String text) => text;

Widget _heading(Casa c, String title, String? note) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_sectionTitle(c, title), style: c.display(TextScale.md, weight: FontWeight.w600, tracking: -0.01, leading: 1.3)),
        if (note != null) ...[
          const SizedBox(height: 4),
          Text(note, style: c.text(TextScale.sm, leading: 1.45, color: c.caption)),
        ],
      ],
    );

/// Il mese in corso: i giorni stimati, oggi, i giorni che vengono; quanto fino a oggi e a fine mese.
class _MonthSection extends StatelessWidget {
  const _MonthSection({required this.g, required this.month});

  final GasState g;
  final GasMonth month;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final m = int.parse(month.month.substring(5));
    final todayIndex = g.days.indexWhere((d) => d.kind == 'oggi');
    final next = _monthNames[m % 12];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(c, 'Il mese in corso · ${_monthNames[m - 1]}', 'Stima dell’app dalle ore di caldaia accesa, aggiornata ogni giorno. ${_capital(_at(next))} arriva il dato di NeN.'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: 'Gas giorno per giorno, ${_monthNames[m - 1]}',
                child: SizedBox(height: 96, child: _DayBars(days: g.days)),
              ),
              const SizedBox(height: 6),
              if (g.days.isNotEmpty)
                LayoutBuilder(
                  builder: (context, box) {
                    final style = c.mono(11, weight: FontWeight.w400, color: c.caption);
                    double wide(String text) {
                      final p = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))..layout();
                      final w = p.width;
                      p.dispose();
                      return w;
                    }

                    final today = '${todayIndex + 1} oggi', last = '${g.days.length}', room = box.maxWidth;
                    // il centro di «oggi» sotto la sua barra, senza uscire dai bordi
                    final left = todayIndex < 0 ? null : math.max(0.0, math.min((todayIndex + 0.5) / g.days.length * room - wide(today) / 2, room - wide(today)));
                    return SizedBox(
                      height: 14,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          if (left == null || left > wide('1') + 4) Positioned(left: 0, child: Text('1', style: style)),
                          if (left == null || left + wide(today) < room - wide(last) - 4) Positioned(right: 0, child: Text(last, style: style)),
                          if (left != null)
                            Positioned(left: left, child: Text(today, style: style.copyWith(color: c.textStrong, fontWeight: FontWeight.w600))),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text.rich(
              TextSpan(children: [
                TextSpan(text: g.usedComplete ? 'Fino a oggi ' : 'Fino a oggi circa '),
                TextSpan(text: smcText(month.soFar ?? 0, digits: 1), style: c.mono(TextScale.sm, color: c.textStrong)),
                const TextSpan(text: ' Smc'),
              ]),
              style: c.text(TextScale.sm, color: c.caption),
            ),
            Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Previsti circa '),
                TextSpan(text: smcText(month.smc), style: c.mono(TextScale.sm, color: c.textStrong)),
                const TextSpan(text: ' a fine mese'),
              ]),
              style: c.text(TextScale.sm, color: c.caption),
            ),
          ],
        ),
        if (g.yesterday != null && g.yesterdayHours != null) ...[
          const SizedBox(height: 6),
          Text(
            'Ieri la caldaia è stata accesa ${hoursText(g.yesterdayHours!)}: circa ${smcText(g.yesterday!, digits: 1)} Smc.',
            style: c.text(TextScale.xs, color: c.caption),
          ),
        ],
      ],
    );
  }
}

/// Le barre dei giorni del mese: stimati pieni, oggi pieno fino a ora, i giorni che vengono tratteggiati;
/// un giorno senza termostato è una lineetta.
class _DayBars extends StatelessWidget {
  const _DayBars({required this.days});

  final List<GasDay> days;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final top = math.max(2.0, days.fold<double>(0, (a, d) => math.max(a, d.expected ?? d.smc ?? 0)) * 1.1);
    return LayoutBuilder(
      builder: (context, box) {
        double h(double? v) => math.max(3.0, (v ?? 0) / top * box.maxHeight);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, d) in days.indexed) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                child: switch (d.kind) {
                  'stima' => _Bar(height: h(d.smc), fill: c.info.base),
                  'oggi' => _Bar(height: h(d.expected ?? d.smc), fill: c.info.base, filled: d.expected != null && d.expected! > 0 ? (d.smc ?? 0) / d.expected! : 1, dashed: c.borderStrong),
                  'previsione' => _Bar(height: h(d.smc), dashed: c.borderStrong),
                  _ => _Bar(height: 3, fill: c.borderStrong),
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Una barra: piena, piena fino a [filled] (il resto tratteggiato, o del colore [rest]), tratteggiata o a righe.
class _Bar extends StatelessWidget {
  const _Bar({required this.height, this.fill, this.filled = 1, this.dashed, this.hatch, this.rest, this.radius = 2});

  final double height;
  final Color? fill, dashed, hatch, rest;
  final double filled, radius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: CustomPaint(painter: _BarPainter(fill: fill, filled: filled.clamp(0.0, 1.0), dashed: dashed, hatch: hatch, rest: rest, radius: radius), size: Size.infinite),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({this.fill, this.filled = 1, this.dashed, this.hatch, this.rest, this.radius = 2});

  final Color? fill, dashed, hatch, rest;
  final double filled, radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(math.min(radius, size.width / 2)));
    if (rest != null) canvas.drawRRect(rrect, Paint()..color = rest!);
    if (dashed != null) {
      final paint = Paint()
        ..color = dashed!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      final path = Path()..addRRect(rrect.deflate(0.6));
      for (final metric in path.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 5) {
          canvas.drawPath(metric.extractPath(d, math.min(d + 2.5, metric.length)), paint);
        }
      }
    }
    if (hatch != null) {
      canvas.save();
      canvas.clipRRect(rrect);
      final paint = Paint()
        ..color = hatch!
        ..strokeWidth = 1.2;
      for (var x = -size.height; x < size.width; x += 4.5) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), paint);
      }
      canvas.restore();
      canvas.drawRRect(rrect.deflate(0.5), Paint()
        ..color = hatch!
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }
    if (fill != null && filled > 0) {
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(0, size.height * (1 - filled), size.width, size.height));
      canvas.drawRRect(rrect, Paint()..color = fill!);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.fill != fill || old.filled != filled || old.dashed != dashed || old.hatch != hatch || old.rest != rest;
}

/// L'anno del contratto, mese per mese, con da dove viene ogni numero.
class _YearSection extends StatelessWidget {
  const _YearSection({required this.g});

  final GasState g;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final top = math.max(10.0, g.months.fold<double>(0, (a, m) => math.max(a, m.smc)) * 1.15);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(c, 'L’anno del contratto', _sources(g.months)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: 'Gas mese per mese: ${[for (final m in g.months) '${_monthNames[int.parse(m.month.substring(5)) - 1]} ${smcText(m.smc)}'].join(', ')}',
                child: ExcludeSemantics(
                  child: SizedBox(
                    height: 168,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final (i, m) in g.months.indexed) ...[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(child: _MonthBar(month: m, top: top)),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _Legend(bar: _Bar(height: 10, fill: c.textMuted), text: 'NeN, letture'),
                  _Legend(bar: _Bar(height: 10, hatch: c.textMuted), text: 'NeN, stima'),
                  _Legend(bar: _Bar(height: 10, fill: c.info.base), text: 'App, mese in corso'),
                  _Legend(bar: _Bar(height: 10, dashed: c.borderStrong), text: 'Previsione'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// «Giugno–ottobre letti da NeN, novembre stimato da NeN, dicembre stimato dall'app, da gennaio la previsione.»
  static String _sources(List<GasMonth> months) {
    final groups = <(String, List<int>)>[];
    for (final m in months) {
      final n = int.parse(m.month.substring(5));
      if (groups.isNotEmpty && groups.last.$1 == m.source) {
        groups.last.$2.add(n);
      } else {
        groups.add((m.source, [n]));
      }
    }
    final parts = [
      for (final (source, ns) in groups)
        if (source == 'previsione')
          'da ${_monthNames[ns.first - 1]} la previsione'
        else
          '${ns.length == 1 ? _monthNames[ns.first - 1] : '${_monthNames[ns.first - 1]}–${_monthNames[ns.last - 1]}'} '
              '${switch (source) { 'nen' => ns.length == 1 ? 'letto da NeN' : 'letti da NeN', 'nen_stima' => ns.length == 1 ? 'stimato da NeN' : 'stimati da NeN', _ => ns.length == 1 ? 'stimato dall’app' : 'stimati dall’app' }}',
    ];
    return parts.isEmpty ? '' : '${_capital(parts.join(', '))}.';
  }
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.month, required this.top});

  final GasMonth month;
  final double top;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final n = int.parse(month.month.substring(5));
    final now = month.source == 'app' && month.soFar != null;
    final h = math.max(4.0, month.smc / top * 130);
    final bar = switch (month.source) {
      'nen' => _Bar(height: h, fill: c.textMuted, radius: 3),
      'nen_stima' => _Bar(height: h, hatch: c.textMuted, radius: 3),
      'app' => Stack(
          fit: StackFit.passthrough, // larghe come la colonna
          children: [
            _Bar(height: h, fill: c.info.base.withValues(alpha: 0.32), radius: 3),
            _Bar(height: h, fill: c.info.base, filled: month.smc > 0 ? (month.soFar ?? month.smc) / month.smc : 1, radius: 3),
          ],
        ),
      _ => _Bar(height: h, dashed: c.borderStrong, radius: 3),
    };
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch, // se no le barre, senza un figlio, sono larghe zero
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(smcText(month.smc), style: c.mono(10, weight: FontWeight.w400, color: month.source == 'previsione' ? c.textFaint : c.caption)),
        ),
        const SizedBox(height: 4),
        bar,
        const SizedBox(height: 4),
        Text(_letters[n - 1], textAlign: TextAlign.center, style: c.text(11, leading: 1.2, weight: now ? FontWeight.w700 : FontWeight.w400, color: now ? c.textStrong : c.caption)),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.bar, required this.text});

  final Widget bar;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(width: 10, child: bar),
        const SizedBox(width: 6),
        Text(text, style: c.text(11, leading: 1.3, color: c.caption)),
      ],
    );
  }
}

/// La carta in cima alla pagina: per quanto si può ancora accendere il riscaldamento oggi, e poi la settimana, il mese e
/// tutto il contratto.
class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.time, required this.today});

  final HeatingTime time;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final d = time.today;
    final over = d.left < 0, whole = d.used + d.left;
    Widget row(String name, String until, HeatingSpan s) {
      final spent = s.left < 0;
      return Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong, leading: 1.3)),
                  Text(until, style: c.text(TextScale.xs, color: c.caption, leading: 1.4)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(boilerText(s.left.abs()), style: c.mono(TextScale.md, color: spent ? c.warn.strong : c.textStrong, leading: 1.3)),
                Text(spent ? 'in più' : '${smcText(s.smc, digits: s.smc < 100 ? 1 : 0)} Smc', style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.4)),
              ],
            ),
          ],
        ),
      );
    }

    final week = time.week.until, month = time.month.until, end = time.total.until;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            over ? 'Oggi hai già acceso il riscaldamento più della parte di oggi' : 'Oggi puoi accendere il riscaldamento${d.used > 0 ? ' ancora' : ''} per',
            style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong, leading: 1.35),
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(over ? '${boilerText(-d.left)} in più' : boilerText(d.left), style: c.mono(44, leading: 1, color: over ? c.warn.strong : c.textStrong)),
          ),
          const SizedBox(height: 12),
          TimeBar(span: d),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              if (!time.counted) const TextSpan(text: 'circa '),
              TextSpan(text: boilerText(d.used), style: c.mono(TextScale.xs, color: c.textStrong)),
              TextSpan(text: d.used == 0 ? ' di caldaia fatti oggi' : ' già fatti oggi'),
              if (whole > 0) ...[
                const TextSpan(text: ', su '),
                TextSpan(text: boilerText(whole), style: c.mono(TextScale.xs, color: c.textStrong)),
              ],
              if (over) const TextSpan(text: '. Si tolgono un po’ ai prossimi giorni.'),
            ]),
            style: c.text(TextScale.xs, color: c.caption, leading: 1.4),
          ),
          const SizedBox(height: 12),
          if (week != null && week.isAfter(today)) row('Questa settimana', 'fino a ${week.weekday == 7 ? 'domenica' : dayName(week)} ${week.day}', time.week),
          if (month != null && month.isAfter(today) && month != end) row(_capital(_monthNames[month.month - 1]), 'fino al ${month.day}', time.month),
          row('In tutto', end != null ? 'fino al ${dayMonth(end)}' : 'fino a fine contratto', time.total),
        ],
      ),
    );
  }
}

/// I prossimi sette giorni: quanto tocca a ognuno e quanti gradi farà fuori.
class _NextDays extends StatelessWidget {
  const _NextDays({required this.time, required this.today});

  final HeatingTime time;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final top = math.max(1, time.days.fold<int>(0, (a, d) => math.max(a, d.minutes)));
    String short(int m) => m < 60 ? '$m min' : '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(c, 'I prossimi giorni', time.weather ? 'Più fa freddo fuori, più tempo tocca a quel giorno.' : 'Le temperature previste non ci sono: vale il freddo medio del mese.'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, d) in time.days.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Semantics(
                    container: true,
                    label: '${i == 0 ? 'Oggi' : _capital(dayName(d.day))}: ${boilerText(d.minutes)}${d.outside == null ? '' : ', fuori ${d.outside!.round()} gradi'}',
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          FittedBox(fit: BoxFit.scaleDown, child: Text(short(d.minutes), style: c.mono(TextScale.xs, color: c.textStrong))),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 84,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: _Bar(
                                height: math.max(3, d.minutes / top * 84),
                                fill: c.info.base,
                                filled: i == 0 && d.minutes > 0 ? (time.today.used / d.minutes).clamp(0.0, 1.0) : 0,
                                rest: c.info.base.withValues(alpha: 0.42),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            i == 0 ? 'Oggi' : _capital(dayName(d.day)).substring(0, 3),
                            maxLines: 1,
                            style: c.text(TextScale.xs, weight: i == 0 ? FontWeight.w700 : FontWeight.w400, color: i == 0 ? c.textStrong : c.caption, leading: 1.3),
                          ),
                          if (time.weather) Text(d.outside == null ? '—' : '${d.outside!.round()}°', style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.4)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// La prova: quanti Smc al mese dare a ogni scenario, quanta caldaia fanno e dove si arriva a fine contratto. I numeri
/// restano sul server, uguali per tutti i telefoni; il termostato non cambia.
class _Simulation extends ConsumerStatefulWidget {
  const _Simulation({required this.g});

  final GasState g;

  @override
  ConsumerState<_Simulation> createState() => _SimulationState();
}

class _SimulationState extends ConsumerState<_Simulation> {
  /// Quello che si sta cambiando: vale finché il server non l'ha preso.
  final _mine = <String, double>{};
  int _saving = 0;

  double _smc(ScenarioShare s) => _mine[s.id] ?? s.smc;

  void _set(ScenarioShare s, double v) => setState(() => _mine[s.id] = v.clamp(0, s.max).toDouble());

  Future<void> _save(Map<String, double?> smc) async {
    final turn = ++_saving;
    final error = await ref.read(gasProvider.notifier).simulate(smc);
    if (!mounted) return;
    if (turn == _saving) setState(_mine.clear); // se intanto si è cambiato altro, vale quello
    if (error != null) showToast(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final g = widget.g, time = g.time;
    final h = ref.watch(heatingProvider);
    if (!h.configured) return const SizedBox.shrink();
    final change = CasaButton(
      label: 'Cambia gli scenari nel riscaldamento',
      icon: Icons.local_fire_department_rounded,
      expand: true,
      onPressed: () => openHeating(context),
    );
    if (time == null || time.times == null || time.limit == null || g.shares.isEmpty || g.threshold == null) {
      return Padding(padding: const EdgeInsets.only(top: 28), child: change);
    }
    final total = g.shares.fold<double>(0, (a, s) => a + _smc(s));
    final limit = time.limit!, threshold = g.threshold!.round();
    final end = (time.base + time.times! * total).round();
    final over = total > limit + 0.1;
    final endMonth = g.end != null ? 'fine ${_monthNames[g.end!.month - 1]}' : 'fine contratto';
    final month = _monthNames[(time.month.until ?? DateTime.now()).month - 1];
    final hours = (total / time.perHour * 60).round();
    final gap = over && end > threshold
        ? ': ${end - threshold} di troppo'
        : threshold - end >= 1
            ? ': ne avanzano ${threshold - end}'
            : ', giusto alla soglia';
    final names = {for (final s in h.timed) s.id: s};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        _heading(c, 'Quanto gas a ogni scenario', 'Gli Smc in un mese freddo come $month. È una prova: il termostato non cambia.'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.surfaceKpi, borderRadius: BorderRadius.circular(10)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      over ? 'Troppo per il contratto' : 'Ci sta nel contratto',
                      style: c.text(TextScale.base, weight: FontWeight.w600, color: over ? c.warn.strong : c.textStrong, leading: 1.3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: smcText(total, digits: 1), style: c.mono(24, leading: 1, color: over ? c.warn.strong : c.textStrong)),
                    TextSpan(text: ' / ${smcText(limit, digits: 1)}', style: c.mono(TextScale.sm, weight: FontWeight.w400, color: c.caption)),
                  ])),
                ],
              ),
              const SizedBox(height: 10),
              GasBar(used: over ? limit : total, projected: over ? total : null, threshold: math.max(limit, 0.1), height: 10),
              const SizedBox(height: 8),
              Text(
                'Così a $endMonth arrivi a circa $end Smc su $threshold$gap. Sono ${boilerText(hours)} di caldaia in un mese, ${boilerText((hours / 31).round())} al giorno.',
                style: c.text(TextScale.sm, leading: 1.45, color: c.textBody),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        for (final (i, s) in g.shares.indexed)
          _ShareRow(
            key: ValueKey('quota-${s.id}'),
            color: s.id == 'base' || names[s.id] == null ? c.borderStrong : scenarioColor(names[s.id]!, i),
            name: s.id == 'base' ? 'Base' : names[s.id]?.name ?? 'Scenario',
            temperature: s.id == 'base' ? shortDeg(h.base) : shortDeg(names[s.id]?.temperature),
            when: s.id == 'base' ? 'Nelle altre ore' : (names[s.id] == null ? '' : whenText(names[s.id]!)),
            share: s,
            smc: _smc(s),
            perHour: time.perHour,
            limit: limit,
            now: g.costs[s.id],
            onChanged: (v) => _set(s, v),
            onDone: (v) {
              _set(s, v);
              _save({s.id: _smc(s)});
            },
          ),
        const SizedBox(height: 12),
        if (g.shares.any((s) => s.chosen) || _mine.isNotEmpty) ...[
          CasaButton(label: 'Torna alla proposta', icon: Icons.restart_alt_rounded, expand: true, onPressed: () => _save({for (final s in g.shares) s.id: null})),
          const SizedBox(height: 10),
        ],
        change,
      ],
    );
  }
}

/// Uno scenario nella prova: il suo numero di Smc, da scrivere o da trascinare, e quanta caldaia al giorno fa.
class _ShareRow extends StatefulWidget {
  const _ShareRow({
    super.key,
    required this.color,
    required this.name,
    required this.temperature,
    required this.when,
    required this.share,
    required this.smc,
    required this.perHour,
    required this.limit,
    required this.now,
    required this.onChanged,
    required this.onDone,
  });

  final Color color;
  final String name, temperature, when;
  final ScenarioShare share;
  final double smc, perHour, limit;

  /// Quanto usa adesso in un giorno in cui comanda, se si sa.
  final double? now;
  final ValueChanged<double> onChanged, onDone;

  @override
  State<_ShareRow> createState() => _ShareRowState();
}

class _ShareRowState extends State<_ShareRow> {
  final _focus = FocusNode();
  late final _text = TextEditingController(text: smcText(widget.smc, digits: 1));

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
      } else {
        _write();
      }
    });
  }

  @override
  void didUpdateWidget(_ShareRow old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus) _text.text = smcText(widget.smc, digits: 1);
  }

  @override
  void dispose() {
    _focus.dispose();
    _text.dispose();
    super.dispose();
  }

  /// Quello che si è scritto: se non è un numero torna com'era.
  void _write() {
    final v = double.tryParse(_text.text.trim().replaceAll(',', '.'));
    if (v == null || (v - widget.smc).abs() < 0.05) {
      _text.text = smcText(widget.smc, digits: 1);
    } else {
      widget.onDone(v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = widget.share;
    final never = s.days == 0 || s.max <= 0;
    // il cursore arriva un po' oltre quello che starebbe nel contratto: una base che comanda tutto il giorno
    // potrebbe usarne molti di più, ma il cursore diventerebbe impossibile da regolare
    final top = math.max(0.5, math.min(s.max, math.max(widget.limit, widget.smc) * 1.2));
    final each = never ? 0 : (widget.smc / widget.perHour * 60 / s.days).round();
    final caption = never
        ? 'In questo mese non comanda mai'
        : '${boilerText(each)} di caldaia al giorno, su ${boilerText(s.minutes)}'
            '${s.chosen && widget.now != null ? ' · ora ne usa ${smcText(widget.now! * s.days, digits: 1)}' : ''}';
    return Container(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(children: [
                        TextSpan(text: '${widget.name} · '),
                        TextSpan(text: widget.temperature, style: c.mono(TextScale.base, color: c.textStrong)),
                      ]),
                      style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong, leading: 1.3),
                    ),
                    Text(widget.when, style: c.text(TextScale.xs, color: c.caption, leading: 1.4)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 104,
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  enabled: !never,
                  textAlign: TextAlign.end,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9.,]')), LengthLimitingTextInputFormatter(6)],
                  style: c.mono(TextScale.md, color: never ? c.textFaint : c.textStrong),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    suffixText: ' Smc',
                    suffixStyle: c.text(TextScale.xs, color: c.caption),
                    semanticCounterText: '',
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.borderStrong)),
                    disabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.border)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c.ring, width: 2)),
                  ),
                  onSubmitted: (_) => _focus.unfocus(),
                ),
              ),
            ],
          ),
          if (!never)
            SliderTheme(
              data: SliderThemeData(
                trackHeight: 8,
                activeTrackColor: c.info.base,
                inactiveTrackColor: c.trackOff,
                thumbColor: c.info.base,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 1, pressedElevation: 2),
                trackShape: const _FullTrack(),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                overlayColor: c.ring.withValues(alpha: 0.18),
              ),
              child: Slider(
                value: widget.smc.clamp(0, top).toDouble(),
                max: top,
                semanticFormatterCallback: (v) => '${widget.name}: ${smcText(v, digits: 1)} Smc al mese',
                onChangeStart: (_) => _focus.unfocus(),
                onChanged: (v) => widget.onChanged((v * 2).round() / 2),
                onChangeEnd: (v) => widget.onDone((v * 2).round() / 2),
              ),
            ),
          Text(caption, style: c.text(TextScale.xs, color: c.caption, leading: 1.4)),
        ],
      ),
    );
  }
}

/// La traccia del cursore larga quanto la riga: agli estremi il pallino arriva a filo del testo sopra e sotto.
class _FullTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _FullTrack();

  static const _thumb = 11.0;

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) {
    final height = sliderTheme.trackHeight ?? 8;
    return Rect.fromLTWH(offset.dx + _thumb, offset.dy + (parentBox.size.height - height) / 2, parentBox.size.width - 2 * _thumb, height);
  }

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {
    final track = getPreferredRect(parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    final whole = Rect.fromLTRB(track.left - _thumb, track.top, track.right + _thumb, track.bottom);
    final round = Radius.circular(whole.height / 2);
    context.canvas
      ..drawRRect(RRect.fromRectAndRadius(whole, round), Paint()..color = sliderTheme.inactiveTrackColor!)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(whole.left, whole.top, thumbCenter.dx, whole.bottom), round), Paint()..color = sliderTheme.activeTrackColor!);
  }
}


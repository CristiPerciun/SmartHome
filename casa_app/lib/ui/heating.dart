// Il riscaldamento nella Casa: la riga del termostato nella scheda del suo piano (proposta A delle
// bozze «Termostato — la carta nell'app Casa»: − la temperatura voluta +), la carta «Riscaldamento»
// nella scheda Casa (proposta 1, larga sotto le altre) e quello che hanno in comune: le icone e i
// colori degli scenari, come si dicono giorni e ore. Toccando l'icona del termostato si apre la
// pagina del riscaldamento, con la settimana e gli scenari.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/gas.dart';
import '../state/heating.dart';
import '../state/view.dart';
import '../theme.dart';
import 'heating_page.dart';
import 'widgets.dart';

/// Il caldo della caldaia accesa: lo stesso arancio della luce dei LED.
const heatWarm = Color(0xFFF2B24C);
const _heatSoft = Color(0x29F2B24C);

void openHeating(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const HeatingPage()));

/// «21,5°», o «—» se non c'è.
String deg(double? v) => v == null ? '—' : '${v.toStringAsFixed(1).replaceAll('.', ',')}°';

const _months = ['gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno', 'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre'];

String _two(int n) => n.toString().padLeft(2, '0');

/// Da quando il termostato non si collega: «dalle 14:30» se è oggi, altrimenti «dal 27 maggio».
String since(DateTime? last, DateTime now) {
  if (last == null) return 'da tempo';
  if (last.year == now.year && last.month == now.month && last.day == now.day) return 'dalle ${_two(last.hour)}:${_two(last.minute)}';
  final day = last.day == 1 ? '1º' : '${last.day}';
  return 'dal $day ${_months[last.month - 1]}${last.year != now.year ? ' ${last.year}' : ''}';
}

/// «alle 07:00» se è oggi o domani di mattina, altrimenti «il 23 dicembre».
String untilText(DateTime until, DateTime now) {
  final days = DateTime(until.year, until.month, until.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  if (days <= 1) return 'alle ${_two(until.hour)}:${_two(until.minute)}';
  return 'al ${until.day} ${_months[until.month - 1]}';
}

/// Le icone degli scenari: il nome sul server → l'icona.
const scenarioIcons = <String, IconData>{
  'sole': Icons.wb_sunny_outlined,
  'luna': Icons.bedtime_outlined,
  'caffe': Icons.coffee_outlined,
  'cena': Icons.restaurant_rounded,
  'divano': Icons.weekend_outlined,
  'neve': Icons.ac_unit_rounded,
  'esco': Icons.logout_rounded,
  'entro': Icons.login_rounded,
  'letto': Icons.bed_outlined,
  'fiamma': Icons.local_fire_department_outlined,
  'casa': Icons.home_outlined,
};

/// Le icone da scegliere per uno scenario, come nella bozza: sei, in una riga anche sul telefono.
const scenarioPicks = ['sole', 'luna', 'caffe', 'cena', 'divano', 'esco'];

IconData scenarioIcon(String key) => scenarioIcons[key] ?? Icons.thermostat_rounded;

/// I colori degli scenari nella settimana (quelli delle bozze: ocra, fiordo, ruggine, muschio, poi
/// prugna e acqua): il server dà a ogni scenario il suo, come indice.
const scenarioColors = [Color(0xFFC79A5C), Color(0xFF7E99A8), Color(0xFFC06B54), Color(0xFF8CA183), Color(0xFFA58BB3), Color(0xFF5E9C95)];

Color scenarioColor(HeatingScenario s, [int index = 0]) => scenarioColors[(s.color ?? index) % scenarioColors.length];

const _short = ['Lun', 'Mar', 'Mer', 'Gio', 'Ven', 'Sab', 'Dom'];
const _dayNames = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];

List<int> _sorted(Iterable<int> days) => {...days}.toList()..sort();

bool _inARow(List<int> d) => d.length >= 3 && d.last - d.first == d.length - 1;

/// I giorni in breve: «Lun–Ven», «Sab e Dom», «Tutti i giorni», «Lun, Mer».
String daysText(Iterable<int> days) {
  final d = _sorted(days);
  if (d.isEmpty) return 'Nessun giorno';
  if (d.length == 7) return 'Tutti i giorni';
  if (d.length == 2 && d.first == 6 && d.last == 7) return 'Sab e Dom';
  if (_inARow(d)) return '${_short[d.first - 1]}–${_short[d.last - 1]}';
  return d.map((x) => _short[x - 1]).join(', ');
}

/// I giorni in una frase: «Dal lunedì al venerdì», «Il sabato e la domenica», «Il lunedì e il giovedì».
String daysSentence(Iterable<int> days) {
  final d = _sorted(days);
  if (d.isEmpty) return 'Nessun giorno';
  if (d.length == 7) return 'Tutti i giorni';
  String the(int x) => x == 7 ? 'la domenica' : 'il ${_dayNames[x - 1]}';
  final text = _inARow(d)
      ? 'dal ${_dayNames[d.first - 1]} ${d.last == 7 ? 'alla' : 'al'} ${_dayNames[d.last - 1]}'
      : d.length == 1
          ? the(d.first)
          : '${d.take(d.length - 1).map(the).join(', ')} e ${the(d.last)}';
  return text[0].toUpperCase() + text.substring(1);
}

/// Quando vale uno scenario: «Lun–Ven · 06:30–08:30», o «Con «Esco di casa»».
String whenText(HeatingScenario s) => s.leave ? 'Con «Esco di casa»' : '${daysText(s.days)} · ${hhmm(s.from)}–${hhmm(s.to)}';

/// La temperatura di uno scenario in breve: «21°», «20,5°», «Spento».
String shortDeg(double? v) => v == null ? 'Spento' : (v == v.roundToDouble() ? '${v.toInt()}°' : deg(v));

/// Un tempo di caldaia accesa: «49 min», «2 h 49 min», «5 h»; da cento ore in su bastano le ore, «198 h».
String boilerText(int minutes) {
  if (minutes < 60) return '$minutes min';
  if (minutes >= 6000 || minutes % 60 == 0) return '${(minutes / 60).round()} h';
  return '${minutes ~/ 60} h ${_two(minutes % 60)} min';
}

/// «venerdì».
String dayName(DateTime d) => _dayNames[d.weekday - 1];

/// Il tempo di oggi: quanta parte se ne è già usata; ambra se se ne è usata di più.
class TimeBar extends StatelessWidget {
  const TimeBar({super.key, required this.span});

  final HeatingSpan span;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final whole = span.used + span.left;
    final share = span.left < 0 ? 1.0 : (whole > 0 ? span.used / whole : 0.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: ColoredBox(
          color: c.surfaceCard,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share.clamp(0.0, 1.0),
            child: ColoredBox(color: span.left < 0 ? c.warn.base : c.info.base),
          ),
        ),
      ),
    );
  }
}

/// Nella carta «Riscaldamento»: per quanto si può ancora accendere oggi, e quanto ne resta nel mese e in tutto.
class _TimeLeft extends StatelessWidget {
  const _TimeLeft({required this.time});

  final HeatingTime time;

  /// «Oggi puoi accenderlo ancora per», e il tempo; o di quanto si è andati oltre.
  static (String, String) words(HeatingTime time) => time.today.left < 0
      ? ('Oggi più della sua parte', '${boilerText(-time.today.left)} in più')
      : ('Oggi puoi accenderlo${time.today.used > 0 ? ' ancora' : ''} per', boilerText(time.today.left));

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final (title, value) = words(time);
    final month = time.month.until, end = time.total.until;
    Widget row(String label, HeatingSpan s) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.35, color: c.caption))),
              const SizedBox(width: 12),
              Text(s.left < 0 ? 'finito' : boilerText(s.left), style: c.mono(TextScale.base, leading: 1.35, color: s.left < 0 ? c.warn.strong : c.textStrong)),
            ],
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(height: 1, margin: const EdgeInsets.symmetric(vertical: 12), color: c.divider),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(child: Text(title, style: c.text(TextScale.sm, leading: 1.35, color: c.textStrong))),
            const SizedBox(width: 12),
            Text(value, style: c.mono(22, leading: 1.1, color: time.today.left < 0 ? c.warn.strong : c.textStrong)),
          ],
        ),
        const SizedBox(height: 10),
        TimeBar(span: time.today),
        const SizedBox(height: 4),
        if (month != null && month != end) row('Budget di ${_months[month.month - 1]}, fino al ${month.day}', time.month),
        row(end != null ? 'In tutto, fino al ${end.day == 1 ? '1°' : end.day} ${_months[end.month - 1]}' : 'In tutto', time.total),
      ],
    );
  }
}

/// L'icona del termostato: la fiamma quando scalda, spento, senza collegamento, o il termometro.
IconData thermostatIcon(Thermostat? t) {
  if (t == null) return Icons.thermostat_rounded;
  if (t.stale) return Icons.wifi_off_rounded;
  if (t.off) return Icons.power_settings_new_rounded;
  return t.heating ? Icons.local_fire_department_rounded : Icons.thermostat_rounded;
}

/// Mezzo grado in più o in meno, sulla scala dei mezzi gradi, tra 5 e 30: da 18,9° (messi a mano sul
/// termostato) si va a 19,5° o a 18,5°, le temperature che casa-server manda davvero.
double halfStep(double v, double delta) => (((v + delta) * 2).round() / 2).clamp(5.0, 30.0);

/// L'icona del termostato: arancio quando scalda, rossa quando il termostato non si collega. Nella riga del suo
/// piano è un pulsante che apre la pagina del riscaldamento; nella carta «Riscaldamento» no ([button] false): lì si
/// tocca tutta la carta.
class HeatingIconButton extends StatelessWidget {
  const HeatingIconButton({super.key, required this.thermostat, this.size = 44, this.button = true});

  final Thermostat? thermostat;
  final double size;
  final bool button;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final t = thermostat;
    final warm = t != null && t.heating && !t.stale && !t.off;
    final ink = t != null && t.stale ? c.danger.strong : (warm ? heatWarm : c.textStrong);
    final fill = warm ? _heatSoft : (c.dark ? c.surfaceCard : c.bgSunken);
    final icon = SizedBox.square(dimension: size, child: Icon(thermostatIcon(t), size: size >= 48 ? 24 : 20, color: ink));
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: BorderSide(color: warm ? heatWarm.withValues(alpha: 0.4) : c.borderStrong),
    );
    if (!button) return DecoratedBox(decoration: ShapeDecoration(color: fill, shape: shape), child: icon);
    return Tooltip(
      message: 'Apri il riscaldamento',
      child: Material(
        color: fill,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: () => openHeating(context), child: icon),
      ),
    );
  }
}

/// Com'è il termostato, in una riga: «Ora 20,5° · scalda», «In attesa · entro 3 min», «Fermo dal 27 maggio».
(String, bool) heatingLine(HeatingState h, DateTime now, {bool waiting = false}) {
  final t = h.main;
  if (t == null) {
    if (h.error != null) return (h.error!, true);
    return (h.read ? 'Nessun termostato su Finder' : 'Leggo il termostato dal cloud', false);
  }
  if (t.stale) return ('Fermo ${since(t.lastUpdate, now)}', true);
  if (waiting || t.pending) return ('In attesa · entro ${t.updateMinutes ?? 15} min', false);
  final what = t.heating ? 'scalda' : (t.off ? 'spento' : (h.away != null ? 'fuori casa' : (t.mode == 'auto' ? 'automatico' : 'manuale')));
  return ('Ora ${deg(t.temperature)} · $what', false);
}

/// Il termostato nella scheda del suo piano, come una luce: l'icona (apre la pagina del
/// riscaldamento), com'è adesso, e la temperatura voluta con − e +. I tocchi di fila partono insieme
/// poco dopo l'ultimo: ogni comando è un giro nel cloud di Finder.
class ThermostatRow extends ConsumerStatefulWidget {
  const ThermostatRow({super.key});

  @override
  ConsumerState<ThermostatRow> createState() => _ThermostatRowState();
}

class _ThermostatRowState extends ConsumerState<ThermostatRow> {
  double? _target;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _bump(Thermostat t, double delta) {
    setState(() => _target = halfStep(_target ?? (t.off ? 20.0 : (t.setpoint ?? 20.0)), delta));
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), _send);
  }

  Future<void> _send() async {
    final target = _target;
    if (target == null) return;
    final error = await ref.read(heatingProvider.notifier).command({'temperatura': target});
    if (!mounted) return;
    if (_target == target) setState(() => _target = null);
    showToast(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    final t = h.main;
    final (line, alert) = heatingLine(h, ref.watch(clockProvider)(), waiting: _target != null);
    final usable = t != null && !t.stale;
    final shown = _target ?? (t == null || t.off ? null : t.setpoint);
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: Row(
        children: [
          // 40 come la piastrella delle luci, così i nomi delle righe partono allineati
          HeatingIconButton(thermostat: t, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Termostato', maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: alert ? c.danger.strong : c.caption)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Opacity(
            opacity: usable ? 1 : 0.45,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CasaIconButton(icon: Icons.remove_rounded, tooltip: 'Abbassa la temperatura voluta', outline: true, size: 40, onPressed: usable ? () => _bump(t, -0.5) : null),
                SizedBox(
                  width: 56,
                  child: Text(
                    t != null && t.off && _target == null ? 'Off' : deg(shown),
                    textAlign: TextAlign.center,
                    style: c.mono(TextScale.md, color: c.textStrong),
                  ),
                ),
                CasaIconButton(icon: Icons.add_rounded, tooltip: 'Alza la temperatura voluta', outline: true, size: 40, onPressed: usable ? () => _bump(t, 0.5) : null),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «Riscaldamento» nella scheda Casa, larga sotto le altre carte: l'icona, lo scenario di adesso o il modo con
/// la temperatura voluta, e quella di adesso grande; sotto, se il server conosce il contratto del gas, per quanto si può
/// ancora accendere. Toccandola in un punto qualsiasi si apre la pagina.
class HeatingTile extends ConsumerWidget {
  const HeatingTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    if (!h.configured) return const SizedBox.shrink();
    final t = h.main;
    final now = ref.watch(clockProvider)();
    final time = ref.watch(gasProvider.select((g) => g.time));
    final String line;
    var alert = false;
    if (t == null || t.stale || t.pending) {
      (line, alert) = heatingLine(h, now);
    } else if (h.away case final away?) {
      line = '${away.name} · ${t.off ? 'antigelo ${deg(t.antifreeze)}' : deg(t.setpoint)}';
    } else if (t.off) {
      line = 'Spento · antigelo ${deg(t.antifreeze)}';
    } else if (t.mode == 'auto') {
      final s = h.scheduledAt(now.weekday, now.hour * 60 + now.minute);
      line = '${s?.name ?? 'Automatico'} · ${deg(t.setpoint)}';
    } else {
      final until = t.until != null ? ' ${untilText(t.until!, now)}' : '';
      line = 'Manuale · ${deg(t.setpoint)}$until';
    }
    return Semantics(
      button: true,
      label: 'Riscaldamento: ${t == null || t.stale ? '' : 'adesso ${deg(t.temperature)}, '}$line'
          '${time == null ? '' : '. ${_TimeLeft.words(time).$1} ${_TimeLeft.words(time).$2}'}',
      child: Material(
        color: c.surfaceKpi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openHeating(context),
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      HeatingIconButton(thermostat: t, size: 48, button: false),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Riscaldamento', style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
                            Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.35, color: alert ? c.danger.strong : c.caption)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        t == null || t.stale ? '—' : deg(t.temperature),
                        style: c.mono(TextScale.x2l, leading: 1, color: t == null || t.stale ? c.textFaint : c.textStrong),
                      ),
                    ],
                  ),
                  if (time != null) _TimeLeft(time: time),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

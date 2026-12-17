// Il riscaldamento nella Casa: la riga del termostato nella scheda del suo piano (proposta A delle
// bozze «Termostato — la carta nell'app Casa»: − la temperatura voluta +), la carta «Riscaldamento»
// nella scheda Casa (proposta 1, larga sotto le altre) e quello che hanno in comune. Toccando
// l'icona del termostato si apre la pagina del riscaldamento, con gli scenari.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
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
  'cena': Icons.restaurant_rounded,
  'divano': Icons.weekend_outlined,
  'letto': Icons.bed_outlined,
  'esco': Icons.logout_rounded,
  'entro': Icons.login_rounded,
  'neve': Icons.ac_unit_rounded,
  'fiamma': Icons.local_fire_department_outlined,
  'casa': Icons.home_outlined,
};

IconData scenarioIcon(String key) => scenarioIcons[key] ?? Icons.thermostat_rounded;

/// Quanto dura uno scenario, in poche parole: «sempre», «2 ore», «fino alle 07:00», «7 giorni».
String durationText(ScenarioDuration d) => switch (d.kind) {
      'ore' when (d.hours ?? 0) % 24 == 0 && (d.hours ?? 0) >= 48 => '${d.hours! ~/ 24} giorni',
      'ore' => d.hours == 1 ? '1 ora' : '${d.hours} ore',
      'fino_a' => 'fino alle ${d.at}',
      _ => 'sempre',
    };

/// L'icona del termostato: la fiamma quando scalda, spento, senza collegamento, o il termometro.
IconData thermostatIcon(Thermostat? t) {
  if (t == null) return Icons.thermostat_rounded;
  if (t.stale) return Icons.wifi_off_rounded;
  if (t.off) return Icons.power_settings_new_rounded;
  return t.heating ? Icons.local_fire_department_rounded : Icons.thermostat_rounded;
}

/// Il pulsante con l'icona del termostato: apre la pagina del riscaldamento. Arancio quando scalda,
/// rosso quando il termostato non si collega.
class HeatingIconButton extends StatelessWidget {
  const HeatingIconButton({super.key, required this.thermostat, this.size = 44});

  final Thermostat? thermostat;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final t = thermostat;
    final warm = t != null && t.heating && !t.stale && !t.off;
    final ink = t != null && t.stale ? c.danger.strong : (warm ? heatWarm : c.textStrong);
    final fill = warm ? _heatSoft : (c.dark ? c.surfaceCard : c.bgSunken);
    return Tooltip(
      message: 'Apri il riscaldamento',
      child: Material(
        color: fill,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: warm ? heatWarm.withValues(alpha: 0.4) : c.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openHeating(context),
          child: SizedBox.square(dimension: size, child: Icon(thermostatIcon(t), size: size >= 48 ? 24 : 20, color: ink)),
        ),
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
  final what = t.heating ? 'scalda' : (t.off ? 'spento' : (t.mode == 'auto' ? 'automatico' : 'in pausa'));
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
    final base = _target ?? (t.off ? 20.0 : (t.setpoint ?? 20.0));
    setState(() => _target = (base + delta).clamp(5.0, 30.0));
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

/// «Riscaldamento» nella scheda Casa, larga sotto le altre carte: l'icona (apre la pagina), lo
/// scenario o il modo con la temperatura voluta, e quella di adesso grande.
class HeatingTile extends ConsumerWidget {
  const HeatingTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final h = ref.watch(heatingProvider);
    if (!h.configured) return const SizedBox.shrink();
    final t = h.main;
    final now = ref.watch(clockProvider)();
    final String line;
    var alert = false;
    if (t == null || t.stale || t.pending) {
      (line, alert) = heatingLine(h, now);
    } else if (t.off) {
      line = 'Spento · antigelo ${deg(t.antifreeze)}';
    } else {
      final name = h.activeScenario ?? (t.mode == 'auto' ? 'Automatico' : 'Manuale');
      final until = t.until != null ? ' ${untilText(t.until!, now)}' : '';
      line = '$name · ${deg(t.setpoint)}$until';
    }
    return Semantics(
      label: 'Riscaldamento: ${t == null || t.stale ? '' : 'adesso ${deg(t.temperature)}, '}$line',
      child: Material(
        color: c.surfaceKpi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Row(
            children: [
              HeatingIconButton(thermostat: t, size: 48),
              const SizedBox(width: 14),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Riscaldamento', style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
                      Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.35, color: alert ? c.danger.strong : c.caption)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: Text(
                  t == null || t.stale ? '—' : deg(t.temperature),
                  style: c.mono(TextScale.x2l, leading: 1, color: t == null || t.stale ? c.textFaint : c.textStrong),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

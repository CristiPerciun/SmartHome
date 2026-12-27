// Gli avvisi sul telefono, dalla bozza N1 «Dentro Impostazioni» (canvas «Scene e automazioni — bozze»): l'interruttore
// per questo telefono, di che cosa avvisare e la prova. Qui c'è anche chi apre la pagina giusta quando si tocca un avviso.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../state/notices.dart';
import '../state/phone_push.dart';
import '../state/view.dart';
import '../theme.dart';
import 'gas.dart';
import 'heating.dart';
import 'home_page.dart';
import 'widgets.dart';

/// Le icone dei gruppi: l'id sul server → l'icona.
const _icons = <String, IconData>{
  'termostato': Icons.thermostat_rounded,
  'gas': Icons.local_fire_department_outlined,
  'luci': Icons.lightbulb_outline_rounded,
  'raspberry': Icons.memory_rounded,
};

/// «telefono», o «computer» se l'app è aperta lì.
String get _here => switch (defaultTargetPlatform) { TargetPlatform.iOS || TargetPlatform.android => 'telefono', _ => 'computer' };

/// La sezione «Avvisi» di Impostazioni.
class NoticesSection extends ConsumerStatefulWidget {
  const NoticesSection({super.key});

  @override
  ConsumerState<NoticesSection> createState() => _NoticesSectionState();
}

class _NoticesSectionState extends ConsumerState<NoticesSection> {
  String? _error;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  Future<void> _load() async {
    if (!mounted) return;
    final error = await ref.read(noticesProvider.notifier).load();
    if (mounted) setState(() => _error = error);
  }

  Future<void> _say(Future<String?> work) async {
    final problem = await work;
    if (problem != null && mounted) showToast(context, problem, error: true);
  }

  Future<void> _test() async {
    setState(() => _testing = true);
    final notice = await ref.read(noticesProvider.notifier).test();
    if (!mounted) return;
    setState(() => _testing = false);
    showToast(context, notice.message, error: notice.error);
  }

  /// Perché qui non si possono accendere, o null.
  String? _obstacle(NoticesState s) {
    if (s.support == PushSupport.install) {
      return "Sull'iPhone gli avvisi arrivano solo all'app nella schermata Home: in Safari tocca Condividi, poi «Aggiungi alla schermata Home», e aprila da lì.";
    }
    if (s.support == PushSupport.none) return "Questo browser non riceve avvisi. Accendili dall'app sul telefono.";
    if (s.loaded && !s.info.configured) return 'Il server di casa non sa ancora mandare avvisi: va aggiornato.';
    if (s.permission == PushPermission.denied) {
      return 'Il $_here li ha bloccati. Per riaverli apri le impostazioni del $_here, cerca Notifiche e poi Casa.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final s = ref.watch(noticesProvider);
    final notices = ref.read(noticesProvider.notifier);
    final obstacle = _obstacle(s);
    final on = s.on && obstacle == null;
    // una riga è una cosa sola anche per chi usa il lettore di schermo: il nome, cosa dice e l'interruttore
    Widget row({IconData? icon, required String title, required String text, required bool value, ValueChanged<bool>? onChanged, bool first = false, bool choice = true}) =>
        MergeSemantics(
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: first ? null : BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
            child: Row(
              children: [
                if (icon != null) ...[Icon(icon, size: 20, color: c.textStrong), const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        excluding: choice, // lo dice già l'interruttore
                        child: Text(title, style: c.text(first ? TextScale.md : TextScale.base, weight: first ? FontWeight.w600 : FontWeight.w500, color: c.textStrong)),
                      ),
                      Text(text, style: c.text(first ? TextScale.sm : TextScale.xs, leading: 1.4, color: c.caption)),
                    ],
                  ),
                ),
                if (choice) ...[const SizedBox(width: 8), CasaSwitch(value: value, label: title, onChanged: onChanged)],
              ],
            ),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Avvisi'),
        const SizedBox(height: 12),
        CasaCard(
          padding: const EdgeInsets.fromLTRB(16, 6, 10, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(
                first: true,
                title: 'Su questo $_here',
                text: obstacle ?? _error ?? 'Ti dico io quando serve guardare la casa.',
                value: on,
                choice: obstacle == null,
                // subito dentro il tocco: dopo un'attesa l'iPhone non chiede il permesso
                onChanged: s.busy ? null : (v) => _say(v ? notices.turnOn() : notices.turnOff()),
              ),
              if (on) ...[
                for (final k in s.info.kinds)
                  row(
                    icon: _icons[k.id] ?? Icons.notifications_none_rounded,
                    title: k.name,
                    text: k.text,
                    value: s.kinds.contains(k.id),
                    onChanged: (v) => _say(notices.setKind(k.id, v)),
                  ),
                Container(
                  padding: const EdgeInsets.only(top: 12, right: 6),
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (s.info.night case (:final from, :final to)) ...[
                        Text('Di notte, dalle $from alle $to, arriva solo quello che non può aspettare, come un guasto elettrico.',
                            style: c.text(TextScale.sm, leading: 1.45, color: c.caption)),
                        const SizedBox(height: 10),
                      ],
                      Semantics(
                        container: true, // un pulsante a sé, non insieme al testo sopra
                        child: CasaButton(label: 'Manda un avviso di prova', busy: _testing, expand: true, onPressed: _testing ? null : _test),
                      ),
                    ],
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

/// Apre la pagina di cui parla un avviso: quando l'app parte da lì, e quando lo si tocca con l'app già aperta. Tiene anche
/// segnato questo telefono sul server, se gli avvisi sono accesi.
class NoticeOpener extends ConsumerStatefulWidget {
  const NoticeOpener({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NoticeOpener> createState() => _NoticeOpenerState();
}

class _NoticeOpenerState extends ConsumerState<NoticeOpener> {
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    final push = ref.read(phonePushProvider);
    _taps = push.openings.listen(_open);
    unawaited(Future.microtask(() => mounted ? ref.read(noticesProvider.notifier).keep() : null));
    final first = push.takeOpening();
    if (first != null) WidgetsBinding.instance.addPostFrameCallback((_) => _open(first));
  }

  @override
  void dispose() {
    unawaited(_taps?.cancel());
    super.dispose();
  }

  void _open(String what) {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    switch (what) {
      case 'riscaldamento':
        openHeating(context);
      case 'gas':
        openGas(context);
      case 'avvisi':
        openSettings(context);
      default: // le luci e il Raspberry: la carta «Stato» della Casa dice cosa c'è
        ref.read(floorFilterProvider.notifier).show(FloorFilter.casa);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

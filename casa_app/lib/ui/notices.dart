// Gli avvisi sul telefono, la pagina «Avvisi» di Impostazioni: l'interruttore per questo telefono, di che cosa avvisare
// e la prova. Qui c'è anche chi apre la pagina giusta quando si tocca un avviso.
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
import 'settings_page.dart';
import 'widgets.dart';

/// Le icone dei gruppi: l'id sul server → l'icona.
const _icons = <String, IconData>{
  'termostato': Icons.thermostat_rounded,
  'gas': Icons.local_fire_department_outlined,
  'luci': Icons.lightbulb_outline_rounded,
  'raspberry': Icons.memory_rounded,
};

/// «telefono», o «computer» se l'app è aperta lì.
String get thisDevice => switch (defaultTargetPlatform) { TargetPlatform.iOS || TargetPlatform.android => 'telefono', _ => 'computer' };

/// Gli avvisi in una riga, per l'elenco di Impostazioni.
String noticesLine(NoticesState s) => switch (s) {
      NoticesState(support: PushSupport.install) => "Solo dall'app nella schermata Home",
      NoticesState(support: PushSupport.none) => 'Non con questo browser',
      NoticesState(permission: PushPermission.denied) => 'Bloccati dal $thisDevice',
      NoticesState(on: false) => 'Spenti',
      NoticesState(loaded: false) => 'Accesi',
      _ => 'Accesi, ${s.kinds.length} gruppi su ${s.info.kinds.length}',
    };

/// La pagina «Avvisi» di Impostazioni.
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
      return 'Il $thisDevice li ha bloccati. Per riaverli apri le impostazioni del $thisDevice, cerca Notifiche e poi Casa.';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LineCard(
          lines: [
            CardLine(
              icon: Icons.notifications_none_rounded,
              title: 'Su questo $thisDevice',
              text: obstacle ?? _error ?? "Arrivano anche con l'app chiusa",
              // subito dentro il tocco: dopo un'attesa l'iPhone non chiede il permesso
              control: obstacle != null
                  ? null
                  : CasaSwitch(value: on, label: 'Su questo $thisDevice', onChanged: s.busy ? null : (v) => _say(v ? notices.turnOn() : notices.turnOff())),
            ),
          ],
        ),
        if (on && s.info.kinds.isNotEmpty) ...[
          const SizedBox(height: 22),
          const GroupLabel('Di che cosa'),
          LineCard(
            lines: [
              for (final k in s.info.kinds)
                CardLine(
                  icon: _icons[k.id] ?? Icons.notifications_none_rounded,
                  title: k.name,
                  text: k.text,
                  control: CasaSwitch(value: s.kinds.contains(k.id), label: k.name, onChanged: (v) => _say(notices.setKind(k.id, v))),
                ),
            ],
          ),
          if (s.info.night case (:final from, :final to)) ...[
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text('Di notte, dalle $from alle $to, arriva solo quello che non può aspettare, come un guasto elettrico.', style: c.text(TextScale.sm, color: c.caption)),
            ),
          ],
          const SizedBox(height: 20),
          CasaButton(label: 'Manda un avviso di prova', size: ButtonSize.lg, busy: _testing, expand: true, onPressed: _testing ? null : _test),
        ],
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
        openSettings(context, topic: SettingsTopic.notices);
      default: // le luci e il Raspberry: la carta «Stato» della Casa dice cosa c'è
        ref.read(floorFilterProvider.notifier).show(FloorFilter.casa);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// La TV della sala: accesa o spenta, il volume, le frecce del telecomando, le app e, la prima volta,
// l'abbinamento con il codice che compare sulla TV.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/tv.dart';
import '../theme.dart';
import 'widgets.dart';

void openTv(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const TvPage()));

/// Manda un comando alla TV; se non va, il messaggio d'errore in basso.
Future<void> sendTv(BuildContext context, WidgetRef ref, Map<String, dynamic> body) async {
  final message = await ref.read(tvProvider.notifier).command(body);
  if (context.mounted) showToast(context, message, error: true);
}

/// Com'è la TV, in poche parole: «Accesa · Netflix», «Spenta», «Da abbinare», «Non risponde».
String tvStateText(TvState tv) {
  if (!tv.paired) return 'Da abbinare';
  if (!tv.available) return 'Non risponde';
  if (!tv.on) return 'Spenta';
  return tv.app == null ? 'Accesa' : 'Accesa · ${tv.app}';
}

class TvPage extends ConsumerWidget {
  const TvPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final tv = ref.watch(tvProvider);
    final ready = tv.ready;
    void send(Map<String, dynamic> body) => sendTv(context, ref, body);

    final body = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 20, 32),
          children: [
            Row(
              children: [
                CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna alla casa', onPressed: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('TV', style: c.display(TextScale.xl)),
                      const SizedBox(height: 2),
                      Text('Sala · ${tvStateText(tv)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, color: c.caption)),
                    ],
                  ),
                ),
                CasaSwitch(value: tv.on, label: 'Accendi o spegni la TV', onChanged: ready ? (v) => send({'on': v}) : null),
              ],
            ),
            const SizedBox(height: 24),
            if (!tv.paired) ...[
              const _Pairing(),
              const SizedBox(height: 24),
            ] else if (!tv.available) ...[
              const _Note("La TV non risponde: dev'essere collegata alla rete di casa. Spenta, deve restare in standby."),
              const SizedBox(height: 24),
            ],
            const SectionTitle('Volume'),
            const SizedBox(height: 8),
            Row(
              children: [
                CasaIconButton(icon: Icons.volume_down_rounded, tooltip: 'Abbassa il volume', outline: true, onPressed: ready ? () => send({'volume': 'giu'}) : null),
                const SizedBox(width: 8),
                CasaIconButton(
                  icon: tv.muted ? Icons.volume_off_rounded : Icons.volume_mute_rounded,
                  tooltip: tv.muted ? "Rimetti l'audio" : 'Togli l\'audio',
                  outline: true,
                  active: tv.muted,
                  onPressed: ready ? () => send({'volume': 'muto'}) : null,
                ),
                const SizedBox(width: 8),
                CasaIconButton(icon: Icons.volume_up_rounded, tooltip: 'Alza il volume', outline: true, onPressed: ready ? () => send({'volume': 'su'}) : null),
                const SizedBox(width: 16),
                if (tv.volume != null && ready)
                  Text(tv.muted ? 'Senza audio' : 'Volume ${tv.volume}', style: c.mono(TextScale.sm, weight: FontWeight.w400, color: c.caption)),
              ],
            ),
            const SizedBox(height: 28),
            const SectionTitle('Telecomando'),
            const SizedBox(height: 12),
            _Pad(enabled: ready, onKey: (k) => send({'tasto': k})),
            if (tv.apps.isNotEmpty) ...[
              const SizedBox(height: 28),
              const SectionTitle('App'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in tv.apps) CasaButton(label: a.name, onPressed: ready ? () => send({'app': a.id}) : null),
                ],
              ),
            ],
          ],
        ),
      ),
    );
    return Scaffold(backgroundColor: c.bgApp, body: SafeArea(child: body));
  }
}

/// Le frecce con «OK» in mezzo, poi Indietro, Home e Play.
class _Pad extends StatelessWidget {
  const _Pad({required this.enabled, required this.onKey});

  final bool enabled;
  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    Widget key(IconData icon, String tooltip, String name) => CasaIconButton(
          icon: icon,
          tooltip: tooltip,
          outline: true,
          size: 52,
          iconSize: 24,
          onPressed: enabled ? () => onKey(name) : null,
        );
    const gap = SizedBox.square(dimension: 8);
    return Column(
      children: [
        key(Icons.keyboard_arrow_up_rounded, 'Su', 'su'),
        gap,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            key(Icons.keyboard_arrow_left_rounded, 'Sinistra', 'sinistra'),
            gap,
            key(Icons.circle_outlined, 'OK', 'ok'),
            gap,
            key(Icons.keyboard_arrow_right_rounded, 'Destra', 'destra'),
          ],
        ),
        gap,
        key(Icons.keyboard_arrow_down_rounded, 'Giù', 'giu'),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            key(Icons.undo_rounded, 'Indietro', 'indietro'),
            gap,
            key(Icons.home_outlined, 'Home', 'home'),
            gap,
            key(Icons.play_arrow_rounded, 'Play o pausa', 'play'),
          ],
        ),
      ],
    );
  }
}

/// La prima volta: «Abbina la TV» fa comparire un codice sulla TV, che si scrive qui.
class _Pairing extends ConsumerStatefulWidget {
  const _Pairing();

  @override
  ConsumerState<_Pairing> createState() => _PairingState();
}

class _PairingState extends ConsumerState<_Pairing> {
  final _code = TextEditingController();
  bool _asked = false, _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    final error = await ref.read(tvProvider.notifier).pairStart();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _asked = error == null;
    });
    showToast(context, error, error: true);
  }

  Future<void> _finish() async {
    setState(() => _busy = true);
    final error = await ref.read(tvProvider.notifier).pairFinish(_code.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, error ?? 'TV abbinata', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return CasaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('La TV va abbinata', style: c.text(TextScale.base, weight: FontWeight.w600, color: c.textStrong)),
          const SizedBox(height: 4),
          Text(
            _asked
                ? 'Scrivi il codice di 6 caratteri che vedi adesso sulla TV.'
                : 'Si fa una volta sola: accendi la TV e tocca «Abbina la TV». Sullo schermo comparirà un codice.',
            style: c.text(TextScale.sm, leading: 1.4, color: c.caption),
          ),
          const SizedBox(height: 12),
          if (_asked) ...[
            TextField(
              controller: _code,
              maxLength: 6,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]'))],
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _finish(),
              style: c.mono(TextScale.lg, color: c.textBody),
              decoration: const InputDecoration(counterText: '', hintText: 'Codice'),
            ),
            const SizedBox(height: 12),
            CasaButton(label: 'Abbina', kind: ButtonKind.primary, busy: _busy, expand: true, onPressed: _finish),
          ] else
            CasaButton(label: 'Abbina la TV', icon: Icons.link_rounded, kind: ButtonKind.primary, busy: _busy, expand: true, onPressed: _start),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.danger.soft, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: c.text(TextScale.sm, color: c.danger.strong)),
    );
  }
}

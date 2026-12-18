// La TV della sala: accesa o spenta, il volume, le frecce del telecomando, la tastiera per scrivere
// nel browser e nelle ricerche, le app e, la prima volta, l'abbinamento con il codice che compare sulla TV.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/tv.dart';
import '../theme.dart';
import 'tv_pointer_page.dart';
import 'widgets.dart';

void openTv(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const TvPage()));

/// Manda un comando alla TV; se non va, il messaggio d'errore in basso.
Future<void> sendTv(BuildContext context, WidgetRef ref, Map<String, dynamic> body) async {
  final message = await ref.read(tvProvider.notifier).command(body);
  if (context.mounted) showToast(context, message, error: true);
}

/// Com'è la TV, in poche parole: «Accesa · Netflix», «Spenta», «Si accende…», «Da abbinare», «Non risponde».
String tvStateText(TvState tv) {
  if (!tv.paired) return 'Da abbinare';
  if (!tv.available) return 'Non risponde';
  if (tv.target == true && !tv.on) return 'Si accende…';
  if (tv.target == false && tv.on) return 'Si spegne…';
  if (tv.powerError case final error?) return error;
  if (!tv.on) return 'Spenta';
  return tv.app == null ? 'Accesa' : 'Accesa · ${tv.app}';
}

/// Lo stato da mostrare in rosso: la TV non risponde, o non ha fatto quello che si è chiesto.
bool tvAlert(TvState tv) => (tv.paired && !tv.available) || (tv.target == null && tv.powerError != null);

/// L'interruttore della TV: va subito dove lo si porta e, finché la TV non conferma, ha accanto la
/// rotellina. Si può toccare anche intanto: il server tiene buono l'ultimo tocco.
class TvSwitch extends ConsumerWidget {
  const TvSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final tv = ref.watch(tvProvider);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tv.ready && tv.target != null)
          Semantics(
            label: tv.target! ? 'La TV si sta accendendo' : 'La TV si sta spegnendo',
            child: SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.textMuted)),
          ),
        CasaSwitch(
          value: tv.ready && tv.shownOn,
          label: 'Accendi o spegni la TV',
          onChanged: tv.ready ? (v) => sendTv(context, ref, {'on': v}) : null,
        ),
      ],
    );
  }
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
                      Text('Sala · ${tvStateText(tv)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, color: tvAlert(tv) ? c.danger.strong : c.caption)),
                    ],
                  ),
                ),
                const TvSwitch(),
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
            _Pad(enabled: ready),
            const SizedBox(height: 16),
            Center(
              child: CasaButton(
                label: 'Touchpad per il puntatore',
                icon: Icons.mouse_outlined,
                onPressed: ready ? () => openTvPointer(context) : null,
              ),
            ),
            const SizedBox(height: 28),
            const SectionTitle('Tastiera'),
            const SizedBox(height: 4),
            Text(
              'Apri sulla TV il campo dove scrivere, come la barra del browser o una ricerca, poi scrivi qui: '
              'le lettere compaiono sulla TV mentre scrivi. $tvKeyboardLimits',
              style: c.text(TextScale.sm, leading: 1.4, color: c.caption),
            ),
            const SizedBox(height: 8),
            TvKeyboard(key: const ValueKey('tastiera'), enabled: ready),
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

/// Le frecce con «OK» in mezzo, poi Indietro, Home e Play. Un tocco preme il tasto una volta. Le frecce
/// e «OK» si possono anche tenere premuti: la TV ripete il tasto finché non lo si lascia, come col
/// telecomando, ed è così che corre il puntatore del browser.
class _Pad extends ConsumerStatefulWidget {
  const _Pad({required this.enabled});

  final bool enabled;

  @override
  ConsumerState<_Pad> createState() => _PadState();
}

class _PadState extends ConsumerState<_Pad> {
  late final TvNotifier _tv;

  /// Il tasto tenuto premuto adesso.
  String? _held;

  /// I comandi partono uno dopo l'altro: il rilascio non deve arrivare alla TV prima della pressione.
  Future<void> _queue = Future.value();

  @override
  void initState() {
    super.initState();
    _tv = ref.read(tvProvider.notifier);
  }

  @override
  void dispose() {
    // via dalla pagina con il dito ancora sopra: la TV non deve continuare a ripetere il tasto
    if (_held != null) _queue = _queue.then((_) => _tv.command({'lascia': true}));
    super.dispose();
  }

  void _send(Map<String, dynamic> body) {
    _queue = _queue.then((_) async {
      final error = await _tv.command(body);
      if (error != null && mounted) showToast(context, error, error: true);
    });
  }

  void _hold(String key) {
    _held = key;
    _send({'tieni': key});
  }

  void _release() {
    if (_held == null) return;
    _held = null;
    _send({'lascia': true});
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    Widget key(IconData icon, String tooltip, String name, {bool hold = false}) => CasaIconButton(
          icon: icon,
          tooltip: tooltip,
          outline: true,
          size: 52,
          iconSize: 24,
          onPressed: enabled ? () => _send({'tasto': name}) : null,
          onHold: enabled && hold ? () => _hold(name) : null,
          onHoldEnd: hold ? _release : null,
        );
    const gap = SizedBox.square(dimension: 8);
    return Column(
      children: [
        key(Icons.keyboard_arrow_up_rounded, 'Su', 'su', hold: true),
        gap,
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            key(Icons.keyboard_arrow_left_rounded, 'Sinistra', 'sinistra', hold: true),
            gap,
            key(Icons.circle_outlined, 'OK', 'ok', hold: true),
            gap,
            key(Icons.keyboard_arrow_right_rounded, 'Destra', 'destra', hold: true),
          ],
        ),
        gap,
        key(Icons.keyboard_arrow_down_rounded, 'Giù', 'giu', hold: true),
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

/// Quello che la tastiera non può mandare: il telecomando scrive come una tastiera senza Maiusc.
const tvKeyboardLimits = 'Arrivano minuscole e senza accenti; : ? ! & _ non arrivano.';

/// La tastiera: quello che si scrive qui va nel campo attivo della TV mentre lo si scrive, e quello
/// che si cancella si cancella anche lì. Un comando alla volta: le lettere scritte mentre uno è in
/// viaggio partono insieme subito dopo. «Invio» lo manda alla TV, «Svuota» pulisce solo qui (per
/// esempio quando sulla TV si passa a un altro campo). Nel foglio del touchpad ([inSheet]) i pulsanti
/// sono più grandi, «Invio» è il principale e, arrivato, chiama [onEntered].
class TvKeyboard extends ConsumerStatefulWidget {
  const TvKeyboard({super.key, required this.enabled, this.inSheet = false, this.onEntered});

  final bool enabled;
  final bool inSheet;
  final VoidCallback? onEntered;

  @override
  ConsumerState<TvKeyboard> createState() => _KeyboardState();
}

class _KeyboardState extends ConsumerState<TvKeyboard> {
  final _field = TextEditingController();

  /// Il testo scritto da qui nel campo della TV (i caratteri senza un tasto sulla TV non ci sono, ma il
  /// server lo sa: per toglierli gli si manda il testo, non quante lettere).
  String _sent = '';
  Future<void>? _sending;

  /// Cresce quando si svuota: un invio in corso non deve cancellare sulla TV quello che c'era.
  int _round = 0;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _changed() {
    _sending ??= _drain().whenComplete(() => _sending = null);
  }

  Future<void> _drain() async {
    final round = _round;
    while (mounted && round == _round && _field.text != _sent) {
      final target = _field.text;
      var same = 0;
      while (same < _sent.length && same < target.length && _sent[same] == target[same]) {
        same++;
      }
      final body = <String, dynamic>{
        if (_sent.length > same) 'togli': _sent.substring(same),
        if (target.length > same) 'testo': target.substring(same),
      };
      final error = await ref.read(tvProvider.notifier).command(body);
      if (!mounted || round != _round) return;
      if (error != null) {
        showToast(context, error, error: true);
        return;
      }
      _sent = target;
    }
  }

  void _clearHere() {
    _round++;
    _field.clear();
    _sent = '';
  }

  Future<void> _enter() async {
    if (_sending case final sending?) await sending;
    if (!mounted) return;
    final error = await ref.read(tvProvider.notifier).command({'tasto': 'invio'});
    if (!mounted) return;
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    _clearHere();
    widget.onEntered?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _field,
          enabled: widget.enabled,
          autofocus: widget.inSheet,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.go,
          onChanged: (_) => _changed(),
          onSubmitted: (_) => _enter(),
          style: c.text(TextScale.md, leading: 1.3, color: c.textBody),
          decoration: const InputDecoration(hintText: 'Scrivi sulla TV'),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            CasaButton(
              label: 'Invio',
              icon: Icons.keyboard_return_rounded,
              kind: widget.inSheet ? ButtonKind.primary : ButtonKind.secondary,
              size: widget.inSheet ? ButtonSize.lg : ButtonSize.md,
              onPressed: widget.enabled ? _enter : null,
            ),
            const SizedBox(width: 8),
            CasaButton(
              label: 'Svuota',
              kind: ButtonKind.ghost,
              size: widget.inSheet ? ButtonSize.lg : ButtonSize.md,
              tooltip: 'Svuota il campo qui, senza cancellare sulla TV',
              onPressed: _clearHere,
            ),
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
              key: const ValueKey('codice-tv'),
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

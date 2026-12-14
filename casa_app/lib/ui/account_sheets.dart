// Impostazioni → Account: i fogli «Cambia nome» e «Cambia password». Controlla e salva casa-server;
// qui ci sono i campi, i controlli che non hanno bisogno del server e i messaggi.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/auth.dart';
import '../theme.dart';
import 'widgets.dart';

/// Apre il foglio del nome; se lo salva, il messaggio in basso.
Future<void> openNameSheet(BuildContext context) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const NameSheet(),
  );
  if (saved == true && context.mounted) showToast(context, 'Nome cambiato');
}

/// Apre il foglio della password; se la cambia, il messaggio in basso.
Future<void> openPasswordSheet(BuildContext context) async {
  final message = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const PasswordSheet(),
  );
  if (message != null && context.mounted) showToast(context, message);
}

class NameSheet extends ConsumerStatefulWidget {
  const NameSheet({super.key});

  @override
  ConsumerState<NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends ConsumerState<NameSheet> {
  late final _name = TextEditingController(text: ref.read(userNameProvider) ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() {
        _busy = true;
        _error = null;
      });
    final auth = ref.read(authServiceProvider);
    try {
      await auth.changeName(_name.text);
      ref.read(userNameProvider.notifier).set(auth.userName);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      title: 'Cambia nome',
      subtitle: 'Il nome del tuo account. Puoi anche lasciarlo vuoto.',
      error: _error,
      busy: _busy,
      onSave: _save,
      fields: [
        _Field(label: 'Nome', controller: _name, autofocus: true, hints: const [AutofillHints.name], onSubmitted: (_) => _save()),
      ],
    );
  }
}

class PasswordSheet extends ConsumerStatefulWidget {
  const PasswordSheet({super.key});

  @override
  ConsumerState<PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends ConsumerState<PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  /// Quello che si vede senza chiedere al server; il resto lo dice casa-server.
  String? _check() {
    if (_current.text.isEmpty || _next.text.isEmpty || _again.text.isEmpty) return 'Compila tutti e tre i campi';
    if (_next.text.length < 8) return 'La nuova password deve avere almeno 8 caratteri';
    if (_next.text != _again.text) return 'Le due password nuove non sono uguali';
    if (_next.text == _current.text) return 'La nuova password è uguale a quella attuale';
    return null;
  }

  Future<void> _save() async {
    if (_busy) return;
    final problem = _check();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
        _busy = true;
        _error = null;
      });
    try {
      final closed = await ref.read(authServiceProvider).changePassword(_current.text, _next.text);
      if (!mounted) return;
      Navigator.of(context).pop(switch (closed) {
        0 => 'Password cambiata',
        1 => 'Password cambiata: scollegato 1 altro dispositivo',
        _ => 'Password cambiata: scollegati $closed altri dispositivi',
      });
    } on AuthFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      title: 'Cambia password',
      subtitle: 'Almeno 8 caratteri. Gli altri telefoni collegati con questo account dovranno entrare di nuovo.',
      error: _error,
      busy: _busy,
      onSave: _save,
      fields: [
        _Field(label: 'Password attuale', controller: _current, obscure: true, autofocus: true, hints: const [AutofillHints.password]),
        _Field(label: 'Nuova password', controller: _next, obscure: true, hints: const [AutofillHints.newPassword]),
        _Field(
          label: 'Ripeti la nuova password',
          controller: _again,
          obscure: true,
          hints: const [AutofillHints.newPassword],
          onSubmitted: (_) => _save(),
        ),
      ],
    );
  }
}

/// Il foglio comune: maniglia, titolo, campi, errore, «Annulla» e «Salva».
class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.error,
    required this.busy,
    required this.onSave,
  });

  final String title, subtitle;
  final List<Widget> fields;
  final String? error;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 14),
            Text(title, style: c.display(TextScale.xl)),
            const SizedBox(height: 2),
            Text(subtitle, style: c.text(TextScale.sm, color: c.caption)),
            const SizedBox(height: 16),
            ...fields,
            if (error != null)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.error_outline_rounded, size: 16, color: c.danger.base)),
                  const SizedBox(width: 6),
                  Expanded(child: Text(error!, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.danger.base))),
                ],
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CasaButton(label: 'Annulla', size: ButtonSize.lg, expand: true, onPressed: busy ? null : () => Navigator.of(context).pop()),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CasaButton(label: 'Salva', kind: ButtonKind.primary, size: ButtonSize.lg, expand: true, busy: busy, onPressed: onSave),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    this.obscure = false,
    this.autofocus = false,
    this.hints = const [],
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final bool obscure, autofocus;
  final List<String> hints;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(label, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            obscureText: obscure,
            autofocus: autofocus,
            autofillHints: hints,
            textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
            onSubmitted: onSubmitted,
            style: c.text(TextScale.md, leading: 1.3, color: c.textBody),
          ),
        ],
      ),
    );
  }
}

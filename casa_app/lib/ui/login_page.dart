// Accesso, nello stile Sistem: la casa vista da fuori con due finestre accese, email, password con
// «mostra», «Ricordami» ed «Entra». Lo stato del modulo è in state/auth.dart.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/auth.dart';
import '../theme.dart';
import 'house_3d.dart';
import 'widgets.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() => ref.read(loginProvider.notifier).signIn(_email.text, _password.text);

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final login = ref.watch(loginProvider);
    final fieldLabel = c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong);
    final field = c.text(TextScale.md, leading: 1.3, color: c.textBody);

    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // a tutta larghezza: chiusa nella colonna del modulo, sul tablet e sul PC il prato
                // finiva ai due lati con un taglio dritto
                SizedBox(
                  height: math.min(360, box.maxHeight * 0.4),
                  child: House3D(
                    camera: HouseCamera.out,
                    lit: 'soggiorno:1,camera-retro:0.62',
                    prepare: const ['soggiorno', 'camera-retro'],
                    background: c.bgApp,
                    dark: c.dark,
                    fit: 0.92,
                    labels: false,
                  ),
                ),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: AutofillGroup(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('Casa', style: c.display(TextScale.x3l)),
                            const SizedBox(height: 8),
                            Text(
                              'Entra con il tuo account di casa per accendere e spegnere le luci, in casa e fuori casa.',
                              style: c.text(TextScale.md, color: c.textMuted),
                            ),
                            const SizedBox(height: 24),
                            Text('Email', style: fieldLabel),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email, AutofillHints.username],
                              textInputAction: TextInputAction.next,
                              style: field,
                            ),
                            const SizedBox(height: 16),
                            Text('Password', style: fieldLabel),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _password,
                              obscureText: !login.showPassword,
                              autofillHints: const [AutofillHints.password],
                              textInputAction: TextInputAction.done,
                              style: field,
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                suffixIcon: Padding(
                                  padding: const EdgeInsets.only(right: 2),
                                  child: CasaIconButton(
                                    icon: login.showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    tooltip: login.showPassword ? 'Nascondi la password' : 'Mostra la password',
                                    onPressed: () => ref.read(loginProvider.notifier).togglePassword(),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Semantics(
                              checked: login.remember,
                              label: 'Ricordami su questo dispositivo',
                              excludeSemantics: true,
                              child: InkWell(
                                onTap: () => ref.read(loginProvider.notifier).toggleRemember(),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: Row(
                                    children: [
                                      CasaCheck(value: login.remember),
                                      const SizedBox(width: 10),
                                      Expanded(child: Text('Ricordami su questo dispositivo', style: c.text(TextScale.base, color: c.textBody))),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (login.error != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 1),
                                    child: Icon(Icons.error_outline_rounded, size: 16, color: c.danger.base),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(login.error!, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.danger.base)),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 24),
                            CasaButton(
                              label: 'Entra',
                              kind: ButtonKind.primary,
                              size: ButtonSize.lg,
                              expand: true,
                              busy: login.busy,
                              onPressed: _submit,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Possono entrare solo gli account autorizzati sul server di casa.',
                              textAlign: TextAlign.center,
                              style: c.text(TextScale.xs, color: c.textMuted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

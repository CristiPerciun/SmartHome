import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'state/auth.dart';
import 'state/settings.dart';
import 'theme.dart';
import 'ui/home_page.dart';
import 'ui/login_page.dart';
import 'ui/system_bars.dart';

void main() {
  runApp(const ProviderScope(child: CasaApp(font: sistemFonts)));
}

/// I caratteri di Sistem da Google Fonts, un file per peso.
String? sistemFonts(CasaFont font, FontWeight weight) => switch (font) {
      CasaFont.display => GoogleFonts.schibstedGrotesk(fontWeight: weight).fontFamily,
      CasaFont.sans => GoogleFonts.ibmPlexSans(fontWeight: weight).fontFamily,
      CasaFont.mono => GoogleFonts.ibmPlexMono(fontWeight: weight).fontFamily,
    };

class CasaApp extends ConsumerWidget {
  const CasaApp({super.key, this.font});

  /// I caratteri; senza, quelli di sistema (nei test).
  final FontFamily? font;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final choice = ref.watch(themeChoiceProvider);
    return MaterialApp(
      title: 'Casa',
      debugShowCheckedModeBanner: false,
      theme: casaTheme(Casa.light(font)),
      darkTheme: casaTheme(Casa.dark(font)),
      themeMode: choice.mode,
      // La barra di stato del telefono (con la Dynamic Island) dello sfondo del tema in uso, e la
      // fine della pagina sopra l'indicatore Home: vedi ui/system_bars.dart.
      builder: (context, child) {
        final dark = switch (choice) {
          ThemeChoice.light => false,
          ThemeChoice.dark => true,
          ThemeChoice.auto => MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        };
        return SystemBarsScope(background: (dark ? Casa.dark() : Casa.light()).bgApp, child: child!);
      },
      home: const AuthGate(),
    );
  }
}

/// L'accesso se non c'è nessuno collegato, altrimenti la casa. Il browser ricorda la sessione.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Chi esce dall'account con una pagina o un foglio aperti sopra la casa deve tornare
    // all'accesso: le pagine sopra si chiudono, altrimenti resterebbero davanti.
    ref.listen(userIdProvider, (previous, next) {
      if (previous?.value != null && next.value == null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });
    return switch (ref.watch(userIdProvider)) {
      AsyncData(value: final String uid) => HomePage(key: ValueKey(uid)),
      AsyncData() || AsyncError() => const LoginPage(),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}

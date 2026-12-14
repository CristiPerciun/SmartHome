// Il design system «Sistem» della proposta 6 (design/Proposte grafiche app SmartHome - 6 · Sistem…):
// i neutri caldi «Nordic Roots», il muschio per quello che è acceso e un colore per ogni stato;
// Schibsted Grotesk per i titoli, IBM Plex Sans per il testo, IBM Plex Mono per i numeri.
// Tema chiaro e scuro, con gli stessi nomi del design (bg-app, surface-card, text-muted, …).
import 'package:flutter/material.dart';

import 'house.dart' show Mood;

/// I tre caratteri di Sistem.
enum CasaFont { display, sans, mono }

/// Dà il nome del carattere per famiglia e peso (Google Fonts ha un file per peso); null: quello di sistema.
typedef FontFamily = String? Function(CasaFont font, FontWeight weight);

/// La scala dei neutri «Nordic Roots»: superfici, testo, bordi e l'azione principale.
abstract final class Neutral {
  static const n000 = Color(0xFFFBFAF8), n050 = Color(0xFFF1EEE9), n100 = Color(0xFFE7E2D9), n150 = Color(0xFFD9D2C6);
  static const n200 = Color(0xFFC8C1B4), n300 = Color(0xFFB3ADA2), n400 = Color(0xFF948E83), n500 = Color(0xFF7A756D);
  static const n600 = Color(0xFF5F5A52), n700 = Color(0xFF463F38), n800 = Color(0xFF2B2A28), n850 = Color(0xFF1F1D1B);
  static const n900 = Color(0xFF141311);
}

/// Un colore di stato: [base] per i pallini e i fondi pieni, [strong] per il testo sul fondo tenue [soft].
@immutable
class Tone {
  const Tone(this.base, this.strong, this.soft);

  final Color base, strong, soft;
}

@immutable
class Casa extends ThemeExtension<Casa> {
  const Casa({
    required this.dark,
    required this.bgApp,
    required this.bgSunken,
    required this.surfaceCard,
    required this.surfaceRaised,
    required this.surfaceInverse,
    required this.surfaceKpi,
    required this.textStrong,
    required this.textBody,
    required this.textMuted,
    required this.textFaint,
    required this.textInverse,
    required this.border,
    required this.borderStrong,
    required this.divider,
    required this.primary,
    required this.primaryHover,
    required this.onPrimary,
    required this.hover,
    required this.press,
    required this.ring,
    required this.trackOff,
    required this.tabsBackground,
    required this.selection,
    required this.ok,
    required this.warn,
    required this.danger,
    required this.info,
    this.fontFamily,
  });

  factory Casa.light([FontFamily? font]) => Casa(
        dark: false,
        bgApp: Neutral.n050,
        bgSunken: Neutral.n100,
        surfaceCard: Neutral.n000,
        surfaceRaised: Neutral.n000,
        surfaceInverse: Neutral.n900,
        surfaceKpi: Neutral.n150,
        textStrong: Neutral.n900,
        textBody: Neutral.n800,
        textMuted: Neutral.n500,
        textFaint: Neutral.n300,
        textInverse: Neutral.n050,
        border: Neutral.n150,
        borderStrong: Neutral.n300,
        divider: Neutral.n100,
        primary: Neutral.n900,
        primaryHover: Neutral.n800,
        onPrimary: Neutral.n050,
        hover: const Color(0x0D141311),
        press: const Color(0x17141311),
        ring: const Color(0x4D141311),
        trackOff: Neutral.n200,
        tabsBackground: Neutral.n100,
        selection: Neutral.n150,
        ok: const Tone(Color(0xFF3F7D57), Color(0xFF2A5E3E), Color(0xFFDEEDE3)),
        warn: const Tone(Color(0xFFC4881F), Color(0xFF8A5A0C), Color(0xFFF7E9C9)),
        danger: const Tone(Color(0xFFC0492F), Color(0xFF8E2C20), Color(0xFFF8DFD8)),
        info: const Tone(Color(0xFF2E7091), Color(0xFF22566F), Color(0xFFDBEAF2)),
        fontFamily: font,
      );

  factory Casa.dark([FontFamily? font]) => Casa(
        dark: true,
        bgApp: Neutral.n900,
        bgSunken: Neutral.n900,
        surfaceCard: Neutral.n850,
        surfaceRaised: Neutral.n800,
        surfaceInverse: Neutral.n050,
        surfaceKpi: Neutral.n800,
        textStrong: Neutral.n050,
        textBody: Neutral.n100,
        textMuted: Neutral.n400,
        textFaint: Neutral.n600,
        textInverse: Neutral.n900,
        border: Neutral.n800,
        borderStrong: Neutral.n600,
        divider: Neutral.n800,
        primary: Neutral.n050,
        primaryHover: Neutral.n000,
        onPrimary: Neutral.n900,
        hover: const Color(0x12F1EEE9),
        press: const Color(0x1FF1EEE9),
        ring: const Color(0x59F1EEE9),
        trackOff: Neutral.n700,
        // nel design, sul tema scuro le schede a tutta larghezza stanno sul fondo delle carte
        tabsBackground: Neutral.n850,
        selection: Neutral.n700,
        ok: const Tone(Color(0xFF6FBE90), Color(0xFF95D6AF), Color(0xFF1C3327)),
        warn: const Tone(Color(0xFFE0A94B), Color(0xFFEDC073), Color(0xFF392C14)),
        danger: const Tone(Color(0xFFDE6A52), Color(0xFFEE8A74), Color(0xFF3E211B)),
        info: const Tone(Color(0xFF6FB3D6), Color(0xFF96C9E4), Color(0xFF1A2F3B)),
        fontFamily: font,
      );

  final bool dark;

  /// Fondo della pagina, fondo incassato (schede, riquadri delle icone), carte, superfici in rilievo
  /// (campi, scheda scelta, fogli), il messaggio scuro in basso, i riquadri dei numeri.
  final Color bgApp, bgSunken, surfaceCard, surfaceRaised, surfaceInverse, surfaceKpi;

  final Color textStrong, textBody, textMuted, textFaint, textInverse;

  final Color border, borderStrong, divider;

  /// L'azione principale: grafite sul chiaro, quasi bianca sullo scuro.
  final Color primary, primaryHover, onPrimary;

  /// Il fondo dei pulsanti chiari sotto il puntatore e alla pressione; il contorno del fuoco.
  final Color hover, press, ring;

  /// L'interruttore spento.
  final Color trackOff;

  /// Il fondo delle schede (Sala, Cucina, …).
  final Color tabsBackground;

  /// Il testo selezionato.
  final Color selection;

  final Tone ok, warn, danger, info;

  final FontFamily? fontFamily;

  /// Il testo secondario piccolo (date, didascalie, la seconda riga): text-muted sul chiaro non arriva
  /// a 4,5:1 sul fondo della pagina, quindi lì si usa un grado più scuro della scala.
  Color get caption => dark ? textMuted : Neutral.n600;

  Tone tone(Mood mood) => switch (mood) {
        Mood.ok => ok,
        Mood.warn => warn,
        Mood.danger => danger,
        Mood.info => info,
        Mood.neutral => Tone(textBody, textBody, bgSunken),
      };

  /// Ombre calde e leggere: carte, superfici in rilievo, fogli e messaggi.
  List<BoxShadow> get shadow1 => const [BoxShadow(color: Color(0x0D141311), blurRadius: 2, offset: Offset(0, 1))];
  List<BoxShadow> get shadow2 => const [BoxShadow(color: Color(0x12141311), blurRadius: 8, offset: Offset(0, 2))];
  List<BoxShadow> get shadow3 => const [BoxShadow(color: Color(0x21141311), blurRadius: 28, offset: Offset(0, 10))];

  /// Un testo di Sistem: dimensione in punti, interlinea come rapporto (1,5 il testo, 1,1 i titoli).
  TextStyle text(
    double size, {
    double leading = 1.5,
    FontWeight weight = FontWeight.w400,
    Color? color,
    CasaFont font = CasaFont.sans,
    double spacing = 0,
  }) =>
      TextStyle(
        fontFamily: fontFamily?.call(font, weight),
        fontSize: size,
        height: leading,
        leadingDistribution: TextLeadingDistribution.even,
        fontWeight: weight,
        letterSpacing: spacing,
        color: color ?? textBody,
      );

  /// I titoli: Schibsted Grotesk, interlinea stretta e lettere un po' più vicine (-0,02 em; -0,01 i nomi delle carte).
  TextStyle display(double size, {FontWeight weight = FontWeight.w700, Color? color, double leading = 1.1, double tracking = -0.02}) =>
      text(size, leading: leading, weight: weight, color: color ?? textStrong, font: CasaFont.display, spacing: tracking * size);

  /// I numeri: IBM Plex Mono.
  TextStyle mono(double size, {FontWeight weight = FontWeight.w500, Color? color, double leading = 1.1, double spacing = 0}) =>
      text(size, leading: leading, weight: weight, color: color ?? textStrong, font: CasaFont.mono, spacing: spacing);

  static Casa of(BuildContext context) => Theme.of(context).extension<Casa>()!;

  @override
  Casa copyWith() => this;

  @override
  Casa lerp(Casa? other, double t) => other == null || t < 0.5 ? this : other;
}

/// La scala dei testi di Sistem, in punti.
abstract final class TextScale {
  static const xs = 12.0, sm = 13.0, base = 14.0, md = 16.0, lg = 18.0, xl = 22.0, x2l = 28.0, x3l = 36.0, display = 64.0;
}

ThemeData casaTheme(Casa c) {
  final brightness = c.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    brightness: brightness,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.ok.base,
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      surface: c.bgApp,
      onSurface: c.textBody,
      onSurfaceVariant: c.textMuted,
      outline: c.borderStrong,
      outlineVariant: c.border,
      error: c.danger.base,
    ),
    scaffoldBackgroundColor: c.bgApp,
    // niente onde: i pulsanti di Sistem cambiano solo il fondo, sotto il puntatore e alla pressione
    splashFactory: NoSplash.splashFactory,
    hoverColor: c.hover,
    highlightColor: c.press,
    focusColor: c.ring,
  );
  final regular = c.fontFamily?.call(CasaFont.sans, FontWeight.w400);
  final field = OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: c.borderStrong));
  return base.copyWith(
    extensions: [c],
    textTheme: base.textTheme.apply(fontFamily: regular, bodyColor: c.textBody, displayColor: c.textStrong),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.textStrong, selectionColor: c.selection),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.fromLTRB(20, 0, 20, 16),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceRaised,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      hintStyle: c.text(TextScale.md, color: c.textFaint),
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(borderSide: BorderSide(color: c.textStrong, width: 1.5)),
      errorBorder: field.copyWith(borderSide: BorderSide(color: c.danger.base)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary, linearTrackColor: c.bgSunken),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: c.surfaceInverse, borderRadius: BorderRadius.circular(4)),
      textStyle: c.text(TextScale.xs, color: c.textInverse),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      waitDuration: const Duration(milliseconds: 400),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
    ),
    dividerColor: c.divider,
    iconTheme: IconThemeData(color: c.textBody),
  );
}

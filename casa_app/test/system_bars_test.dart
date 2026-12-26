// Le barre del telefono attorno all'app installata: la barra di stato (con la Dynamic Island) dello
// sfondo del tema in uso, anche cambiandolo con l'app aperta; la fine della Casa, la barra delle schede,
// sopra l'indicatore Home; e web/index.html con gli stessi colori del tema e senza black-translucent.
import 'dart:io';

import 'package:casa_app/main.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/state/settings.dart';
import 'package:casa_app/theme.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/system_bars.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Le barre di un iPhone finto: ricorda i colori dati alla pagina; gli spazi li decide il test.
class FakeSystemBars implements SystemBars {
  final painted = <Color>[];

  @override
  final ValueNotifier<EdgeInsets> insets = ValueNotifier(EdgeInsets.zero);

  @override
  void paint(Color background) => painted.add(background);
}

String cssHex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

void main() {
  final light = Casa.light().bgApp, dark = Casa.dark().bgApp;
  const phone = Size(430, 932); // iPhone con la Dynamic Island, in punti

  Future<FakeSystemBars> pumpCasa(WidgetTester tester, {PrefsStore? prefs}) async {
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final bars = FakeSystemBars();
    await tester.pumpWidget(ProviderScope(
      overrides: [...fakes(FakeServer(), prefs: prefs), systemBarsProvider.overrideWithValue(bars)],
      child: const CasaApp(),
    ));
    await tester.pumpAndSettle();
    return bars;
  }

  testWidgets('la barra di stato prende lo sfondo del tema scelto, anche cambiandolo con l\'app aperta', (tester) async {
    final bars = await pumpCasa(tester, prefs: MemoryPrefsStore({ThemeChoiceNotifier.key: 'scuro'}));
    expect(bars.painted.last, dark);

    // il tema sta nel menu laterale che apre il profilo in alto
    await tester.tap(find.byTooltip('Profilo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Passa al tema chiaro'));
    await tester.pumpAndSettle();
    expect(bars.painted.last, light);

    await tester.tap(find.byTooltip('Passa al tema scuro'));
    await tester.pumpAndSettle();
    expect(bars.painted.last, dark);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('con «Automatico» segue il telefono, anche quando passa da scuro a chiaro', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final bars = await pumpCasa(tester, prefs: MemoryPrefsStore({ThemeChoiceNotifier.key: 'automatico'}));
    expect(bars.painted.last, dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(bars.painted.last, light);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la fine della Casa, la barra delle schede, resta sopra l\'indicatore Home', (tester) async {
    final bars = await pumpCasa(tester);
    double bottom() => tester.getBottomLeft(find.byType(FloorBar)).dy;
    // le carte stanno subito sopra la barra, che sta ferma in fondo
    expect(tester.getTopLeft(find.byType(FloorBar)).dy, greaterThan(tester.getBottomLeft(find.text('Luci accese')).dy));
    expect(bottom(), phone.height); // senza indicatore arriva in fondo

    bars.insets.value = const EdgeInsets.only(bottom: 34);
    await tester.pumpAndSettle();
    expect(bottom(), phone.height - 34); // sale quanto l'indicatore
    await tester.pumpWidget(const SizedBox());
  });

  test('withSystemBars: gli spazi vanno nel MediaQuery; con la tastiera aperta quello in basso è già coperto', () {
    const insets = EdgeInsets.only(bottom: 34, left: 59);
    expect(withSystemBars(const MediaQueryData(), insets).padding, insets);
    expect(withSystemBars(const MediaQueryData(), insets).viewPadding, insets);

    final typing = withSystemBars(const MediaQueryData(viewInsets: EdgeInsets.only(bottom: 300)), insets);
    expect(typing.viewPadding, insets);
    expect(typing.padding, const EdgeInsets.only(left: 59));

    const none = MediaQueryData(padding: EdgeInsets.only(top: 1));
    expect(withSystemBars(none, EdgeInsets.zero), same(none));
  });

  test('web/index.html: l\'app lasciata aperta sa la sua versione, e la build da pubblicare gliela scrive', () {
    final html = File('web/index.html').readAsStringSync(), build = File('tool/pages.sh').readAsStringSync();
    expect('name="casa-versione" content="prova"'.allMatches(html).length, 1);
    expect(html, contains("fetch('./', { cache: 'no-store' })"));
    expect(build, contains('casa-versione')); // se cambia il nome di qua, cambia anche di là
  });

  test('web/index.html: i colori del tema prima che parta l\'app (scuro senza una scelta), e niente black-translucent', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains("var bg = dark ? '${cssHex(dark)}' : '${cssHex(light)}';"));
    expect(html, contains(':root { --casa-bg: ${cssHex(dark)}; }'));
    expect(html, contains('<meta name="theme-color" content="${cssHex(dark)}">'));
    expect(html, contains('html, body { margin: 0; background-color: var(--casa-bg); }'));
    expect(html, contains("localStorage.getItem('${ThemeChoiceNotifier.key}')"));
    expect(html, contains("choice === 'automatico'")); // come il telefono
    expect(html, contains(": choice !== 'chiaro';")); // altrimenti scuro, anche senza una scelta
    expect(html, isNot(contains('name="apple-mobile-web-app-status-bar-style"')));
    // l'animazione d'avvio prende il tema dallo script e se ne va al primo fotogramma di Flutter
    expect(html, contains("setAttribute('data-casa-tema', dark ? 'scuro' : 'chiaro')"));
    expect(html, contains("addEventListener('flutter-first-frame', via)"));
    final splash = html.substring(html.indexOf('<div id="casa-avvio"'), html.indexOf('<script>', html.indexOf('<div id="casa-avvio"')));
    expect(splash.replaceAll(RegExp('<[^>]*>'), '').trim(), isEmpty); // solo il disegno, nessuna scritta
    // la schermata d'avvio di Android e la barra dell'app installata: lo stesso scuro
    final manifest = File('web/manifest.json').readAsStringSync();
    expect(manifest, contains('"background_color": "${cssHex(dark)}"'));
    expect(manifest, contains('"theme_color": "${cssHex(dark)}"'));
  });
}

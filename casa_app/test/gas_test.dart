// Il gas: la carta nella scheda Casa e la sua pagina (la versione A delle bozze «Gas · consumi e contratto»):
// il verdetto contro la soglia, il ritmo, il mese giorno per giorno, l'anno, il costo degli scenari; NeN che
// non risponde, il termostato fermo, un server senza NeN. I numeri sono di un contratto inventato.
import 'package:casa_app/models.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/gas.dart';
import 'package:casa_app/ui/heating_page.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// I testi di una schermata, anche quelli fatti di pezzi di stile diverso.
Finder says(String text) => find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == text);

/// La pagina del gas, aperta dalla carta nella scheda Casa.
Future<FakeServer> openPage(WidgetTester tester, Map<String, dynamic> gas, {Size size = const Size(430, 2600)}) async {
  screen(tester, size);
  final server = FakeServer(heating: FakeServer.calore(), gas: gas);
  await tester.pumpWidget(app(server, const HomePage()));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byType(GasTile));
  await tester.tap(find.byType(GasTile));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('il gas dal JSON vero del server: il contratto, i mesi, i giorni, i costi', () {
    final g = GasState.fromJson(FakeServer.consumi());
    expect((g.configured, g.read, g.thermostat, g.threshold, g.used, g.projected, g.verdict), (true, true, 'ok', 520.0, 176.0, 511.4, 'linea'));
    expect((g.start, g.end), (DateTime(2026, 5), DateTime(2027, 4, 30)));
    expect(g.months.map((m) => m.source), [...List.filled(6, 'nen'), 'nen_stima', 'app', ...List.filled(4, 'previsione')]);
    expect((g.current!.month, g.current!.soFar, g.current!.smc), ('2026-12', 40.0, 92.7));
    expect((g.days[12].kind, g.days[13].kind, g.days[14].kind), ('stima', 'oggi', 'previsione'));
    expect((g.yesterday, g.yesterdayHours), (3.74, 6.18));
    expect(g.costs, {'mattina': 0.38, 'sera': 0.95, 'weekend': 2.85, 'base': 0.97});
    expect(GasState.fromJson(const {'configured': false}).configured, isFalse);
  });

  test('cosa vuol dire il verdetto, in parole', () {
    String advice(Map<String, dynamic> change) => gasAdvice(GasState.fromJson({...FakeServer.consumi(), ...change}));
    expect(advice(const {}), 'Al ritmo degli ultimi giorni a fine aprile arrivi a circa 511 Smc su 520. Gli scenari vanno bene così.');
    expect(advice(const {'previsti': 450.0, 'verdetto': 'margine'}),
        'Al ritmo degli ultimi giorni a fine aprile arrivi a circa 450 Smc: ne avanzano circa 70. Puoi permetterti un grado in più.');
    expect(advice(const {'previsti': 540.0, 'verdetto': 'ridurre'}),
        'Al ritmo degli ultimi giorni a fine aprile arriveresti a circa 540 Smc, 20 oltre la soglia: un grado in meno su tutti gli scenari basta per rientrare.');
    expect(advice(const {'previsti': 600.0, 'verdetto': 'ridurre'}), contains('80 oltre la soglia: per rientrare servono circa 3 gradi in meno'));
    // finché non ci sono ore di caldaia contate: i numeri, senza consigli
    expect(advice(const {'ritmo': null}),
        'Al ritmo degli ultimi mesi a fine aprile arrivi a circa 511 Smc su 520, vicino alla soglia. È una prima stima, dai soli mesi di NeN.');
    expect(advice(const {'ritmo': null, 'previsti': 400.0, 'verdetto': 'margine'}), contains('circa 400 Smc su 520, 120 sotto la soglia. È una prima stima'));
    expect(advice(const {'ritmo': null, 'previsti': 600.0, 'verdetto': 'ridurre'}), contains('circa 600 Smc su 520, 80 oltre la soglia. È una prima stima'));
    expect(advice(const {'soglia': null, 'previsti': null, 'verdetto': null}), startsWith('NeN non dice la soglia'));
  });

  testWidgets('la carta «Gas» solo nella scheda Casa, e solo se il server ha NeN', (tester) async {
    screen(tester, const Size(430, 1600));
    final server = FakeServer(heating: FakeServer.calore(), gas: FakeServer.consumi());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(find.text('In linea'), findsOneWidget);
    expect(says('176 / 520'), findsOneWidget);
    expect(find.text('ad aprile circa 511'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(GasTile)).dy, greaterThan(tester.getBottomLeft(find.text('Riscaldamento')).dy)); // sotto il riscaldamento

    await tester.tap(find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == 'Primo'));
    await tester.pumpAndSettle();
    expect(find.byType(GasTile), findsNothing); // con le stanze no
    await tester.pumpWidget(const SizedBox());

    // casa-server senza l'account di NeN: niente carta
    await tester.pumpWidget(app(FakeServer(heating: FakeServer.calore()), const HomePage()));
    await tester.pumpAndSettle();
    expect(find.byType(GasTile), findsNothing);
    expect(find.text('Riscaldamento'), findsOneWidget);
  });

  testWidgets('la pagina: verdetto, ritmo, mese, anno e costo degli scenari; il tasto per cambiarli', (tester) async {
    final server = await openPage(tester, FakeServer.consumi());
    expect(find.text('Contratto NeN · dal 1° maggio al 30 aprile'), findsOneWidget);
    for (final text in [
      'In linea', 'Previsti a fine aprile', '511', '/ 520 Smc', 'Il ritmo di dicembre', 'Per stare in 520, a dicembre: 3,0 al giorno',
      'Il mese in corso · dicembre', '14 oggi', 'Ieri la caldaia è stata accesa 6 h 11 min: circa 3,7 Smc.', 'L’anno del contratto',
      'Maggio–ottobre letti da NeN, novembre stimato da NeN, dicembre stimato dall’app, da gennaio la previsione.',
      'Quanto costano gli scenari', 'Nelle altre ore', 'Restano circa 9 Smc di margine: tieni gli scenari come sono.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    for (final text in ['176 usati · 344 restano', 'Fino a oggi 40,0 Smc', 'Previsti circa 93 a fine mese', 'Mattina · 21,0°', 'Base · 17,0°']) {
      expect(says(text), findsOneWidget, reason: text);
    }
    for (final cost in ['≈ 0,4', '≈ 1,0', '≈ 2,9']) {
      expect(find.text(cost), findsWidgets, reason: cost);
    }
    expect(find.textContaining('potenza media della caldaia 6,0 kW, da tarare su un mese di NeN'), findsOneWidget);

    await tester.tap(find.text('Cambia gli scenari nel riscaldamento'));
    await tester.pumpAndSettle();
    expect(find.byType(HeatingPage), findsOneWidget);
    expect(server.calls, contains('GET gas'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('le barre si vedono: 31 giorni e 12 mesi, larghe e alte quanto devono', (tester) async {
    await openPage(tester, FakeServer.consumi());
    final bars = find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_BarPainter');
    final sizes = [for (final e in bars.evaluate()) e.size!];
    expect(sizes.length, 31 + 13 + 4); // il mese in corso ne ha due, una sull'altra; quattro sono nella legenda
    expect(sizes.where((s) => s.width < 4 || s.height < 3), isEmpty);
    final months = sizes.skip(31).take(13).toList();
    expect(months.every((s) => s.width > 15), isTrue, reason: '$months');
    // gennaio (previsti 100) più alto di luglio (7)
    expect(months[9].height, greaterThan(months[2].height * 5));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tirando giù rilegge NeN; se NeN non risponde lo dice e tiene i numeri', (tester) async {
    final server = await openPage(tester, FakeServer.consumi(), size: const Size(430, 900));
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1200);
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST gas/aggiorna'));

    server.gasError = 'NeN non risponde';
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1200);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('NeN non risponde'), findsOneWidget);
    expect(find.text('511'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('prima lettura di NeN: in arrivo, o l\'errore; il termostato fermo e i costi che mancano', (tester) async {
    await openPage(tester, {'configured': true, 'read': false, 'error': null, 'read_at': null, 'termostato': 'ok'});
    expect(find.text('Leggo i consumi da NeN…'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await openPage(tester, {'configured': true, 'read': false, 'error': 'NeN rifiuta email o password', 'read_at': null, 'termostato': 'ok'});
    expect(find.text('NeN rifiuta email o password'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    final gas = FakeServer.consumi();
    (gas['stima'] as Map<String, dynamic>)['anno_prima'] = true;
    await openPage(tester, {...gas, 'termostato': 'ok', 'ritmo': null});
    expect(find.text('Il ritmo arriva dopo cinque giorni interi di ore di caldaia contate.'), findsOneWidget);
    expect(find.textContaining('per metà il tuo anno scorso'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await openPage(tester, {...FakeServer.consumi(), 'termostato': 'fermo', 'ritmo': null, 'ieri': null, 'scenari': <dynamic>[], 'usati_completi': false});
    expect(find.textContaining('Il termostato non si legge'), findsOneWidget);
    expect(find.textContaining('I costi arrivano dopo cinque giorni'), findsOneWidget);
    expect(says('circa 176 usati · 344 restano'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sotto le barre del mese «oggi» sta sotto la sua, e non copre il primo né l\'ultimo giorno', (tester) async {
    for (final day in [1, 2, 4, 14, 26, 29, 31]) {
      final gas = FakeServer.consumi();
      final days = (gas['giorni'] as List<dynamic>).cast<Map<String, dynamic>>();
      final now = days.firstWhere((d) => d['tipo'] == 'oggi');
      gas['giorni'] = [for (final (i, d) in days.indexed) i + 1 == day ? {...now, 'giorno': d['giorno']} : {...d, 'tipo': i + 1 < day ? 'stima' : 'previsione', 'smc': 3.0}];
      await openPage(tester, gas, size: const Size(390, 2600));
      final label = tester.getRect(find.text('$day oggi'));
      if (day == 14) expect((find.text('1').evaluate().length, find.text('31').evaluate().length), (1, 1));
      if (day == 1) expect(find.text('1'), findsNothing);
      if (day == 31) expect(find.text('31'), findsNothing);
      for (final other in ['1', '31']) {
        if (find.text(other).evaluate().isNotEmpty) expect(tester.getRect(find.text(other)).overlaps(label), isFalse, reason: 'giorno $day e $other');
      }
      expect(label.left >= 30 && label.right <= 390 - 34, isTrue, reason: 'giorno $day: $label'); // dentro la carta
      await tester.pumpWidget(const SizedBox());
    }
  });

  // il carattere dei test è largo quasi il doppio di quello vero: a 320 punti vale come i caratteri molto grandi
  for (final (size, scale) in [(const Size(320, 640), 1.0), (const Size(390, 844), 1.3), (const Size(1280, 800), 1.0)]) {
    testWidgets('ci sta tutto a ${size.width.toInt()} punti con i caratteri a $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPage(tester, {...FakeServer.consumi(), 'previsti': 1240.0, 'verdetto': 'ridurre'}, size: size);
      final page = find.byType(ListView);
      for (var i = 0; i < 8; i++) {
        await tester.drag(page, Offset(0, -size.height / 2));
        await tester.pumpAndSettle();
      }
      expect(find.text('Cambia gli scenari nel riscaldamento'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

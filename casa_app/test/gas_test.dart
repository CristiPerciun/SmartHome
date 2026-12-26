// Il gas: la carta nella scheda del primo piano e la sua pagina: per quanto si può ancora scaldare, il verdetto contro
// la soglia, il ritmo, la prova con gli Smc di ogni scenario, il mese giorno per giorno, l'anno; NeN che non risponde,
// il termostato fermo, un server senza NeN. I numeri sono di un contratto inventato.
import 'package:casa_app/models.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/gas.dart';
import 'package:casa_app/ui/heating.dart';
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

/// La scheda di un piano, dalla barra in basso.
Future<void> showFloor(WidgetTester tester, String label) async {
  await tester.tap(find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == label));
  await tester.pumpAndSettle();
}

/// La pagina del gas, aperta dalla carta nella scheda del primo piano.
Future<FakeServer> openPage(WidgetTester tester, Map<String, dynamic> gas, {Size size = const Size(430, 3400)}) async {
  screen(tester, size);
  final server = FakeServer(heating: FakeServer.calore(), gas: gas);
  await tester.pumpWidget(app(server, const HomePage()));
  await tester.pumpAndSettle();
  await showFloor(tester, 'Primo');
  await tester.ensureVisible(find.byType(GasTile));
  await tester.tap(find.byType(GasTile));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('il gas dal JSON vero del server: il contratto, i mesi, i giorni, i costi', () {
    final g = GasState.fromJson(FakeServer.consumi());
    expect((g.configured, g.read, g.thermostat, g.threshold, g.used, g.projected, g.verdict), (true, true, 'ok', 520.0, 176.0, 508.0, 'linea'));
    expect((g.start, g.end), (DateTime(2026, 5), DateTime(2027, 4, 30)));
    expect(g.months.map((m) => m.source), [...List.filled(6, 'nen'), 'nen_stima', 'app', ...List.filled(4, 'previsione')]);
    expect((g.current!.month, g.current!.soFar, g.current!.smc), ('2026-12', 40.0, 92.1));
    expect((g.days[12].kind, g.days[13].kind, g.days[14].kind), ('stima', 'oggi', 'previsione'));
    expect((g.yesterday, g.yesterdayHours), (3.74, 6.18));
    expect(g.costs, {'mattina': 0.38, 'sera': 0.95, 'weekend': 2.85, 'base': 0.97});
    final t = g.time!;
    expect((t.today.left, t.today.used, t.week.left, t.month.left, t.total.left), (179, 86, 2020, 5293, 32874));
    expect((t.week.until, t.month.until, t.total.until), (DateTime(2026, 12, 20), DateTime(2026, 12, 31), DateTime(2027, 4, 30)));
    expect((t.days.length, t.days.first, t.counted, t.weather), (7, (day: DateTime(2026, 12, 14), minutes: 265, outside: 5.2), true, true));
    expect(g.shares.map((s) => (s.id, s.smc, s.chosen)), [('mattina', 8.7, false), ('sera', 21.8, false), ('weekend', 22.8, false), ('base', 30.1, false)]);
    expect(GasState.fromJson(const {'configured': false}).configured, isFalse);
    // senza soglia, o con un casa-server di prima: niente tempo, e il resto c'è lo stesso
    expect(GasState.fromJson({...FakeServer.consumi(), 'tempo': null, 'simulazione': null}).time, isNull);
  });

  test('cosa vuol dire il verdetto, in parole', () {
    String advice(Map<String, dynamic> change) => gasAdvice(GasState.fromJson({...FakeServer.consumi(), ...change}));
    expect(advice(const {}), 'Al ritmo degli ultimi giorni a fine aprile arrivi a circa 508 Smc su 520. Gli scenari vanno bene così.');
    expect(advice(const {'previsti': 450.0, 'verdetto': 'margine'}),
        'Al ritmo degli ultimi giorni a fine aprile arrivi a circa 450 Smc: ne avanzano circa 70. Puoi permetterti un grado in più.');
    expect(advice(const {'previsti': 540.0, 'verdetto': 'ridurre'}),
        'Al ritmo degli ultimi giorni a fine aprile arriveresti a circa 540 Smc, 20 oltre la soglia: un grado in meno su tutti gli scenari basta per rientrare.');
    expect(advice(const {'previsti': 600.0, 'verdetto': 'ridurre'}), contains('80 oltre la soglia: per rientrare servono circa 3 gradi in meno'));
    // finché non ci sono ore di caldaia contate: i numeri, senza consigli
    expect(advice(const {'ritmo': null}),
        'Al ritmo degli ultimi mesi a fine aprile arrivi a circa 508 Smc su 520, vicino alla soglia. È una prima stima, dai soli mesi di NeN.');
    expect(advice(const {'ritmo': null, 'previsti': 400.0, 'verdetto': 'margine'}), contains('circa 400 Smc su 520, 120 sotto la soglia. È una prima stima'));
    expect(advice(const {'ritmo': null, 'previsti': 600.0, 'verdetto': 'ridurre'}), contains('circa 600 Smc su 520, 80 oltre la soglia. È una prima stima'));
    expect(advice(const {'soglia': null, 'previsti': null, 'verdetto': null}), startsWith('NeN non dice la soglia'));
  });

  testWidgets('la carta «Gas» solo nel primo piano, sotto il termostato, e solo se il server ha NeN', (tester) async {
    screen(tester, const Size(430, 1600));
    final server = FakeServer(heating: FakeServer.calore(), gas: FakeServer.consumi());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(find.byType(GasTile), findsNothing); // nella Casa no: lì c'è il riscaldamento con il suo tempo
    await showFloor(tester, 'Primo');
    expect(find.text('In linea'), findsOneWidget);
    expect(says('176 / 520'), findsOneWidget);
    expect(find.text('ad aprile circa 508'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(GasTile)).dy, greaterThan(tester.getBottomLeft(find.byType(ThermostatRow)).dy));
    for (final other in ['Terra', 'Secondo']) {
      await showFloor(tester, other);
      expect(find.byType(GasTile), findsNothing);
    }
    await tester.pumpWidget(const SizedBox());

    // casa-server senza l'account di NeN: niente carta
    await tester.pumpWidget(app(FakeServer(heating: FakeServer.calore()), const HomePage()));
    await tester.pumpAndSettle();
    expect(find.text('Riscaldamento'), findsOneWidget);
    expect(find.textContaining('accenderlo'), findsNothing);
    await showFloor(tester, 'Primo');
    expect(find.byType(GasTile), findsNothing);
  });

  testWidgets('la carta «Riscaldamento» in Casa dice per quanto si può accendere oggi, nel mese e in tutto', (tester) async {
    Future<FakeServer> open(Map<String, dynamic> gas) async {
      screen(tester, const Size(430, 1600));
      final server = FakeServer(heating: FakeServer.calore(), gas: gas);
      await tester.pumpWidget(app(server, const HomePage()));
      await tester.pumpAndSettle();
      return server;
    }

    Map<String, dynamic> with_(Map<String, int> today, {int? month, int? total}) {
      final gas = FakeServer.consumi(), time = {...gas['tempo'] as Map<String, dynamic>};
      time['oggi'] = {...time['oggi'] as Map<String, dynamic>, ...today};
      if (month != null) time['mese'] = {...time['mese'] as Map<String, dynamic>, 'restano': month};
      if (total != null) time['anno'] = {...time['anno'] as Map<String, dynamic>, 'restano': total};
      return {...gas, 'tempo': time};
    }

    await open(FakeServer.consumi());
    for (final text in [
      'Oggi puoi accenderlo ancora per', '2 h 59 min', 'Budget di dicembre, fino al 31', '88 h 13 min', 'In tutto, fino al 30 aprile', '548 h',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    await tester.tap(find.text('88 h 13 min')); // tutta la carta apre il riscaldamento
    await tester.pumpAndSettle();
    expect(find.byType(HeatingPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await open(with_({'restano': 45, 'usati': 0}));
    expect(find.text('Oggi puoi accenderlo per'), findsOneWidget);
    expect(find.text('45 min'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await open(with_({'restano': -35, 'usati': 300}, month: 100, total: 9000));
    expect(find.text('Oggi più della sua parte'), findsOneWidget);
    expect(find.text('35 min in più'), findsOneWidget);
    expect(find.text('1 h 40 min'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    await open(with_({'restano': -35, 'usati': 35}, month: -35, total: -35)); // la soglia è già superata
    expect(find.text('finito'), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la pagina: il tempo, i prossimi giorni, verdetto, ritmo, mese e anno; il tasto per cambiare gli scenari', (tester) async {
    final server = await openPage(tester, FakeServer.consumi());
    expect(find.text('Contratto NeN · dal 1° maggio al 30 aprile'), findsOneWidget);
    for (final text in [
      'Oggi puoi accendere il riscaldamento ancora per', '2 h 59 min', 'Questa settimana', 'fino a domenica 20', '33 h 40 min', '19,1 Smc',
      'fino al 31', '88 h 13 min', '49,9 Smc', 'In tutto', 'fino al 30 aprile', '548 h', '310 Smc',
      'I prossimi giorni', 'Più fa freddo fuori, più tempo tocca a quel giorno.', '4h25', '5h01', 'Oggi', 'Dom', '5°', '0°',
      'In linea', 'Previsti a fine aprile', '508', '/ 520 Smc', 'Il ritmo di dicembre', 'Per stare in 520, a dicembre: 3,0 al giorno',
      'Il mese in corso · dicembre', '14 oggi', 'Ieri la caldaia è stata accesa 6 h 11 min: circa 3,7 Smc.', 'L’anno del contratto',
      'Maggio–ottobre letti da NeN, novembre stimato da NeN, dicembre stimato dall’app, da gennaio la previsione.',
      'Quanto gas a ogni scenario', 'Gli Smc in un mese freddo come dicembre. È una prova: il termostato non cambia.', 'Nelle altre ore',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    for (final text in [
      '1 h 26 min già fatti oggi, su 4 h 25 min', '176 usati · 344 restano', 'Fino a oggi 40,0 Smc', 'Previsti circa 92 a fine mese', 'Mattina · 21°', 'Base · 17°',
    ]) {
      expect(says(text), findsOneWidget, reason: text);
    }
    // il tempo viene prima di tutto il resto
    expect(tester.getTopLeft(find.text('In tutto')).dy, lessThan(tester.getTopLeft(find.text('In linea')).dy));
    expect(find.textContaining('potenza media della caldaia 6,0 kW, da tarare su un mese di NeN'), findsOneWidget);

    await tester.tap(find.text('Cambia gli scenari nel riscaldamento'));
    await tester.pumpAndSettle();
    expect(find.byType(HeatingPage), findsOneWidget);
    expect(server.calls, contains('GET gas'));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la prova: gli Smc di ogni scenario si trascinano o si scrivono, dicono dove si arriva e restano sul server', (tester) async {
    final server = await openPage(tester, FakeServer.consumi());
    // la proposta: 83,4 Smc al mese in tutto, ne starebbero 87,9
    expect(says('83,4 / 87,9'), findsOneWidget);
    expect(find.text('Ci sta nel contratto'), findsOneWidget);
    expect(find.text('Così a fine aprile arrivi a circa 504 Smc su 520: ne avanzano 16. Sono 147 h di caldaia in un mese, 4 h 45 min al giorno.'), findsOneWidget);
    expect(find.text('1 h 40 min di caldaia al giorno, su 5 h'), findsOneWidget); // la sera: 21,8 Smc in 23 giorni
    expect(find.text('Torna alla proposta'), findsNothing);

    Finder field(String id) => find.descendant(of: find.byKey(ValueKey('quota-$id')), matching: find.byType(TextField));
    Finder slider(String id) => find.descendant(of: find.byKey(ValueKey('quota-$id')), matching: find.byType(Slider));

    // scritto a mano, con la virgola
    await tester.ensureVisible(field('sera'));
    await tester.enterText(field('sera'), '40,5');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(server.simulated, [{'sera': 40.5}]);
    expect(says('102,1 / 87,9'), findsOneWidget);
    expect(find.text('Troppo per il contratto'), findsOneWidget);
    expect(find.textContaining('a circa 570 Smc su 520: 50 di troppo.'), findsOneWidget);
    expect(find.text('3 h 07 min di caldaia al giorno, su 5 h · ora ne usa 21,8'), findsOneWidget);

    // trascinato: il conto cambia mentre si muove, e parte quando si lascia
    final knob = await tester.startGesture(tester.getCenter(slider('base')));
    await knob.moveBy(const Offset(-120, 0));
    await tester.pump();
    expect(server.simulated.length, 1);
    expect(says('102,1 / 87,9'), findsNothing);
    await knob.up();
    await tester.pumpAndSettle();
    expect(server.simulated.length, 2);
    final base = server.simulated.last['base'] as num;
    expect((base * 2) % 1, 0); // a mezzo Smc
    expect(base, lessThan(45));

    // più di sempre accesa non si può; un testo che non è un numero torna com'era
    await tester.enterText(field('mattina'), '900');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(server.simulated.last, {'mattina': 26.0});
    await tester.enterText(field('mattina'), '..');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(server.simulated.length, 3);
    expect(tester.widget<TextField>(field('mattina')).controller!.text, '26,0');

    await tester.ensureVisible(find.text('Torna alla proposta'));
    await tester.tap(find.text('Torna alla proposta'));
    await tester.pumpAndSettle();
    expect(server.simulated.last, {'mattina': null, 'sera': null, 'weekend': null, 'base': null});
    expect(says('83,4 / 87,9'), findsOneWidget);
    expect(find.text('Torna alla proposta'), findsNothing);

    // il server non la salva: lo dice, e il numero torna quello di prima
    server.gasError = 'Il Raspberry non riesce a scrivere la simulazione del gas sulla scheda';
    await tester.enterText(field('sera'), '12');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('non riesce a scrivere'), findsOneWidget);
    expect(says('83,4 / 87,9'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('d\'estate, senza soglia o con un server di prima: la pagina resta senza tempo e senza prova', (tester) async {
    await openPage(tester, {...FakeServer.consumi(), 'tempo': null, 'simulazione': <dynamic>[]});
    expect(find.textContaining('Oggi puoi accendere'), findsNothing);
    expect(find.text('Quanto gas a ogni scenario'), findsNothing);
    expect(find.text('Cambia gli scenari nel riscaldamento'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());

    final gas = FakeServer.consumi(), time = {...gas['tempo'] as Map<String, dynamic>, 'volte': null, 'massimo_mese': null, 'meteo': false, 'contato': false};
    time['giorni'] = [for (final d in time['giorni'] as List<dynamic>) {...d as Map<String, dynamic>, 'minuti': 0, 'fuori': null}];
    time['oggi'] = {'restano': 0, 'usati': 0, 'smc': 0.0, 'fino': '2026-12-14'};
    await openPage(tester, {...gas, 'tempo': time, 'simulazione': <dynamic>[]});
    expect(says('circa 0 min di caldaia fatti oggi'), findsOneWidget);
    expect(find.text('Le temperature previste non ci sono: vale il freddo medio del mese.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('le barre si vedono: la settimana, 31 giorni e 12 mesi, larghe e alte quanto devono', (tester) async {
    await openPage(tester, FakeServer.consumi());
    final bars = find.byWidgetPredicate((w) => w is CustomPaint && '${w.painter.runtimeType}' == '_BarPainter');
    final sizes = [for (final e in bars.evaluate()) e.size!];
    expect(sizes.length, 7 + 31 + 13 + 4); // il mese in corso ne ha due, una sull'altra; quattro sono nella legenda
    expect(sizes.where((s) => s.width < 4 || s.height < 3), isEmpty);
    final week = sizes.take(7).toList();
    expect(week.every((s) => s.width > 35), isTrue, reason: '$week');
    expect(week.last.height, 84); // domenica, il giorno più freddo
    final months = sizes.skip(7 + 31).take(13).toList();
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
    expect(says('circa 176 usati · 344 restano'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sotto le barre del mese «oggi» sta sotto la sua, e non copre il primo né l\'ultimo giorno', (tester) async {
    for (final day in [1, 2, 4, 14, 26, 29, 31]) {
      final gas = FakeServer.consumi();
      final days = (gas['giorni'] as List<dynamic>).cast<Map<String, dynamic>>();
      final now = days.firstWhere((d) => d['tipo'] == 'oggi');
      gas['giorni'] = [for (final (i, d) in days.indexed) i + 1 == day ? {...now, 'giorno': d['giorno']} : {...d, 'tipo': i + 1 < day ? 'stima' : 'previsione', 'smc': 3.0}];
      await openPage(tester, gas, size: const Size(390, 3400));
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
      var seen = false;
      for (var i = 0; i < 16; i++) {
        await tester.drag(page, Offset(0, -size.height / 2));
        await tester.pumpAndSettle();
        seen = seen || find.text('Cambia gli scenari nel riscaldamento').evaluate().isNotEmpty;
      }
      expect(seen, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

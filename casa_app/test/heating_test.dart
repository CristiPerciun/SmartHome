// Il riscaldamento con il server finto: la carta «Riscaldamento» nella scheda Casa, la riga del
// termostato nel Primo piano con − e +, la pagina del riscaldamento (la tavola O5: i modi, la
// settimana con gli scenari a colori, «Quando esco di casa», la temperatura di base), il foglio di uno
// scenario (la O6: giorni e ore, o «Esco di casa», con il riepilogo e l'avviso delle sovrapposizioni),
// «Esco di casa» ed «Entro in casa» che mettono in pausa e riprendono la settimana, e il termostato
// che non si collega.
import 'dart:async';

import 'package:casa_app/models.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/heating.dart';
import 'package:casa_app/ui/heating_page.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/scenario_page.dart';
import 'package:casa_app/ui/week_chart.dart';
import 'package:casa_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == label));
  await tester.pumpAndSettle();
}

Finder byTooltip(String text) => find.byTooltip(text);

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).first);
  await tester.pumpAndSettle();
}

Future<void> tapTooltip(WidgetTester tester, String text, {int times = 1}) async {
  await tester.ensureVisible(byTooltip(text).first);
  await tester.pumpAndSettle();
  for (var i = 0; i < times; i++) {
    await tester.tap(byTooltip(text).first);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Il riscaldamento di [FakeServer.calore] cambiato: modo del termostato, pausa di «Esco di casa».
Map<String, dynamic> calore({String? mode, Map<String, dynamic>? away}) {
  final h = FakeServer.calore();
  final t = (h['thermostats'] as List<dynamic>).first as Map<String, dynamic>;
  if (mode != null) t['mode'] = mode;
  if (away != null) h['fuori'] = away;
  return h;
}

/// La pagina del riscaldamento aperta dall'icona della carta nella scheda Casa.
Future<FakeServer> openPage(WidgetTester tester, {Map<String, dynamic>? heating}) async {
  screen(tester, const Size(430, 2400));
  final server = FakeServer(heating: heating ?? FakeServer.calore());
  await tester.pumpWidget(app(server, const HomePage()));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(HeatingIconButton));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('il riscaldamento dal JSON vero del server: la settimana, la base, lo scenario per uscire', () {
    final h = HeatingState.fromJson(FakeServer.calore());
    final t = h.main!;
    expect((h.configured, h.read, t.name, t.temperature, t.setpoint, t.mode, t.heating), (true, true, 'Calore', 20.5, 21.0, 'manual', true));
    expect((t.ageMinutes, t.stale, t.pending, t.updateMinutes, t.antifreeze), (4, false, false, 5, 5.0));
    expect((h.base, h.away), (17.0, null));
    expect(h.timed.map((s) => (s.name, s.days.join(','), s.from, s.to, s.temperature, s.color)), [
      ('Mattina', '1,2,3,4,5', 390, 510, 21.0, 0),
      ('Sera', '1,2,3,4,5', 1050, 1350, 21.0, 1),
      ('Weekend', '6,7', 480, 1380, 20.0, 2),
    ]);
    expect((h.leaveScenario!.name, h.leaveScenario!.temperature), ('Fuori casa', 16.0));

    // cosa vale, e quando cambia
    expect(h.scheduledAt(1, 7 * 60)?.name, 'Mattina');
    expect(h.scheduledAt(1, 10 * 60), isNull);
    expect(h.scheduledAt(6, 10 * 60)?.name, 'Weekend');
    expect(h.nextChange(1, 10 * 60)?.$1, 1050);
    expect(h.nextChange(1, 10 * 60)?.$2?.name, 'Sera');
    expect(h.nextChange(1, 18 * 60), (1350, null));
    expect(h.nextChange(6, 23 * 60 + 30), isNull);

    // il corpo per il server
    expect(h.timed.first.toJson(),
        {'nome': 'Mattina', 'icona': 'caffe', 'temperatura': 21.0, 'quando': 'orari', 'giorni': [1, 2, 3, 4, 5], 'dalle': '06:30', 'alle': '08:30'});
    expect(h.leaveScenario!.toJson(), {'nome': 'Fuori casa', 'icona': 'esco', 'temperatura': 16.0, 'quando': 'esco'});
  });

  test('le frasi: i giorni, il riepilogo dello scenario e com\'è adesso', () {
    expect([for (final d in [[1, 2, 3, 4, 5], [6, 7], [1, 2, 3, 4, 5, 6, 7], [1, 3], [1, 2, 3, 4, 5, 6], <int>[]]) daysText(d)],
        ['Lun–Ven', 'Sab e Dom', 'Tutti i giorni', 'Lun, Mer', 'Lun–Sab', 'Nessun giorno']);
    expect([for (final d in [[1, 2, 3, 4, 5], [6, 7], [4, 5, 6, 7], [4, 1], [7]]) daysSentence(d)],
        ['Dal lunedì al venerdì', 'Il sabato e la domenica', 'Dal giovedì alla domenica', 'Il lunedì e il giovedì', 'La domenica']);

    expect(scenarioSummary(leave: false, days: [1, 2, 3, 4, 5], from: 750, to: 840, temperature: 20, base: 17),
        'Dal lunedì al venerdì, dalle 12:30 alle 14:00, il termostato scalda a 20,0°. Fuori dagli scenari vale la temperatura di base, 17,0°.');
    expect(scenarioSummary(leave: false, days: [6], from: 0, to: 1440, temperature: null, base: 17),
        "Il sabato, dalle 00:00 alle 24:00, il termostato resta spento (solo l'antigelo). Fuori dagli scenari vale la temperatura di base, 17,0°.");
    expect(scenarioSummary(leave: true, days: const [], from: 0, to: 0, temperature: 16, base: 17),
        'Quando tocchi «Esco di casa», la settimana va in pausa e il termostato scalda a 16,0°, finché non tocchi «Entro in casa».');

    final auto = HeatingState.fromJson(calore(mode: 'auto'));
    expect(heatingStatus(auto, DateTime(2026, 12, 14, 10)),
        'Automatico: segue la settimana. Ora la temperatura di base, 17,0°; alle 17:30 parte «Sera».');
    expect(heatingStatus(auto, DateTime(2026, 12, 14, 7)), 'Automatico: segue la settimana. Ora «Mattina», 21,0° fino alle 08:30.');
    expect(heatingStatus(auto, DateTime(2026, 12, 14, 23)), 'Automatico: segue la settimana. Ora la temperatura di base, 17,0°.');
    expect(heatingStatus(HeatingState.fromJson(FakeServer.calore()), testNow()), 'Manuale: 21,0° finché non cambi. La settimana è in pausa.');
    final away = HeatingState.fromJson(calore(away: {'scenario': 'fuori', 'nome': 'Fuori casa', 'dal': 1765702800}));
    expect(heatingStatus(away, testNow()), 'Sei fuori casa: «Fuori casa», 21,0°, finché non tocchi «Entro in casa». La settimana è in pausa.');
    expect(heatingStatus(away, testNow(), sending: true),
        'Sei fuori casa: «Fuori casa», 21,0°, finché non tocchi «Entro in casa». Il termostato lo riceve entro 5 minuti.');
  });

  testWidgets('«Riscaldamento» largo nella scheda Casa; il termostato nel Primo piano, con − e +', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(heating: FakeServer.calore());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();

    expect(find.text('Riscaldamento'), findsOneWidget);
    expect(find.text('Manuale · 21,0°'), findsOneWidget);
    expect(find.text('20,5°'), findsOneWidget);

    await tapTab(tester, 'Primo');
    expect(find.text('Riscaldamento'), findsNothing); // la carta sta solo nella scheda Casa
    expect(find.text('Termostato'), findsOneWidget);
    expect(find.text('Ora 20,5° · scalda'), findsOneWidget);

    // due tocchi su +: si vede subito 22, parte un comando solo poco dopo l'ultimo tocco
    await tester.ensureVisible(byTooltip('Alza la temperatura voluta'));
    await tester.tap(byTooltip('Alza la temperatura voluta'));
    await tester.pump();
    await tester.tap(byTooltip('Alza la temperatura voluta'));
    await tester.pump();
    expect(find.text('22,0°'), findsOneWidget);
    expect(find.text('In attesa · entro 5 min'), findsOneWidget);
    expect(server.calls.where((c) => c == 'POST termostato'), isEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato'], {'temperatura': 22.0});
    expect(server.calls.where((c) => c == 'POST termostato').length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('da 18,9° messi sul termostato, − e + vanno ai mezzi gradi: si vede quello che parte', (tester) async {
    screen(tester, const Size(430, 1400));
    // sul termostato la temperatura si mette a decimi di grado, e l'umidità il 1C.91 non la manda
    final h = FakeServer.calore();
    ((h['thermostats'] as List<dynamic>).first as Map<String, dynamic>)
        .addAll({'name': 'Termostato', 'temperature': 18.6, 'humidity': null, 'setpoint': 18.9, 'mode': 'manual', 'battery': 67});
    final server = FakeServer(heating: h);
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Primo');
    expect(find.text('Ora 18,6° · scalda'), findsOneWidget);
    expect(find.text('18,9°'), findsOneWidget);

    await tapTooltip(tester, 'Alza la temperatura voluta');
    expect(find.text('19,5°'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato'], {'temperatura': 19.5});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la carta «Riscaldamento» si tocca dappertutto: ogni punto apre la pagina', (tester) async {
    screen(tester, const Size(430, 1400));
    await tester.pumpWidget(app(FakeServer(heating: FakeServer.calore()), const HomePage()));
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byType(HeatingTile));
    // l'icona, il nome, lo spazio vuoto in mezzo, la temperatura, e appena dentro i quattro angoli
    final points = {
      'icona': tester.getCenter(find.descendant(of: find.byType(HeatingTile), matching: find.byType(HeatingIconButton))),
      'nome': tester.getCenter(find.text('Riscaldamento')),
      'temperatura': tester.getCenter(find.text('20,5°')),
      'centro': card.center,
      'in alto a sinistra': card.topLeft + const Offset(5, 5),
      'in alto a destra': card.topRight + const Offset(-5, 5),
      'in basso a sinistra': card.bottomLeft + const Offset(5, -5),
      'in basso a destra': card.bottomRight + const Offset(-5, -5),
    };
    for (final MapEntry(key: name, value: point) in points.entries) {
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(find.byType(HeatingPage), findsOneWidget, reason: name);
      await tester.tap(byTooltip('Torna alla casa'));
      await tester.pumpAndSettle();
      expect(find.byType(HeatingPage), findsNothing, reason: name);
    }
    // per chi usa la voce del telefono è un pulsante solo
    expect(tester.getSemantics(find.byType(HeatingTile)), isSemantics(isButton: true, label: 'Riscaldamento: adesso 20,5°, Manuale · 21,0°', hasTapAction: true));
    await tester.pumpWidget(const SizedBox());
  });

  Finder scenarioSwitch(String name) => find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Scenario «$name»');
  bool isOn(WidgetTester tester, String name) => tester.widget<CasaSwitch>(scenarioSwitch(name)).value;
  List<WeekBand> bands(WidgetTester tester) => tester.widget<WeekChart>(find.byType(WeekChart)).bands;

  testWidgets('ogni scenario ha il suo interruttore: spento resta nell\'elenco ma esce dalla settimana', (tester) async {
    final server = await openPage(tester, heating: calore(mode: 'auto'));
    expect([for (final s in ['Mattina', 'Sera', 'Weekend', 'Fuori casa']) isOn(tester, s)], [true, true, true, true]);
    expect(bands(tester).length, 3);

    await tester.tap(scenarioSwitch('Mattina'));
    await tester.pump();
    expect((isOn(tester, 'Mattina'), bands(tester).length), (false, 2)); // subito, prima della risposta
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato/scenari/mattina/attivo'], {'attivo': false});
    expect((isOn(tester, 'Mattina'), isOn(tester, 'Sera')), (false, true));
    expect(find.text('Lun–Ven · 06:30–08:30'), findsOneWidget); // giorni e ore restano

    for (final s in ['Sera', 'Weekend']) {
      await tester.tap(scenarioSwitch(s));
      await tester.pumpAndSettle();
    }
    expect(find.text('Scenari tutti spenti: tutta la settimana vale la temperatura di base, 17,0°.'), findsOneWidget);

    await tester.tap(scenarioSwitch('Mattina'));
    await tester.pumpAndSettle();
    expect((isOn(tester, 'Mattina'), bands(tester).length), (true, 1));

    await tester.tap(scenarioSwitch('Fuori casa'));
    await tester.pumpAndSettle();
    expect(find.text('Con lo scenario spento, uscendo il riscaldamento non cambia.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('due tocchi di fila sull\'interruttore: vale l\'ultimo, e non torna indietro nel frattempo', (tester) async {
    final server = await openPage(tester, heating: calore(mode: 'auto'));
    final first = server.hold = Completer<void>();
    await tester.tap(scenarioSwitch('Sera'));
    await tester.pump();
    expect(isOn(tester, 'Sera'), isFalse);
    final second = server.hold = Completer<void>();
    await tester.tap(scenarioSwitch('Weekend')); // e intanto un altro scenario
    await tester.pump();
    first.complete();
    await tester.pump(const Duration(milliseconds: 50));
    expect((isOn(tester, 'Sera'), isOn(tester, 'Weekend')), (false, false)); // la prima risposta non riaccende il secondo
    server.hold = null;
    await tester.tap(scenarioSwitch('Sera'));
    await tester.pump(const Duration(milliseconds: 50));
    expect((isOn(tester, 'Sera'), isOn(tester, 'Weekend')), (true, false)); // né la terza, arrivata prima della seconda
    second.complete();
    await tester.pumpAndSettle();
    expect((isOn(tester, 'Sera'), isOn(tester, 'Weekend')), (true, false));
    expect(server.calls.where((c) => c.endsWith('/attivo')).toList(),
        ['POST termostato/scenari/sera/attivo', 'POST termostato/scenari/weekend/attivo', 'POST termostato/scenari/sera/attivo']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('se il termostato non prende il cambio, l\'interruttore e la temperatura tornano com\'erano', (tester) async {
    final server = await openPage(tester, heating: calore(mode: 'auto'));
    server.heatingError = 'Il cloud di Finder non risponde. Riprova tra poco.';
    server.hold = Completer<void>();
    await tester.tap(scenarioSwitch('Sera'));
    await tester.pump();
    expect(isOn(tester, 'Sera'), isFalse); // in viaggio: si vede già quello che si è chiesto
    server.hold!.complete();
    await tester.pumpAndSettle();
    expect((isOn(tester, 'Sera'), bands(tester).length), (true, 3));
    expect(find.text('Il cloud di Finder non risponde. Riprova tra poco.'), findsOneWidget);

    // anche la temperatura a mano e quella di base: prima restava quella chiesta, come se fosse andata
    await tapTooltip(tester, 'Alza la temperatura di base');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('17,0°'), findsWidgets);
    await tapText(tester, 'Spento');
    expect(find.textContaining('Automatico: segue la settimana.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la pagina: i modi, la settimana con gli scenari, «Quando esco di casa», la temperatura di base', (tester) async {
    final server = await openPage(tester);
    expect(server.calls, contains('POST termostato/aggiorna')); // la pagina rilegge subito il cloud
    expect(find.text('Primo piano · Calore · aggiornato 4 min fa'), findsOneWidget);
    expect(find.text('Manuale: 21,0° finché non cambi. La settimana è in pausa.'), findsOneWidget);
    expect(find.text('In pausa: riparte con «Automatico».'), findsOneWidget);
    for (final text in [
      'Come deve scaldare', 'Segue la settimana qui sotto', 'La settimana', 'Mattina', 'Lun–Ven · 06:30–08:30', 'Sera', 'Lun–Ven · 17:30–22:30',
      'Weekend', 'Sab e Dom · 08:00–23:00', 'Nuovo scenario', 'Quando esco di casa', 'Fuori casa · 16°',
      'Parte con «Esco di casa» · finché non rientri', 'Temperatura di base', '17,0°',
    ]) {
      expect(find.text(text), findsWidgets, reason: text);
    }

    // la temperatura di base: si vede subito, parte poco dopo l'ultimo tocco
    await tapTooltip(tester, 'Alza la temperatura di base', times: 2);
    expect(find.text('18,0°'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato/base'], {'temperatura': 18.0});
    expect(server.calls.where((c) => c == 'POST termostato/base').length, 1);

    // «Torna in automatico», poi la settimana non è più in pausa
    await tapText(tester, 'Torna in automatico');
    expect(server.bodies['POST termostato'], {'modo': 'auto'});
    expect(find.text('Ogni colore è uno scenario. Il termostato la segue da solo, anche a telefono spento.'), findsOneWidget);
    expect(find.text('Torna in automatico'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nuovo scenario: giorni e ore sulla settimana, il riepilogo, l\'avviso se si sovrappone, «Salva scenario»', (tester) async {
    final server = await openPage(tester);
    await tapText(tester, 'Nuovo scenario');
    expect(find.text('Quando parte'), findsOneWidget);
    expect(find.text('Dal lunedì al venerdì, dalle 07:00 alle 09:00, il termostato scalda a 20,0°. Fuori dagli scenari vale la temperatura di base, 17,0°.'),
        findsOneWidget);
    // dalle 7 alle 9 dei giorni di lavoro tocca «Mattina»
    expect(find.text('Si sovrappone a «Mattina» (06:30–08:30): nelle ore in comune vale questo scenario.'), findsOneWidget);

    await tapText(tester, 'Salva scenario');
    expect(find.text('Dai un nome allo scenario'), findsOneWidget); // senza nome non parte niente
    expect(server.calls, isNot(contains('POST termostato/scenari')));

    // dalle 12:30 alle 14:00: prima la fine, poi l'inizio
    await tapTooltip(tester, 'Fine 30 minuti dopo', times: 10);
    await tapTooltip(tester, 'Inizio 30 minuti dopo', times: 11);
    expect(find.text('12:30'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    expect(find.textContaining('Si sovrappone'), findsNothing);
    await tapTooltip(tester, 'Abbassa la temperatura dello scenario');
    await tester.enterText(find.byType(TextField), 'Pranzo');
    await tester.ensureVisible(find.byIcon(Icons.restaurant_rounded));
    await tester.tap(find.byIcon(Icons.restaurant_rounded));
    await tester.pump();

    // i giorni: «Sab e Dom», poi a mano il lunedì
    await tapText(tester, 'Sab e Dom');
    expect(find.text('Si sovrappone a «Weekend» (08:00–23:00): nelle ore in comune vale questo scenario.'), findsOneWidget);
    await tapText(tester, 'Lun–Ven');
    expect(
      find.text('Dal lunedì al venerdì, dalle 12:30 alle 14:00, il termostato scalda a 19,5°. Fuori dagli scenari vale la temperatura di base, 17,0°.'),
      findsOneWidget,
    );

    await tapText(tester, 'Salva scenario');
    expect(server.bodies['POST termostato/scenari'], {
      'nome': 'Pranzo',
      'icona': 'cena',
      'temperatura': 19.5,
      'quando': 'orari',
      'giorni': [1, 2, 3, 4, 5],
      'dalle': '12:30',
      'alle': '14:00',
    });
    expect(find.text('«Pranzo» è nella settimana: il termostato la riceve entro 5 min'), findsOneWidget);
    expect(find.text('Come deve scaldare'), findsOneWidget); // di nuovo sulla pagina del riscaldamento
    expect(find.text('Lun–Ven · 12:30–14:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('lo scenario di «Esco di casa», da cambiare; uno scenario da togliere; il cloud che non prende', (tester) async {
    final server = await openPage(tester);
    await tapTooltip(tester, 'Modifica «Fuori casa»');
    expect(find.text('Modifica scenario'), findsOneWidget);
    expect(find.text('Quando tocchi «Esco di casa», la settimana va in pausa e il termostato scalda a 16,0°, finché non tocchi «Entro in casa».'),
        findsOneWidget);
    expect(find.text('Giorni'), findsNothing); // niente giorni né ore: parte con «Esco di casa»
    await tapTooltip(tester, 'Abbassa la temperatura dello scenario');
    await tapText(tester, 'Salva modifiche');
    expect(server.bodies['PATCH termostato/scenari/fuori'], {'nome': 'Fuori casa', 'icona': 'esco', 'temperatura': 15.5, 'quando': 'esco'});
    expect(find.text('Fuori casa · 15,5°'), findsOneWidget);

    // togliere chiede un secondo tocco
    await tapTooltip(tester, 'Modifica «Weekend»');
    await tapText(tester, 'Togli lo scenario');
    expect(server.calls, isNot(contains('DELETE termostato/scenari/weekend')));
    await tapText(tester, 'Tocca di nuovo per togliere');
    expect(server.calls, contains('DELETE termostato/scenari/weekend'));
    expect(find.text('«Weekend» tolto'), findsOneWidget);
    expect(find.text('Sab e Dom · 08:00–23:00'), findsNothing);

    // il cloud di Finder non prende la settimana: lo scenario non si salva e il foglio resta aperto
    server.heatingError = 'Il cloud di Finder non risponde';
    await tapText(tester, 'Nuovo scenario');
    await tester.enterText(find.byType(TextField), 'Notte');
    await tapText(tester, 'Salva scenario');
    expect(find.text('Il cloud di Finder non risponde'), findsOneWidget);
    expect(find.text('Quando parte'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Esco di casa» mette in pausa la settimana, «Entro in casa» la fa ripartire', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(heating: calore(mode: 'auto'));
    await tester.pumpWidget(app(server, const HomePage(), prefs: MemoryPrefsStore({'casa.entro': 'a4cf12000001/0'})));
    await tester.pumpAndSettle();
    expect(find.text('Automatico · 21,0°'), findsOneWidget);

    Finder action(String label) => find.byWidgetPredicate((w) => w is ActionTile && w.label == label);
    await tester.tap(action('Esco di casa'));
    await tester.pumpAndSettle();
    expect(find.text('Spente 2 luci · riscaldamento «Fuori casa»'), findsOneWidget);
    expect(find.text('In attesa · entro 5 min'), findsOneWidget); // la carta si è riletta: il termostato lo prende al collegamento

    // il termostato si collega e lo prende
    ((server.heating!['thermostats'] as List<dynamic>).first as Map<String, dynamic>)['pending'] = false;
    await tester.tap(find.byType(HeatingIconButton));
    await tester.pumpAndSettle();
    expect(find.text('Sei fuori casa: «Fuori casa», 16,0°, finché non tocchi «Entro in casa». La settimana è in pausa.'), findsOneWidget);
    expect(find.text('Attivo adesso · finché non tocchi «Entro in casa»'), findsOneWidget);
    expect(find.text('In pausa: riparte con «Automatico» o con «Entro in casa».'), findsOneWidget);
    expect(find.text('Torna in automatico'), findsNothing);
    await tester.tap(byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(find.text('Fuori casa · 16,0°'), findsOneWidget);

    await tester.tap(action('Entro in casa'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST termostato/rientro'));
    expect(find.textContaining('· riscaldamento ripreso'), findsOneWidget);
    expect(find.text('In attesa · entro 5 min'), findsOneWidget);

    // una seconda volta non c'è niente da riprendere (lo dice il server: la pausa può venire da un altro telefono)
    await tester.pump(const Duration(seconds: 5)); // il messaggio di prima se ne va
    await tester.tap(action('Entro in casa'));
    await tester.pumpAndSettle();
    expect(server.calls.where((c) => c == 'POST termostato/rientro').length, 2);
    expect(find.textContaining('riscaldamento'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('termostato che non si collega: lo dicono la carta, la riga e la pagina; − e + spenti', (tester) async {
    screen(tester, const Size(430, 1400));
    final h = FakeServer.calore();
    final t = (h['thermostats'] as List<dynamic>).first as Map<String, dynamic>;
    t.addAll({'stale': true, 'last_update': '2026-05-27T21:14:22', 'age_minutes': 289000, 'temperature': 25.8});
    final server = FakeServer(heating: h);
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(find.text('Fermo dal 27 maggio'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);

    await tapTab(tester, 'Primo');
    expect(find.text('Fermo dal 27 maggio'), findsOneWidget);
    final plus = tester.widget<CasaIconButton>(find.byWidgetPredicate((w) => w is CasaIconButton && w.tooltip == 'Alza la temperatura voluta'));
    expect(plus.onPressed, isNull);
    await tester.tap(find.byType(HeatingIconButton));
    await tester.pumpAndSettle();
    expect(find.textContaining('Il termostato non si collega dal 27 maggio'), findsOneWidget);
    expect(find.text('Ultima temperatura ricevuta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('senza termostato sul server niente carta e niente riga', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(); // GET termostato: 404
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(server.calls, contains('GET termostato'));
    expect(find.text('Riscaldamento'), findsNothing);
    await tapTab(tester, 'Primo');
    expect(find.text('Termostato'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TV: lo switch va subito dove lo porti, «Si accende…» con la rotellina finché la TV non conferma', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv())..tvSlow = true;
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Secondo');
    final tvSwitch = find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Accendi o spegni la TV');
    await tester.ensureVisible(tvSwitch);
    await tester.tap(tvSwitch);
    await tester.pump();
    await tester.pump();
    expect(server.bodies['POST tv'], {'on': true});
    expect(tester.widget<CasaSwitch>(tvSwitch).value, isTrue); // va subito dove l'hai portato
    expect(find.text('Sala · Si accende…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 1)); // la lettura dopo: la TV dice di essere accesa
    await tester.pumpAndSettle();
    expect(find.text('Sala · Accesa'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.widget<CasaSwitch>(tvSwitch).value, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}

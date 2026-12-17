// Il riscaldamento con il server finto: la carta «Riscaldamento» nella scheda Casa, la riga del
// termostato nel Primo piano con − e +, l'icona che apre la pagina del riscaldamento nelle due
// versioni da provare (A · tutto in vista, B · una scelta sola), il foglio per creare uno scenario
// con il riepilogo e «Salva e attiva adesso», e il termostato che non si collega.
import 'package:casa_app/models.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/theme.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/heating.dart';
import 'package:casa_app/ui/heating_page.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/scenario_page.dart';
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

/// La pagina del riscaldamento aperta dall'icona della carta nella scheda Casa.
Future<FakeServer> openPage(WidgetTester tester, {String layout = 'a'}) async {
  screen(tester, const Size(430, 1400));
  final server = FakeServer(heating: FakeServer.calore());
  await tester.pumpWidget(app(server, const HomePage(), prefs: MemoryPrefsStore({'casa.riscaldamento.pagina': layout})));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(HeatingIconButton));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('il riscaldamento dal JSON vero del server', () {
    final h = HeatingState.fromJson(FakeServer.calore());
    final t = h.main!;
    expect((h.configured, h.read, t.name, t.temperature, t.setpoint, t.mode, t.heating), (true, true, 'Calore', 20.5, 21.0, 'manual', true));
    expect((t.ageMinutes, t.stale, t.pending, t.updateMinutes, t.antifreeze), (4, false, false, 3, 5.0));
    expect(t.program.length, 7);
    expect(t.program.first.segments.map((s) => (s.from, s.to, s.temperature)), [(0, 390, 17.0), (390, 1350, 21.0), (1350, 1440, 17.0)]);
    expect(h.scenarios.map((s) => (s.name, s.temperature, durationText(s.duration))),
        [('Comfort', 21.0, 'sempre'), ('Notte', 18.0, 'fino alle 07:00'), ('Fuori casa', 16.0, 'sempre'), ('Vacanza', null, '7 giorni')]);
  });

  test('il riepilogo di uno scenario dice cosa farà', () {
    expect(scenarioSummary(temperature: 21.5, duration: const ScenarioDuration('ore', hours: 2)),
        'Quando lo attivi, il termostato scalda fino a 21,5° per 2 ore, poi torna in automatico.');
    expect(scenarioSummary(temperature: null, duration: const ScenarioDuration('ore', hours: 168), withLeave: true),
        "Quando lo attivi, il termostato spegne il riscaldamento (resta solo l'antigelo) per 7 giorni, poi torna in automatico. "
        'Si attiva da solo anche con «Esco di casa».');
    expect(scenarioSummary(temperature: 18, duration: const ScenarioDuration('sempre')),
        'Quando lo attivi, il termostato scalda fino a 18,0° finché non scegli altro.');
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
    expect(find.text('In attesa · entro 3 min'), findsOneWidget);
    expect(server.calls.where((c) => c == 'POST termostato'), isEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato'], {'temperatura': 22.0});
    expect(server.calls.where((c) => c == 'POST termostato').length, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('A · tutto in vista: i modi spiegati, gli scenari con «Attiva» e «Termina», «Torna in automatico»', (tester) async {
    final server = await openPage(tester);
    expect(server.calls, contains('POST termostato/aggiorna')); // la pagina rilegge subito il cloud
    expect(find.text('Primo piano · Calore · aggiornato 4 min fa'), findsOneWidget);
    expect(find.text('Manuale: 21,0° finché non cambi.'), findsOneWidget);
    for (final text in ['Come deve scaldare', 'Automatico', 'Segue il programma della settimana', 'Manuale', 'Spento', 'Scenari', 'Crea uno scenario']) {
      expect(find.text(text), findsWidgets, reason: text);
    }
    expect(find.text('Attiva'), findsNWidgets(4));

    // «Attiva» sulla riga di «Notte»
    final notte = find.ancestor(of: find.text('Notte'), matching: find.byType(ScenarioRow));
    await tester.ensureVisible(notte);
    await tester.tap(find.descendant(of: notte, matching: find.text('Attiva')));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST termostato/scenari/notte/usa'));
    expect(find.text('«Notte» attivato: il termostato lo riceve entro 3 min'), findsOneWidget);
    expect(find.descendant(of: notte, matching: find.text('Termina')), findsOneWidget);

    // «Torna in automatico»
    await tapText(tester, 'Torna in automatico');
    expect(server.bodies['POST termostato'], {'modo': 'auto'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('B · una scelta sola: una scelta parte con un tocco, la temperatura a mano con «Usa»', (tester) async {
    final server = await openPage(tester, layout: 'b');
    expect(find.text('Cosa deve fare il riscaldamento'), findsOneWidget);
    expect(find.text('Nuovo scenario'), findsOneWidget);
    await tapText(tester, 'Vacanza');
    expect(server.calls, contains('POST termostato/scenari/vacanza/usa'));
    await tapText(tester, 'Automatico');
    expect(server.bodies['POST termostato'], {'modo': 'auto'});

    await tester.ensureVisible(byTooltip('Alza la temperatura a mano'));
    await tester.tap(byTooltip('Alza la temperatura a mano'));
    await tester.pump();
    expect(server.calls.where((c) => c == 'POST termostato').length, 1); // solo «Automatico»: − e + non mandano niente
    await tapText(tester, 'Usa');
    expect(server.bodies['POST termostato'], {'temperatura': 21.5});

    // dalla versione A alla B e ritorno, in alto
    await tester.ensureVisible(find.text('A · Tutto in vista'));
    await tester.tap(find.text('A · Tutto in vista'));
    await tester.pumpAndSettle();
    expect(find.text('Come deve scaldare'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('crea uno scenario: il riepilogo dice cosa farà, «Salva e attiva adesso» lo salva e lo usa', (tester) async {
    final server = await openPage(tester);
    await tapText(tester, 'Crea uno scenario');
    expect(find.text('Quando lo attivi, il termostato scalda fino a 20,0° finché non scegli altro.'), findsOneWidget);
    // la durata scelta si legge: testo del colore che sta sul pieno, le altre del testo normale
    expect(tester.widget<Text>(find.text('Finché non cambio')).style!.color, Casa.light().onPrimary);
    expect(tester.widget<Text>(find.text('Per 2 ore')).style!.color, Casa.light().textStrong);

    await tapText(tester, 'Salva e attiva adesso');
    expect(find.text('Dai un nome allo scenario'), findsOneWidget); // senza nome non parte niente
    expect(server.calls, isNot(contains('POST termostato/scenari')));

    await tester.enterText(find.byType(TextField), 'Cena con amici');
    await tester.tap(byTooltip('Alza la temperatura dello scenario'));
    await tester.tap(byTooltip('Alza la temperatura dello scenario'));
    await tester.pump();
    await tapText(tester, 'Per 2 ore');
    await tapText(tester, 'Quando tocco «Esco di casa»');
    expect(find.text('Cena con amici'), findsWidgets);
    expect(
      find.text('Quando lo attivi, il termostato scalda fino a 21,0° per 2 ore, poi torna in automatico. Si attiva da solo anche con «Esco di casa».'),
      findsOneWidget,
    );
    await tapText(tester, 'Salva e attiva adesso');
    expect(server.bodies['POST termostato/scenari'], {
      'nome': 'Cena con amici',
      'icona': 'sole',
      'temperatura': 21.0,
      'durata': {'tipo': 'ore', 'ore': 2},
      'con_esco': true,
      'con_entro': false,
    });
    expect(server.calls, contains('POST termostato/scenari/nuovo/usa')); // salvato e subito attivato
    expect(find.text('Come deve scaldare'), findsOneWidget); // di nuovo sulla pagina del riscaldamento
    expect(find.text('Cena con amici'), findsOneWidget);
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

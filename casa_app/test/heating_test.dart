// Il riscaldamento con il server finto: la carta «Riscaldamento» nella scheda Casa, la riga del
// termostato nel Primo piano con − e +, l'icona che apre la pagina del riscaldamento, gli scenari
// (usarne uno, crearne uno) e il termostato che non si collega.
import 'package:casa_app/models.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/heating.dart';
import 'package:casa_app/ui/home_page.dart';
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
    expect(find.text('21,0°'), findsOneWidget);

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
    expect(find.text('In attesa · entro 3 min'), findsOneWidget); // finché il termostato non si collega
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("l'icona apre la pagina del riscaldamento; uno scenario si usa toccandolo", (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(heating: FakeServer.calore());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(HeatingIconButton));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST termostato/aggiorna')); // la pagina rilegge subito il cloud
    expect(find.text('Primo piano · Calore · aggiornato 4 min fa'), findsOneWidget);
    expect(find.text('Riscalda'), findsOneWidget);
    expect(find.text('Scenari'), findsOneWidget);
    for (final name in ['Comfort', 'Notte', 'Fuori casa', 'Vacanza']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Più arancio, più caldo: da 17,0° a 21,0°. Vale nel modo Programma.'), findsOneWidget);
    expect(find.text('Pile 89% · si collega ogni 3 min'), findsOneWidget);

    await tester.ensureVisible(find.text('Notte'));
    await tester.tap(find.text('Notte'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST termostato/scenari/notte/usa'));
    expect(find.text('«Notte»: il termostato lo riceve entro 3 min'), findsOneWidget);

    // il modo: Programma
    await tester.ensureVisible(find.text('Programma'));
    await tester.tap(find.text('Programma'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato'], {'modo': 'auto'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nuovo scenario: nome, temperatura, quanto dura, e con «Esco di casa»', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(heating: FakeServer.calore());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(HeatingIconButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuovo scenario'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salva scenario'));
    await tester.pumpAndSettle();
    expect(find.text('Dai un nome allo scenario'), findsOneWidget); // senza nome non parte niente
    expect(server.calls, isNot(contains('POST termostato/scenari')));

    await tester.enterText(find.byType(TextField), 'Cena con amici');
    await tester.tap(byTooltip('Alza la temperatura dello scenario'));
    await tester.tap(byTooltip('Alza la temperatura dello scenario'));
    await tester.pump();
    expect(find.text('21,0°'), findsOneWidget);
    await tester.tap(find.text('Per 2 ore, poi torna al programma'));
    await tester.ensureVisible(find.text('Quando tocco «Esco di casa»'));
    await tester.tap(find.text('Quando tocco «Esco di casa»'));
    await tester.ensureVisible(find.text('Salva scenario'));
    await tester.tap(find.text('Salva scenario'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST termostato/scenari'], {
      'nome': 'Cena con amici',
      'icona': 'sole',
      'temperatura': 21.0,
      'durata': {'tipo': 'ore', 'ore': 2},
      'con_esco': true,
      'con_entro': false,
    });
    expect(find.text('Scenari'), findsOneWidget); // di nuovo sulla pagina del riscaldamento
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
}

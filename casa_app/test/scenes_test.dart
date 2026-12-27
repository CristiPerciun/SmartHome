// Le scene con il server finto: la carta «Scene» nella Casa (un tocco la fa, tenendola premuta si
// cambia), il foglio di una scena nuova con la partenza da sola, «Entro in casa» uguale su tutti i
// telefoni (e la scelta di prima che passa dal telefono al server), e un server di prima delle scene.
import 'package:casa_app/models.dart';
import 'package:casa_app/state/scenes.dart';
import 'package:casa_app/state/session_store.dart';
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

Future<void> tapText(WidgetTester tester, String text, {int at = 0}) async {
  await tester.ensureVisible(find.text(text).at(at));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).at(at));
  await tester.pumpAndSettle();
}

/// «—» nella riga del riscaldamento: la scena non lo tocca.
Finder heatUntouched() => find.descendant(of: find.ancestor(of: find.text('Gradi'), matching: find.byType(Row)).first, matching: find.text('—'));

Finder action(String label) => find.byWidgetPredicate((w) => w is ActionTile && w.label == label);

Future<FakeServer> openCasa(WidgetTester tester, {Map<String, dynamic>? scenes, MemoryPrefsStore? prefs, Map<String, dynamic>? heating}) async {
  screen(tester, const Size(430, 2000));
  final server = FakeServer(scenes: scenes ?? FakeServer.casaScenes(), heating: heating);
  await tester.pumpWidget(app(server, const HomePage(), prefs: prefs));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  test('le scene dal JSON vero del server', () {
    final s = ScenesState.fromJson(FakeServer.casaScenes());
    expect((s.supported, s.sunset, s.arrival!.name, s.arrival!.lights.length), (true, 16 * 60 + 39, 'Entro in casa', 2));
    final sera = s.others.first;
    expect((sera.name, sera.icon, sera.tv, sera.start!.days.join(','), sera.start!.at, sera.start!.sunset), ('Sera', 'divano', true, '1,2,3,4,5', 19 * 60 + 30, false));
    expect(sera.lights.map((l) => (l.key, l.on, l.brightness)), [('c4dd57000003/0', true, 35), ('c4dd57000002/1', false, null)]);
    expect((s.others.last.name, s.others.last.start!.sunset), ('Notte', true));
    expect(sera.toJson(), {
      'nome': 'Sera',
      'icona': 'divano',
      'luci': [
        {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': true, 'luminosita': 35},
        {'dispositivo': 'c4dd57000002', 'uscita': 1, 'accesa': false, 'luminosita': null},
      ],
      'tv': true,
      'riscaldamento': null,
      'parte': {'giorni': [1, 2, 3, 4, 5], 'ora': '19:30'},
    });
    // «Notte» porta anche il riscaldamento a 17° fino alle 7
    final notte = s.others.last;
    expect((notte.heating!.mode, notte.heating!.temperature, notte.heating!.until, notte.heating!.hours), (HeatMode.warm, 17.0, 7 * 60, null));
    expect(notte.toJson()['riscaldamento'], {'modo': 'manuale', 'temperatura': 17.0, 'ore': null, 'fino_a': '07:00'});
    expect(sceneMessage(notte, const SceneRun(name: 'Notte', lights: 2, heatingDone: true)), 'Notte: 1 luce accesa, 1 spenta, riscaldamento a 17,0° fino alle 07:00');
    expect(sceneMessage(notte, const SceneRun(name: 'Notte', heatingError: 'Il cloud di Finder non risponde')),
        'Notte: 1 luce accesa, 1 spenta · riscaldamento: Il cloud di Finder non risponde');
    expect([
      const SceneHeating(mode: HeatMode.off, hours: 1).text,
      const SceneHeating(temperature: 20.5, hours: 3).text,
      const SceneHeating(mode: HeatMode.week, until: 60).text,
    ], ["spento per un'ora", 'a 20,5° per 3 ore', 'di nuovo sulla settimana']);
    expect(const SceneHeating(mode: HeatMode.week, hours: 2).toJson(), {'modo': 'auto', 'temperatura': null, 'ore': null, 'fino_a': null});

    // vale quando la casa è già così: con le Shelly di prima no, dopo la scena sì
    final before = devicesFromJson((fixture('devices.json') as Map<String, dynamic>)['devices']);
    final run = SceneRun.fromJson(fixture('scena_sera_avviata.json') as Map<String, dynamic>);
    expect((sceneActive(sera, before), sceneActive(sera, run.devices)), (false, true));
    expect(sceneMessage(sera, run), 'Sera: 1 luce accesa, 1 spenta, TV accesa');
    expect(sceneMessage(s.arrival!, const SceneRun(name: 'Entro in casa', failed: 1, heatingScenario: 'Fuori casa')),
        'Entro in casa: 2 luci accese (1 non risponde) · riscaldamento ripreso');
  });

  testWidgets('la carta «Scene»: un tocco la fa, tenendola premuta si cambia', (tester) async {
    final server = await openCasa(tester);
    expect(find.text('Scene'), findsOneWidget);
    expect(find.text('Sera'), findsOneWidget);
    expect(find.text('Notte'), findsOneWidget);

    await tapText(tester, 'Sera');
    expect(server.calls, contains('POST scenes/sera/avvia'));
    expect(find.text('Sera: 1 luce accesa, 1 spenta, TV accesa'), findsOneWidget);

    await tester.longPress(find.text('Sera'));
    await tester.pumpAndSettle();
    expect(find.text('Modifica scena'), findsOneWidget);
    expect(find.text('Sera accende Lampada al 35% e la TV, spegne Faretti. Le altre luci restano come sono. Parte anche da sola dal lunedì al venerdì alle 19:30.'),
        findsOneWidget);
    // la Lampada: spenta
    await tapText(tester, 'Spenta', at: 2);
    expect(find.textContaining('spegne Faretti e Lampada'), findsOneWidget);
    await tapText(tester, 'Salva modifiche');
    final body = server.bodies['PATCH scenes/sera'] as Map<String, dynamic>;
    expect(body['luci'], [
      {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': false, 'luminosita': null},
      {'dispositivo': 'c4dd57000002', 'uscita': 1, 'accesa': false, 'luminosita': null},
    ]);
    expect(find.text('«Sera» salvata'), findsOneWidget);

    // togliere chiede un secondo tocco
    await tester.longPress(find.text('Notte'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Togli la scena');
    expect(server.calls, isNot(contains('DELETE scenes/notte')));
    await tapText(tester, 'Tocca di nuovo per togliere');
    expect(server.calls, contains('DELETE scenes/notte'));
    expect(find.text('Notte'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('una scena nuova: cosa fa ogni luce, e se parte da sola al tramonto', (tester) async {
    final server = await openCasa(tester);
    await tapText(tester, 'Nuova scena');
    expect(find.text('Nuova scena'), findsWidgets);
    await tapText(tester, 'Salva scena');
    expect(find.text('Dai un nome alla scena'), findsOneWidget);
    expect(server.calls, isNot(contains('POST scenes')));

    await tester.enterText(find.byType(TextField), 'Film');
    await tester.tap(find.byIcon(Icons.movie_outlined));
    // la Lampada (terza riga): accesa, dal 60% di adesso al 50%
    await tapText(tester, 'Accesa', at: 2);
    expect(find.text('60%'), findsOneWidget);
    await tester.tap(find.byTooltip('Meno luce: Lampada'));
    await tester.pump();
    await tester.tap(find.byTooltip('Meno luce: Lampada'));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget);

    // «Prova adesso» la fa senza salvarla
    await tapText(tester, 'Prova adesso');
    expect(server.calls, contains('POST scenes/prova'));
    expect((server.bodies['POST scenes/prova'] as Map)['luci'], [
      {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': true, 'luminosita': 50},
    ]);

    await tapText(tester, 'Parte anche da sola');
    await tapText(tester, 'Al tramonto');
    expect(find.text('Oggi il tramonto è alle 16:39: il server lo calcola ogni giorno.'), findsOneWidget);
    expect(find.text('Film accende Lampada al 50%. Le altre luci restano come sono. Parte anche da sola dal lunedì al venerdì al tramonto (oggi alle 16:39).'),
        findsOneWidget);
    await tapText(tester, 'Salva scena');
    expect(server.bodies['POST scenes'], {
      'nome': 'Film',
      'icona': 'film',
      'luci': [
        {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': true, 'luminosita': 50},
      ],
      'tv': null,
      'riscaldamento': null,
      'parte': {'giorni': [1, 2, 3, 4, 5], 'tramonto': true},
    });
    expect(find.text('«Film» salvata'), findsOneWidget);
    expect(find.text('Film'), findsOneWidget); // nella carta
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('il riscaldamento nella scena: una riga come le luci, con la temperatura e la fine', (tester) async {
    final server = await openCasa(tester, heating: FakeServer.calore());
    Map<String, dynamic>? sent(String call) => (server.bodies[call] as Map<String, dynamic>)['riscaldamento'] as Map<String, dynamic>?;
    await tapText(tester, 'Nuova scena');
    expect(find.text('Riscaldamento'), findsWidgets);
    expect(find.text('Fino alle'), findsNothing);

    // di giorno si parte dalla temperatura voluta adesso, e la fine c'è sempre
    await tapText(tester, 'Gradi');
    expect(find.text('21,0°'), findsOneWidget);
    expect(find.text('23:00'), findsOneWidget);
    await tester.tap(heatUntouched());
    await tester.pumpAndSettle();
    expect(find.text('Fino alle'), findsNothing);
    // per la notte 17° fino alle 7
    await tester.enterText(find.byType(TextField), 'Buonanotte');
    await tester.tap(find.byIcon(Icons.bed_outlined));
    await tapText(tester, 'Gradi');
    expect(find.text('17,0°'), findsOneWidget);
    expect(find.text('07:00'), findsOneWidget);
    // il termostato di prova è in manuale: finita la scena non ci torna, e lo si dice
    expect(find.text('Buonanotte porta il riscaldamento a 17,0° fino alle 07:00. Poi riprende la settimana, anche se adesso è in manuale.'), findsOneWidget);

    await tester.tap(find.byTooltip('Mezzo grado in meno'));
    await tester.pump();
    await tester.tap(find.byTooltip("Mezz'ora prima"));
    await tester.pump();
    await tapText(tester, 'Prova adesso');
    expect(sent('POST scenes/prova'), {'modo': 'manuale', 'temperatura': 16.5, 'ore': null, 'fino_a': '06:30'});

    // senza fine lo si dice chiaro
    await tapText(tester, 'Senza fine');
    expect(find.text('Finché non lo cambi'), findsOneWidget);
    expect(find.text('Buonanotte porta il riscaldamento a 16,5°. Il riscaldamento resta così finché non lo cambi.'), findsOneWidget);
    await tapText(tester, "Metti un'ora di fine");
    expect(find.text('07:00'), findsOneWidget);

    await tapText(tester, 'Spento');
    expect(find.text('Temperatura'), findsNothing);
    await tapText(tester, 'Salva scena');
    expect(sent('POST scenes'), {'modo': 'spento', 'temperatura': null, 'ore': null, 'fino_a': '07:00'});
    expect(find.text('«Buonanotte» salvata'), findsOneWidget);

    // una scena che ce l'ha già la mostra, e la si può togliere
    await tester.longPress(find.text('Notte'));
    await tester.pumpAndSettle();
    expect(find.text('17,0°'), findsOneWidget);
    expect(find.text('07:00'), findsOneWidget);
    await tester.tap(heatUntouched());
    await tester.pumpAndSettle();
    await tapText(tester, 'Salva modifiche');
    expect((server.bodies['PATCH scenes/notte'] as Map<String, dynamic>).containsKey('riscaldamento'), isTrue);
    expect(sent('PATCH scenes/notte'), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('senza termostato la riga non c\'è, e la scena tiene quello che aveva', (tester) async {
    final server = await openCasa(tester);
    await tester.longPress(find.text('Notte'));
    await tester.pumpAndSettle();
    expect(find.text('Gradi'), findsNothing);
    await tapText(tester, 'Salva modifiche');
    expect(((server.bodies['PATCH scenes/notte'] as Map<String, dynamic>)['riscaldamento'] as Map)['temperatura'], 17.0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Entro in casa» è la scena del server: la fa un tocco, tenendola premuta se ne scelgono le luci', (tester) async {
    final server = await openCasa(tester);
    await tester.ensureVisible(action('Entro in casa'));
    await tester.tap(action('Entro in casa'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST scenes/entro/avvia'));
    expect(find.text('Entro in casa: 2 luci accese'), findsOneWidget);

    await tester.longPress(action('Entro in casa'));
    await tester.pumpAndSettle();
    expect(find.text('Le luci che si accendono quando tocchi «Entro in casa». Uguali per tutti i telefoni.'), findsOneWidget);
    Finder light(String name) => find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Accende $name');
    bool on(String name) => tester.widget<CasaSwitch>(light(name)).value;
    expect((on('Luce garage'), on('Lampada'), on('Faretti')), (true, false, true));
    expect(find.text('Luminosità'), findsNothing);
    // la Lampada si regola: parte da com'è adesso
    await tester.tap(light('Lampada'));
    await tester.pumpAndSettle();
    expect(find.text('35%'), findsOneWidget);
    await tester.tap(find.byTooltip('Meno luce: Lampada'));
    await tester.pumpAndSettle();
    await tester.tap(light('Luce garage'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Salva per tutti');
    expect((server.bodies['PATCH scenes/entro'] as Map)['luci'], [
      {'dispositivo': 'c4dd57000002', 'uscita': 1, 'accesa': true, 'luminosita': null},
      {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': true, 'luminosita': 30},
    ]);
    expect(find.text('«Entro in casa» salvata per tutti i telefoni'), findsOneWidget);
    expect(find.text('Salva per tutti'), findsNothing); // la pagina si è chiusa
    expect(action('Entro in casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Entro in casa» da Impostazioni: l\'elenco dice cosa accende, senza luci non si salva', (tester) async {
    final server = await openCasa(tester);
    await tester.tap(find.byTooltip('Profilo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Impostazioni'));
    await tester.pumpAndSettle();
    expect(find.text('Accende Luce garage e Faretti'), findsOneWidget);
    await tapText(tester, 'Entro in casa');
    for (final name in ['Luce garage', 'Faretti']) {
      await tester.tap(find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Accende $name'));
      await tester.pumpAndSettle();
    }
    await tapText(tester, 'Salva per tutti');
    expect(find.text('Scegli almeno una luce da accendere'), findsOneWidget);
    expect(server.calls, isNot(contains('PATCH scenes/entro')));
    await tester.tap(find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Accende Faretti'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Salva per tutti');
    expect(find.text('Accende Faretti'), findsOneWidget); // di nuovo nell'elenco
    expect(find.text('CASA'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('la scelta di «Entro in casa» fatta sul telefono passa sul server la prima volta', (tester) async {
    final scenes = FakeServer.casaScenes();
    ((scenes['scene'] as List<dynamic>).first as Map<String, dynamic>)['luci'] = <dynamic>[];
    final prefs = MemoryPrefsStore({'casa.entro': 'a4cf12000001/0,c4dd57000003/0'});
    final server = await openCasa(tester, scenes: scenes, prefs: prefs);
    expect(server.bodies['PATCH scenes/entro'], {
      'nome': 'Entro in casa',
      'icona': 'entro',
      'luci': [
        {'dispositivo': 'a4cf12000001', 'uscita': 0, 'accesa': true, 'luminosita': null},
        {'dispositivo': 'c4dd57000003', 'uscita': 0, 'accesa': true, 'luminosita': null},
      ],
      'tv': null,
      'riscaldamento': null,
      'parte': null,
    });
    expect(prefs.read('casa.entro'), isNull); // ora sta sul server
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('con un server di prima delle scene niente carta, e «Entro in casa» come prima', (tester) async {
    screen(tester, const Size(430, 2000));
    final server = FakeServer(); // GET scenes: 404
    await tester.pumpWidget(app(server, const HomePage(), prefs: MemoryPrefsStore({'casa.entro': 'a4cf12000001/0'})));
    await tester.pumpAndSettle();
    expect(server.calls, contains('GET scenes'));
    expect(find.text('Scene'), findsNothing);
    await tester.ensureVisible(action('Entro in casa'));
    await tester.tap(action('Entro in casa'));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST devices/a4cf12000001/channels/0'));
    expect(server.calls, isNot(contains('POST scenes/entro/avvia')));
    await tester.pumpWidget(const SizedBox());
  });
}

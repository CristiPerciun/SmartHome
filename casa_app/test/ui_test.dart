// Le schermate con il server e l'accesso finti: la Casa della bozza «A · Orizzonte» (telefono e schermo
// largo) con le carte di stato e le azioni piccole, «Entro in casa» con la scelta delle luci, le schede
// dei piani con le righe delle luci, la pagina «Regola» di un dimmer, Impostazioni con le voci per categoria
// (telefono e schermo largo) e il foglio «nome e stanza», il tema, l'accesso e la sessione chiusa.
import 'package:casa_app/main.dart';
import 'package:casa_app/state/home.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/ui/account_sheets.dart';
import 'package:casa_app/theme.dart';
import 'package:casa_app/ui/arrival.dart';
import 'package:casa_app/ui/assign_sheet.dart';
import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/house_3d.dart';
import 'package:casa_app/ui/settings_page.dart';
import 'package:casa_app/ui/side_menu.dart';
import 'package:casa_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Finder switchOf(String label) => find.byWidgetPredicate((w) => w is CasaSwitch && w.label == label);

/// Un'azione piccola della Casa, che ha solo l'icona: «Esco di casa», «Entro in casa», la TV.
Finder actionOf(String label) => find.byWidgetPredicate((w) => w is ActionTile && w.label == label);

ActionTile actionTile(WidgetTester tester, String label) => tester.widget<ActionTile>(actionOf(label));

/// Una scheda dei piani nella barra in basso: ha solo l'icona, il nome per esteso è nel suggerimento.
Finder tabOf(String label) => find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == label);

Future<void> tapTab(WidgetTester tester, String label) async {
  await tester.tap(tabOf(label));
  await tester.pumpAndSettle();
}

/// Tocca un testo (o un pulsante) anche se è fuori vista: la Casa scorre.
/// Con [last] l'ultimo di quei testi (il «100%» delle scelte rapide, dopo quello sotto il cursore).
Future<void> tapText(WidgetTester tester, String text, {bool last = false}) async {
  final target = last ? find.text(text).last : find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Apre il menu laterale dal profilo in alto, se non è già aperto.
Future<void> openMenu(WidgetTester tester) async {
  if (find.byTooltip('Impostazioni').evaluate().isNotEmpty) return;
  await tester.tap(find.byTooltip('Profilo'));
  await tester.pumpAndSettle();
}

Future<void> openSettingsPage(WidgetTester tester) async {
  await openMenu(tester);
  await tester.tap(find.byTooltip('Impostazioni'));
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, size) in [('sul telefono', const Size(430, 1400)), ('sullo schermo largo', const Size(1280, 1100))]) {
    testWidgets('Casa $name: carte di stato e azioni, le luci nelle schede dei piani, interruttore, «Esco di casa»', (tester) async {
      screen(tester, size);
      final server = FakeServer();
      await tester.pumpWidget(app(server, const HomePage()));
      await tester.pumpAndSettle();

      expect(find.text('LUNEDÌ 14 DICEMBRE'), findsOneWidget);
      expect(find.text('La Shelly «Portico» chiede la password'), findsOneWidget); // «Stato»: il Portico
      expect(find.text('Luci accese'), findsOneWidget);
      expect(find.text('Soggiorno · Camera sul retro'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget); // accese su quelle delle stanze
      expect(actionOf('Esco di casa'), findsOneWidget);
      expect(actionOf('Entro in casa'), findsOneWidget);
      expect(actionTile(tester, 'Entro in casa').hint, 'Scegli le luci da accendere');
      // nessuna delle due è piena: ci sono luci accese e quelle dell'arrivo non sono ancora scelte
      expect((actionTile(tester, 'Esco di casa').active, actionTile(tester, 'Entro in casa').active), (false, false));
      // come i comandi dell'app dell'auto: a sinistra le due azioni piccole, affiancate, e sotto «Stato»,
      // larga quanto loro e alta uguale; a destra «Luci accese», alta quanto le due righe
      Rect card(String text) => tester.getRect(find.ancestor(of: find.text(text), matching: find.byType(Material)).first);
      final leave = tester.getRect(actionOf('Esco di casa')), arrive = tester.getRect(actionOf('Entro in casa'));
      final status = card('La Shelly «Portico» chiede la password'), lights = card('Luci accese');
      void same(double actual, double expected, String what) => expect(actual, moreOrLessEquals(expected), reason: what);
      same(arrive.top, leave.top, 'Entro accanto a Esco');
      same(arrive.width, leave.width, 'Entro larga come Esco');
      same(arrive.height, leave.height, 'Entro alta come Esco');
      same(arrive.left - leave.right, 12, 'lo spazio fra Esco ed Entro');
      same(status.left, leave.left, 'Stato sotto Esco');
      same(status.right, arrive.right, 'Stato larga quanto le due');
      same(status.top - leave.bottom, 12, 'lo spazio sopra Stato');
      same(status.height, leave.height, 'Stato alta come le azioni');
      same(lights.top, leave.top, 'Luci accese in alto');
      same(lights.bottom, status.bottom, 'Luci accese alta quanto le due righe');
      same(lights.left - arrive.right, 12, 'lo spazio prima di Luci accese');
      expect(leave.height, greaterThanOrEqualTo(ActionTile.minHeight));
      final phone = size.width < wideLayout;
      final canvasOnCasa = tester.getSize(find.byType(House3D));
      final insetOnCasa = tester.widget<House3D>(find.byType(House3D)).inset;
      if (phone) {
        // sul telefono le carte stanno in basso, subito sopra la barra, e la casa prende tutto lo spazio sopra;
        // la sua tela arriva sempre fino alla barra, e la casa sa quanto ne coprono le carte
        final bar = tester.getRect(find.byType(FloorBar));
        same(bar.top - lights.bottom, 16, 'le carte sopra la barra');
        same(tester.getRect(find.byType(House3D)).bottom, bar.top, 'la tela della casa fino alla barra');
        same(tester.widget<House3D>(find.byType(House3D)).inset, bar.top - (leave.top - 8), 'la casa coperta dalle carte');
      }
      expect(find.text('TV'), findsNothing); // la TV sta nella scheda del suo piano
      for (final tab in ['Casa', 'Terra', 'Primo', 'Secondo']) {
        expect(tabOf(tab), findsOneWidget, reason: tab);
      }
      expect(tabOf('Fuori'), findsNothing); // niente in giardino
      // le schede sono icone nella barra in basso, sotto le carte; il nome per esteso è nel suggerimento
      expect(tester.getTopLeft(tabOf('Casa')).dy, greaterThan(tester.getBottomLeft(find.text('Luci accese')).dy));
      expect(tester.widget<FloorTabButton>(tabOf('Casa')).selected, isTrue);
      expect(find.byTooltip('Secondo piano'), findsOneWidget);
      // su «Casa» solo le carte: le luci stanno nelle schede dei piani
      for (final light in ['Luce garage', 'Faretti', 'Lampada']) {
        expect(find.text(light), findsNothing, reason: light);
      }
      expect(find.byType(DeviceRow), findsNothing);
      expect(find.byType(House3D), findsOneWidget);

      // in nessun piano la tapparella (non è automatizzata) né il lampadario (senza stanza: solo in Impostazioni)
      for (final tab in ['Terra', 'Primo', 'Secondo']) {
        await tapTab(tester, tab);
        expect(find.byType(DeviceRow), findsOneWidget, reason: tab);
        expect(find.text('Tapparella'), findsNothing, reason: tab);
        expect(find.text('Lampadario'), findsNothing, reason: tab);
      }

      // un piano: la casa 3D apre quel piano e sotto ci sono le sue luci; le carte stanno solo su «Casa»
      expect(find.text('Lampada'), findsOneWidget);
      expect(find.text('Faretti'), findsNothing);
      expect(find.text('Secondo piano'), findsOneWidget);
      expect(actionOf('Esco di casa'), findsNothing);
      expect(find.text('La Shelly «Portico» chiede la password'), findsNothing);
      final house = tester.widget<House3D>(find.byType(House3D));
      expect((house.camera, house.floor, house.labels), (HouseCamera.floor, 2, true));
      // cambiando scheda la tela della casa non cambia misura (si svuoterebbe e per un attimo sarebbe nera):
      // cambia solo quanto ne copre il contenuto, e la casa ci va con il suo movimento
      expect(tester.getSize(find.byType(House3D)), canvasOnCasa);
      if (phone) expect(house.inset, isNot(insetOnCasa));

      await tapTab(tester, 'Primo');
      await tester.ensureVisible(switchOf('Faretti'));
      await tester.pumpAndSettle();
      await tester.tap(switchOf('Faretti'));
      await tester.pumpAndSettle();
      expect(server.bodies['POST devices/c4dd57000002/channels/1'], {'on': false});
      expect(tester.widget<CasaSwitch>(switchOf('Faretti')).value, isFalse);
      expect(find.text('Faretti'), findsOneWidget); // la riga non si è spostata via

      // su «Casa» le carte contano la luce spenta
      await tester.tap(tabOf('Casa'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Camera sul retro'), findsOneWidget); // ora la carta dice solo questa stanza
      expect(tester.widget<House3D>(find.byType(House3D)).floor, isNull);
      await tester.ensureVisible(actionOf('Esco di casa'));
      await tester.pumpAndSettle();
      await tester.tap(actionOf('Esco di casa'));
      await tester.pumpAndSettle();
      expect(server.calls, contains('POST scenes/all-off'));
      expect(find.text('Spente 2 luci'), findsOneWidget);

      await tester.pumpWidget(const SizedBox()); // chiude la pagina e il messaggio
    });
  }

  testWidgets('la casa da fuori sul telefono: una finestra accesa apre la scheda del suo piano', (tester) async {
    screen(tester, const Size(430, 1400));
    await tester.pumpWidget(app(FakeServer(), const HomePage()));
    await tester.pumpAndSettle();
    House3D house() => tester.widget<House3D>(find.byType(House3D));
    expect(house().camera, HouseCamera.out);
    expect(house().lit, 'camera-retro:0.60,soggiorno:1');

    house().onPick!('camera-retro');
    await tester.pumpAndSettle();
    expect(find.text('Lampada'), findsOneWidget);
    expect(find.text('Faretti'), findsNothing);
    expect((house().camera, house().floor), (HouseCamera.floor, 2)); // si apre il secondo piano

    house().onPick!('soggiorno');
    await tester.pumpAndSettle();
    expect(find.text('Faretti'), findsOneWidget);
    expect(find.text('Lampada'), findsNothing);
    expect((house().camera, house().floor), (HouseCamera.floor, 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Entro in casa»: al primo tocco si scelgono le luci, poi un tocco le accende', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer();
    final prefs = MemoryPrefsStore();
    await tester.pumpWidget(app(server, const HomePage(), prefs: prefs));
    await tester.pumpAndSettle();
    Finder inSheet(String text) => find.descendant(of: find.byType(ArrivalSheet), matching: find.text(text));

    await tester.tap(actionOf('Entro in casa'));
    await tester.pumpAndSettle();
    expect(inSheet('Le luci da accendere quando entri. La scelta resta su questo telefono.'), findsOneWidget);
    await tester.tap(inSheet('Luce garage'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Salva'));
    await tester.pumpAndSettle();
    expect(prefs.read('casa.entro'), 'a4cf12000001/0');
    expect(server.bodies['POST devices/a4cf12000001/channels/0'], {'on': true});
    expect(find.text('Accesa 1 luce'), findsOneWidget);
    expect(actionTile(tester, 'Entro in casa').hint, 'Accende 1 luce. Tieni premuto per scegliere le luci');

    // la seconda volta accende subito, senza foglio
    server.bodies.clear();
    await tester.tap(actionOf('Entro in casa'));
    await tester.pumpAndSettle();
    expect(find.byType(ArrivalSheet), findsNothing);
    expect(server.bodies['POST devices/a4cf12000001/channels/0'], {'on': true});

    // tenendola premuta si cambia la scelta
    await tester.longPress(actionOf('Entro in casa'));
    await tester.pumpAndSettle();
    expect(find.byType(ArrivalSheet), findsOneWidget);
    await tester.tap(inSheet('Annulla'));
    await tester.pumpAndSettle();
    expect(prefs.read('casa.entro'), 'a4cf12000001/0');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Regola»: la riga del dimmer apre il cursore e le scelte rapide', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Secondo'); // la Lampada è nella camera sul retro
    await tapText(tester, 'Lampada');
    expect(find.text('Luminosità'), findsOneWidget);
    expect(find.text('Camera sul retro · Shelly Camera retro'), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    await tapText(tester, '100%', last: true);
    expect(server.bodies['POST devices/c4dd57000003/channels/0'], {'on': true, 'brightness': 100});

    await tester.tap(find.byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(find.text('Luminosità'), findsNothing);

    // la riga di un interruttore non apre nulla: si usa l'interruttore
    await tapTab(tester, 'Terra');
    await tapText(tester, 'Luce garage');
    expect(find.text('Luminosità'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('il dimmer nella lista: il cursore regola, accende e spegne, senza aprire «Regola»', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    const call = 'POST devices/c4dd57000003/channels/0';
    final dimmer = find.byWidgetPredicate((w) => w is CasaDimmerSlider && w.label == 'Lampada');

    await tapTab(tester, 'Primo');
    expect(switchOf('Faretti'), findsOneWidget); // le altre luci tengono l'interruttore
    final switchWidth = tester.getSize(switchOf('Faretti')).width;
    await tapTab(tester, 'Secondo');
    expect(dimmer, findsOneWidget);
    expect(switchOf('Lampada'), findsNothing); // niente interruttore per il dimmer
    final shown = tester.widget<CasaDimmerSlider>(dimmer);
    expect((shown.on, shown.level), (true, 60));
    expect(tester.getSize(dimmer).width, 120); // il canale è più lungo dell'interruttore
    expect(switchWidth, lessThan(120));
    await tester.ensureVisible(dimmer);
    await tester.pumpAndSettle();
    final box = tester.getRect(dimmer);
    // il centro del pallino va da 10 a 110 punti dal bordo sinistro: un punto per ogni 1%
    Offset at(int percent) => Offset(box.left + 10 + percent, box.center.dy);

    // un tocco sul canale porta lì il pallino: all'80%
    await tester.tapAt(at(80));
    await tester.pumpAndSettle();
    expect(server.bodies[call], {'on': true, 'brightness': 80});
    expect(find.text('Luminosità'), findsNothing);

    // trascinato fino in fondo a destra: piena (il server finto risponde con la luce com'era, al 60%)
    await tester.dragFrom(at(60), const Offset(200, 0));
    await tester.pumpAndSettle();
    expect(server.bodies[call], {'on': true, 'brightness': 100});

    // il pallino segue il dito: dal 60% lasciato al 30%
    await tester.dragFrom(at(60), const Offset(-30, 0));
    await tester.pumpAndSettle();
    expect(server.bodies[call], {'on': true, 'brightness': 30});

    // portato tutto a sinistra spegne
    await tester.dragFrom(at(60), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(server.bodies[call], {'on': false});
    expect(find.text('Luminosità'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  Finder tvSwitch() => switchOf('Accendi o spegni la TV');

  testWidgets('TV: nella scheda del secondo piano con l\'interruttore; la riga apre il telecomando con volume, frecce e app', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();

    // la scheda Casa ha solo gli scenari e lo stato di tutta la casa: la TV sta con le luci del suo piano
    expect(find.text('TV'), findsNothing);
    expect(tvSwitch(), findsNothing);
    await tapTab(tester, 'Secondo');
    expect(find.text('Lampada'), findsOneWidget);
    expect(find.text('Sala · Spenta'), findsOneWidget);
    expect(tester.getTopLeft(find.text('TV')).dy, greaterThan(tester.getTopLeft(find.text('Lampada')).dy)); // dopo le luci

    await tester.ensureVisible(tvSwitch());
    await tester.pumpAndSettle();
    await tester.tap(tvSwitch());
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'on': true});
    expect(find.text('Sala · Accesa'), findsOneWidget);
    expect(tester.widget<CasaSwitch>(tvSwitch()).value, isTrue);

    // il resto della riga apre il telecomando
    await tapText(tester, 'TV');
    expect(find.text('Telecomando'), findsOneWidget);
    expect(find.text('Volume 12'), findsOneWidget);
    await tester.tap(find.byTooltip('Alza il volume'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'volume': 'su'});
    await tester.tap(find.byTooltip('OK'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'tasto': 'ok'});

    // una freccia tenuta premuta: la TV la ripete finché non la si lascia
    final before = server.calls.length;
    final finger = await tester.startGesture(tester.getCenter(find.byTooltip('Destra')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'tieni': 'destra'});
    await finger.up();
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'lascia': true});
    expect(server.calls.length, before + 2); // e nessun tocco in più al rilascio
    await tapText(tester, 'Netflix');
    expect(server.bodies['POST tv'], {'app': 'netflix'});
    expect(find.text('Sala · Accesa · Netflix'), findsOneWidget);

    // tornando indietro, la riga dice l'app aperta
    await tester.tap(find.byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(find.text('Sala · Accesa · Netflix'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TV: la tastiera scrive sulla TV mentre scrivi, Invio la manda, Svuota pulisce solo qui', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Secondo');
    await tapText(tester, 'TV');
    expect(find.text('Tastiera'), findsOneWidget);
    final field = find.byType(TextField);
    String text() => tester.widget<TextField>(field).controller!.text;
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();

    await tester.enterText(field, 'cinema');
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'testo': 'cinema'});
    await tester.enterText(field, 'cine'); // cancellate due lettere
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'togli': 'ma'}); // il testo, non quante lettere: il server sa cosa era arrivato
    await tester.enterText(field, 'cinefilo');
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'testo': 'filo'});
    await tester.enterText(field, 'cinema it'); // cambiata in mezzo: cancella fino lì e riscrive
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'togli': 'filo', 'testo': 'ma it'});

    // l'invio della tastiera del telefono
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'tasto': 'invio'});
    expect(text(), isEmpty);

    await tester.enterText(field, 'abc');
    await tester.pumpAndSettle();
    final sent = server.calls.length;
    await tapText(tester, 'Svuota');
    expect(server.calls.length, sent); // la TV non riceve niente
    expect(text(), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TV da abbinare: il codice che compare sulla TV, poi si comanda', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv(paired: false));
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await tapTab(tester, 'Secondo');
    expect(find.text('Sala · Da abbinare'), findsOneWidget);
    expect(tester.widget<CasaSwitch>(tvSwitch()).onChanged, isNull); // l'interruttore resta fermo finché non è abbinata

    await tapText(tester, 'TV');
    expect(find.text('La TV va abbinata'), findsOneWidget);
    await tapText(tester, 'Abbina la TV');
    expect(server.calls, contains('POST tv/abbina'));
    final code = find.byKey(const ValueKey('codice-tv')); // sotto c'è anche la tastiera
    await tester.enterText(code, '000000');
    await tapText(tester, 'Abbina');
    expect(find.textContaining('Codice sbagliato'), findsOneWidget);
    await tester.enterText(code, 'a1b2c3');
    await tapText(tester, 'Abbina');
    expect(server.bodies['POST tv/abbina/codice'], {'code': 'a1b2c3'});
    expect(find.text('La TV va abbinata'), findsNothing);
    expect(find.text('Sala · Spenta'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('senza TV sul server, o con un server di prima della TV, la riga non c\'è', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(); // GET tv: 404
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(server.calls, contains('GET tv')); // chiesta già sulla scheda Casa
    expect(actionOf('Esco di casa'), findsOneWidget);
    await tapTab(tester, 'Secondo');
    expect(find.text('Lampada'), findsOneWidget);
    expect(find.text('TV'), findsNothing);
    expect(tvSwitch(), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tablet a muro: la casa a piani tagliati senza carta; una stanza toccata apre il suo piano', (tester) async {
    screen(tester, const Size(1280, 800));
    await tester.pumpWidget(app(FakeServer(), const HomePage()));
    await tester.pumpAndSettle();
    House3D house() => tester.widget<House3D>(find.byType(House3D));
    expect(house().camera, HouseCamera.all);
    expect(house().labels, isTrue);
    expect(find.ancestor(of: find.byType(House3D), matching: find.byType(CasaCard)), findsNothing);

    house().onPick!('autorimessa');
    await tester.pumpAndSettle();
    expect(find.text('Luce garage'), findsOneWidget);
    expect(find.text('Faretti'), findsNothing);
    expect((house().camera, house().floor), (HouseCamera.floor, 0)); // a sinistra solo il piano terra
    expect(actionOf('Esco di casa'), findsNothing); // le carte stanno su «Casa»

    house().onPick!('bagno-pt'); // stessa scheda, nessuna luce in più
    await tester.pumpAndSettle();
    expect(find.text('Luce garage'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('senza server: errore, poi «Riprova» porta alla casa', (tester) async {
    final server = FakeServer(down: true);
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(find.text('Server di casa non raggiungibile'), findsOneWidget);
    expect(find.text('casa-server non risponde sul Raspberry'), findsOneWidget);

    server.down = false;
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();
    expect(actionOf('Esco di casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Impostazioni: le voci sotto la loro categoria, ognuna con scritto com\'è', (tester) async {
    screen(tester, const Size(390, 844));
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage(), auth: FakeAuth(name: 'Cristian')));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);
    for (final text in [
      'Cristian', 'Account, nome e password',
      'CASA', 'Luci e stanze', 'Portico: vuole la password', 'Entro in casa', 'Scegli le luci da accendere',
      'QUESTO TELEFONO', 'Avvisi', 'Non con questo browser', 'Aspetto', 'Tema scuro',
      'Server di casa collegato',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // sta tutto in uno schermo, senza scorrere, e niente di quello che sta dentro le voci
    expect(tester.getBottomLeft(find.text('Server di casa collegato')).dy, lessThan(844));
    for (final text in ['Lampadario', 'Automatico', "Esci dall'account"]) {
      expect(find.text(text), findsNothing, reason: text);
    }

    // ogni voce apre la sua pagina, e indietro si torna all'elenco
    final voice = tester.ensureSemantics();
    for (final (topic, inside) in [('Luci e stanze', 'Lampadario'), ('Entro in casa', 'Scegli le luci'), ('Avvisi', 'Su questo telefono'), ('Aspetto', 'Automatico'), ('Cristian', "Esci dall'account")]) {
      await tapText(tester, topic);
      expect(find.text(inside), findsOneWidget, reason: topic);
      expect(find.text('Impostazioni'), findsNothing, reason: topic);
      // per il lettore di schermo il titolo e la freccia sono due cose, non una sola con tutta la pagina
      final title = topic == 'Cristian' ? 'Account' : topic;
      expect(tester.getSemantics(find.text(title).first).label, title);
      expect(tester.getSemantics(find.byTooltip('Indietro')), isSemantics(tooltip: 'Indietro', label: '', isButton: true, hasTapAction: true));
      await tester.tap(find.byTooltip('Indietro'));
      await tester.pumpAndSettle();
      expect(find.text('Impostazioni'), findsOneWidget, reason: topic);
    }

    voice.dispose();

    // il server si perde: lo dice in fondo, e le voci restano come le ha lette
    server.down = true;
    final container = ProviderScope.containerOf(tester.element(find.byType(SettingsPage)));
    await container.read(homeProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(find.text('Il server di casa non risponde'), findsOneWidget);
    expect(find.text('Portico: vuole la password'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Impostazioni sullo schermo largo: l\'elenco a sinistra e la pagina accanto', (tester) async {
    screen(tester, const Size(1280, 900));
    await tester.pumpWidget(app(FakeServer(scenes: FakeServer.casaScenes()), const HomePage()));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);
    final list = tester.getRect(find.text('Impostazioni'));
    expect(find.text('Lampadario'), findsOneWidget); // si parte da «Luci e stanze»
    expect(tester.getTopLeft(find.text('Lampadario')).dx, greaterThan(372));
    for (final (topic, inside) in [('Avvisi', 'Su questo telefono'), ('Aspetto', 'Automatico'), ('Il tuo account', "Esci dall'account"), ('Entro in casa', 'Salva per tutti')]) {
      await tester.tap(find.text(topic).first);
      await tester.pumpAndSettle();
      expect(find.text(inside), findsOneWidget, reason: topic);
      expect(tester.getRect(find.text('Impostazioni')), list, reason: topic); // l'elenco resta fermo
      expect(find.byTooltip('Indietro'), findsNothing, reason: topic);
    }
    // salvando si resta lì
    await tapText(tester, 'Salva per tutti');
    expect(find.text('«Entro in casa» salvata per tutti i telefoni'), findsOneWidget);
    expect(find.text('Salva per tutti'), findsOneWidget);
    await tester.tap(find.byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(actionOf('Esco di casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('«Luci e stanze»: le luci per piano, quella che non risponde, nome e stanza di una luce', (tester) async {
    screen(tester, const Size(430, 1600));
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);
    await tapText(tester, 'Luci e stanze');

    expect(find.text('Una ha un problema'), findsOneWidget);
    expect(find.text('La Shelly «Portico» chiede la password'), findsOneWidget);
    expect(find.textContaining('SHELLY_PASSWORD'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = ['PIANO TERRA', 'Luce garage', 'PRIMO PIANO', 'Tapparella', 'Faretti', 'SECONDO PIANO', 'Lampada', 'SENZA STANZA', 'Lampadario'];
    expect([for (final t in order) top(t)], orderedEquals([for (final t in order) top(t)]..sort()));
    expect(find.text('Camera sul retro, si regola'), findsOneWidget);
    expect(find.text('Shelly Soggiorno'), findsOneWidget); // il Lampadario, senza stanza
    // i codici e gli indirizzi stanno da parte
    expect(find.textContaining('192.168.1.23'), findsNothing);
    await tapText(tester, 'Dati tecnici delle Shelly');
    expect(find.text('SNDM-0013US · 192.168.1.23'), findsOneWidget);
    await tapText(tester, 'Cerca');
    expect(find.text('Trovate 5 Shelly'), findsOneWidget);

    await tapText(tester, 'Lampadario');
    await tester.pumpAndSettle();
    expect(find.text('Shelly Soggiorno · uscita 1'), findsOneWidget);
    expect(find.text('Tocca la stanza dove si trova la luce'), findsOneWidget);
    // Scala, Albero di Natale, Giardino e «Nessuna stanza» sono pillole affiancate, non righe intere
    expect(tester.getTopLeft(find.text('Albero di Natale')).dy, tester.getTopLeft(find.text('Scala')).dy);
    expect(tester.getTopLeft(find.text('Albero di Natale')).dx, greaterThan(tester.getTopRight(find.text('Scala')).dx));

    // scelto l'albero, compare nella casa del foglio, al suo piano
    House3D sheetHouse() => tester.widget<House3D>(find.descendant(of: find.byType(AssignSheet), matching: find.byType(House3D)));
    expect(sheetHouse().prepare, isEmpty);
    await tester.tap(find.text('Albero di Natale'));
    await tester.pumpAndSettle();
    expect(find.text('Albero di Natale · Primo piano'), findsOneWidget);
    expect(sheetHouse().prepare, ['albero']);
    expect((sheetHouse().floor, sheetHouse().select), (1, null));

    await tester.tap(find.text('Giardino'));
    await tester.pumpAndSettle();
    expect(find.text('Giardino · Esterno'), findsOneWidget);

    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(server.bodies['PATCH devices/c4dd57000002/channels/0'], {'room': 'giardino', 'label': 'Lampadario'});
    expect(find.text('Lampadario: Giardino'), findsOneWidget);

    await tester.tap(find.byTooltip('Indietro'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(actionOf('Esco di casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Impostazioni → Account: cambia nome e password', (tester) async {
    screen(tester, const Size(430, 2600));
    final auth = FakeAuth(name: 'Cristian');
    await tester.pumpWidget(ProviderScope(overrides: fakes(FakeServer(), auth: auth), child: const CasaApp()));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);
    await tapText(tester, 'Cristian');

    await tapText(tester, 'Nome');
    await tester.enterText(find.descendant(of: find.byType(NameSheet), matching: find.byType(TextField)), ' Doina ');
    await tapText(tester, 'Salva');
    expect(find.byType(NameSheet), findsNothing);
    expect(auth.name, 'Doina');
    expect(find.text('Nome cambiato'), findsOneWidget);
    expect(find.text('Doina'), findsNWidgets(2)); // in cima e nella riga del nome

    await tapText(tester, 'Password');
    final fields = find.descendant(of: find.byType(PasswordSheet), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), 'giusta');
    await tester.enterText(fields.at(1), 'nuova-password');
    await tester.enterText(fields.at(2), 'altra-password');
    await tapText(tester, 'Salva');
    expect(find.text('Le due password nuove non sono uguali'), findsOneWidget);
    await tester.enterText(fields.at(1), 'corta');
    await tester.enterText(fields.at(2), 'corta');
    await tapText(tester, 'Salva');
    expect(find.text('La nuova password deve avere almeno 8 caratteri'), findsOneWidget);
    await tester.enterText(fields.at(0), 'sbagliata');
    await tester.enterText(fields.at(1), 'nuova-password');
    await tester.enterText(fields.at(2), 'nuova-password');
    await tapText(tester, 'Salva');
    expect(find.text('La password attuale non è giusta'), findsOneWidget); // detto dal server
    await tester.enterText(fields.at(0), 'giusta');
    await tapText(tester, 'Salva');
    expect(find.byType(PasswordSheet), findsNothing);
    expect(find.text('Password cambiata: scollegato 1 altro dispositivo'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('menu laterale: il profilo fa scivolare la pagina e mostra impostazioni e tema; la casa 3D resta quella', (tester) async {
    screen(tester, const Size(430, 1400));
    await tester.pumpWidget(app(FakeServer(), const HomePage()));
    await tester.pumpAndSettle();
    final themeButton = find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').startsWith('Passa al tema'));
    expect(find.byTooltip('Impostazioni'), findsNothing); // chiuso: solo il profilo
    expect(themeButton, findsNothing);
    final house = tester.element(find.byType(House3D));
    final barLeft = tester.getTopLeft(find.byType(FloorBar)).dx;

    await tester.tap(find.byTooltip('Profilo'));
    await tester.pumpAndSettle();
    // tutta la pagina, barra compresa, è scivolata a sinistra quanto è larga la colonna
    expect(tester.getTopLeft(find.byType(FloorBar)).dx, barLeft - SideMenu.width);
    expect(find.byTooltip('Impostazioni'), findsOneWidget);
    expect(themeButton, findsOneWidget);
    expect(tester.getTopLeft(find.byTooltip('Impostazioni')).dx, greaterThanOrEqualTo(430 - SideMenu.width));
    // la casa 3D non si è ricostruita: ripartirebbe da una tela vuota
    expect(tester.element(find.byType(House3D)), same(house));

    // un tocco sulla pagina lo richiude
    await tester.tapAt(const Offset(100, 300));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Impostazioni'), findsNothing);
    expect(tester.getTopLeft(find.byType(FloorBar)).dx, barLeft);
    expect(tester.element(find.byType(House3D)), same(house));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tema: scuro senza una scelta, il menu del profilo passa al chiaro, Impostazioni sceglie «Automatico»', (tester) async {
    screen(tester, const Size(430, 2000));
    final prefs = MemoryPrefsStore();
    await tester.pumpWidget(ProviderScope(overrides: fakes(FakeServer(), prefs: prefs), child: const CasaApp()));
    await tester.pumpAndSettle();
    // anche con Impostazioni aperta sopra, quando la Casa è fuori vista
    bool dark() => Casa.of(tester.element(find.byType(HomePage, skipOffstage: false))).dark;
    expect(dark(), isTrue);

    await openMenu(tester);
    await tester.tap(find.byTooltip('Passa al tema chiaro'));
    await tester.pumpAndSettle();
    expect(dark(), isFalse);
    expect(prefs.read('casa.tema'), 'chiaro');
    expect(find.byTooltip('Passa al tema scuro'), findsOneWidget);

    await tester.tap(find.byTooltip('Passa al tema scuro'));
    await tester.pumpAndSettle();
    expect(dark(), isTrue);
    expect(prefs.read('casa.tema'), 'scuro');

    await openSettingsPage(tester);
    await tapText(tester, 'Aspetto');
    await tapText(tester, 'Automatico');
    expect(dark(), isFalse); // il sistema dei test è chiaro
    expect(prefs.read('casa.tema'), 'automatico');
    await tester.tap(find.byTooltip('Indietro'));
    await tester.pumpAndSettle();
    expect(find.text('Tema automatico'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Accesso: password sbagliata, poi dentro; «Esci dall\'account» torna all\'accesso', (tester) async {
    screen(tester, const Size(430, 1000));
    final server = FakeServer();
    final auth = FakeAuth(user: null);
    await tester.pumpWidget(ProviderScope(overrides: fakes(server, auth: auth), child: const CasaApp()));
    await tester.pumpAndSettle();
    expect(find.text('Entra con il tuo account di casa per accendere e spegnere le luci, in casa e fuori casa.'), findsOneWidget);
    expect(tester.widget<CasaCheck>(find.byType(CasaCheck)).value, isTrue); // «Ricordami» acceso all'inizio
    await tester.tap(find.text('Ricordami su questo dispositivo'));
    await tester.pump();
    expect(tester.widget<CasaCheck>(find.byType(CasaCheck)).value, isFalse);

    await tester.tap(find.text('Entra'));
    await tester.pumpAndSettle();
    expect(find.text('Inserisci email e password'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'io@casa.test');
    await tester.enterText(find.byType(TextField).at(1), 'sbagliata');
    await tester.tap(find.text('Entra'));
    await tester.pumpAndSettle();
    expect(find.text('Email o password non corrette'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), 'giusta');
    await tester.tap(find.text('Entra'));
    await tester.pumpAndSettle();
    expect(actionOf('Esco di casa'), findsOneWidget);
    expect(auth.remembered, isFalse); // la sessione finirà chiudendo l'app

    await openSettingsPage(tester);
    await tapText(tester, 'Il tuo account');
    expect(find.text('io@casa.test'), findsOneWidget); // l'account collegato
    await tapText(tester, "Esci dall'account");
    expect(find.text('Entra'), findsOneWidget);
    expect(find.text('Impostazioni'), findsNothing); // la pagina sopra si è chiusa
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Sessione chiusa dal Raspberry: «Entra di nuovo» torna all\'accesso', (tester) async {
    screen(tester, const Size(430, 1000));
    final server = FakeServer()..sessionClosed = true;
    await tester.pumpWidget(ProviderScope(overrides: fakes(server), child: const CasaApp()));
    await tester.pumpAndSettle();
    expect(find.text('Accesso scaduto'), findsOneWidget);
    expect(find.text('Sessione scaduta o chiusa: entra di nuovo'), findsOneWidget);
    expect(find.text('Riprova'), findsNothing);
    expect(find.byTooltip('Impostazioni'), findsNothing); // si può solo rientrare

    await tester.tap(find.text('Entra di nuovo'));
    await tester.pumpAndSettle();
    expect(find.text('Entra con il tuo account di casa per accendere e spegnere le luci, in casa e fuori casa.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

// Le schermate con il server e l'accesso finti: la Casa della bozza «A · Orizzonte» (telefono e schermo
// largo) con le carte di stato e di azione, «Entro in casa» con la scelta delle luci, le schede dei piani
// e le righe delle luci, la pagina «Regola» di un dimmer, Impostazioni dal pulsante in alto con il foglio
// «nome e stanza», il tema, l'accesso e la sessione chiusa.
import 'package:casa_app/main.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/ui/account_sheets.dart';
import 'package:casa_app/theme.dart';
import 'package:casa_app/ui/arrival_sheet.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/house_3d.dart';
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

/// Una scheda dei piani («Casa» è anche il titolo in alto).
Finder tabOf(String label) => find.descendant(of: find.byType(PillTabs), matching: find.text(label));

/// Tocca un testo (o un pulsante) anche se è fuori vista: la Casa scorre.
/// Con [last] l'ultimo di quei testi (il «100%» delle scelte rapide, dopo quello sotto il cursore).
Future<void> tapText(WidgetTester tester, String text, {bool last = false}) async {
  final target = last ? find.text(text).last : find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openSettingsPage(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Impostazioni'));
  await tester.pumpAndSettle();
}

void main() {
  for (final (name, size) in [('sul telefono', const Size(430, 1400)), ('sullo schermo largo', const Size(1280, 1100))]) {
    testWidgets('Casa $name: carte di stato e azioni, schede dei piani, interruttore, «Esco di casa»', (tester) async {
      screen(tester, size);
      final server = FakeServer();
      await tester.pumpWidget(app(server, const HomePage()));
      await tester.pumpAndSettle();

      expect(find.text('LUNEDÌ 14 DICEMBRE'), findsOneWidget);
      expect(find.text('Stato'), findsOneWidget);
      expect(find.text('1 Shelly non risponde'), findsOneWidget); // il Portico
      expect(find.text('Luci accese'), findsOneWidget);
      expect(find.text('Soggiorno · Camera sul retro'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget); // accese su quelle delle stanze
      expect(find.text('Esco di casa'), findsOneWidget);
      expect(find.text('Entro in casa'), findsOneWidget);
      expect(find.text('Scegli le luci da accendere'), findsOneWidget);
      for (final tab in ['Casa', 'Terra', 'Primo', 'Secondo']) {
        expect(tabOf(tab), findsOneWidget, reason: tab);
      }
      expect(tabOf('Fuori'), findsNothing); // niente in giardino
      for (final light in ['Luce garage', 'Faretti', 'Lampada']) {
        expect(find.text(light), findsOneWidget, reason: light);
      }
      expect(find.text('Tapparella'), findsNothing); // non è automatizzata
      expect(find.text('Lampadario'), findsNothing); // senza stanza: solo in Impostazioni
      expect(find.byType(House3D), findsOneWidget);

      await tester.ensureVisible(switchOf('Faretti'));
      await tester.pumpAndSettle();
      await tester.tap(switchOf('Faretti'));
      await tester.pumpAndSettle();
      expect(server.bodies['POST devices/c4dd57000002/channels/1'], {'on': false});
      expect(tester.widget<CasaSwitch>(switchOf('Faretti')).value, isFalse);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Camera sul retro'), findsOneWidget); // ora la carta dice solo questa stanza
      expect(find.text('Faretti'), findsOneWidget); // la riga non si è spostata via

      // un piano: la casa 3D apre quel piano, le carte stanno solo su «Casa»
      await tapText(tester, 'Secondo');
      expect(find.text('Lampada'), findsOneWidget);
      expect(find.text('Faretti'), findsNothing);
      expect(find.text('Secondo piano'), findsOneWidget);
      expect(find.text('Esco di casa'), findsNothing);
      expect(find.text('Stato'), findsNothing);
      final house = tester.widget<House3D>(find.byType(House3D));
      expect((house.camera, house.floor, house.labels), (HouseCamera.floor, 2, true));

      await tester.tap(tabOf('Casa'));
      await tester.pumpAndSettle();
      expect(find.text('Faretti'), findsOneWidget);
      expect(tester.widget<House3D>(find.byType(House3D)).floor, isNull);
      await tapText(tester, 'Esco di casa');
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

    await tester.tap(find.text('Entro in casa'));
    await tester.pumpAndSettle();
    expect(inSheet('Le luci da accendere quando entri. La scelta resta su questo telefono.'), findsOneWidget);
    await tester.tap(inSheet('Luce garage'));
    await tester.pumpAndSettle();
    await tester.tap(inSheet('Salva'));
    await tester.pumpAndSettle();
    expect(prefs.read('casa.entro'), 'a4cf12000001/0');
    expect(server.bodies['POST devices/a4cf12000001/channels/0'], {'on': true});
    expect(find.text('Accesa 1 luce'), findsOneWidget);
    expect(find.text('Accende 1 luce'), findsOneWidget);

    // la seconda volta accende subito, senza foglio
    server.bodies.clear();
    await tester.tap(find.text('Entro in casa'));
    await tester.pumpAndSettle();
    expect(find.byType(ArrivalSheet), findsNothing);
    expect(server.bodies['POST devices/a4cf12000001/channels/0'], {'on': true});

    // tenendola premuta si cambia la scelta
    await tester.longPress(find.text('Entro in casa'));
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

    expect(dimmer, findsOneWidget);
    expect(switchOf('Lampada'), findsNothing); // niente interruttore per il dimmer
    expect(switchOf('Faretti'), findsOneWidget); // le altre luci lo tengono
    final shown = tester.widget<CasaDimmerSlider>(dimmer);
    expect((shown.on, shown.level), (true, 60));
    expect(tester.getSize(dimmer).width, 120); // il canale è più lungo dell'interruttore
    expect(tester.getSize(switchOf('Faretti')).width, lessThan(120));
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

  Finder tvSwitch() => find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Accendi o spegni la TV');

  testWidgets('TV: la carta con l\'interruttore, il telecomando con volume, frecce e app', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();

    expect(find.text('Sala · Spenta'), findsOneWidget);
    await tester.ensureVisible(tvSwitch());
    await tester.pumpAndSettle();
    await tester.tap(tvSwitch());
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'on': true});
    expect(find.text('Sala · Accesa'), findsOneWidget);

    // il resto della carta apre il telecomando
    await tapText(tester, 'TV');
    expect(find.text('Telecomando'), findsOneWidget);
    expect(find.text('Volume 12'), findsOneWidget);
    await tester.tap(find.byTooltip('Alza il volume'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'volume': 'su'});
    await tester.tap(find.byTooltip('OK'));
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'tasto': 'ok'});
    await tapText(tester, 'Netflix');
    expect(server.bodies['POST tv'], {'app': 'netflix'});
    expect(find.text('Sala · Accesa · Netflix'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('TV: la tastiera scrive sulla TV mentre scrivi, Invio la manda, Svuota pulisce solo qui', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(tv: FakeServer.livingRoomTv());
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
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
    expect(server.bodies['POST tv'], {'cancella': 2});
    await tester.enterText(field, 'cinefilo');
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'testo': 'filo'});
    await tester.enterText(field, 'cinema it'); // cambiata in mezzo: cancella fino lì e riscrive
    await tester.pumpAndSettle();
    expect(server.bodies['POST tv'], {'cancella': 4, 'testo': 'ma it'});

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
    expect(find.text('Sala · Da abbinare'), findsOneWidget);
    expect(tvSwitch(), findsNothing); // niente interruttore sulla carta finché non è abbinata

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

  testWidgets('senza TV sul server, o con un server di prima della TV, la carta non c\'è', (tester) async {
    screen(tester, const Size(430, 1400));
    final server = FakeServer(); // GET tv: 404
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(server.calls, contains('GET tv'));
    expect(find.text('Esco di casa'), findsOneWidget);
    expect(find.text('TV'), findsNothing);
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
    expect(find.text('Esco di casa'), findsNothing); // le carte stanno su «Casa»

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
    expect(find.text('Esco di casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Impostazioni dal pulsante in alto: elenco, Shelly che non risponde, nome e stanza di una luce', (tester) async {
    screen(tester, const Size(430, 2600));
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);

    expect(find.text('5 Shelly sulla rete di casa · 1 non risponde'), findsOneWidget);
    expect(find.textContaining('SHELLY_PASSWORD', findRichText: true), findsOneWidget);
    expect(find.text('Interruttore · uscita 2'), findsOneWidget); // i Faretti
    expect(find.text('Senza stanza'), findsOneWidget); // il Lampadario

    await tester.tap(find.text('Lampadario'));
    await tester.pumpAndSettle();
    expect(find.text('Shelly Soggiorno · uscita 1'), findsOneWidget);
    expect(find.text('Tocca la stanza dove si trova la luce'), findsOneWidget);
    // Scala, Giardino e «Nessuna stanza» sono pillole affiancate, non righe intere
    expect(tester.getTopLeft(find.text('Giardino')).dy, tester.getTopLeft(find.text('Scala')).dy);
    expect(tester.getTopLeft(find.text('Giardino')).dx, greaterThan(tester.getTopRight(find.text('Scala')).dx));

    await tester.tap(find.text('Giardino'));
    await tester.pumpAndSettle();
    expect(find.text('Giardino · Esterno'), findsOneWidget);

    await tester.tap(find.text('Salva'));
    await tester.pumpAndSettle();
    expect(server.bodies['PATCH devices/c4dd57000002/channels/0'], {'room': 'giardino', 'label': 'Lampadario'});
    expect(find.text('Lampadario: Giardino'), findsOneWidget);

    await tester.tap(find.byTooltip('Torna alla casa'));
    await tester.pumpAndSettle();
    expect(find.text('Esco di casa'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Impostazioni → Account: cambia nome e password', (tester) async {
    screen(tester, const Size(430, 2600));
    final auth = FakeAuth(name: 'Cristian');
    await tester.pumpWidget(ProviderScope(overrides: fakes(FakeServer(), auth: auth), child: const CasaApp()));
    await tester.pumpAndSettle();
    await openSettingsPage(tester);

    await tapText(tester, 'Cambia nome');
    await tester.enterText(find.descendant(of: find.byType(NameSheet), matching: find.byType(TextField)), ' Doina ');
    await tapText(tester, 'Salva');
    expect(find.byType(NameSheet), findsNothing);
    expect(auth.name, 'Doina');
    expect(find.text('Nome cambiato'), findsOneWidget);
    expect(find.text('Doina'), findsNWidgets(2)); // nella carta e nella riga del nome

    await tapText(tester, 'Cambia password');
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

  testWidgets('tema: scuro senza una scelta, il pulsante in alto passa al chiaro, Impostazioni sceglie «Automatico»', (tester) async {
    screen(tester, const Size(430, 2000));
    final prefs = MemoryPrefsStore();
    await tester.pumpWidget(ProviderScope(overrides: fakes(FakeServer(), prefs: prefs), child: const CasaApp()));
    await tester.pumpAndSettle();
    // anche con Impostazioni aperta sopra, quando la Casa è fuori vista
    bool dark() => Casa.of(tester.element(find.byType(HomePage, skipOffstage: false))).dark;
    expect(dark(), isTrue);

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
    await tapText(tester, 'Automatico');
    expect(dark(), isFalse); // il sistema dei test è chiaro
    expect(prefs.read('casa.tema'), 'automatico');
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
    expect(find.text('Esco di casa'), findsOneWidget);
    expect(auth.remembered, isFalse); // la sessione finirà chiudendo l'app

    await openSettingsPage(tester);
    await tester.scrollUntilVisible(find.text("Esci dall'account"), 300);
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

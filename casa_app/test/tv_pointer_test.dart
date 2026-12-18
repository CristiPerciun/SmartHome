// Il touchpad del puntatore della TV con il server finto: si apre dalla pagina della TV, il dito diventa
// frecce (a raffiche, nell'ordine; in diagonale si alternano), il tocco breve è il clic, la velocità resta
// sul telefono, «Tastiera» apre il foglio che scrive sulla TV e si richiude con Invio. Con la TV che non
// risponde il dito non manda niente.
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/ui/tv_page.dart';
import 'package:casa_app/ui/tv_pointer_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void screen(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Trascina il dito sul touchpad di [by], dal centro.
Future<void> swipe(WidgetTester tester, Offset by) async {
  final finger = await tester.startGesture(tester.getCenter(find.text('Trascina per muovere il puntatore')));
  await finger.moveBy(by);
  await finger.up();
}

void main() {
  testWidgets('Puntatore: si apre dalla TV, il dito diventa frecce, il tocco è il clic, la tastiera nel foglio', (tester) async {
    screen(tester, const Size(430, 932)); // un iPhone 15 Pro Max
    final server = FakeServer(tv: FakeServer.livingRoomTv()..['on'] = true);
    final prefs = MemoryPrefsStore();
    await tester.pumpWidget(app(server, const TvPage(), prefs: prefs));
    await tester.pumpAndSettle();

    // le app restano nella pagina della TV; il touchpad si apre da sotto le frecce
    expect(find.text('Netflix'), findsOneWidget);
    final open = find.text('Touchpad per il puntatore');
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.text('Puntatore'), findsOneWidget);
    expect(find.text('Sala · Accesa'), findsOneWidget);

    // 60 punti a destra con «Media» (12 a freccia): cinque frecce, in una raffica sola
    await swipe(tester, const Offset(60, 0));
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {
      'tasti': ['destra', 'destra', 'destra', 'destra', 'destra'],
    });

    // in diagonale le frecce si alternano
    await swipe(tester, const Offset(24, 24));
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {
      'tasti': ['destra', 'giu', 'destra', 'giu'],
    });

    // il tocco breve è il clic, e arriva dopo le frecce che lo precedono
    final before = server.tvCommands.length;
    await swipe(tester, const Offset(-36, 0));
    await tester.tapAt(tester.getCenter(find.text('Trascina per muovere il puntatore')));
    await tester.pumpAndSettle();
    expect(server.tvCommands.sublist(before), [
      {
        'tasti': ['sinistra', 'sinistra', 'sinistra'],
      },
      {'tasto': 'ok'},
    ]);

    // «Veloce»: 7 punti a freccia, e il telefono se lo ricorda
    await tester.tap(find.text('Veloce'));
    await tester.pumpAndSettle();
    expect(prefs.read('casa.tv.velocita'), 'veloce');
    await swipe(tester, const Offset(0, -14));
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {
      'tasti': ['su', 'su'],
    });

    await tester.tap(find.text('Indietro'));
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {'tasto': 'indietro'});
    await tester.tap(find.text('Clic'));
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {'tasto': 'ok'});

    // la tastiera nel foglio: scrive sulla TV mentre scrivi, Invio la manda e richiude il foglio
    await tester.tap(find.text('Tastiera'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'rai');
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {'testo': 'rai'});
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(server.tvCommands.last, {'tasto': 'invio'});
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Puntatore'), findsOneWidget);

    await tester.tap(find.byTooltip('Torna alla TV'));
    await tester.pumpAndSettle();
    expect(find.text('Telecomando'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Puntatore: con la TV che non risponde il dito non manda niente', (tester) async {
    screen(tester, const Size(430, 932));
    final server = FakeServer(tv: FakeServer.livingRoomTv()..['available'] = false);
    await tester.pumpWidget(app(server, const TvPointerPage()));
    await tester.pumpAndSettle();
    expect(find.text('Sala · Non risponde'), findsOneWidget);
    await swipe(tester, const Offset(60, 0));
    await tester.tapAt(tester.getCenter(find.text('Trascina per muovere il puntatore')));
    await tester.tap(find.text('Clic'));
    await tester.pumpAndSettle();
    expect(server.tvCommands, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });
}

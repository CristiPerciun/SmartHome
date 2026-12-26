// La casa 3D va sulla stanza della luce che si cambia (focus.dart), poi torna da sola alla vista della
// scheda; toccando una scheda torna subito.
import 'dart:async';
import 'dart:convert';

import 'package:casa_app/ui/floor_bar.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/house_3d.dart';
import 'package:casa_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('cambiando una luce la casa va sulla sua stanza, poi torna alla vista della scheda', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final server = FakeServer();
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    House3D house() => tester.widget<House3D>(find.byType(House3D));
    Finder tab(String label) => find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == label);
    final faretti = find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Faretti');
    expect((house().camera, house().room, house().select, house().fit), (HouseCamera.out, null, null, 0.9));

    // i Faretti sono in soggiorno, nella scheda del primo piano: la casa si avvicina al soggiorno e lo contorna
    await tester.tap(tab('Primo'));
    await tester.pumpAndSettle();
    expect((house().camera, house().floor), (HouseCamera.floor, 1));
    await tester.ensureVisible(faretti);
    await tester.pumpAndSettle();
    await tester.tap(faretti);
    await tester.pumpAndSettle();
    expect(server.bodies['POST devices/c4dd57000002/channels/1'], {'on': false});
    expect((house().camera, house().room, house().select, house().floor, house().fit), (HouseCamera.room, 'soggiorno', 'soggiorno', null, null));

    // dopo qualche secondo senza altri cambi torna alla vista della scheda, il primo piano
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect((house().camera, house().room, house().select, house().floor), (HouseCamera.floor, null, null, 1));

    // di nuovo sul soggiorno; una scheda toccata riporta subito alla sua vista
    await tester.tap(faretti);
    await tester.pumpAndSettle();
    expect(house().camera, HouseCamera.room);
    await tester.tap(tab('Secondo'));
    await tester.pumpAndSettle();
    expect((house().camera, house().floor, house().room), (HouseCamera.floor, 2, null));

    await tester.pumpWidget(const SizedBox()); // chiude la pagina e i suoi timer
  });

  testWidgets('l\'albero di Natale: c\'è finché ha una luce, si accende dalla sua riga e la casa ci va', (tester) async {
    tester.view.physicalSize = const Size(430, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    House3D house() => tester.widget<House3D>(find.byType(House3D));
    Finder tab(String label) => find.byWidgetPredicate((w) => w is FloorTabButton && w.filter.label == label);

    // senza una luce sua nel modello non c'è: la casa della prova non ce l'ha
    await tester.pumpWidget(app(FakeServer(), const HomePage()));
    await tester.pumpAndSettle();
    expect(house().prepare, isNot(contains('albero')));
    await tester.pumpWidget(const SizedBox());

    // la prima uscita della Shelly del soggiorno, spenta, è la presa dell'albero
    final data = jsonDecode(jsonEncode(fixture('devices.json'))) as Map<String, dynamic>;
    final plug = (data['devices'] as List<dynamic>).cast<Map<String, dynamic>>().firstWhere((d) => d['id'] == 'c4dd57000002');
    ((plug['channels'] as List<dynamic>).first as Map<String, dynamic>)
      ..['room'] = 'albero'
      ..['label'] = 'Albero di Natale';
    final server = FakeServer(home: data);
    await tester.pumpWidget(app(server, const HomePage()));
    await tester.pumpAndSettle();
    expect(house().attributes['data-rooms']!.split(','), contains('albero'));
    expect(house().lit, isNot(contains('albero')));

    await tester.tap(tab('Primo'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.park_outlined), findsOneWidget);
    expect(find.text('Albero di Natale'), findsOneWidget); // il nome una volta sola, non anche come stanza
    final plugSwitch = find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Albero di Natale');
    await tester.ensureVisible(plugSwitch);
    await tester.pumpAndSettle();
    server.hold = Completer<void>(); // la Shelly non ha ancora risposto
    await tester.tap(plugSwitch);
    await tester.pump();
    expect(house().lit, contains('albero:1')); // le lucine si accendono subito, con l'interruttore
    expect((house().camera, house().room), (HouseCamera.room, 'albero'));
    expect(find.byIcon(Icons.park_rounded), findsOneWidget);
    expect(find.text('Acceso', findRichText: true), findsOneWidget); // l'albero, non «Accesa»
    server.hold!.complete();
    await tester.pumpAndSettle();
    expect(server.bodies['POST devices/c4dd57000002/channels/0'], {'on': true});
    await tester.pumpWidget(const SizedBox());
  });
}

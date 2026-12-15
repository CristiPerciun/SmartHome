// La casa 3D va sulla stanza della luce che si cambia (focus.dart), poi torna da sola alla vista della
// scheda; toccando una scheda torna subito.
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
    final faretti = find.byWidgetPredicate((w) => w is CasaSwitch && w.label == 'Faretti');
    expect((house().camera, house().room, house().select, house().fit), (HouseCamera.out, null, null, 0.9));

    // i Faretti sono in soggiorno: la casa si avvicina al soggiorno e lo contorna
    await tester.ensureVisible(faretti);
    await tester.pumpAndSettle();
    await tester.tap(faretti);
    await tester.pumpAndSettle();
    expect(server.bodies['POST devices/c4dd57000002/channels/1'], {'on': false});
    expect((house().camera, house().room, house().select, house().floor, house().fit), (HouseCamera.room, 'soggiorno', 'soggiorno', null, null));

    // dopo qualche secondo senza altri cambi torna alla casa da fuori
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect((house().camera, house().room, house().select, house().fit), (HouseCamera.out, null, null, 0.9));

    // di nuovo sul soggiorno; una scheda toccata riporta subito alla sua vista
    await tester.tap(faretti);
    await tester.pumpAndSettle();
    expect(house().camera, HouseCamera.room);
    await tester.tap(find.descendant(of: find.byType(PillTabs), matching: find.text('Secondo')));
    await tester.pumpAndSettle();
    expect((house().camera, house().floor, house().room), (HouseCamera.floor, 2, null));

    await tester.pumpWidget(const SizedBox()); // chiude la pagina e i suoi timer
  });
}

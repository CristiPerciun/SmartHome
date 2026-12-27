// Gli avvisi sul telefono: quando si possono accendere e cosa dire quando no, i gruppi, la prova, il telefono che resta
// segnato sul server a ogni apertura, e la pagina giusta quando si tocca un avviso.
import 'package:casa_app/models.dart';
import 'package:casa_app/state/notices.dart';
import 'package:casa_app/state/phone_push.dart';
import 'package:casa_app/state/phone_push_stub.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/ui/gas.dart';
import 'package:casa_app/ui/heating_page.dart';
import 'package:casa_app/ui/home_page.dart';
import 'package:casa_app/ui/notices.dart';
import 'package:casa_app/ui/settings_page.dart';
import 'package:casa_app/ui/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const all = ['termostato', 'gas', 'luci', 'raspberry'];

Finder toggle(String label) => find.byWidgetPredicate((w) => w is CasaSwitch && w.label == label);

bool isOn(WidgetTester tester, String label) => tester.widget<CasaSwitch>(toggle(label)).value;

Future<void> press(WidgetTester tester, Finder what) async {
  await tester.ensureVisible(what);
  await tester.pumpAndSettle();
  await tester.tap(what);
  await tester.pumpAndSettle();
}

/// La pagina «Avvisi» su un telefono, con gli avvisi del server come sono davvero ([old]: un server che non li manda).
Future<FakeServer> openNotices(WidgetTester tester, MemoryPhonePush push, {MemoryPrefsStore? prefs, bool old = false}) async {
  tester.view.physicalSize = const Size(430, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final server = FakeServer()..notices = old ? null : FakeServer.phoneNotices();
  await tester.pumpWidget(app(server, const SettingsTopicPage(SettingsTopic.notices), prefs: prefs, push: push));
  await tester.pumpAndSettle();
  return server;
}

void main() {
  const label = 'Su questo telefono';

  testWidgets('accenderli chiede il permesso e segna il telefono; poi si scelgono i gruppi e si prova', (tester) async {
    final push = MemoryPhonePush(support: PushSupport.ready), prefs = MemoryPrefsStore();
    final server = await openNotices(tester, push, prefs: prefs);
    Map<String, dynamic> sent(String call) => server.bodies[call] as Map<String, dynamic>;
    expect(isOn(tester, label), isFalse);
    expect(find.text('Gas di oggi'), findsNothing);

    await press(tester, toggle(label));
    expect((push.permission, push.key), (PushPermission.granted, 'CHIAVE'));
    expect(sent('POST avvisi/telefono'), {...MemoryPhonePush.phone.toJson(), 'pagina': 'https://casa.test/casa/', 'tipi': all});
    expect(prefs.read('casa.avvisi'), all.join(','));
    expect([for (final k in ['Termostato', 'Gas di oggi', 'Luci', 'Raspberry']) isOn(tester, k)], everyElement(isTrue));
    expect(find.text('Di notte, dalle 22:30 alle 07:30, arriva solo quello che non può aspettare, come un guasto elettrico.'), findsOneWidget);

    await press(tester, toggle('Luci'));
    expect(sent('POST avvisi/telefono')['tipi'], ['termostato', 'gas', 'raspberry']);
    expect(prefs.read('casa.avvisi'), 'termostato,gas,raspberry');

    await press(tester, find.text('Manda un avviso di prova'));
    expect(sent('POST avvisi/prova'), {'endpoint': MemoryPhonePush.phone.endpoint});
    expect(find.text('Mandato: dovrebbe arrivare tra pochi secondi'), findsOneWidget);

    // il server non lo prende: l'interruttore torna com'era
    server.noticesError = 'Il server di casa non risponde';
    await press(tester, toggle('Gas di oggi'));
    expect((isOn(tester, 'Gas di oggi'), prefs.read('casa.avvisi')), (true, 'termostato,gas,raspberry'));

    // spegnerli va sempre, anche se il server non risponde
    await press(tester, toggle(label));
    expect((isOn(tester, label), push.key, prefs.read('casa.avvisi')), (false, null, null));
    expect(find.text('Manda un avviso di prova'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets('quando non si può, dice perché e cosa fare', (tester) async {
    Future<void> says(MemoryPhonePush push, String text, {bool old = false}) async {
      await openNotices(tester, push, old: old);
      expect(find.textContaining(text), findsOneWidget);
      expect(toggle(label), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }

    await says(MemoryPhonePush(support: PushSupport.install), 'solo all\'app nella schermata Home');
    await says(MemoryPhonePush(), 'Questo browser non riceve avvisi');
    await says(MemoryPhonePush(support: PushSupport.ready), 'non sa ancora mandare avvisi', old: true);
    await says(MemoryPhonePush(support: PushSupport.ready, permission: PushPermission.denied), 'Il telefono li ha bloccati');

    // rifiutati quando li si chiede
    final push = MemoryPhonePush(support: PushSupport.ready, answer: PushPermission.denied);
    final server = await openNotices(tester, push);
    await press(tester, toggle(label));
    expect(find.text('Il telefono ha bloccato gli avvisi'), findsOneWidget);
    expect(find.textContaining('Il telefono li ha bloccati'), findsOneWidget);
    expect(server.calls, isNot(contains('POST avvisi/telefono')));
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  testWidgets("un abbonamento che non riesce non resta a metà", (tester) async {
    final push = MemoryPhonePush(support: PushSupport.ready)..error = StateError('niente rete'), prefs = MemoryPrefsStore();
    await openNotices(tester, push, prefs: prefs);
    await press(tester, toggle(label));
    expect(find.textContaining('non è riuscito ad accendere gli avvisi'), findsOneWidget);
    expect((isOn(tester, label), prefs.read('casa.avvisi')), (false, null));
    await tester.pumpWidget(const SizedBox());
  }, variant: const TargetPlatformVariant({TargetPlatform.iOS}));

  Future<FakeServer> openHome(WidgetTester tester, MemoryPhonePush push, {MemoryPrefsStore? prefs}) async {
    tester.view.physicalSize = const Size(430, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final server = FakeServer(heating: FakeServer.calore(), gas: FakeServer.consumi())..notices = FakeServer.phoneNotices();
    await tester.pumpWidget(app(server, const HomePage(), prefs: prefs, push: push));
    await tester.pumpAndSettle();
    return server;
  }

  testWidgets("aprendo l'app il telefono resta segnato, anche se il server o il telefono l'avevano dimenticato", (tester) async {
    final prefs = MemoryPrefsStore({'casa.avvisi': 'gas,luci'});
    final push = MemoryPhonePush(support: PushSupport.ready, permission: PushPermission.granted, key: 'UNA CHIAVE DI PRIMA');
    var server = await openHome(tester, push, prefs: prefs);
    expect(push.key, 'CHIAVE');
    expect((server.bodies['POST avvisi/telefono'] as Map<String, dynamic>)['tipi'], ['gas', 'luci']);
    await tester.pumpWidget(const SizedBox());

    // uscire e rientrare senza chiudere l'app: il server l'aveva dimenticato, e lo segna di nuovo
    server = FakeServer()..notices = FakeServer.phoneNotices();
    Widget home(String who) => HomePage(key: ValueKey(who));
    await tester.pumpWidget(app(server, home('uno'), prefs: prefs, push: push));
    await tester.pumpAndSettle();
    server.calls.clear();
    await tester.pumpWidget(app(server, home('due'), prefs: prefs, push: push));
    await tester.pumpAndSettle();
    expect(server.calls, contains('POST avvisi/telefono'));
    await tester.pumpWidget(const SizedBox());

    // spenti qui, o dalle impostazioni del telefono: il server non si disturba
    server = await openHome(tester, MemoryPhonePush(support: PushSupport.ready, permission: PushPermission.granted));
    expect(server.calls.where((c) => c.contains('avvisi')), isEmpty);
    await tester.pumpWidget(const SizedBox());
    server = await openHome(tester, MemoryPhonePush(support: PushSupport.ready, permission: PushPermission.denied), prefs: prefs);
    expect(server.calls.where((c) => c.contains('avvisi')), isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('toccando un avviso si apre la sua pagina', (tester) async {
    final push = MemoryPhonePush(support: PushSupport.ready, opening: 'riscaldamento');
    await openHome(tester, push);
    expect(find.byType(HeatingPage), findsOneWidget);
    // con l'app già aperta: la pagina di prima si chiude
    push.tap('gas');
    await tester.pumpAndSettle();
    expect(find.byType(HeatingPage), findsNothing);
    expect(find.byType(GasPage), findsOneWidget);
    // la pagina «Avvisi», con sotto l'elenco di Impostazioni
    push.tap('avvisi');
    await tester.pumpAndSettle();
    expect(find.text('Su questo telefono'), findsOneWidget);
    await tester.tap(find.byTooltip('Indietro'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('Spenti'), findsOneWidget);
    push.tap('avvisi');
    await tester.pumpAndSettle();
    push.tap('luci');
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage, skipOffstage: false), findsNothing);
    expect(find.byType(SettingsTopicPage, skipOffstage: false), findsNothing);
    expect(find.byType(CasaScreen), findsOneWidget);
    expect(push.takeOpening(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('come stanno gli avvisi, in una riga', () {
    expect(const NoticesState().on, isFalse);
    const ready = PushSupport.ready;
    final info = NoticesInfo.fromJson(FakeServer.phoneNotices());
    expect([
      noticesLine(const NoticesState()),
      noticesLine(const NoticesState(support: PushSupport.install)),
      noticesLine(const NoticesState(support: ready)),
      noticesLine(const NoticesState(support: ready, permission: PushPermission.denied, on: true)),
      noticesLine(const NoticesState(support: ready, on: true, kinds: {'gas'})),
      noticesLine(NoticesState(support: ready, on: true, kinds: const {'gas', 'luci', 'raspberry'}, info: info, loaded: true)),
    ], ['Non con questo browser', "Solo dall'app nella schermata Home", 'Spenti', 'Bloccati dal telefono', 'Accesi', 'Accesi, 3 gruppi su 4']);
  });
}

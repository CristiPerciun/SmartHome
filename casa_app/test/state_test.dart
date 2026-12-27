// Lo stato dell'app senza schermate: i provider di Riverpod con il server e l'accesso finti.
import 'package:casa_app/house.dart';
import 'package:casa_app/models.dart';
import 'package:casa_app/state/auth.dart';
import 'package:casa_app/state/focus.dart';
import 'package:casa_app/state/home.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:casa_app/state/settings.dart';
import 'package:casa_app/state/view.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Un contenitore con i finti, già con le Shelly lette.
Future<ProviderContainer> loaded(FakeServer server, {AuthService? auth, PrefsStore? prefs}) async {
  final container = ProviderContainer.test(overrides: fakes(server, auth: auth, prefs: prefs));
  container.listen(homeProvider, (_, _) {}); // la tiene viva, come fa la schermata
  await pumpEventQueue();
  return container;
}

DeviceChannel channel(ProviderContainer container, String key) => container.read(homeProvider).channel(key)!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('casa', () {
    test('legge stanze e Shelly e ne ricava stanze, luci accese e stato', () async {
      final container = await loaded(FakeServer());
      final home = container.read(homeProvider);
      expect(home.loading, isFalse);
      expect(home.error, isNull);
      expect(home.rooms.length, 15);
      expect(home.devices.length, 5);
      // la cucina ha solo la tapparella, che non è automatizzata: niente stanza nella Casa
      expect(container.read(roomGroupsProvider).map((g) => g.room.id), ['autorimessa', 'soggiorno', 'camera-retro']);
      expect(container.read(roomLevelsProvider), {'camera-retro': 0.6, 'soggiorno': 1.0});
      expect(container.read(homeSummaryProvider).text, '2 luci accese · Shelly 4 su 5');
      // i riquadri: 2 luci accese su 3 nelle stanze (il Lampadario non ha stanza), 1 Shelly non risponde
      expect(container.read(homeSummaryProvider), const HomeSummary(lightsOn: 2, lights: 3, online: 4, total: 5));
      expect(container.read(homeSummaryProvider).offline, 1);
    });

    test('un comando muove subito l\'interruttore e poi prende la risposta del server', () async {
      final server = FakeServer();
      final container = await loaded(server);
      final faretti = channel(container, 'c4dd57000002/1');
      final sent = container.read(homeProvider.notifier).command(faretti, {'on': false}, on: false);
      // prima della risposta: già spento e «occupato»
      expect(channel(container, 'c4dd57000002/1').channel.isOn, isFalse);
      expect(container.read(homeProvider).busy, contains('c4dd57000002/1'));
      expect(await sent, isNull);
      expect(server.bodies['POST devices/c4dd57000002/channels/1'], {'on': false});
      expect(channel(container, 'c4dd57000002/1').channel.isOn, isFalse);
      expect(container.read(homeProvider).busy, isEmpty);
      expect(container.read(homeSummaryProvider).lightsOn, 1);
    });

    test('se il comando non va l\'uscita torna com\'era e arriva il messaggio', () async {
      final server = FakeServer()..commandError = 503;
      final container = await loaded(server);
      final faretti = channel(container, 'c4dd57000002/1');
      final message = await container.read(homeProvider.notifier).command(faretti, {'on': false}, on: false);
      expect(message, 'La Shelly «Garage» non risponde. Controlla che abbia corrente e che sia sul Wi-Fi di casa.');
      expect(channel(container, 'c4dd57000002/1').channel.isOn, isTrue);
      expect(container.read(homeProvider).busy, isEmpty);
    });

    test('la casa 3D va sulla stanza della luce che cambia, poi torna da sola o con una scheda', () async {
      final container = ProviderContainer.test(
        overrides: [...fakes(FakeServer()), focusHoldProvider.overrideWithValue(const Duration(milliseconds: 60))],
      );
      container.listen(homeProvider, (_, _) {});
      container.listen(focusRoomProvider, (_, _) {});
      container.listen(floorFilterProvider, (_, _) {});
      await pumpEventQueue();
      final faretti = channel(container, 'c4dd57000002/1'); // in soggiorno
      expect(container.read(focusRoomProvider), isNull);

      await container.read(homeProvider.notifier).command(faretti, {'on': false}, on: false);
      expect(container.read(focusRoomProvider), 'soggiorno');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(container.read(focusRoomProvider), isNull); // nessun altro cambio: torna alla vista di prima

      await container.read(homeProvider.notifier).command(faretti, {'on': true}, on: true);
      expect(container.read(focusRoomProvider), 'soggiorno');
      container.read(floorFilterProvider.notifier).show(FloorFilter.primo);
      expect(container.read(focusRoomProvider), isNull); // una scheda toccata la fa tornare subito

      final lampadario = channel(container, 'c4dd57000002/0'); // senza stanza: la casa non si muove
      await container.read(homeProvider.notifier).command(lampadario, {'on': true}, on: true);
      expect(container.read(focusRoomProvider), isNull);
    });

    test('«Esco di casa» spegne tutto e dice quante luci ha spento', () async {
      final server = FakeServer();
      final container = await loaded(server);
      expect(await container.read(homeProvider.notifier).allOff(), const Notice('Spente 2 luci'));
      expect(server.calls, contains('POST scenes/all-off'));
      expect(container.read(homeProvider).allOffBusy, isFalse);
    });

    test('«Entro in casa» accende le luci scelte, una dopo l\'altra, e dice quante', () async {
      final server = FakeServer();
      final container = await loaded(server);
      final garage = channel(container, 'a4cf12000001/0');
      final lampada = channel(container, 'c4dd57000003/0');
      expect(await container.read(homeProvider.notifier).turnOn([garage, lampada]), const Notice('Accese 2 luci'));
      expect(server.bodies['POST devices/a4cf12000001/channels/0'], {'on': true});
      expect(server.bodies['POST devices/c4dd57000003/channels/0'], {'on': true});
      expect(container.read(homeProvider).arriveBusy, isFalse);

      server.commandError = 503;
      expect(await container.read(homeProvider.notifier).turnOn([garage]), const Notice('Nessuna luce accesa (1 non risponde)', error: true));
    });

    test('le luci di «Entro in casa» restano nel browser; quelle sparite escono da sole', () async {
      final prefs = MemoryPrefsStore();
      final container = await loaded(FakeServer(), prefs: prefs);
      container.listen(arrivalLightsProvider, (_, _) {});
      expect(container.read(arrivalLightsProvider), isEmpty);

      container.read(arrivalProvider.notifier).choose(['a4cf12000001/0', 'sparita/0', 'c4dd57000003/0']);
      expect(prefs.read('casa.entro'), 'a4cf12000001/0,sparita/0,c4dd57000003/0');
      expect([for (final i in container.read(arrivalLightsProvider)) i.channel.label], ['Luce garage', 'Lampada']);

      container.read(arrivalProvider.notifier).choose([]);
      expect(prefs.read('casa.entro'), isNull);
      expect(container.read(arrivalLightsProvider), isEmpty);
    });

    test('stanza e nome di un\'uscita vanno al server, poi le Shelly si rileggono', () async {
      final server = FakeServer();
      final container = await loaded(server);
      final lampadario = channel(container, 'c4dd57000002/0');
      final message = await container.read(homeProvider.notifier).assign(lampadario, room: 'soggiorno', label: 'Lampadario');
      expect(server.bodies['PATCH devices/c4dd57000002/channels/0'], {'room': 'soggiorno', 'label': 'Lampadario'});
      expect(server.calls.last, 'GET devices');
      expect(message, const Notice('Lampadario: Soggiorno'));
    });

    test('«Cerca» dice quante Shelly ha trovato', () async {
      final server = FakeServer();
      final container = await loaded(server);
      expect(await container.read(homeProvider.notifier).discover(), const Notice('Trovate 5 Shelly'));
      expect(server.calls, contains('POST discover'));
      expect(container.read(homeProvider).searching, isFalse);
    });

    test('senza server: errore e, con «Riprova», di nuovo i dati', () async {
      final server = FakeServer(down: true);
      final container = await loaded(server);
      expect(container.read(homeProvider).error?.message, 'casa-server non risponde sul Raspberry');
      server.down = false;
      container.read(homeProvider.notifier).retry();
      expect(container.read(homeProvider).loading, isTrue);
      await pumpEventQueue();
      expect(container.read(homeProvider).error, isNull);
      expect(container.read(homeProvider).devices.length, 5);
    });
  });

  group('vista della casa', () {
    test('le schede dei piani: tutte le uscite nell\'ordine della casa, poi un piano alla volta', () async {
      final server = FakeServer();
      final container = await loaded(server);
      container.listen(homeRowsProvider, (_, _) {});
      container.listen(floorTabsProvider, (_, _) {});
      List<String> labels() => [for (final i in container.read(homeRowsProvider)) i.channel.label];

      expect(container.read(floorFilterProvider), FloorFilter.casa);
      expect(labels(), ['Luce garage', 'Faretti', 'Lampada']); // il Lampadario non ha stanza, la tapparella non c'è
      expect(container.read(floorTabsProvider), [FloorFilter.casa, FloorFilter.terra, FloorFilter.primo, FloorFilter.secondo]);
      expect([for (final f in FloorFilter.values) f.label], ['Casa', 'Terra', 'Primo', 'Secondo', 'Fuori']);
      // il piano che ogni scheda apre nella casa 3D, e il nome per esteso (il titolo sopra le luci di un piano)
      expect([for (final f in FloorFilter.values) f.level], [null, 0, 1, 2, null]);
      expect([for (final f in FloorFilter.values) f.title], ['Casa', 'Piano terra', 'Primo piano', 'Secondo piano', 'Fuori']);

      container.read(floorFilterProvider.notifier).show(FloorFilter.primo);
      expect(labels(), ['Faretti']);

      // spegnere una luce non la sposta: la riga resta sotto il dito
      await container.read(homeProvider.notifier).command(channel(container, 'c4dd57000002/1'), {'on': false}, on: false);
      expect(labels(), ['Faretti']);

      container.read(floorFilterProvider.notifier).show(FloorFilter.secondo);
      expect(labels(), ['Lampada']);
      expect(litRoomNames(container.read(roomGroupsProvider)), ['Camera sul retro']);
    });

    test('la bozza della stanza parte dall\'uscita e segue le scelte', () async {
      final container = await loaded(FakeServer());
      final draft = assignDraftProvider('c4dd57000003/0'); // la Lampada, in camera sul retro
      container.listen(draft, (_, _) {});
      expect(container.read(draft).label, 'Lampada');
      expect(container.read(draft).room, 'camera-retro');
      expect(container.read(draft).floor, 2);
      container.read(draft.notifier).pickRoom('cucina');
      expect((container.read(draft).room, container.read(draft).floor), ('cucina', 1));
      container.read(draft.notifier).pickRoom('giardino'); // fuori dal modello: il piano resta
      expect((container.read(draft).room, container.read(draft).floor), ('giardino', 1));
      container.read(draft.notifier).pickRoom(null);
      expect(container.read(draft).room, isNull);
    });
  });

  group('accesso', () {
    test('campi vuoti, password sbagliata, poi dentro', () async {
      final auth = FakeAuth(user: null);
      final container = ProviderContainer.test(overrides: [authServiceProvider.overrideWithValue(auth)]);
      container.listen(loginProvider, (_, _) {});
      container.listen(userIdProvider, (_, _) {});
      final login = container.read(loginProvider.notifier);

      await login.signIn('  ', '');
      expect(container.read(loginProvider).error, 'Inserisci email e password');

      await login.signIn('io@casa.test', 'sbagliata');
      expect(container.read(loginProvider).error, 'Email o password non corrette');
      expect(container.read(loginProvider).busy, isFalse);

      login.togglePassword();
      expect(container.read(loginProvider).showPassword, isTrue);

      await login.signIn(' io@casa.test ', 'giusta');
      await pumpEventQueue();
      expect(container.read(loginProvider).error, isNull);
      expect(container.read(userIdProvider).value, 'io@casa.test');
    });

    test('il nome del saluto: subito quello ricordato, poi quello del server', () async {
      final auth = FakeAuth(name: 'Cristian', freshName: 'Cristi');
      final container = ProviderContainer.test(overrides: [authServiceProvider.overrideWithValue(auth)]);
      container.listen(userNameProvider, (_, _) {});
      await pumpEventQueue();
      expect(container.read(userNameProvider), 'Cristi');
      await auth.signOut();
      await pumpEventQueue();
      expect(container.read(userNameProvider), isNull);
    });
  });

  group('preferenze', () {
    test('il tema scelto resta nel browser; senza una scelta è scuro', () {
      final prefs = MemoryPrefsStore();
      ProviderContainer make() => ProviderContainer.test(overrides: [prefsStoreProvider.overrideWithValue(prefs)]);
      final first = make();
      expect(first.read(themeChoiceProvider), ThemeChoice.dark);
      first.read(themeChoiceProvider.notifier).choose(ThemeChoice.light);
      expect(prefs.read('casa.tema'), 'chiaro');
      expect(make().read(themeChoiceProvider), ThemeChoice.light); // all'apertura dopo
      first.read(themeChoiceProvider.notifier).choose(ThemeChoice.auto);
      expect(prefs.read('casa.tema'), 'automatico'); // le stesse parole legge web/index.html
      expect(make().read(themeChoiceProvider), ThemeChoice.auto);
      first.read(themeChoiceProvider.notifier).choose(ThemeChoice.dark);
      expect(prefs.read('casa.tema'), 'scuro');
      expect(ThemeChoice.light.mode, ThemeMode.light);
    });
  });

  group('frasi e livelli', () {
    test('quanto è accesa una stanza e come lo legge il modello 3D', () {
      final devices = devicesFromJson((fixture('devices.json') as Map<String, dynamic>)['devices']);
      final levels = roomLevels(devices);
      expect(litAttribute(levels), 'camera-retro:0.60,soggiorno:1');
      expect(lightsOn(devices), 2);
      final rooms = [for (final r in (fixture('rooms.json') as Map<String, dynamic>)['rooms'] as List<dynamic>) Room.fromJson(r as Map<String, dynamic>)];
      expect([for (final r in rooms) floorOf(r)], [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, null]);
      final groups = {for (final g in groupByRoom(rooms, devices)) g.room.id: g};
      // la tapparella della cucina non è automatizzata: la cucina non entra tra le stanze della Casa
      expect(groups.containsKey('cucina'), isFalse);
      final tapparella = devices.firstWhere((d) => d.id == 'a4cf12000004');
      expect(channelStatus(DeviceChannel(tapparella, tapparella.channels.single)), 'Ferma al 50%'); // in Impostazioni
      expect(roomStatus(groups['soggiorno']!.items), '1 luce accesa');
      expect(roomStatus(groups['autorimessa']!.items), 'Luci spente');
      expect(channelStatus(groups['soggiorno']!.items.single), 'Accesa · 43 W');
      expect(channelStatus(groups['camera-retro']!.items.single), 'Accesa al 60%');
      // le carte: la parola dell'etichetta, il suo colore e il numero accanto
      expect(channelState(groups['soggiorno']!.items.single), (word: 'Accesa', mood: Mood.ok, value: '43 W'));
      expect(channelState(groups['camera-retro']!.items.single), (word: 'Accesa', mood: Mood.ok, value: '60%'));
      expect(channelState(groups['autorimessa']!.items.single), (word: 'Spenta', mood: Mood.neutral, value: null));
      final offline = DeviceChannel(Device.fromJson({'id': 'x', 'online': false, 'channels': const []}), const Channel(id: 0, kind: 'switch', label: 'X'));
      expect(channelState(offline).word, 'Non risponde');
      expect(lightsInRooms(devices), 3);
      // le righe della Casa: il numero accanto, o la parola
      expect(rowState(groups['soggiorno']!.items.single), '43 W');
      expect(rowState(groups['camera-retro']!.items.single), '60%');
      expect(rowState(groups['autorimessa']!.items.single), 'Spenta');
      expect(litRoomNames(groups.values.toList()), ['Soggiorno', 'Camera sul retro']);
      expect({for (final r in rooms) FloorFilter.of(r)}, {FloorFilter.terra, FloorFilter.primo, FloorFilter.secondo, FloorFilter.fuori});
      expect(FloorFilter.primo.matches(rooms.firstWhere((r) => r.id == 'cucina')), isTrue);
      expect(FloorFilter.casa.matches(rooms.firstWhere((r) => r.id == 'giardino')), isTrue);
    });

    test('Impostazioni: le luci in una riga, i nomi delle uscite e i piani', () {
      Map<String, dynamic> shelly(String id, String model, List<Map<String, dynamic>> channels, {Map<String, dynamic>? fault}) =>
          {'id': id, 'model': model, 'name': '', 'online': fault == null, 'errore': fault, 'channels': channels};
      final sala = shelly('a', 'SHDM-2', [{'id': 0, 'kind': 'light', 'label': 'LED sala', 'room': 'soggiorno'}]);
      final cucina = shelly('b', 'SNSW-102P16EU', [{'id': 0, 'kind': 'switch', 'label': 'Led Cucina', 'room': 'cucina', 'insieme': [1]}]);
      final albero = shelly('c', 'SNSW-102P16EU', [
        {'id': 0, 'kind': 'switch', 'label': 'Albero di Natale', 'room': 'albero'},
        {'id': 1, 'kind': 'switch', 'label': 'SNSW-102P16EU 2', 'room': null},
      ]);
      final fault = {'tipo': 'non_risponde', 'testo': 'La Shelly «Led Cucina» non risponde', 'dal': DateTime(2026, 12, 14, 9, 5).millisecondsSinceEpoch / 1000};
      final casa = devicesFromJson([sala, cucina, albero]);

      expect([for (final d in casa) d.title], ['LED sala', 'Led Cucina', 'Albero di Natale']); // non i codici
      expect([for (final d in casa) for (final ch in d.channels) outputName(DeviceChannel(d, ch))], ['LED sala', 'Led Cucina', 'Albero di Natale', 'Uscita 2']);
      expect([for (final d in casa) d.channels.first.joined], [0, 1, 0]);
      final rooms = [for (final r in (fixture('rooms.json') as Map<String, dynamic>)['rooms'] as List<dynamic>) Room.fromJson(r as Map<String, dynamic>)];
      expect([for (final (floor, items) in outputsByFloor(rooms, casa)) (floor, [for (final (i, room) in items) '${i.channel.label}/${room == null ? '' : roomText(room)}'].join(', '))], [
        ('Primo piano', 'Led Cucina/Cucina, LED sala/Soggiorno, Albero di Natale/Ai piedi della scala'),
        ('Senza stanza', 'SNSW-102P16EU 2/'),
      ]);

      expect(lightsLine(casa), ('3 luci, rispondono tutte', Mood.neutral)); // l'uscita libera non conta
      expect(lightsLine(devicesFromJson([sala])), ('1 luce, risponde', Mood.neutral));
      expect(lightsLine(const []), ('Nessuna luce trovata', Mood.neutral));
      expect(lightsLine(devicesFromJson([shelly('d', 'SHDM-2', [{'id': 0, 'kind': 'light', 'label': 'SHDM-2'}])])), ('Scegli dove sono le luci', Mood.warn));
      final rotta = shelly('b', 'SNSW-102P16EU', cucina['channels'] as List<Map<String, dynamic>>, fault: fault);
      expect(lightsLine(devicesFromJson([sala, rotta, albero])), ('Led Cucina: non risponde', Mood.danger));
      expect(lightsLine(devicesFromJson([shelly('a', 'SHDM-2', const [], fault: fault), rotta])), ('2 hanno un problema', Mood.danger));
      final since = devicesFromJson([rotta]).single.problem!.since!;
      expect((sinceText(since, DateTime(2026, 12, 14, 10)), sinceText(since, DateTime(2026, 12, 15))), ('Dalle 9:05', 'Dal 14 dicembre alle 9:05'));

      expect((listed(const []), listed(['A']), listed(['A', 'B']), listed(['A', 'B', 'C'])), ('', 'A', 'A e B', 'A, B e C'));
      expect((versionText('20261227-144622'), versionText(''), versionText('prova')), ('app del 27 dicembre, 14:46', null, null));
    });

    test('la data e il saluto in alto', () {
      expect(longDate(DateTime(2026, 12, 14)), 'Lunedì 14 dicembre');
      expect(longDate(DateTime(2027, 1, 3)), 'Domenica 3 gennaio');
      expect(greeting(' Cristian '), 'Ciao, Cristian');
      expect(greeting(''), 'Ciao');
      expect(greeting(null), 'Ciao');
    });
  });
}

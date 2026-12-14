// L'accesso con gli account di casa (CasaAuthService) contro un casa-server finto: login,
// sessione ricordata o no («Ricordami»), uscita, messaggi d'errore, nome e password da Impostazioni.
import 'dart:convert';

import 'package:casa_app/state/auth.dart';
import 'package:casa_app/state/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response jsonResponse(Object? body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json'},
    );

/// Lascia arrivare gli eventi dello stream.
Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  final base = Uri.parse('https://casa.test/casa/api/');

  test('entra, ricorda la sessione ed esce', () async {
    final requests = <http.Request>[];
    final server = MockClient((r) async {
      requests.add(r);
      return switch (r.url.path) {
        '/casa/api/login' => jsonResponse({'token': 'tok-1', 'email': 'io@casa.test'}),
        '/casa/api/logout' => jsonResponse({'ok': true}),
        _ => jsonResponse({'detail': 'Not Found'}, 404),
      };
    });
    final store = MemorySessionStore();
    final auth = CasaAuthService(base: base, client: server, store: store);
    final users = <String?>[];
    final listening = auth.userIds().listen(users.add);
    await settle();
    expect(users, [null]);
    expect(await auth.token(), isNull);

    await auth.signIn('io@casa.test', 'una-password-lunga');
    await settle();
    final login = requests.single;
    expect((login.method, login.url.toString()), ('POST', 'https://casa.test/casa/api/login'));
    expect(jsonDecode(login.body), {'email': 'io@casa.test', 'password': 'una-password-lunga'});
    expect(login.headers['Authorization'], isNull);
    expect(users, [null, 'io@casa.test']);
    expect(await auth.token(), 'tok-1');

    // riaprendo l'app la sessione c'è ancora
    final reopened = CasaAuthService(base: base, client: server, store: store);
    expect(await reopened.userIds().first, 'io@casa.test');
    expect(await reopened.token(), 'tok-1');

    await auth.signOut();
    await settle();
    expect(users.last, isNull);
    expect(store.read(), isNull);
    expect(await auth.token(), isNull);
    expect(requests.last.url.path, '/casa/api/logout');
    expect(requests.last.headers['Authorization'], 'Bearer tok-1');
    await listening.cancel();
  });

  test('nome e password da Impostazioni; senza «Ricordami» la sessione non resta', () async {
    final requests = <http.Request>[];
    final server = MockClient((r) async {
      requests.add(r);
      final body = r.body.isEmpty ? null : jsonDecode(r.body) as Map<String, dynamic>;
      return switch ((r.method, r.url.path)) {
        ('POST', '/casa/api/login') => jsonResponse({'token': 'tok-1', 'email': 'io@casa.test', 'name': 'Cristian'}),
        ('PATCH', '/casa/api/me') => jsonResponse({'email': 'io@casa.test', 'name': 'Doina'}),
        ('POST', '/casa/api/me/password') when body?['current'] == 'giusta' => jsonResponse({'ok': true, 'closed': 2}),
        ('POST', '/casa/api/me/password') => jsonResponse({'detail': 'La password attuale non è giusta'}, 400),
        _ => jsonResponse({'detail': 'Not Found'}, 404),
      };
    });
    final store = MemorySessionStore();
    final auth = CasaAuthService(base: base, client: server, store: store);
    await auth.signIn('io@casa.test', 'giusta', remember: false);
    expect(store.read()!.remember, isFalse);

    await auth.changeName('  Doina ');
    final rename = requests.last;
    expect((rename.method, rename.url.path), ('PATCH', '/casa/api/me'));
    expect(jsonDecode(rename.body), {'name': '  Doina '});
    expect(rename.headers['Authorization'], 'Bearer tok-1');
    expect(auth.userName, 'Doina');
    expect((store.read()!.name, store.read()!.remember), ('Doina', false)); // resta dov'era la sessione

    expect(await auth.changePassword('giusta', 'nuova-password'), 2);
    expect(jsonDecode(requests.last.body), {'current': 'giusta', 'new': 'nuova-password'});
    await expectLater(
      auth.changePassword('sbagliata', 'nuova-password'),
      throwsA(isA<AuthFailure>().having((e) => e.message, 'message', 'La password attuale non è giusta')),
    );
    expect(await auth.token(), 'tok-1'); // questa sessione resta aperta
  });

  test('mostra i messaggi del server', () async {
    Future<String> failure(http.Response Function() reply) async {
      final auth = CasaAuthService(base: base, client: MockClient((_) async => reply()), store: MemorySessionStore());
      try {
        await auth.signIn('io@casa.test', 'sbagliata');
        return 'nessun errore';
      } on AuthFailure catch (e) {
        expect(await auth.token(), isNull);
        return e.message;
      }
    }

    expect(await failure(() => jsonResponse({'detail': 'Email o password non corrette'}, 401)), 'Email o password non corrette');
    expect(await failure(() => jsonResponse({'detail': 'Troppi tentativi: riprova tra 15 minuti'}, 429)),
        'Troppi tentativi: riprova tra 15 minuti');
    expect(await failure(() => http.Response('<html>502 Bad Gateway</html>', 502)), 'casa-server non risponde sul Raspberry');
    expect(await failure(() => jsonResponse({'ok': true})), 'Risposta inattesa dal server');
    expect(await failure(() => throw http.ClientException('XMLHttpRequest error.')),
        'Il server di casa non risponde: controlla la connessione');
  });

  test('il nome del saluto: dal login, poi riletto dal server', () async {
    var name = 'Cristian';
    final requests = <http.Request>[];
    final server = MockClient((r) async {
      requests.add(r);
      return switch (r.url.path) {
        '/casa/api/login' => jsonResponse({'token': 'tok-1', 'email': 'io@casa.test', 'name': 'Cristian'}),
        '/casa/api/me' => jsonResponse({'email': 'io@casa.test', 'name': name}),
        _ => jsonResponse({'detail': 'Not Found'}, 404),
      };
    });
    final store = MemorySessionStore();
    final auth = CasaAuthService(base: base, client: server, store: store);
    expect(auth.userName, isNull);
    await auth.signIn('io@casa.test', 'una-password-lunga');
    expect(auth.userName, 'Cristian');
    expect(store.read()?.name, 'Cristian');

    name = 'Cristi'; // cambiato sul Raspberry con «utenti.py nome»
    expect(await auth.refreshName(), 'Cristi');
    expect((requests.last.url.path, requests.last.headers['Authorization']), ('/casa/api/me', 'Bearer tok-1'));
    expect(CasaAuthService(base: base, client: server, store: store).userName, 'Cristi'); // ricordato

    final offline = CasaAuthService(base: base, client: MockClient((_) async => throw http.ClientException('offline')), store: store);
    expect(await offline.refreshName(), 'Cristi'); // senza rete resta quello di prima
  });

  test('si esce anche quando il server non risponde', () async {
    final store = MemorySessionStore(const Session(email: 'io@casa.test', token: 'tok-1'));
    final auth = CasaAuthService(
      base: base,
      client: MockClient((_) async => throw http.ClientException('offline')),
      store: store,
    );
    expect(await auth.userIds().first, 'io@casa.test');
    await auth.signOut();
    expect(store.read(), isNull);
    expect(await auth.token(), isNull);
  });
}

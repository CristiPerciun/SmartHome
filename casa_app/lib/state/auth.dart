// Accesso all'app: chi è collegato e il modulo «Entra».
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../api.dart';
import 'session_store.dart';

/// L'accesso. In produzione sono gli account di casa, controllati da casa-server sul
/// Raspberry; nei test e nella demo un accesso finto.
abstract interface class AuthService {
  /// L'id dell'utente collegato, o null quando non c'è nessuno; il primo valore arriva subito.
  Stream<String?> userIds();

  /// Lancia [AuthFailure] con il messaggio da mostrare. Con [remember] falso la sessione finisce
  /// quando si chiude l'app.
  Future<void> signIn(String email, String password, {bool remember = true});

  Future<void> signOut();

  /// Il token che casa-server verifica a ogni richiesta, o null se nessuno è collegato.
  Future<String?> token();

  /// Il nome per il saluto («Ciao, Cristian»), o null: quello che l'app ricorda.
  String? get userName;

  /// Rilegge il nome dal server (cambiato da un altro telefono o con utenti.py) e lo dà; senza
  /// rete resta quello di prima.
  Future<String?> refreshName();

  /// Il nome del saluto, da Impostazioni (vuoto: l'app dice solo «Ciao»). Lancia [AuthFailure].
  Future<void> changeName(String name);

  /// La password, da Impostazioni: serve quella attuale. Dà quante sessioni di altri telefoni o
  /// browser ha chiuso il server; questa resta aperta. Lancia [AuthFailure].
  Future<int> changePassword(String current, String next);
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Gli account di casa: casa-server controlla email e password e risponde con un token di
/// sessione, che il browser ricorda finché non si esce (o il Raspberry chiude la sessione).
class CasaAuthService implements AuthService {
  CasaAuthService({Uri? base, http.Client? client, SessionStore? store})
      : _base = base ?? defaultApiBase(),
        _client = client ?? http.Client(),
        _store = store ?? browserSessionStore() {
    _session = _store.read();
  }

  final Uri _base;
  final http.Client _client;
  final SessionStore _store;
  final _changes = StreamController<String?>.broadcast();
  Session? _session;

  /// L'id dell'utente è la sua email.
  @override
  Stream<String?> userIds() async* {
    yield _session?.email;
    yield* _changes.stream;
  }

  @override
  Future<void> signIn(String email, String password, {bool remember = true}) async {
    final Map<String, dynamic> data;
    try {
      data = await sendJson(_client, 'POST', _base.resolve('login'), body: {'email': email, 'password': password});
    } on ApiException catch (e) {
      // il server dice già cosa mostrare: password sbagliata, troppi tentativi, nessun account
      throw AuthFailure(e.message);
    }
    if (data case {'token': final String token, 'email': final String mail}) {
      _set(Session(email: mail, token: token, name: data['name'] is String ? data['name'] as String : '', remember: remember));
    } else {
      throw const AuthFailure('Risposta inattesa dal server');
    }
  }

  @override
  Future<void> signOut() async {
    final token = _session?.token;
    _set(null);
    if (token == null) return;
    try {
      await sendJson(_client, 'POST', _base.resolve('logout'), token: token);
    } on ApiException {
      // senza rete, o sessione già chiusa: in questo browser è comunque chiusa
    }
  }

  @override
  Future<String?> token() async => _session?.token;

  @override
  String? get userName {
    final name = _session?.name ?? '';
    return name.isEmpty ? null : name;
  }

  @override
  Future<String?> refreshName() async {
    final session = _session;
    if (session == null) return null;
    try {
      final data = await sendJson(_client, 'GET', _base.resolve('me'), token: session.token);
      // la stessa sessione di prima: chi è uscito o è entrato con un altro account nel frattempo non cambia
      if (data['name'] case final String name when identical(_session, session) && name != session.name) {
        _session = session.withName(name);
        _store.write(_session!);
      }
    } on ApiException {
      // senza rete resta il nome di prima; una sessione chiusa la fa vedere la schermata Casa
    }
    return userName;
  }

  @override
  Future<void> changeName(String name) async {
    final session = _session;
    if (session == null) throw const AuthFailure('Non sei collegato');
    final Map<String, dynamic> data;
    try {
      data = await sendJson(_client, 'PATCH', _base.resolve('me'), token: session.token, body: {'name': name});
    } on ApiException catch (e) {
      throw AuthFailure(e.message);
    }
    final saved = data['name'] is String ? data['name'] as String : name.trim();
    if (identical(_session, session)) {
      _session = session.withName(saved);
      _store.write(_session!);
    }
  }

  @override
  Future<int> changePassword(String current, String next) async {
    final session = _session;
    if (session == null) throw const AuthFailure('Non sei collegato');
    try {
      final data = await sendJson(_client, 'POST', _base.resolve('me/password'),
          token: session.token, body: {'current': current, 'new': next});
      return data['closed'] is int ? data['closed'] as int : 0;
    } on ApiException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  void _set(Session? session) {
    _session = session;
    if (session == null) {
      _store.clear();
    } else {
      _store.write(session);
    }
    _changes.add(session?.email);
  }
}

final authServiceProvider = Provider<AuthService>((ref) => CasaAuthService());

/// L'id dell'utente collegato, o null.
final userIdProvider = StreamProvider<String?>((ref) => ref.watch(authServiceProvider).userIds());

/// Il nome per il saluto: subito quello ricordato, poi quello riletto dal server.
class UserNameNotifier extends Notifier<String?> {
  @override
  String? build() {
    final user = ref.watch(userIdProvider).value;
    final auth = ref.watch(authServiceProvider);
    if (user == null) return null;
    Future.microtask(() async {
      final fresh = await auth.refreshName();
      if (ref.mounted && fresh != state) state = fresh;
    });
    return auth.userName;
  }

  /// Dopo «Cambia nome» in Impostazioni.
  void set(String? name) => state = (name == null || name.isEmpty) ? null : name;
}

final userNameProvider = NotifierProvider<UserNameNotifier, String?>(UserNameNotifier.new);

class LoginState {
  const LoginState({this.busy = false, this.error, this.showPassword = false, this.remember = true});

  final bool busy;
  final String? error;
  final bool showPassword;

  /// «Ricordami»: resta collegato anche chiudendo l'app.
  final bool remember;
}

/// Il modulo «Entra»: controlla i campi, chiama l'accesso e tiene l'errore da mostrare.
class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  void togglePassword() => state = LoginState(error: state.error, showPassword: !state.showPassword, remember: state.remember);

  void toggleRemember() => state = LoginState(error: state.error, showPassword: state.showPassword, remember: !state.remember);

  Future<void> signIn(String email, String password) async {
    if (state.busy) return;
    final show = state.showPassword;
    final remember = state.remember;
    final mail = email.trim();
    if (mail.isEmpty || password.isEmpty) {
      state = LoginState(error: 'Inserisci email e password', showPassword: show, remember: remember);
      return;
    }
    state = LoginState(busy: true, showPassword: show, remember: remember);
    final auth = ref.read(authServiceProvider);
    try {
      await auth.signIn(mail, password, remember: remember);
      // Entrato: la pagina di accesso se ne va e con lei questo stato.
      if (ref.mounted) state = LoginState(showPassword: show, remember: remember);
    } on AuthFailure catch (e) {
      if (ref.mounted) state = LoginState(error: e.message, showPassword: show, remember: remember);
    }
  }
}

final loginProvider = NotifierProvider.autoDispose<LoginController, LoginState>(LoginController.new);

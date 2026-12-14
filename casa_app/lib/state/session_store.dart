// Dove l'app ricorda le cose tra un'apertura e l'altra (la sessione e le preferenze, come il
// tema): nel browser il localStorage, fuori dal web (nei test) la memoria.
import 'session_store_stub.dart' if (dart.library.js_interop) 'session_store_web.dart' as platform;

/// La sessione che casa-server dà al login: chi è entrato, il nome per il saluto (può essere
/// vuoto) e il token da mandare a ogni richiesta.
class Session {
  const Session({required this.email, required this.token, this.name = '', this.remember = true});

  final String email;
  final String token;
  final String name;

  /// «Ricordami» dell'accesso: la sessione resta anche chiudendo l'app; se no finisce quando si
  /// chiude l'app (o la scheda del browser).
  final bool remember;

  Session withName(String name) => Session(email: email, token: token, name: name, remember: remember);
}

abstract interface class SessionStore {
  Session? read();

  void write(Session session);

  void clear();
}

/// Le preferenze di questo telefono o tablet, per chiave.
abstract interface class PrefsStore {
  String? read(String key);

  void write(String key, String value);

  void remove(String key);
}

/// Quella del browser: con «Ricordami» resta anche chiudendo l'app, finché non si esce dall'account.
SessionStore browserSessionStore() => platform.browserSessionStore();

/// Le preferenze del browser: restano anche uscendo dall'account.
PrefsStore browserPrefsStore() => platform.browserPrefsStore();

/// In memoria: nei test, e fuori dal web.
class MemorySessionStore implements SessionStore {
  MemorySessionStore([this._session]);

  Session? _session;

  @override
  Session? read() => _session;

  @override
  void write(Session session) => _session = session;

  @override
  void clear() => _session = null;
}

class MemoryPrefsStore implements PrefsStore {
  MemoryPrefsStore([Map<String, String>? values]) : _values = {...?values};

  final Map<String, String> _values;

  @override
  String? read(String key) => _values[key];

  @override
  void write(String key, String value) => _values[key] = value;

  @override
  void remove(String key) => _values.remove(key);
}

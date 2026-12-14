// Nel browser la sessione e le preferenze stanno nel localStorage della pagina: restano anche
// chiudendo l'app o riavviando il telefono; la sessione finché non si esce dall'account.
import 'package:web/web.dart' as web;

import 'session_store.dart';

const _emailKey = 'casa.email';
const _tokenKey = 'casa.token';
const _nameKey = 'casa.nome';

SessionStore browserSessionStore() => _LocalStorage();

PrefsStore browserPrefsStore() => _LocalPrefs();

class _LocalStorage implements SessionStore {
  @override
  Session? read() {
    try {
      final storage = web.window.localStorage;
      final email = storage.getItem(_emailKey);
      final token = storage.getItem(_tokenKey);
      if (email == null || email.isEmpty || token == null || token.isEmpty) return null;
      return Session(email: email, token: token, name: storage.getItem(_nameKey) ?? '');
    } catch (_) {
      return null; // localStorage spento (certe navigazioni private): si entra a ogni apertura
    }
  }

  @override
  void write(Session session) {
    try {
      web.window.localStorage
        ..setItem(_emailKey, session.email)
        ..setItem(_tokenKey, session.token)
        ..setItem(_nameKey, session.name);
    } catch (_) {
      // senza localStorage la sessione dura finché la pagina resta aperta
    }
  }

  @override
  void clear() {
    try {
      web.window.localStorage
        ..removeItem(_emailKey)
        ..removeItem(_tokenKey)
        ..removeItem(_nameKey);
    } catch (_) {
      // niente da cancellare
    }
  }
}

class _LocalPrefs implements PrefsStore {
  @override
  String? read(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null; // senza localStorage valgono le scelte predefinite
    }
  }

  @override
  void write(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {
      // la scelta vale finché la pagina resta aperta
    }
  }

  @override
  void remove(String key) {
    try {
      web.window.localStorage.removeItem(key);
    } catch (_) {
      // niente da cancellare
    }
  }
}

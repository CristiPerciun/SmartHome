// Nel browser le preferenze stanno nel localStorage della pagina: restano anche chiudendo l'app o
// riavviando il telefono. La sessione pure, con «Ricordami» e finché non si esce dall'account;
// senza «Ricordami» sta nel sessionStorage, che il browser svuota quando si chiude l'app.
import 'package:web/web.dart' as web;

import 'session_store.dart';

const _emailKey = 'casa.email';
const _tokenKey = 'casa.token';
const _nameKey = 'casa.nome';

SessionStore browserSessionStore() => _BrowserSession();

PrefsStore browserPrefsStore() => _LocalPrefs();

class _BrowserSession implements SessionStore {
  @override
  Session? read() => _read(() => web.window.localStorage, remember: true) ?? _read(() => web.window.sessionStorage, remember: false);

  @override
  void write(Session session) {
    // una sessione sola: quella dell'altro posto si toglie
    _clear(() => session.remember ? web.window.sessionStorage : web.window.localStorage);
    try {
      (session.remember ? web.window.localStorage : web.window.sessionStorage)
        ..setItem(_emailKey, session.email)
        ..setItem(_tokenKey, session.token)
        ..setItem(_nameKey, session.name);
    } catch (_) {
      // senza storage la sessione dura finché la pagina resta aperta
    }
  }

  @override
  void clear() {
    _clear(() => web.window.localStorage);
    _clear(() => web.window.sessionStorage);
  }

  static Session? _read(web.Storage Function() storage, {required bool remember}) {
    try {
      final s = storage();
      final email = s.getItem(_emailKey);
      final token = s.getItem(_tokenKey);
      if (email == null || email.isEmpty || token == null || token.isEmpty) return null;
      return Session(email: email, token: token, name: s.getItem(_nameKey) ?? '', remember: remember);
    } catch (_) {
      return null; // storage spento (certe navigazioni private): si entra a ogni apertura
    }
  }

  static void _clear(web.Storage Function() storage) {
    try {
      storage()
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

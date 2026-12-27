// Gli avvisi del telefono, visti dal browser: se li sa ricevere, il permesso, e l'abbonamento al servizio di Apple o Google
// a cui casa-server li manda. Fuori dal web (nei test) un telefono finto.
import 'phone_push_stub.dart' if (dart.library.js_interop) 'phone_push_web.dart' as platform;

/// [install]: un iPhone con l'app aperta in Safari. Gli avvisi li riceve solo l'app aggiunta alla schermata Home.
enum PushSupport { ready, install, none }

/// Il permesso del telefono: [ask] vuol dire che non lo si è ancora chiesto.
enum PushPermission { ask, granted, denied }

/// Dove e come cifrare gli avvisi per questo telefono.
class PhoneKeys {
  const PhoneKeys({required this.endpoint, required this.p256dh, required this.auth});

  final String endpoint, p256dh, auth;

  Map<String, dynamic> toJson() => {'endpoint': endpoint, 'p256dh': p256dh, 'auth': auth};
}

abstract interface class PhonePush {
  PushSupport get support;

  PushPermission get permission;

  /// Dove sta l'app: è l'indirizzo che un avviso apre.
  String get page;

  /// Chiede il permesso. Va chiamata subito, dentro il tocco: dopo un'attesa l'iPhone non mostra la domanda.
  Future<PushPermission> ask();

  /// L'abbonamento di questo telefono, se c'è ed è per la chiave [serverKey] (null: una qualsiasi).
  Future<PhoneKeys?> current([String? serverKey]);

  /// Abbona questo telefono agli avvisi firmati con [serverKey].
  Future<PhoneKeys> subscribe(String serverKey);

  Future<void> unsubscribe();

  /// Cosa aprire, se l'app è partita da un avviso («riscaldamento», «gas», …). Una volta sola.
  String? takeOpening();

  /// Gli avvisi toccati con l'app già aperta.
  Stream<String> get openings;
}

PhonePush browserPhonePush() => platform.browserPhonePush();

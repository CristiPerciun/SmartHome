// Fuori dal web (nei test): un telefono finto, che si abbona e tiene il conto.
import 'dart:async';

import 'phone_push.dart';

PhonePush browserPhonePush() => MemoryPhonePush();

class MemoryPhonePush implements PhonePush {
  MemoryPhonePush({this.support = PushSupport.none, this.permission = PushPermission.ask, this.answer = PushPermission.granted, this.opening, this.key});

  @override
  PushSupport support;

  @override
  PushPermission permission;

  /// Cosa risponde chi ha in mano il telefono, quando gli si chiede il permesso.
  PushPermission answer;
  String? opening;

  /// La chiave del server a cui è abbonato; null: non lo è.
  String? key;

  /// Se non è null, abbonarsi non riesce.
  Object? error;

  final _taps = StreamController<String>.broadcast(sync: true);

  static const phone = PhoneKeys(endpoint: 'https://web.push.apple.com/telefono', p256dh: 'chiave', auth: 'segreto');

  @override
  String get page => 'https://casa.test/casa/';

  @override
  Future<PushPermission> ask() async => permission = answer;

  @override
  Future<PhoneKeys?> current([String? serverKey]) async => key == null || (serverKey != null && serverKey != key) ? null : phone;

  @override
  Future<PhoneKeys> subscribe(String serverKey) async {
    if (error case final e?) throw e;
    key = serverKey;
    return phone;
  }

  @override
  Future<void> unsubscribe() async => key = null;

  @override
  String? takeOpening() {
    final o = opening;
    opening = null;
    return o;
  }

  /// Un avviso toccato con l'app aperta.
  void tap(String what) => _taps.add(what);

  @override
  Stream<String> get openings => _taps.stream;
}

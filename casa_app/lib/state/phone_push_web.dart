// Nel browser: il service worker web/avvisi/sw.js, che riceve gli avvisi anche ad app chiusa, e l'abbonamento del telefono.
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'phone_push.dart';

PhonePush browserPhonePush() => _BrowserPush();

const _script = 'avvisi/sw.js', _scope = 'avvisi/';

class _BrowserPush implements PhonePush {
  _BrowserPush() {
    if (support != PushSupport.ready) return;
    _worker.addEventListener('message', ((web.MessageEvent e) {
      final data = e.data;
      if (data.isA<JSObject>()) {
        final what = (data as JSObject)['apri'];
        if (what.isA<JSString>()) _taps.add((what as JSString).toDart);
      }
    }).toJS);
    _worker.startMessages();
  }

  final _taps = StreamController<String>.broadcast();

  static web.ServiceWorkerContainer get _worker => web.window.navigator.serviceWorker;

  @override
  PushSupport get support {
    final phone = web.window.navigator as JSObject;
    if (globalContext.has('PushManager') && globalContext.has('Notification') && phone.has('serviceWorker')) return PushSupport.ready;
    // solo Safari ha «standalone»: falso vuol dire che l'app è aperta nel browser e non dalla schermata Home
    final standalone = phone.has('standalone') ? phone['standalone'] : null;
    return standalone.isA<JSBoolean>() && !(standalone as JSBoolean).toDart ? PushSupport.install : PushSupport.none;
  }

  @override
  PushPermission get permission => support == PushSupport.ready ? _read(web.Notification.permission) : PushPermission.ask;

  static PushPermission _read(String word) => switch (word) {
        'granted' => PushPermission.granted,
        'denied' => PushPermission.denied,
        _ => PushPermission.ask,
      };

  @override
  String get page => Uri.parse(web.document.baseURI).replace(query: '').toString().split('?').first.split('#').first;

  @override
  Future<PushPermission> ask() async => _read((await web.Notification.requestPermission().toDart).toDart);

  @override
  Future<PhoneKeys?> current([String? serverKey]) async {
    if (support != PushSupport.ready) return null;
    final where = await _worker.getRegistration('$page$_scope').toDart;
    final sub = await where?.pushManager.getSubscription().toDart;
    if (sub == null) return null;
    final key = sub.options.applicationServerKey;
    return serverKey != null && key != null && _text(key.toDart.asUint8List()) != serverKey ? null : _keys(sub);
  }

  @override
  Future<PhoneKeys> subscribe(String serverKey) async {
    final where = await _worker.register(_script.toJS, web.RegistrationOptions(scope: _scope)).toDart;
    // appena registrato il service worker si sta ancora avviando, e senza non ci si può abbonare
    for (var i = 0; where.active == null && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final old = await where.pushManager.getSubscription().toDart;
    if (old != null) {
      final key = old.options.applicationServerKey;
      if (key == null || _text(key.toDart.asUint8List()) == serverKey) return _keys(old);
      await old.unsubscribe().toDart; // era per un'altra chiave: il server è stato reinstallato
    }
    final options = web.PushSubscriptionOptionsInit(userVisibleOnly: true, applicationServerKey: _bytes(serverKey).toJS);
    return _keys(await where.pushManager.subscribe(options).toDart);
  }

  @override
  Future<void> unsubscribe() async {
    if (support != PushSupport.ready) return;
    final where = await _worker.getRegistration('$page$_scope').toDart;
    final sub = await where?.pushManager.getSubscription().toDart;
    await sub?.unsubscribe().toDart;
  }

  @override
  String? takeOpening() {
    final here = Uri.parse(web.window.location.href);
    final what = here.queryParameters['apri'];
    if (what == null) return null;
    // via dall'indirizzo: ricaricando l'app non deve riaprirsi la stessa pagina
    final rest = {...here.queryParameters}..remove('apri');
    final hash = here.hasFragment ? '#${here.fragment}' : '';
    final query = rest.isEmpty ? '' : '?${Uri(queryParameters: rest).query}';
    web.window.history.replaceState(web.window.history.state, '', '${here.path}$query$hash');
    return what;
  }

  @override
  Stream<String> get openings => _taps.stream;

  static PhoneKeys _keys(web.PushSubscription s) => PhoneKeys(
        endpoint: s.endpoint,
        p256dh: _text(s.getKey('p256dh')!.toDart.asUint8List()),
        auth: _text(s.getKey('auth')!.toDart.asUint8List()),
      );

  /// base64url senza gli «=», come lo scrive casa-server.
  static String _text(Uint8List bytes) => base64Url.encode(bytes).replaceAll('=', '');

  static Uint8List _bytes(String text) => base64Url.decode(text.padRight((text.length + 3) ~/ 4 * 4, '='));
}

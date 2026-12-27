// Gli avvisi sul telefono (Impostazioni → Avvisi): se questo telefono li riceve, di che cosa, e la prova. Li manda
// casa-server, anche ad app chiusa. La scelta resta scritta anche qui: rientrando nell'account, o se il server dimentica
// il telefono, l'app lo segna di nuovo da sola.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../models.dart';
import 'home.dart';
import 'phone_push.dart';
import 'settings.dart';

final phonePushProvider = Provider<PhonePush>((ref) => browserPhonePush());

final noticesProvider = NotifierProvider<NoticesNotifier, NoticesState>(NoticesNotifier.new);

class NoticesState {
  const NoticesState({
    this.info = const NoticesInfo(),
    this.loaded = false,
    this.support = PushSupport.none,
    this.permission = PushPermission.ask,
    this.on = false,
    this.kinds = const {},
    this.busy = false,
  });

  /// Quello che dice il server: se li manda, i gruppi, le ore della notte.
  final NoticesInfo info;
  final bool loaded;
  final PushSupport support;
  final PushPermission permission;

  /// Questo telefono li riceve.
  final bool on;

  /// I gruppi scelti; quando sono spenti, quelli da cui si riparte.
  final Set<String> kinds;
  final bool busy;

  NoticesState copyWith({NoticesInfo? info, bool? loaded, PushPermission? permission, bool? on, Set<String>? kinds, bool? busy}) => NoticesState(
        info: info ?? this.info,
        loaded: loaded ?? this.loaded,
        support: support,
        permission: permission ?? this.permission,
        on: on ?? this.on,
        kinds: kinds ?? this.kinds,
        busy: busy ?? this.busy,
      );
}

class NoticesNotifier extends Notifier<NoticesState> {
  static const key = 'casa.avvisi';

  PhonePush get _push => ref.read(phonePushProvider);
  CasaApi get _api => ref.read(apiProvider);

  @override
  NoticesState build() {
    ref.watch(apiProvider);
    final push = ref.watch(phonePushProvider);
    final saved = _saved();
    return NoticesState(support: push.support, permission: push.permission, on: saved != null && push.permission == PushPermission.granted, kinds: saved ?? const {});
  }

  /// I gruppi scelti su questo telefono, o null se gli avvisi sono spenti.
  Set<String>? _saved() {
    final text = ref.read(prefsStoreProvider).read(key);
    return text == null ? null : {for (final k in text.split(',')) if (k.isNotEmpty) k};
  }

  void _save(Set<String>? kinds) {
    final store = ref.read(prefsStoreProvider);
    kinds == null ? store.remove(key) : store.write(key, kinds.join(','));
  }

  /// Quello che serve alla pagina: i gruppi dal server e se il telefono è davvero segnato. Il messaggio d'errore, o null.
  Future<String?> load() async {
    try {
      final info = await _api.notices();
      if (!ref.mounted) return null;
      state = state.copyWith(info: info, loaded: true, permission: _push.permission, kinds: state.kinds.isEmpty && !state.on ? {for (final k in info.kinds) k.id} : null);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// All'apertura dell'app e a ogni accesso, se qui gli avvisi sono accesi: il server deve saperlo, perché uscendo
  /// dall'account dimentica il telefono. Senza rete ci si riprova la prossima volta.
  Future<void> keep() async {
    if (_saved() == null || _push.support != PushSupport.ready) return;
    if (_push.permission != PushPermission.granted) {
      if (ref.mounted) state = state.copyWith(on: false);
      return;
    }
    try {
      final info = await _api.notices();
      if (!info.configured || !ref.mounted) return;
      final phone = await _push.current(info.key) ?? await _push.subscribe(info.key);
      final kinds = await _api.noticesOn(phone, page: _push.page, kinds: state.kinds);
      if (ref.mounted) state = state.copyWith(info: info, loaded: true, on: true, kinds: kinds);
    } catch (_) {
      // un avviso che non arriva si vede dalla prova in Impostazioni
    }
  }

  /// Accende gli avvisi: chiede il permesso (subito, dentro il tocco) e segna questo telefono. Il perché, se non riesce.
  Future<String?> turnOn() async {
    final asked = _push.permission == PushPermission.granted ? null : _push.ask();
    state = state.copyWith(busy: true);
    try {
      final permission = asked == null ? PushPermission.granted : await asked;
      if (!ref.mounted) return null;
      state = state.copyWith(permission: permission);
      if (permission != PushPermission.granted) return permission == PushPermission.denied ? 'Il telefono ha bloccato gli avvisi' : 'Serve il permesso del telefono';
      final info = state.info.configured ? state.info : await _api.notices();
      if (!info.configured) return 'Il server di casa non sa ancora mandare avvisi';
      final phone = await _push.subscribe(info.key);
      final kinds = await _api.noticesOn(phone, page: _push.page, kinds: state.kinds.isEmpty ? {for (final k in info.kinds) k.id} : state.kinds);
      _save(kinds);
      if (ref.mounted) state = state.copyWith(info: info, loaded: true, on: true, kinds: kinds);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Il telefono non è riuscito ad accendere gli avvisi: riprova tra poco';
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }

  /// Li spegne su questo telefono. Anche se il server non risponde qui non arrivano più.
  Future<String?> turnOff() async {
    state = state.copyWith(busy: true, on: false);
    _save(null);
    try {
      final phone = await _push.current();
      await _push.unsubscribe();
      if (phone != null) await _api.noticesOff(phone.endpoint);
      return null;
    } on ApiException {
      return null; // il servizio del telefono lo dirà al server al prossimo avviso
    } catch (_) {
      return 'Il telefono non è riuscito a spegnere gli avvisi: riprova tra poco';
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }

  /// Un gruppo, sì o no. Se il server non lo prende torna com'era.
  Future<String?> setKind(String id, bool wanted) async {
    final before = state.kinds;
    final next = {for (final k in state.info.kinds) if (k.id == id ? wanted : before.contains(k.id)) k.id};
    state = state.copyWith(kinds: next);
    try {
      final phone = await _push.current(state.info.key) ?? await _push.subscribe(state.info.key);
      await _api.noticesOn(phone, page: _push.page, kinds: next);
      _save(next);
      return null;
    } on ApiException catch (e) {
      if (ref.mounted) state = state.copyWith(kinds: before);
      return e.message;
    } catch (_) {
      if (ref.mounted) state = state.copyWith(kinds: before);
      return 'Il telefono non risponde: riprova tra poco';
    }
  }

  /// Un avviso di prova, solo a questo telefono.
  Future<Notice> test() async {
    try {
      final phone = await _push.current(state.info.key) ?? await _push.subscribe(state.info.key);
      await _api.noticesTest(phone.endpoint);
      return const Notice('Mandato: dovrebbe arrivare tra pochi secondi');
    } on ApiException catch (e) {
      return Notice(e.message, error: true);
    } catch (_) {
      return const Notice('Il telefono non risponde: riprova tra poco', error: true);
    }
  }
}

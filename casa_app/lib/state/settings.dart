// Le preferenze di questo telefono o tablet: il tema, scuro (anche senza una scelta), chiaro o come il sistema.
// Restano nel browser anche uscendo dall'account.
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_store.dart';

final prefsStoreProvider = Provider<PrefsStore>((ref) => browserPrefsStore());

/// Il tema scelto: automatico (come il telefono), chiaro o scuro. Senza una scelta l'app è scura.
enum ThemeChoice {
  auto(ThemeMode.system),
  light(ThemeMode.light),
  dark(ThemeMode.dark);

  const ThemeChoice(this.mode);

  final ThemeMode mode;
}

class ThemeChoiceNotifier extends Notifier<ThemeChoice> {
  static const key = 'casa.tema';

  // Le stesse parole legge web/index.html, prima che parta l'app.
  @override
  ThemeChoice build() => switch (ref.watch(prefsStoreProvider).read(key)) {
        'chiaro' => ThemeChoice.light,
        'automatico' => ThemeChoice.auto,
        _ => ThemeChoice.dark,
      };

  void choose(ThemeChoice choice) {
    final store = ref.read(prefsStoreProvider);
    switch (choice) {
      case ThemeChoice.auto:
        store.write(key, 'automatico');
      case ThemeChoice.light:
        store.write(key, 'chiaro');
      case ThemeChoice.dark:
        store.write(key, 'scuro');
    }
    state = choice;
  }
}

final themeChoiceProvider = NotifierProvider<ThemeChoiceNotifier, ThemeChoice>(ThemeChoiceNotifier.new);

/// Le luci che «Entro in casa» accende, come chiavi «deviceId/channelId». Restano su questo telefono:
/// casa-server non ha ancora scene da condividere tra i telefoni.
class ArrivalNotifier extends Notifier<List<String>> {
  static const key = 'casa.entro';

  @override
  List<String> build() => [
        for (final k in (ref.watch(prefsStoreProvider).read(key) ?? '').split(','))
          if (k.isNotEmpty) k,
      ];

  void choose(List<String> keys) {
    final store = ref.read(prefsStoreProvider);
    if (keys.isEmpty) {
      store.remove(key);
    } else {
      store.write(key, keys.join(','));
    }
    state = List.unmodifiable(keys);
  }
}

final arrivalProvider = NotifierProvider<ArrivalNotifier, List<String>>(ArrivalNotifier.new);

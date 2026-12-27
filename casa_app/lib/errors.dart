// Gli errori, tutti qui: quelli dei dispositivi, come li dice casa-server (errori.py: che cosa è successo e che cosa
// si può fare), e quelli del viaggio fino al server: la rete, la sessione, una risposta che non si capisce.

/// Il problema di un dispositivo: una Shelly, una sua uscita, la TV, il termostato, il gas o il Raspberry.
class DeviceProblem {
  const DeviceProblem({required this.kind, required this.text, this.remedy = '', this.who = '', this.warning = false, this.since});

  /// Null se il dispositivo sta bene, o se il server è di prima del file degli errori.
  static DeviceProblem? fromJson(Object? json) => json is! Map<String, dynamic> || json['testo'] is! String
      ? null
      : DeviceProblem(
          kind: '${json['tipo']}',
          text: json['testo'] as String,
          remedy: '${json['rimedio'] ?? ''}',
          who: '${json['chi'] ?? ''}',
          warning: json['avviso'] == true,
          since: switch (json['dal']) { final num at => DateTime.fromMillisecondsSinceEpoch((at * 1000).round()), _ => null },
        );

  static List<DeviceProblem> listFromJson(Object? json) => [
        for (final p in json is List<dynamic> ? json : const <dynamic>[]) ?fromJson(p),
      ];

  /// Il tipo, come nel catalogo del server: 'non_risponde', 'accesso', 'scambiata'…
  final String kind;

  /// Che cosa è successo («La Shelly «Garage» chiede la password») e che cosa si può fare.
  final String text, remedy;

  /// 'luce', 'tv', 'termostato', 'gas' o 'raspberry'.
  final String who;

  /// Si può vivere anche così (la TV staccata, le pile che calano): non è un guasto.
  final bool warning;

  /// Da quando, se il server lo dice.
  final DateTime? since;

  /// La frase intera: «Il cloud di Finder non risponde. Riprova tra poco.»
  String get full => remedy.isEmpty ? text : '$text. $remedy';

  /// In due parole, per la riga di una luce.
  String get word => switch (kind) {
        'accesso' => 'Vuole la password',
        'scambiata' => 'La sto cercando',
        'risposta' => 'Risposta strana',
        'calore' => 'Troppo calda',
        'carico' => 'Troppo carico',
        'tensione' => 'Tensione anomala',
        'guasto' => 'Guasto',
        _ => 'Non risponde',
      };
}

/// Una richiesta andata male, con il messaggio da mostrare.
class ApiException implements Exception {
  ApiException(this.message, {this.status = 0, this.problem});

  /// Una risposta di errore: la frase del server o, se non ce n'è una (il server è spento e risponde nginx),
  /// quello che si capisce dal numero.
  factory ApiException.response(int status, Object? data) {
    final json = data is Map<String, dynamic> ? data : const <String, dynamic>{};
    final message = switch (json['detail']) {
      final String detail => detail,
      _ when status == 502 || status == 503 || status == 504 => 'casa-server non risponde sul Raspberry',
      _ when status == 422 => 'Richiesta non valida',
      _ => 'Errore del server ($status)',
    };
    return ApiException(message, status: status, problem: DeviceProblem.fromJson(json['errore']));
  }

  /// Nessuna risposta: il telefono è senza rete, o il Raspberry non si raggiunge.
  ApiException.noAnswer() : this('Il server di casa non risponde: controlla la connessione');

  /// Il server ha risposto con dati di una forma che l'app non conosce.
  ApiException.unknown() : this('Il server di casa risponde in un modo che non conosco: chiudi e riapri l\'app per aggiornarla');

  final String message;
  final int status;

  /// Il problema del dispositivo, se è di lui che si tratta.
  final DeviceProblem? problem;

  /// Accesso da rifare: sessione scaduta o chiusa (401), o rifiutato (403).
  bool get isAuth => status == 401 || status == 403;

  @override
  String toString() => message;
}

/// Legge i dati di una risposta. Senza, un campo cambiato sul server fermerebbe la schermata sul caricamento, senza
/// dire niente: così è un errore come gli altri.
T understood<T>(T Function() read) {
  try {
    return read();
  } on ApiException {
    rethrow;
  } catch (_) {
    throw ApiException.unknown();
  }
}

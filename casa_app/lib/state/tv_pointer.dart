// Il puntatore della TV: quello che fa il dito sul touchpad, mandato a casa-server appena possibile. Gli spostamenti
// non si mettono in fila: ne viaggiano al più due insieme, e il prossimo porta tutto quello che il dito ha fatto nel
// frattempo, così il puntatore non resta indietro. Un clic aspetta gli spostamenti che lo precedono, e quelli dopo
// aspettano il clic.
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Quanto si sposta il puntatore per un punto di dito, con il dito a [velocity] punti al secondo: piano è preciso, e
/// più il dito corre più il puntatore va lontano, come con il touchpad di un computer.
double pointerGain(double base, double velocity) => base * (1 + 2.2 * math.min(1, math.max(0, velocity - 120) / 900));

/// Uno spostamento del dito, o un clic ([by] null).
class _Step {
  _Step(this.by);

  Offset? by;

  bool get click => by == null;

  Map<String, dynamic> get body => switch (by) {
        final by? => {'x': _round(by.dx), 'y': _round(by.dy)},
        null => {'clic': true},
      };

  static double _round(double v) => (v * 10).roundToDouble() / 10;
}

class PointerLink {
  PointerLink(this._send, {required this.onError, this.every = const Duration(milliseconds: 24)});

  /// Un comando al server: il messaggio d'errore, o null.
  final Future<String?> Function(Map<String, dynamic> body) _send;
  final void Function(String message) onError;

  /// Il tempo più corto tra uno spostamento e il prossimo.
  final Duration every;

  final _steps = <_Step>[];
  final _clock = Stopwatch()..start();
  Duration? _last;
  Timer? _timer;
  int _flying = 0;
  bool _clicking = false, _closed = false;

  void move(Offset by) {
    final last = _steps.lastOrNull;
    if (last != null && !last.click) {
      last.by = last.by! + by;
    } else {
      _steps.add(_Step(by));
    }
    _pump();
  }

  void click() {
    _steps.add(_Step(null));
    _pump();
  }

  void _pump() {
    if (_closed || _steps.isEmpty || _clicking) return;
    final step = _steps.first;
    if (step.click) {
      if (_flying > 0) return; // gli spostamenti di prima devono essere arrivati
    } else {
      if (_flying >= 2) return;
      final wait = _last == null ? Duration.zero : every - (_clock.elapsed - _last!);
      if (wait > Duration.zero) {
        _timer ??= Timer(wait, () {
          _timer = null;
          _last = null; // è ora
          _pump();
        });
        return;
      }
    }
    _steps.removeAt(0);
    _go(step);
  }

  Future<void> _go(_Step step) async {
    _flying++;
    _clicking = step.click;
    _last = _clock.elapsed;
    final error = await _send(step.body);
    _flying--;
    if (step.click) _clicking = false;
    if (_closed) return;
    if (error != null) {
      _steps.clear(); // la TV non risponde: quello che manca non serve più
      onError(error);
      return;
    }
    _pump();
  }

  void close() {
    _closed = true;
    _timer?.cancel();
  }
}

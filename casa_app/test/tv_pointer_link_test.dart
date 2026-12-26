// Gli spostamenti del dito verso la TV: pochi in viaggio, niente in fila, il clic al suo posto.
import 'dart:async';

import 'package:casa_app/state/tv_pointer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<Map<String, dynamic>> sent;
  late List<Completer<String?>> replies;
  final errors = <String>[];
  PointerLink link({Duration every = Duration.zero}) {
    sent = [];
    replies = [];
    errors.clear();
    return PointerLink((body) {
      sent.add(body);
      replies.add(Completer<String?>());
      return replies.last.future;
    }, onError: errors.add, every: every);
  }

  test('ne viaggiano due insieme, e il terzo porta tutto quello che il dito ha fatto nel frattempo', () async {
    final l = link()..move(const Offset(10, 0));
    l.move(const Offset(5, 1));
    expect(sent, [{'x': 10.0, 'y': 0.0}, {'x': 5.0, 'y': 1.0}]);
    for (var i = 0; i < 30; i++) {
      l.move(const Offset(2, -1));
    }
    expect(sent.length, 2); // la rete è occupata: non si mette in fila niente
    replies[0].complete(null);
    await pumpEventQueue();
    expect(sent.last, {'x': 60.0, 'y': -30.0});
    l.close();
  });

  test('il clic arriva dopo gli spostamenti che lo precedono, e quelli dopo aspettano lui', () async {
    final l = link()..move(const Offset(10, 0));
    l
      ..click()
      ..move(const Offset(3, 0));
    expect(sent.length, 1);
    replies[0].complete(null);
    await pumpEventQueue();
    expect(sent.last, {'clic': true});
    expect(sent.length, 2);
    replies[1].complete(null);
    await pumpEventQueue();
    expect(sent.last, {'x': 3.0, 'y': 0.0});
    l.close();
  });

  test('con la TV che non risponde lo dice una volta e lascia perdere il resto', () async {
    final l = link()..move(const Offset(10, 0));
    l
      ..click()
      ..click();
    replies[0].complete('La TV non risponde');
    await pumpEventQueue();
    expect(errors, ['La TV non risponde']);
    expect(sent.length, 1);
    l.close();
  });

  test('non più di uno ogni tanto: il primo parte subito', () async {
    final l = link(every: const Duration(milliseconds: 30))..move(const Offset(1, 0));
    expect(sent.length, 1);
    l.move(const Offset(2, 0));
    expect(sent.length, 1);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(sent.last, {'x': 2.0, 'y': 0.0});
    l.close();
  });

  test('piano è preciso, veloce va lontano', () {
    expect(pointerGain(2, 0), 2);
    expect(pointerGain(2, 120), 2);
    expect(pointerGain(2, 1020), closeTo(6.4, 0.01));
    expect(pointerGain(2, 5000), closeTo(6.4, 0.01)); // e non oltre
  });
}

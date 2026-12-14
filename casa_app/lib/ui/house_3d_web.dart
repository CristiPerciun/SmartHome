// Sul web la casa 3D è un vero <canvas data-casa3d>: casa3d.js (caricato da web/index.html)
// lo trova, ci disegna il modello e segue i cambi dei suoi attributi. Un tocco su una
// stanza arriva come evento «casa3d:pick».
import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

@JS('Casa3D')
external _Casa3D? get _casa3d;

extension type _Casa3D._(JSObject _) implements JSObject {
  external void scan();
}

extension type _Pick._(JSObject _) implements JSObject {
  external String? get room;
}

class House3DView extends StatefulWidget {
  const House3DView({super.key, required this.attributes, required this.background, this.onPick});

  final Map<String, String?> attributes;
  final Color background;
  final ValueChanged<String>? onPick;

  @override
  State<House3DView> createState() => _House3DViewState();
}

class _House3DViewState extends State<House3DView> {
  web.HTMLCanvasElement? _canvas;
  JSFunction? _onPick;
  Timer? _scan;

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(tagName: 'canvas', onElementCreated: _created);

  void _created(Object element) {
    final canvas = element as web.HTMLCanvasElement;
    canvas.style
      ..display = 'block'
      ..width = '100%'
      ..height = '100%';
    _write(canvas);
    canvas.setAttribute('data-casa3d', '1');
    _onPick = _picked.toJS;
    canvas.addEventListener('casa3d:pick', _onPick);
    _canvas = canvas;
    // Il modulo trova da solo i canvas nuovi (entro 2 secondi): glielo dico subito,
    // appena Flutter ha messo il canvas nella pagina.
    _scan = Timer(const Duration(milliseconds: 80), () => _casa3d?.scan());
  }

  void _picked(web.Event event) {
    final detail = (event as web.CustomEvent).detail;
    if (detail == null) return;
    final room = (detail as _Pick).room;
    if (room != null && room.isNotEmpty) widget.onPick?.call(room);
  }

  /// Scrive solo gli attributi cambiati: ogni scrittura fa ripartire il modulo.
  void _write(web.HTMLCanvasElement canvas) {
    widget.attributes.forEach((name, value) {
      if (value == null) {
        if (canvas.hasAttribute(name)) canvas.removeAttribute(name);
      } else if (canvas.getAttribute(name) != value) {
        canvas.setAttribute(name, value);
      }
    });
  }

  @override
  void didUpdateWidget(House3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final canvas = _canvas;
    if (canvas != null) _write(canvas);
  }

  @override
  void dispose() {
    _scan?.cancel();
    final canvas = _canvas;
    final onPick = _onPick;
    if (canvas != null && onPick != null) canvas.removeEventListener('casa3d:pick', onPick);
    super.dispose();
  }
}

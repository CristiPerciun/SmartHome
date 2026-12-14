// Nel browser: il colore della pagina (e quindi della barra di stato) e gli spazi da lasciare liberi
// attorno alla Dynamic Island e all'indicatore Home. Vedi system_bars.dart; la parte che vale
// prima che parta l'app sta in web/index.html.
import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:web/web.dart' as web;

import 'system_bars.dart';

SystemBars browserSystemBars() => _PageSystemBars();

class _PageSystemBars implements SystemBars {
  _PageSystemBars() {
    try {
      _coverViewport();
      _probe = _createProbe();
      _measure();
      // iOS ricalcola gli spazi dopo il cambio di viewport, e di nuovo quando si gira il telefono
      web.window.requestAnimationFrame(((JSNumber _) => _measure()).toJS);
      Timer(const Duration(milliseconds: 500), _measure);
      web.window.addEventListener('resize', ((web.Event _) => _measure()).toJS);
      web.window.addEventListener('orientationchange', ((web.Event _) => _measure()).toJS);
    } catch (e) {
      // gli spazi restano zero: l'app funziona, solo senza spazi extra
      _warn('spazi delle barre', e);
    }
  }

  @override
  final ValueNotifier<EdgeInsets> insets = ValueNotifier(EdgeInsets.zero);

  web.HTMLElement? _probe;

  /// Flutter rimette il suo `<meta name="viewport">` senza `viewport-fit=cover`: senza, iOS non dà
  /// gli spazi dell'indicatore Home (env(safe-area-inset-bottom) resta 0) e la fine della pagina ci
  /// finirebbe sotto.
  static void _coverViewport() {
    final meta = web.document.querySelector('meta[name="viewport"]') as web.HTMLMetaElement?;
    if (meta != null && !meta.content.contains('viewport-fit')) {
      meta.content = '${meta.content}, viewport-fit=cover';
    }
  }

  /// Un elemento invisibile con gli spazi del telefono come padding: il browser li risolve in pixel.
  /// Largo e alto 0 e nascosto, così iOS non lo prende per la barra da cui tingere quella di stato.
  static web.HTMLElement _createProbe() {
    final probe = web.HTMLDivElement()
      ..id = 'casa-safe-area'
      ..style.cssText = 'position:fixed;top:0;left:0;width:0;height:0;visibility:hidden;pointer-events:none;'
          'padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left);';
    web.document.body!.appendChild(probe);
    return probe;
  }

  void _measure() {
    final probe = _probe;
    if (probe == null) return;
    final style = web.window.getComputedStyle(probe);
    double px(String value) => double.tryParse(value.replaceAll('px', '').trim()) ?? 0;
    insets.value = EdgeInsets.fromLTRB(px(style.paddingLeft), px(style.paddingTop), px(style.paddingRight), px(style.paddingBottom));
  }

  @override
  void paint(Color background) {
    final css = '#${(background.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    try {
      // html e body prendono lo sfondo da --casa-bg (web/index.html): iPhone lo usa per la barra di stato
      (web.document.documentElement as web.HTMLElement?)?.style.setProperty('--casa-bg', css);
      // Android e i vecchi iOS usano theme-color: anche quello che Flutter aggiunge da sé
      final metas = web.document.querySelectorAll('meta[name="theme-color"]');
      for (var i = 0; i < metas.length; i++) {
        (metas.item(i) as web.HTMLMetaElement).content = css;
      }
    } catch (e) {
      _warn('colore della pagina', e); // resta quello impostato all'apertura
    }
  }
}

void _warn(String what, Object error) => web.console.warn('Casa, barre del telefono ($what): $error'.toJS);

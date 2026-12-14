// Le barre del telefono attorno all'app web installata sulla schermata Home: in alto la barra di
// stato (con la Dynamic Island sugli iPhone), in basso l'indicatore Home.
//
// - Il colore della barra di stato. Su iPhone (iOS 26 e 27) lo prende dalla pagina: dallo sfondo
//   del primo elemento fisso a tutta larghezza in cima, che in un'app Flutter è il <body>.
//   theme-color e il manifest non contano più. Su Android e sui vecchi iOS conta theme-color.
//   L'app li tiene tutti e due del colore dello sfondo del tema scelto (chiaro, scuro o come il
//   telefono), anche quando lo si cambia con l'app aperta.
// - Gli spazi da lasciare liberi (env(safe-area-inset-*)). Flutter web non li passa all'app, e
//   senza `viewport-fit=cover` iOS non li calcola: l'app li legge e li mette nel MediaQuery, così
//   le SafeArea tengono la fine della pagina sopra l'indicatore Home e, in orizzontale, i lati lontani
//   dalla Dynamic Island. In alto lo spazio è 0: la pagina parte già sotto la barra di stato.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'system_bars_stub.dart' if (dart.library.js_interop) 'system_bars_web.dart' as platform;

abstract interface class SystemBars {
  /// Quanto coprono barra di stato, Dynamic Island e indicatore Home, in pixel logici.
  ValueListenable<EdgeInsets> get insets;

  /// Lo sfondo della pagina e il theme-color: il colore con cui il telefono dipinge la barra di stato.
  void paint(Color background);
}

/// Nel browser quelle della pagina; fuori dal web (nei test) nessuna.
final systemBarsProvider = Provider<SystemBars>((ref) => platform.browserSystemBars());

/// Senza barre: fuori dal web, e nei test.
class NoSystemBars implements SystemBars {
  @override
  final ValueListenable<EdgeInsets> insets = ValueNotifier(EdgeInsets.zero);

  @override
  void paint(Color background) {}
}

/// Sotto MaterialApp: colora la barra di stato come [background] e aggiunge al MediaQuery gli spazi
/// delle barre del telefono.
class SystemBarsScope extends ConsumerStatefulWidget {
  const SystemBarsScope({super.key, required this.background, required this.child});

  /// Lo sfondo del tema in uso.
  final Color background;

  final Widget child;

  @override
  ConsumerState<SystemBarsScope> createState() => _SystemBarsScopeState();
}

class _SystemBarsScopeState extends ConsumerState<SystemBarsScope> {
  @override
  void initState() {
    super.initState();
    ref.read(systemBarsProvider).paint(widget.background);
  }

  @override
  void didUpdateWidget(SystemBarsScope old) {
    super.didUpdateWidget(old);
    if (old.background != widget.background) ref.read(systemBarsProvider).paint(widget.background);
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EdgeInsets>(
        valueListenable: ref.watch(systemBarsProvider).insets,
        builder: (context, insets, child) => MediaQuery(data: withSystemBars(MediaQuery.of(context), insets), child: child!),
        child: widget.child,
      );
}

/// [data] con gli spazi delle barre del telefono: come fa Flutter sulle app native, `viewPadding`
/// è lo spazio coperto e `padding` quello che resta coperto con la tastiera aperta.
MediaQueryData withSystemBars(MediaQueryData data, EdgeInsets insets) {
  if (insets == EdgeInsets.zero) return data;
  final view = EdgeInsets.fromLTRB(
    math.max(data.viewPadding.left, insets.left),
    math.max(data.viewPadding.top, insets.top),
    math.max(data.viewPadding.right, insets.right),
    math.max(data.viewPadding.bottom, insets.bottom),
  );
  final keyboard = data.viewInsets;
  return data.copyWith(
    viewPadding: view,
    padding: EdgeInsets.fromLTRB(
      math.max(0, view.left - keyboard.left),
      math.max(0, view.top - keyboard.top),
      math.max(0, view.right - keyboard.right),
      math.max(0, view.bottom - keyboard.bottom),
    ),
  );
}

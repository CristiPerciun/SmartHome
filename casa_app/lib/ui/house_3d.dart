// La casa 3D nell'app: un <canvas data-casa3d> comandato dal modulo casa3d.js (web/casa3d.js,
// compilato da design/casa3d). Fuori dal web (nei test) al suo posto c'è un riquadro vuoto.
import 'package:flutter/widgets.dart';

import 'house_3d_stub.dart' if (dart.library.js_interop) 'house_3d_web.dart' as platform;

/// Quanto dura un movimento della casa 3D (in casa3d.js `tween.ms`): quello che si muove con la casa, come il
/// contenuto sotto di lei, usa la stessa durata.
const Duration houseMove = Duration(milliseconds: 1200);

/// La curva dei movimenti della casa 3D (in casa3d.js `ease`): smootherstep, senza strappi né all'inizio né
/// alla fine.
const Curve houseMoveCurve = _Smootherstep();

class _Smootherstep extends Curve {
  const _Smootherstep();

  @override
  double transformInternal(double t) => t * t * t * (t * (6 * t - 15) + 10);
}

/// Da dove guarda la telecamera.
enum HouseCamera {
  /// La casa da fuori.
  out,

  /// I tre piani affiancati, tagliati.
  all,

  /// Un piano visto dall'alto.
  floor,

  /// Dentro una stanza.
  room,
}

class House3D extends StatelessWidget {
  const House3D({
    super.key,
    required this.camera,
    this.floor,
    this.room,
    this.select,
    this.lit = '',
    required this.background,
    this.dark = false,
    this.fit,
    this.inset = 0,
    this.prepare = const [],
    this.labels = true,
    this.controls = true,
    this.onPick,
  });

  final HouseCamera camera;

  /// Il piano (0, 1, 2) per [HouseCamera.floor].
  final int? floor;

  /// La stanza per [HouseCamera.room].
  final String? room;

  /// La stanza da contornare senza spostare la telecamera.
  final String? select;

  /// Le stanze accese, come le dà litAttribute: «soggiorno:1,camera-retro:0.6».
  final String lit;

  /// Il fondo della pagina: la casa ci si appoggia senza bordo.
  final Color background;

  /// Il tema «sera».
  final bool dark;

  /// Distanza della telecamera: 1 come nel modello, sotto 1 più vicina.
  final double? fit;

  /// I punti in fondo al riquadro che la pagina copre con il suo contenuto: la casa si inquadra nella parte
  /// sopra e lì sfuma. Quando cambia, la casa ci va con lo stesso movimento della telecamera, e il riquadro non
  /// cambia misura (una tela che cambia misura si svuota per un attimo).
  final double inset;

  /// Stanze che possono accendersi, preparate subito.
  final List<String> prepare;

  /// Nomi delle stanze sul pavimento.
  final bool labels;

  /// Rotazione col dito.
  final bool controls;

  /// Una stanza toccata (o, da fuori, una finestra accesa).
  final ValueChanged<String>? onPick;

  /// Gli attributi del canvas; null toglie l'attributo.
  Map<String, String?> get attributes => {
        'data-view': camera.name,
        'data-floor': floor?.toString(),
        'data-room': room,
        'data-select': select ?? '',
        'data-lit': lit,
        'data-bg': _hex(background),
        'data-dark': dark ? 'true' : null,
        'data-fit': fit?.toString(),
        // a punti interi: ogni attributo che cambia fa ripartire il movimento
        'data-inset': inset >= 1 ? inset.round().toString() : null,
        'data-rooms': prepare.isEmpty ? null : prepare.join(','),
        'data-labels': labels ? null : 'false',
        'data-controls': controls ? null : 'false',
        // la rotella fa scorrere la pagina, non avvicina la casa; sul telefono si ingrandisce con due dita
        'data-zoom': 'pinch',
      };

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: platform.House3DView(attributes: attributes, background: background, onPick: onPick),
      );
}

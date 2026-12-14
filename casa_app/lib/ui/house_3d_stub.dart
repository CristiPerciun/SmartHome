// Fuori dal web non c'è il modello 3D: un riquadro del colore della pagina con la casa disegnata.
import 'package:flutter/material.dart';

class House3DView extends StatelessWidget {
  const House3DView({super.key, required this.attributes, required this.background, this.onPick});

  final Map<String, String?> attributes;
  final Color background;
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: background,
        child: const Center(child: Icon(Icons.home_outlined, size: 56, color: Color(0x40888888))),
      );
}

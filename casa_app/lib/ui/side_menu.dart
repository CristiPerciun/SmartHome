// Il menu laterale della Casa: toccando il profilo in alto tutta la pagina, barra delle schede compresa,
// scivola a sinistra e da destra compare una colonna stretta con le impostazioni e il tema. Le icone sono
// come quelle della barra delle schede: grigie, a tratto, senza bordo né fondo. Si chiude toccando la
// pagina; l'ingranaggio apre Impostazioni e intanto lo chiude.
//
// La pagina scivola con una traslazione e resta sempre allo stesso posto nell'albero dei widget: così la
// casa 3D non si ricostruisce (ripartirebbe da una tela vuota) e il movimento parte da dov'è.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/settings.dart';
import '../state/view.dart';
import '../theme.dart';

class SideMenu extends ConsumerStatefulWidget {
  const SideMenu({super.key, required this.onSettings, required this.child});

  /// Apre Impostazioni.
  final VoidCallback onSettings;

  /// La pagina che scivola.
  final Widget child;

  /// Quanto è larga la colonna, e quanto scivola la pagina.
  static const double width = 76;

  @override
  ConsumerState<SideMenu> createState() => _SideMenuState();
}

class _SideMenuState extends ConsumerState<SideMenu> with SingleTickerProviderStateMixin {
  // una curva sola, anche all'indietro: richiudendo a metà si riparte da dov'è, senza salti
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: ref.read(sideMenuProvider) ? 1 : 0,
  );
  late final Animation<double> _t = CurvedAnimation(parent: _open, curve: const Cubic(0.2, 0.6, 0.2, 1));

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  void _close() => ref.read(sideMenuProvider.notifier).close();

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(sideMenuProvider, (_, open) => open ? _open.forward() : _open.reverse());
    final c = Casa.of(context);
    return AnimatedBuilder(
      animation: _t,
      // la pagina è piena: chiusa, non lascia vedere la colonna sotto
      child: ColoredBox(color: c.bgApp, child: widget.child),
      builder: (context, page) {
        final t = _t.value;
        return Stack(
          children: [
            if (t > 0)
              Positioned(
                key: const ValueKey('colonna'),
                top: 0,
                bottom: 0,
                right: 0,
                width: SideMenu.width,
                child: Opacity(
                  opacity: t,
                  child: _Rail(
                    onSettings: () {
                      _close();
                      widget.onSettings();
                    },
                  ),
                ),
              ),
            Transform.translate(
              key: const ValueKey('pagina'),
              offset: Offset(-SideMenu.width * t, 0),
              child: Stack(
                children: [
                  page!,
                  // aperto, un tocco sulla pagina lo richiude
                  if (t > 0)
                    Positioned.fill(
                      child: Semantics(
                        button: true,
                        label: 'Chiudi il menu',
                        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _close),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// La colonna: l'ingranaggio di Impostazioni e il tema, chiaro o scuro.
class _Rail extends ConsumerWidget {
  const _Rail({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final dark = c.dark;
    return ColoredBox(
      color: c.surfaceCard,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            PlainIconButton(icon: Icons.settings_outlined, tooltip: 'Impostazioni', onPressed: onSettings),
            PlainIconButton(
              icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              tooltip: dark ? 'Passa al tema chiaro' : 'Passa al tema scuro',
              onPressed: () => ref.read(themeChoiceProvider.notifier).choose(dark ? ThemeChoice.light : ThemeChoice.dark),
            ),
          ],
        ),
      ),
    );
  }
}

/// Il profilo in alto: apre e chiude il menu laterale.
class ProfileButton extends ConsumerWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PlainIconButton(icon: Icons.account_circle_outlined, tooltip: 'Profilo', size: 48, onPressed: () => ref.read(sideMenuProvider.notifier).toggle());
}

/// Un pulsante con la sola icona, come le schede della barra in basso: grigia, a tratto, senza bordo né
/// fondo; si tocca tutto il riquadro.
class PlainIconButton extends StatelessWidget {
  const PlainIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed, this.size = 56});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  /// Il lato del riquadro che si tocca.
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: SizedBox.square(dimension: size, child: Center(child: Icon(icon, size: 24, color: c.textMuted))),
          ),
        ),
      ),
    );
  }
}

// I componenti di Sistem usati da più schermate: pulsanti, pulsanti icona, interruttore (anche quello
// che scorre, dei dimmer), cursore, carte, etichette di stato, schede, titoli di sezione, il messaggio
// in basso e la transizione tra le pagine.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../house.dart';
import '../theme.dart';

enum ButtonKind { primary, secondary, ghost }

enum ButtonSize { sm, md, lg }

/// Il pulsante di Sistem: pieno (l'azione principale), con il bordo o senza; alto 32, 40 o 48.
class CasaButton extends StatelessWidget {
  const CasaButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.kind = ButtonKind.secondary,
    this.size = ButtonSize.md,
    this.busy = false,
    this.expand = false,
    this.tooltip,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final ButtonKind kind;
  final ButtonSize size;
  final bool busy;

  /// A tutta larghezza.
  final bool expand;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final (height, pad, font, iconSize) = switch (size) {
      ButtonSize.sm => (32.0, 12.0, TextScale.sm, 16.0),
      ButtonSize.md => (40.0, 16.0, TextScale.base, 18.0),
      ButtonSize.lg => (48.0, 20.0, TextScale.md, 20.0),
    };
    final primary = kind == ButtonKind.primary;
    final fg = switch (kind) {
      ButtonKind.primary => c.onPrimary,
      ButtonKind.secondary => c.textStrong,
      ButtonKind.ghost => c.textBody,
    };
    final enabled = onPressed != null && !busy;
    Widget button = Opacity(
      opacity: enabled || busy ? 1 : 0.45,
      child: Material(
        color: primary ? c.primary : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: kind == ButtonKind.secondary ? BorderSide(color: c.borderStrong) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onPressed : null,
          hoverColor: primary ? c.primaryHover : c.hover,
          highlightColor: primary ? (c.dark ? Neutral.n150 : Colors.black) : c.press,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: pad),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox.square(dimension: iconSize - 2, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
                  else if (icon != null)
                    Icon(icon, size: iconSize, color: fg),
                  if (busy || icon != null) const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: c.text(font, leading: 1.2, weight: FontWeight.w500, color: fg),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) button = Tooltip(message: tooltip!, child: button);
    button = Semantics(button: true, enabled: enabled, child: button);
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Pulsante con la sola icona, quadrato con gli angoli da 6: da 44 (il minimo da toccare), con o senza bordo.
class CasaIconButton extends StatelessWidget {
  const CasaIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.outline = false,
    this.size = 44,
    this.iconSize = 20,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool outline;
  final double size, iconSize;

  /// Evidenziato: per esempio la freccia della tapparella che si sta muovendo.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final enabled = onPressed != null;
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Material(
          color: active ? c.bgSunken : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
            side: outline ? BorderSide(color: c.borderStrong) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            hoverColor: c.hover,
            highlightColor: c.press,
            child: SizedBox.square(dimension: size, child: Icon(icon, size: iconSize, color: active ? c.textStrong : c.textBody)),
          ),
        ),
      ),
    );
  }
}

/// L'interruttore di Sistem: 38 × 22, grafite (o chiaro, sul tema scuro) quando è acceso.
class CasaSwitch extends StatelessWidget {
  const CasaSwitch({super.key, required this.value, required this.label, this.onChanged});

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final enabled = onChanged != null;
    const ease = Cubic(0.2, 0.6, 0.2, 1);
    return Semantics(
      toggled: value,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? () => onChanged!(!value) : null,
          child: SizedBox(
            width: 50,
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: ease,
                width: 38,
                height: 22,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: value ? c.primary : c.trackOff, borderRadius: BorderRadius.circular(11)),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 180),
                  curve: ease,
                  alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(color: c.surfaceRaised, shape: BoxShape.circle, boxShadow: c.shadow1),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'interruttore che scorre, per le luci dimmerabili (la bozza «2 · Interruttore che scorre», della
/// misura dell'interruttore normale): la luce calda riempie la pista fino al pallino, e dove sta il
/// pallino è la luminosità. Un tocco accende o spegne; trascinandolo si regola, e il valore parte
/// quando lo si lascia. Portato tutto a sinistra spegne.
class CasaDimmerSwitch extends StatefulWidget {
  const CasaDimmerSwitch({super.key, required this.on, required this.level, required this.label, this.onToggle, this.onLevel});

  final bool on;

  /// La luminosità, 1-100: a luce spenta quella con cui si riaccende.
  final int level;
  final String label;

  /// Il tocco: accendi (true) o spegni. Senza, l'interruttore è smorzato e fermo.
  final ValueChanged<bool>? onToggle;

  /// Dove si lascia il pallino, 0-100: 0 spegne.
  final ValueChanged<int>? onLevel;

  @override
  State<CasaDimmerSwitch> createState() => _CasaDimmerSwitchState();
}

class _CasaDimmerSwitchState extends State<CasaDimmerSwitch> {
  // come CasaSwitch: la pista 38×22 in un bersaglio 50×44, il pallino da 16 a 3 dal bordo
  static const _width = 38.0, _height = 22.0, _knob = 16.0, _inset = 3.0;
  static const _span = _width - 2 * _inset - _knob;
  // la luce calda dei LED, come nelle bozze
  static const _warmSoft = Color(0xFFFFE3A8), _warm = Color(0xFFF2B24C), _warmEdge = Color(0xFFE09A2E);
  static const _ease = Cubic(0.2, 0.6, 0.2, 1);

  double? _drag; // 0-100 mentre il dito trascina
  double _dragFrom = 0, _dragX = 0, _roomLeft = 1, _roomRight = 1;
  bool _focused = false;

  bool get _enabled => widget.onToggle != null;
  int get _shown => widget.on ? widget.level.clamp(1, 100) : 0;

  void _toggle() => widget.onToggle?.call(!widget.on);

  // La pista è corta e sta sul bordo dello schermo: il dito non segue il pallino, ma lo spazio che ha
  // da qui al bordo (al massimo 160 punti per lato) va fino a 100 a destra e fino a 0 a sinistra.
  void _dragStart(DragStartDetails d) {
    final x = d.globalPosition.dx;
    _dragFrom = _shown.toDouble();
    _dragX = x;
    _roomRight = (MediaQuery.sizeOf(context).width - x - 8).clamp(24.0, 160.0);
    _roomLeft = (x - 8).clamp(24.0, 160.0);
    setState(() => _drag = _dragFrom);
  }

  void _dragUpdate(DragUpdateDetails d) {
    final dx = d.globalPosition.dx - _dragX;
    final to = dx >= 0 ? _dragFrom + (100 - _dragFrom) * dx / _roomRight : _dragFrom + _dragFrom * dx / _roomLeft;
    setState(() => _drag = to.clamp(0.0, 100.0));
  }

  void _step(int by) {
    final to = (_shown + by).clamp(0, 100);
    if (to != _shown) widget.onLevel?.call(to);
  }

  void _release() {
    final to = _drag?.round();
    setState(() => _drag = null);
    if (to != null && to != _shown) widget.onLevel?.call(to);
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.arrowUp) {
      _step(5);
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowDown) {
      _step(-5);
    } else if (event is KeyDownEvent && (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space)) {
      _toggle();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final level = _drag?.round() ?? _shown;
    final lit = level > 0;
    final x = _inset + _span * level / 100;
    // mentre il dito trascina, il pallino lo segue senza ritardo
    final move = _drag == null ? const Duration(milliseconds: 180) : Duration.zero;
    String said(int v) => v == 0 ? 'spenta' : '$v%';
    return Semantics(
      container: true,
      slider: true,
      enabled: _enabled,
      label: widget.label,
      value: said(_shown),
      increasedValue: said((_shown + 5).clamp(0, 100)),
      decreasedValue: said((_shown - 5).clamp(0, 100)),
      hint: 'Tocca per accendere o spegnere, trascina per la luminosità',
      onTap: _enabled ? _toggle : null,
      onIncrease: _enabled ? () => _step(5) : null,
      onDecrease: _enabled ? () => _step(-5) : null,
      child: ExcludeSemantics(
        child: Opacity(
          opacity: _enabled ? 1 : 0.45,
          child: Focus(
            canRequestFocus: _enabled,
            onKeyEvent: _key,
            onFocusChange: (f) => setState(() => _focused = f),
            child: MouseRegion(
              cursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _enabled ? _toggle : null,
                onHorizontalDragStart: _enabled ? _dragStart : null,
                onHorizontalDragUpdate: _enabled ? _dragUpdate : null,
                onHorizontalDragEnd: _enabled ? (_) => _release() : null,
                onHorizontalDragCancel: _enabled ? () => setState(() => _drag = null) : null,
                child: SizedBox(
                  width: 50,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: _width,
                      height: _height,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: c.trackOff,
                        borderRadius: BorderRadius.circular(_height / 2),
                        boxShadow: _focused ? [BoxShadow(color: c.ring, spreadRadius: 3)] : null,
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(_height / 2),
                        border: Border.all(color: lit ? _warmEdge : Colors.transparent),
                      ),
                      child: Stack(
                        children: [
                          // la luce riempie la pista fino al pallino; al 100% tutta, come l'interruttore acceso
                          AnimatedPositioned(
                            duration: move,
                            curve: _ease,
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: lit ? x + _knob / 2 + (_inset + _knob / 2) * level / 100 : 0,
                            child: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(colors: [_warmSoft, _warm]))),
                          ),
                          AnimatedPositioned(
                            duration: move,
                            curve: _ease,
                            left: x,
                            top: (_height - _knob) / 2,
                            width: _knob,
                            height: _knob,
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: c.surfaceRaised, shape: BoxShape.circle, boxShadow: c.shadow1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La casella di Sistem: angoli da 4, piena dell'azione principale quando è spuntata. Il tocco lo
/// prende la riga che la contiene.
class CasaCheck extends StatelessWidget {
  const CasaCheck({super.key, required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: value ? c.primary : c.surfaceRaised,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: value ? c.primary : c.borderStrong, width: 1.5),
      ),
      child: value ? Icon(Icons.check_rounded, size: 14, color: c.onPrimary) : null,
    );
  }
}

/// Il cursore di Sistem (come l'«input range» del design, con il colore dell'azione principale):
/// il valore parte quando lo si lascia.
class CasaSlider extends StatefulWidget {
  const CasaSlider({
    super.key,
    required this.value,
    required this.onDone,
    required this.semantics,
    this.min = 0,
    this.max = 100,
    this.lit = true,
    this.enabled = true,
  });

  final int value, min, max;
  final ValueChanged<int> onDone;

  /// Come lo legge lo screen reader: «Luminosità di Lampada: 60%».
  final String Function(int value) semantics;

  /// Pieno quando la luce è accesa, smorzato quando è spenta.
  final bool lit;
  final bool enabled;

  @override
  State<CasaSlider> createState() => _CasaSliderState();
}

class _CasaSliderState extends State<CasaSlider> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final value = (_dragging ?? widget.value.toDouble()).clamp(widget.min.toDouble(), widget.max.toDouble()).toDouble();
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: widget.lit || _dragging != null ? c.primary : c.borderStrong,
        inactiveTrackColor: c.trackOff,
        thumbColor: widget.lit || _dragging != null ? c.primary : c.borderStrong,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10, elevation: 1, pressedElevation: 2),
        trackShape: const RoundedRectSliderTrackShape(),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
        overlayColor: c.ring.withValues(alpha: 0.18),
        showValueIndicator: ShowValueIndicator.onDrag,
        valueIndicatorColor: c.surfaceInverse,
        valueIndicatorTextStyle: c.mono(TextScale.sm, color: c.textInverse),
      ),
      child: Slider(
        value: value,
        min: widget.min.toDouble(),
        max: widget.max.toDouble(),
        divisions: widget.max - widget.min,
        label: '${value.round()}%',
        semanticFormatterCallback: (v) => widget.semantics(v.round()),
        onChanged: widget.enabled ? (v) => setState(() => _dragging = v) : null,
        onChangeEnd: widget.enabled
            ? (v) {
                setState(() => _dragging = null);
                widget.onDone(v.round());
              }
            : null,
      ),
    );
  }
}

/// La carta di Sistem: bordo sottile, angoli da 10, ombra leggera.
class CasaCard extends StatelessWidget {
  const CasaCard({super.key, required this.child, this.padding = EdgeInsets.zero});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), boxShadow: c.shadow1),
      child: Material(
        color: c.surfaceCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: c.border)),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Riga separatrice dentro una carta.
class CardDivider extends StatelessWidget {
  const CardDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(height: 1, color: Casa.of(context).divider);
}

/// L'etichetta di stato: il pallino e la parola, con il colore dello stato («Accesa», «Non risponde»).
/// Se non c'è spazio la parola finisce con i puntini: dentro una Row va messa in un Flexible.
class CasaBadge extends StatelessWidget {
  const CasaBadge({super.key, required this.label, this.mood = Mood.neutral, this.dot = true, this.icon});

  final String label;
  final Mood mood;
  final bool dot;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final tone = c.tone(mood);
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: tone.soft, borderRadius: BorderRadius.circular(4)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 13, color: tone.strong), const SizedBox(width: 5)],
          if (dot && icon == null) ...[
            Container(width: 6, height: 6, decoration: BoxDecoration(color: tone.base, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: c.text(TextScale.xs, leading: 1, weight: FontWeight.w600, color: tone.strong, spacing: 0.24),
            ),
          ),
        ],
      ),
    );
  }
}

/// Il riquadro quadrato di un'icona, su fondo incassato (le carte delle luci, l'account).
class IconTile extends StatelessWidget {
  const IconTile({super.key, required this.icon, this.active = false, this.size = 40});

  final IconData icon;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.bgSunken, borderRadius: BorderRadius.circular(6)),
      child: Icon(icon, size: 20, color: active ? c.textStrong : c.textMuted),
    );
  }
}

/// Le schede a pillola di Sistem (Sala, Cucina, …; 25%, 50%, …): tutte larghe uguali se ci stanno,
/// altrimenti ognuna larga quanto il suo nome, e si scorrono. [selected] -1: nessuna scelta.
class PillTabs extends StatefulWidget {
  const PillTabs({super.key, required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  State<PillTabs> createState() => _PillTabsState();
}

class _PillTabsState extends State<PillTabs> {
  final _scroll = ScrollController();

  /// Le larghezze delle schede e quella visibile, dall'ultimo disegno; [_scrolling] se non ci stanno tutte.
  List<double> _widths = const [];
  double _viewport = 0;
  bool _scrolling = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(animate: false));
  }

  @override
  void didUpdateWidget(PillTabs old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Porta al centro la scheda scelta, quando le schede si scorrono. Solo in orizzontale: la pagina
  /// sotto non si muove.
  void _reveal({bool animate = true}) {
    final i = widget.selected;
    if (!mounted || !_scrolling || !_scroll.hasClients || i < 0 || i >= _widths.length) return;
    var left = 0.0;
    for (var k = 0; k < i; k++) {
      left += _widths[k] + 2;
    }
    final target = (left + _widths[i] / 2 - _viewport / 2).clamp(0.0, _scroll.position.maxScrollExtent).toDouble();
    if (animate) {
      _scroll.animateTo(target, duration: const Duration(milliseconds: 180), curve: const Cubic(0.2, 0.6, 0.2, 1));
    } else {
      _scroll.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final style = c.text(TextScale.base, leading: 1.2, weight: FontWeight.w500);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        final labels = widget.labels;
        final widths = [
          for (final l in labels)
            math.max(56.0, (TextPainter(text: TextSpan(text: l, style: style), textDirection: TextDirection.ltr, textScaler: scaler)..layout()).width + 22),
        ];
        final gaps = 2.0 * math.max(0, labels.length - 1);
        final total = widths.fold(0.0, (a, b) => a + b);
        _widths = widths;
        _viewport = box.maxWidth - 6;
        _scrolling = total + gaps > _viewport;
        Widget tab(int i) => _PillTab(label: labels[i], selected: i == widget.selected, onTap: () => widget.onSelect(i));
        final Widget row;
        if (!_scrolling) {
          // lo spazio che avanza si divide in parti uguali: nessun nome viene tagliato
          final extra = labels.isEmpty ? 0.0 : (_viewport - total - gaps) / labels.length;
          row = Row(
            children: [
              for (var i = 0; i < labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                SizedBox(width: widths[i] + extra, child: tab(i)),
              ],
            ],
          );
        } else {
          row = SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  SizedBox(width: widths[i], child: tab(i)),
                ],
              ],
            ),
          );
        }
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: c.tabsBackground, borderRadius: BorderRadius.circular(6)),
          child: SizedBox(height: 44, child: row),
        );
      },
    );
  }
}

class _PillTab extends StatelessWidget {
  const _PillTab({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: selected ? c.surfaceRaised : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          boxShadow: selected ? c.shadow1 : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            hoverColor: c.hover,
            highlightColor: c.press,
            onTap: onTap,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: c.text(TextScale.base, leading: 1.2, weight: FontWeight.w500, color: selected ? c.textStrong : c.textMuted),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Il titolo di una sezione (h2 del design), con un pulsante a destra se serve.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Row(
      children: [
        Expanded(child: Text(text, style: c.display(TextScale.md))),
        ?trailing,
      ],
    );
  }
}

/// Messaggio a tutta pagina (errore, elenco vuoto) con eventuali pulsanti.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, required this.message, this.actions = const []});

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.bgSunken, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, size: 24, color: c.textMuted),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: c.display(TextScale.xl)),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center, style: c.text(TextScale.base, color: c.textMuted)),
              if (actions.isNotEmpty) ...[
                const SizedBox(height: 20),
                Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: actions),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Il messaggio di Sistem in basso: scuro (chiaro sul tema scuro), con la riga del colore a sinistra.
class CasaToast extends StatelessWidget {
  const CasaToast({super.key, required this.message, this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      decoration: BoxDecoration(color: c.surfaceInverse, borderRadius: BorderRadius.circular(10), boxShadow: c.shadow3),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 3, color: error ? c.danger.base : c.ok.base),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 16, 12),
                child: Row(
                  children: [
                    Icon(error ? Icons.error_outline_rounded : Icons.check_rounded, size: 18, color: c.textInverse),
                    const SizedBox(width: 10),
                    Expanded(child: Text(message, style: c.text(TextScale.base, color: c.textInverse))),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mostra il messaggio in basso, sopra la barra delle sezioni.
void showToast(BuildContext context, String? message, {bool error = false}) {
  if (message == null || message.isEmpty) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      padding: EdgeInsets.zero,
      backgroundColor: Colors.transparent,
      elevation: 0,
      duration: const Duration(milliseconds: 2800),
      content: CasaToast(message: message, error: error),
    ));
}

/// Le pagine sopra la Casa entrano salendo di 8 punti mentre compaiono, come le schermate del design.
Route<T> riseRoute<T>(WidgetBuilder builder) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        final t = CurvedAnimation(parent: animation, curve: const Cubic(0.2, 0.6, 0.2, 1));
        return FadeTransition(
          opacity: t,
          child: AnimatedBuilder(
            animation: t,
            builder: (context, child) => Transform.translate(offset: Offset(0, 8 * (1 - t.value)), child: child),
            child: child,
          ),
        );
      },
    );

// La schermata Casa della bozza «A · Orizzonte» (canvas Claude Design «Casa sul telefono — tre bozze»),
// con le carte come nell'esempio dell'app dell'auto: in alto «Casa» con la data, il tema e le
// impostazioni; la casa 3D a tutta larghezza, senza carta, che sfuma nella pagina con il suo giardino;
// su «Casa» le carte disposte come i comandi dell'app dell'auto (i due lucchetti, il clima e
// «Comandi»): «Esco di casa» ed «Entro in casa» piccole, con la sola icona, sotto di loro «Stato» e
// accanto «Luci accese». La scheda Casa ha solo gli scenari e lo stato di tutta la casa: le luci, e la
// TV, stanno nelle schede dei piani, che sono icone nella barra in basso (floor_bar.dart). Su uno
// schermo largo (tablet a muro, PC) la casa a piani tagliati sta a sinistra e il resto in un pannello a
// destra.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../house.dart';
import '../models.dart';
import '../state/auth.dart';
import '../state/focus.dart';
import '../state/gas.dart';
import '../state/heating.dart';
import '../state/home.dart';
import '../state/scenes.dart';
import '../state/tv.dart';
import '../state/view.dart';
import '../theme.dart';
import 'arrival_sheet.dart';
import 'channel_page.dart';
import 'floor_bar.dart';
import 'gas.dart';
import 'heating.dart';
import 'house_3d.dart';
import 'notices.dart';
import 'scenes.dart';
import 'settings_page.dart';
import 'side_menu.dart';
import 'tv_page.dart';
import 'widgets.dart';

/// Da questa larghezza la casa e il pannello stanno affiancati.
const double wideLayout = 900;

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    // la SafeArea tiene la fine della pagina sopra l'indicatore Home
    return Scaffold(backgroundColor: c.bgApp, body: const SafeArea(child: NoticeOpener(child: CasaScreen())));
  }
}

class CasaScreen extends ConsumerWidget {
  const CasaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // la TV si legge già all'apertura, così la sua riga è pronta nella scheda del suo piano
    ref.listen(tvProvider.select((t) => t.configured), (_, _) {});
    final loading = ref.watch(homeProvider.select((s) => s.loading));
    final error = ref.watch(homeProvider.select((s) => s.error));
    final empty = ref.watch(homeProvider.select((s) => s.devices.isEmpty));
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null && (error.isAuth || empty)) return ErrorView(error: error);
    // le schede dei piani nella barra in basso, ferma mentre la pagina sopra scorre; il profilo in alto
    // fa scivolare tutto a sinistra per il menu con le impostazioni e il tema
    return SideMenu(
      onSettings: () => openSettings(context),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => box.maxWidth >= wideLayout ? _WideCasa(width: box.maxWidth) : _PhoneCasa(height: box.maxHeight),
            ),
          ),
          const FloorBar(),
        ],
      ),
    );
  }
}

void openSettings(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const SettingsPage()));

/// Il telefono: il contenuto sta in basso, sopra la barra delle schede, alto quanto serve (le carte di
/// «Casa», o le luci del piano scelto); la casa 3D prende tutto lo spazio sopra. Se le luci di un piano
/// non ci stanno, scorrono loro, e la casa resta alta almeno [minHouse].
///
/// Cambiando scheda nulla riparte da capo: la tela della casa resta sempre alta uguale, da sotto «Casa»
/// fino alla barra (una tela che cambia misura si svuota, e per un attimo si vedrebbe nero); il contenuto
/// in basso la copre e la casa si inquadra nella parte libera (House3D.inset). Il contenuto cresce o cala
/// con la stessa durata e la stessa curva del movimento della telecamera, così casa e contenuto si
/// muovono insieme, partendo da come sono.
class _PhoneCasa extends ConsumerStatefulWidget {
  const _PhoneCasa({required this.height});

  final double height;

  /// La casa, con «Casa» e i pulsanti sopra, non scende sotto questa altezza.
  static const double minHouse = 280;

  @override
  ConsumerState<_PhoneCasa> createState() => _PhoneCasaState();
}

class _PhoneCasaState extends ConsumerState<_PhoneCasa> {
  /// L'altezza del contenuto in basso, misurata: quanto della casa resta coperto.
  double _panel = 0;

  /// Conta solo il contenuto della scheda di adesso, non quello che sta sfumando via.
  void _measured(FloorFilter filter, Size size) {
    if (!mounted || filter != ref.read(floorFilterProvider) || (size.height - _panel).abs() < 0.5) return;
    setState(() => _panel = size.height);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final filter = ref.watch(floorFilterProvider);
    final maxPanel = math.max(0.0, widget.height - _PhoneCasa.minHouse);
    final canvas = math.max(0.0, widget.height - 64);
    final content = _MeasureSize(
      key: ValueKey(filter),
      onSize: (size) => _measured(filter, size),
      child: filter == FloorFilter.casa
          ? const Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 16), child: _CasaPanel())
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [SectionTitle(filter.title), const _RowList()],
              ),
            ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 64,
                bottom: 0,
                // la tela resta lunga fino alla barra; si vede solo la parte sopra il contenuto
                child: ClipRect(
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: canvas,
                    maxHeight: canvas,
                    child: _House(wide: false, inset: math.min(_panel, maxPanel)),
                  ),
                ),
              ),
              const Positioned(left: 20, right: 20, top: 8, child: _TopBar()),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxPanel),
          child: AnimatedSize(
            duration: houseMove,
            curve: houseMoveCurve,
            alignment: Alignment.bottomCenter,
            child: RefreshIndicator(
              color: c.primary,
              backgroundColor: c.surfaceRaised,
              onRefresh: () => ref.read(homeProvider.notifier).refresh(),
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  layoutBuilder: (current, previous) => Stack(alignment: Alignment.bottomCenter, children: [...previous, ?current]),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dice la sua altezza dopo ogni layout in cui cambia, a frame finito (lì si può ricostruire la pagina).
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({super.key, required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasureSize(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasureSize renderObject) => renderObject.onSize = onSize;
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    final measured = _last = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(measured));
  }
}

/// Il tablet a muro (e il PC): in alto «Casa» e i pulsanti; sotto, a sinistra la casa (su «Casa» i piani
/// tagliati, dove si tocca una stanza qualsiasi; su un piano solo quel piano), a destra le carte di
/// «Casa» o le luci del piano. Le schede stanno nella barra in basso, come sul telefono.
class _WideCasa extends ConsumerWidget {
  const _WideCasa({required this.width});

  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final filter = ref.watch(floorFilterProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 16, 32, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TopBar(),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(child: Padding(padding: EdgeInsets.only(bottom: 24), child: _House(wide: true))),
                const SizedBox(width: 32),
                SizedBox(
                  width: (width * 0.36).clamp(400, 480).toDouble(),
                  child: RefreshIndicator(
                    color: c.primary,
                    backgroundColor: c.surfaceRaised,
                    onRefresh: () => ref.read(homeProvider.notifier).refresh(),
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        if (filter == FloorFilter.casa)
                          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 12, bottom: 24), child: _CasaPanel()))
                        else ...[
                          SliverToBoxAdapter(
                            child: Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: SectionTitle(filter.title)),
                          ),
                          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(bottom: 24), child: _RowList())),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «Casa» con la data sotto, il tema e le impostazioni.
class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final now = ref.watch(clockProvider)();
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Casa', style: c.display(TextScale.lg)),
              const SizedBox(height: 2),
              Text(
                longDate(now).toUpperCase(),
                style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.3, spacing: 0.08 * TextScale.xs),
              ),
            ],
          ),
        ),
        // le impostazioni e il tema stanno nel menu laterale che apre (side_menu.dart)
        const ProfileButton(),
      ],
    );
  }
}

/// La casa 3D sulla pagina, senza carta. Sul telefono la casa da fuori, che sfuma in basso con il suo
/// giardino: toccando una finestra accesa si apre la scheda del suo piano. Sullo schermo largo i piani
/// tagliati, dove si tocca una stanza qualsiasi.
class _House extends ConsumerWidget {
  const _House({required this.wide, this.inset = 0});

  final bool wide;

  /// Quanto del fondo della casa copre il contenuto della pagina (vedi [House3D.inset]).
  final double inset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final levels = ref.watch(roomLevelsProvider);
    final rooms = ref.watch(homeProvider.select((s) => s.rooms));
    final prepare = ref.watch(roomGroupsProvider.select((g) => [for (final x in g) x.room.id].join(',')));
    // la scheda di un piano apre quel piano; «Casa» e «Fuori» guardano la casa intera
    final level = ref.watch(floorFilterProvider.select((f) => f.level));
    // una luce appena accesa, spenta o regolata: la casa va sulla sua stanza, poi torna da sola (focus.dart)
    final focus = ref.watch(focusRoomProvider);
    return House3D(
      camera: focus != null ? HouseCamera.room : (level != null ? HouseCamera.floor : (wide ? HouseCamera.all : HouseCamera.out)),
      floor: focus != null ? null : level,
      room: focus,
      select: focus,
      lit: litAttribute(levels),
      background: c.bgApp,
      dark: c.dark,
      fit: wide || level != null || focus != null ? null : 0.9,
      inset: inset,
      labels: wide || level != null,
      prepare: prepare.isEmpty ? const [] : prepare.split(','),
      onPick: (id) {
        for (final r in rooms) {
          if (r.id == id) ref.read(floorFilterProvider.notifier).show(FloorFilter.of(r));
        }
      },
    );
  }
}

/// Le carte sotto la casa, disposte come i comandi dell'app dell'auto: a sinistra «Esco di casa» ed
/// «Entro in casa» piccole, una accanto all'altra, e sotto di loro «Stato», larga quanto le due; a
/// destra, alta quanto le due righe, «Luci accese». Qui solo gli scenari e lo stato di tutta la casa:
/// le luci e la TV stanno nelle schede dei piani.
class _Tiles extends StatelessWidget {
  const _Tiles();

  /// L'altezza del blocco con il testo normale: quella di «Luci accese» con due righe di stanze. Così le
  /// carte non cambiano altezza quando si accende o si spegne una luce.
  static const double height = 134;

  @override
  Widget build(BuildContext context) {
    const gap = 12.0;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
      child: const IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [Expanded(child: _LeaveTile()), SizedBox(width: gap), Expanded(child: _ArriveTile())],
                    ),
                  ),
                  SizedBox(height: gap),
                  Expanded(child: _StatusTile()),
                ],
              ),
            ),
            SizedBox(width: gap),
            Expanded(child: _LightsTile()),
          ],
        ),
      ),
    );
  }
}

/// La scheda Casa: le carte delle scene e dello stato, la carta «Scene» se il server le sa fare (la
/// proposta C delle bozze «Scene e automazioni») e, larga sotto, «Riscaldamento» se c'è un termostato, con il tempo
/// per cui si può ancora accendere.
class _CasaPanel extends ConsumerWidget {
  const _CasaPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final heating = ref.watch(heatingProvider.select((h) => h.configured));
    final scenes = ref.watch(scenesProvider.select((s) => s.supported));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const _Tiles(),
        if (scenes) ...[const SizedBox(height: 12), const ScenesCard()],
        if (heating) ...[const SizedBox(height: 12), const HeatingTile()],
      ],
    );
  }
}

/// Una carta di stato, sul fondo sabbia dei numeri di Sistem: il titolo e la riga sotto in alto,
/// l'icona in basso a sinistra e il valore in basso a destra.
class _Tile extends StatelessWidget {
  const _Tile({required this.title, required this.subtitle, required this.icon, required this.value});

  final String title, subtitle;
  final IconData icon;
  final Widget value;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Material(
      color: c.surfaceKpi,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
                const SizedBox(height: 2),
                Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.35, color: c.caption)),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [Icon(icon, size: 22, color: c.textStrong), const Spacer(), value],
            ),
          ],
        ),
      ),
    );
  }
}

/// Un'azione a un tocco, piccola e con la sola icona al centro, come i lucchetti nell'app dell'auto.
/// [active] la riempie del colore dei pulsanti principali (chiara sul tema scuro): dice com'è la casa
/// adesso. Il colore passa dall'uno all'altro con un movimento breve; mentre lavora, la rotella prende
/// il posto dell'icona. Senza [onTap] è sbiadita e non si tocca.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    this.hint,
    this.active = false,
    this.busy = false,
    this.onTap,
    this.onLongPress,
  });

  final IconData icon;

  /// Cosa fa, per lo screen reader: sulla carta c'è solo l'icona.
  final String label;
  final String? hint;
  final bool active, busy;
  final VoidCallback? onTap, onLongPress;

  /// L'altezza minima, comoda da toccare. Nel blocco della Casa la riga delle azioni è alta quanto
  /// quella di «Stato» sotto.
  static const double minHeight = 52;

  static const _radius = BorderRadius.all(Radius.circular(10));
  static const _motion = Duration(milliseconds: 200);

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final enabled = onTap != null;
    final fill = active ? c.primary : c.surfaceCard;
    final ink = active ? c.onPrimary : c.textStrong;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: active,
      label: label,
      hint: hint,
      excludeSemantics: true,
      child: AnimatedOpacity(
        opacity: enabled || busy ? 1 : 0.45,
        duration: _motion,
        child: AnimatedContainer(
          duration: _motion,
          curve: Curves.easeOut,
          constraints: const BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(color: fill, borderRadius: _radius, border: Border.all(color: active ? fill : c.border)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: busy ? null : onTap,
              onLongPress: busy ? null : onLongPress,
              customBorder: const RoundedRectangleBorder(borderRadius: _radius),
              // su una carta chiara il fondo della pressione scurisce, come sui pulsanti principali
              hoverColor: active ? c.onPrimary.withValues(alpha: 0.08) : c.hover,
              highlightColor: active ? c.onPrimary.withValues(alpha: 0.14) : c.press,
              child: Center(
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: ink),
                  duration: _motion,
                  curve: Curves.easeOut,
                  builder: (context, color, _) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 150),
                    child: busy
                        ? SizedBox.square(
                            key: const ValueKey('busy'),
                            dimension: 22,
                            child: CircularProgressIndicator(strokeWidth: 2, color: color),
                          )
                        : Icon(icon, key: const ValueKey('icon'), size: 24, color: color),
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

/// «Stato», larga e bassa sotto le due azioni: l'icona e il messaggio, senza titolo: tutto bene, il problema di un
/// dispositivo, quanti sono, o il server che non risponde più.
class _StatusTile extends ConsumerWidget {
  const _StatusTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final s = ref.watch(homeSummaryProvider);
    final lost = ref.watch(homeProvider.select((s) => s.error));
    final problems = ref.watch(homeProvider.select((s) => s.problems));
    final (text, alert) = homeStatus(lost: lost != null, lights: s, problems: problems);
    final color = alert ? c.danger.strong : c.textStrong;
    // la carta è piccola: toccandola si legge tutto, con che cosa si può fare
    final more = lost?.message ?? [for (final p in problems) if (!p.warning) p.full].join('\n');
    final long = text.length > 34;
    return Semantics(
      label: 'Stato: $text',
      button: more.isNotEmpty,
      child: Material(
        color: c.surfaceKpi,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: more.isEmpty ? null : () => showToast(context, more, error: true),
          child: ExcludeSemantics(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: long ? 7 : 12),
              child: Row(
                children: [
                  Icon(alert ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, size: 22, color: color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      text,
                      maxLines: long ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: c.text(long ? TextScale.xs : TextScale.sm, leading: long ? 1.25 : 1.35, weight: FontWeight.w500, color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «Luci accese»: dove, e quante su tutte quelle delle stanze, con il numero grande.
class _LightsTile extends ConsumerWidget {
  const _LightsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final s = ref.watch(homeSummaryProvider);
    final where = ref.watch(roomGroupsProvider.select((g) => litRoomNames(g).join(' · ')));
    return _Tile(
      title: 'Luci accese',
      subtitle: where.isEmpty ? 'Tutto spento' : where,
      icon: s.lightsOn > 0 ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded,
      value: Semantics(
        label: '${lightsOnText(s.lightsOn)} su ${s.lights}',
        excludeSemantics: true,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${s.lightsOn}', style: c.mono(TextScale.x2l, leading: 1)),
              TextSpan(text: ' / ${s.lights}', style: c.mono(TextScale.sm, weight: FontWeight.w400, color: c.caption, leading: 1)),
            ],
          ),
        ),
      ),
    );
  }
}

/// «Esco di casa»: spegne le luci delle stanze (quello che il server sa fare di questa scena). È piena
/// quando sono già tutte spente, come il lucchetto chiuso dell'auto chiusa.
class _LeaveTile extends ConsumerWidget {
  const _LeaveTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(homeProvider.select((s) => s.allOffBusy));
    final allOff = ref.watch(homeSummaryProvider.select((s) => s.lights > 0 && s.lightsOn == 0));
    return ActionTile(
      icon: Icons.logout_rounded,
      label: 'Esco di casa',
      hint: 'Spegne tutte le luci',
      active: allOff,
      busy: busy,
      onTap: () async {
        final notice = await ref.read(homeProvider.notifier).allOff();
        // il server mette in pausa anche la settimana del riscaldamento, se c'è lo scenario per uscire
        unawaited(ref.read(heatingProvider.notifier).refresh());
        if (context.mounted) showToast(context, notice.message, error: notice.error);
      },
    );
  }
}

/// «Entro in casa»: accende le sue luci. Con un server che sa fare le scene è la scena «Entro in casa»,
/// uguale su tutti i telefoni (e riprende il riscaldamento); con uno di prima, le luci scelte su questo
/// telefono. La prima volta, o tenendola premuta, si scelgono le luci. È piena quando sono tutte accese.
class _ArriveTile extends ConsumerWidget {
  const _ArriveTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final arrival = ref.watch(scenesProvider.select((s) => s.supported ? s.arrival : null));
    if (arrival != null) return _SharedArriveTile(scene: arrival);
    final lights = ref.watch(arrivalLightsProvider);
    final busy = ref.watch(homeProvider.select((s) => s.arriveBusy));
    final allOn = lights.isNotEmpty && lights.every((i) => i.device.online && i.channel.isOn);

    Future<void> arrive() async {
      final chosen = ref.read(arrivalLightsProvider);
      if (chosen.isEmpty) return;
      final notice = await ref.read(homeProvider.notifier).turnOn(chosen);
      var message = notice.message;
      var error = notice.error;
      // la settimana del riscaldamento riparte, se «Esco di casa» l'aveva messa in pausa
      final heating = await ref.read(heatingProvider.notifier).back();
      if (heating.error != null) {
        message += ' · riscaldamento: ${heating.error}';
        error = true;
      } else if (heating.ended) {
        message += ' · riscaldamento ripreso';
      }
      if (context.mounted) showToast(context, message, error: error);
    }

    return ActionTile(
      icon: Icons.login_rounded,
      label: 'Entro in casa',
      hint: switch (lights.length) {
        0 => 'Scegli le luci da accendere',
        1 => 'Accende 1 luce. Tieni premuto per scegliere le luci',
        final n => 'Accende $n luci. Tieni premuto per scegliere le luci',
      },
      active: allOn,
      busy: busy,
      onTap: () async {
        if (lights.isEmpty && !await chooseArrival(context)) return;
        await arrive();
      },
      onLongPress: () => chooseArrival(context),
    );
  }
}

/// «Entro in casa» come scena del server: la stessa su tutti i telefoni.
class _SharedArriveTile extends ConsumerWidget {
  const _SharedArriveTile({required this.scene});

  final HomeScene scene;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(homeProvider.select((s) => s.devices));
    final busy = ref.watch(scenesProvider.select((s) => s.running == scene.id));
    final n = scene.lights.length;

    Future<void> arrive() async {
      var s = scene;
      if (s.lights.isEmpty) {
        if (!await openScene(context, scene: s)) return;
        final saved = ref.read(scenesProvider).arrival;
        if (saved == null || saved.lights.isEmpty) return;
        s = saved;
      }
      final notice = await ref.read(scenesProvider.notifier).run(s);
      if (context.mounted) showToast(context, notice.message, error: notice.error);
    }

    return ActionTile(
      icon: Icons.login_rounded,
      label: 'Entro in casa',
      hint: switch (n) {
        0 => 'Scegli le luci da accendere',
        1 => 'Accende 1 luce. Tieni premuto per scegliere le luci',
        _ => 'Accende $n luci. Tieni premuto per scegliere le luci',
      },
      active: sceneActive(scene, devices),
      busy: busy,
      onTap: arrive,
      onLongPress: () => openScene(context, scene: scene),
    );
  }
}

/// Le righe della scheda scelta, o cosa fare se non ce ne sono; dopo le luci del loro piano, la TV e il termostato con
/// la carta «Gas».
class _RowList extends ConsumerWidget {
  const _RowList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(homeRowsProvider);
    final rooms = ref.watch(homeProvider.select((s) => s.rooms));
    final floor = ref.watch(floorFilterProvider);
    final tv = ref.watch(tvProvider.select((t) => t.configured)) && floor == tvTab;
    final heating = ref.watch(heatingProvider.select((h) => h.configured)) && floor == heatingTab;
    final gas = ref.watch(gasProvider.select((g) => g.configured)) && floor == heatingTab;
    if (rows.isEmpty) {
      final anyRoom = ref.watch(roomGroupsProvider.select((g) => g.isNotEmpty));
      final none = ref.watch(homeProvider.select((s) => s.devices.isEmpty));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 16),
          _EmptyNote(
            title: anyRoom ? 'Nessuna luce su questo piano' : 'Nessuna luce nelle stanze',
            message: none
                ? 'Il server non ha ancora trovato Shelly sulla rete di casa.'
                : 'In Impostazioni scegli la stanza di ogni luce.',
          ),
          if (tv) ...[const SizedBox(height: 16), const TvRow()],
          if (heating) ...[SizedBox(height: tv ? 0 : 16), const ThermostatRow()],
          if (gas) ...[const SizedBox(height: 16), const GasTile()],
        ],
      );
    }
    String roomName(String? id) {
      for (final r in rooms) {
        if (r.id == id) return r.name;
      }
      return '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in rows) DeviceRow(key: ValueKey(item.key), item: item, roomName: roomName(item.channel.room)),
        if (tv) const TvRow(key: ValueKey('tv')),
        if (heating) const ThermostatRow(key: ValueKey('termostato')),
        if (gas) ...[const SizedBox(height: 16), const GasTile(key: ValueKey('gas'))],
      ],
    );
  }
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote({required this.title, required this.message});

  final String title, message;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
        const SizedBox(height: 2),
        Text(message, style: c.text(TextScale.sm, color: c.caption)),
        const SizedBox(height: 12),
        CasaButton(label: 'Apri Impostazioni', icon: Icons.settings_outlined, size: ButtonSize.sm, onPressed: () => openSettings(context)),
      ],
    );
  }
}

/// Manda un comando a un'uscita; se non va, il messaggio d'errore in basso.
Future<void> sendCommand(BuildContext context, WidgetRef ref, DeviceChannel item, Map<String, dynamic> body, {bool? on, int? brightness}) async {
  final message = await ref.read(homeProvider.notifier).command(item, body, on: on, brightness: brightness);
  if (context.mounted) showToast(context, message, error: true);
}

/// La luminosità di un dimmer, 0-100: 0 spegne, il resto accende anche la luce, come nel design.
Future<void> sendLevel(BuildContext context, WidgetRef ref, DeviceChannel item, int level) => level == 0
    ? sendCommand(context, ref, item, {'on': false}, on: false)
    : sendCommand(context, ref, item, {'on': true, 'brightness': level}, on: true, brightness: level);

/// Una luce con l'interruttore; quella di un dimmer scorre e porta la luminosità. Toccando la riga di
/// un dimmer si apre la pagina con il cursore e le scelte rapide.
class DeviceRow extends ConsumerWidget {
  const DeviceRow({super.key, required this.item, required this.roomName});

  final DeviceChannel item;
  final String roomName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final ch = item.channel;
    final online = item.device.online;
    final lit = online && ch.isOn;
    final state = rowState(item);
    // i numeri da soli in carattere mono («60%», «43 W»), le parole no
    final numeric = RegExp(r'^\d+ ?(%|W)$').hasMatch(state);
    final caption = c.text(TextScale.xs, color: online && ch.problem == null ? c.caption : c.danger.strong);
    final tree = ch.room == treeRoom;
    return _ListRow(
      icon: tree
          ? (lit ? Icons.park_rounded : Icons.park_outlined)
          : (lit ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded),
      lit: lit,
      title: ch.label,
      caption: Text.rich(
        TextSpan(
          children: [
            // «Albero di Natale · Albero di Natale»: una volta basta
            if (roomName.isNotEmpty && roomName != ch.label) TextSpan(text: '$roomName · '),
            TextSpan(text: state, style: numeric ? c.mono(TextScale.xs, weight: FontWeight.w400, color: caption.color, leading: 1.5) : null),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: caption,
      ),
      control: ch.isDimmer
          ? CasaDimmerSlider(
              on: ch.isOn,
              level: ch.brightness ?? 100,
              label: ch.label,
              onLevel: online ? (v) => sendLevel(context, ref, item, v) : null,
            )
          : CasaSwitch(
              value: ch.isOn,
              label: ch.label,
              onChanged: online ? (v) => sendCommand(context, ref, item, {'on': v}, on: v) : null,
            ),
      hint: 'Apre la luminosità',
      onTap: online && ch.isDimmer ? () => openChannel(context, item) : null,
    );
  }
}

/// La TV nella scheda del suo piano, come una luce: l'interruttore la accende e la spegne (finché non
/// si può comandare resta fermo); toccando la riga si apre il telecomando.
class TvRow extends ConsumerWidget {
  const TvRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final tv = ref.watch(tvProvider);
    final on = tv.ready && tv.on;
    return _ListRow(
      icon: on ? Icons.tv_rounded : Icons.tv_outlined,
      lit: on,
      title: 'TV',
      caption: Text(
        'Sala · ${tvStateText(tv)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: c.text(TextScale.xs, color: tvAlert(tv) ? c.danger.strong : c.caption),
      ),
      control: const TvSwitch(),
      hint: 'Apre il telecomando',
      onTap: () => openTv(context),
    );
  }
}

/// Una riga nella scheda di un piano: la piastrella con l'icona (piena se è acceso), il nome e la riga
/// sotto, il comando a destra e la linea sotto. Con [onTap] la riga si tocca e apre la pagina di quella
/// cosa.
class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.icon,
    required this.lit,
    required this.title,
    required this.caption,
    required this.control,
    required this.hint,
    this.onTap,
  });

  final IconData icon;
  final bool lit;
  final String title;
  final Widget caption, control;

  /// Per lo screen reader: cosa apre toccando la riga.
  final String hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              // sul tema scuro il fondo incassato è quello della pagina: la piastrella spenta prende quello delle carte
              decoration: BoxDecoration(
                color: lit ? c.surfaceKpi : (c.dark ? c.surfaceCard : c.bgSunken),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 20, color: lit ? c.textStrong : c.caption),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                  caption,
                ],
              ),
            ),
            const SizedBox(width: 8),
            control,
          ],
        ),
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: onTap != null ? Semantics(hint: hint, child: InkWell(onTap: onTap, child: row)) : row,
    );
  }
}

/// Il server non risponde, o l'accesso è scaduto.
class ErrorView extends ConsumerWidget {
  const ErrorView({super.key, required this.error});

  final ApiException error;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MessageView(
      icon: error.isAuth ? Icons.lock_outline_rounded : Icons.cloud_off_rounded,
      title: error.isAuth ? 'Accesso scaduto' : 'Server di casa non raggiungibile',
      message: error.message,
      actions: [
        // con la sessione chiusa «Riprova» non servirebbe: si torna all'accesso
        if (error.isAuth)
          CasaButton(label: 'Entra di nuovo', kind: ButtonKind.primary, onPressed: () => ref.read(authServiceProvider).signOut())
        else
          CasaButton(label: 'Riprova', kind: ButtonKind.primary, onPressed: () => ref.read(homeProvider.notifier).retry()),
      ],
    );
  }
}

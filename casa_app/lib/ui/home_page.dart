// La schermata Casa della bozza «A · Orizzonte» (canvas Claude Design «Casa sul telefono — tre bozze»),
// con le carte come nell'esempio dell'app dell'auto: in alto «Casa» con la data, il tema e le
// impostazioni; la casa 3D a tutta larghezza, senza carta, che sfuma nella pagina con il suo giardino;
// le carte «Stato» e «Luci accese», le azioni «Esco di casa» ed «Entro in casa»; poi le luci, una scheda
// per piano. Su uno schermo largo (tablet a muro, PC) la casa a piani tagliati sta a sinistra e il resto
// in un pannello a destra.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../house.dart';
import '../models.dart';
import '../state/auth.dart';
import '../state/focus.dart';
import '../state/home.dart';
import '../state/settings.dart';
import '../state/tv.dart';
import '../state/view.dart';
import '../theme.dart';
import 'arrival_sheet.dart';
import 'channel_page.dart';
import 'house_3d.dart';
import 'settings_page.dart';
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
    return Scaffold(backgroundColor: c.bgApp, body: const SafeArea(child: CasaScreen()));
  }
}

class CasaScreen extends ConsumerWidget {
  const CasaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(homeProvider.select((s) => s.loading));
    final error = ref.watch(homeProvider.select((s) => s.error));
    final empty = ref.watch(homeProvider.select((s) => s.devices.isEmpty));
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null && (error.isAuth || empty)) return ErrorView(error: error);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= wideLayout ? _WideCasa(width: box.maxWidth) : _PhoneCasa(height: box.maxHeight),
    );
  }
}

void openSettings(BuildContext context) => Navigator.of(context).push(riseRoute<void>((_) => const SettingsPage()));

/// Il telefono: sotto la casa le schede dei piani, che restano in alto mentre si scorre. «Casa» è la
/// pagina principale, con le carte e tutte le luci; un piano apre quel piano nella casa 3D e mostra
/// solo le sue luci.
class _PhoneCasa extends ConsumerWidget {
  const _PhoneCasa({required this.height});

  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final house = (height * 0.4).clamp(220.0, 400.0).toDouble();
    final filter = ref.watch(floorFilterProvider);
    return RefreshIndicator(
      color: c.primary,
      backgroundColor: c.surfaceRaised,
      onRefresh: () => ref.read(homeProvider.notifier).refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64 + house,
              child: const Stack(
                children: [
                  Positioned(left: 0, right: 0, top: 64, bottom: 0, child: _House(wide: false)),
                  Positioned(left: 20, right: 20, top: 8, child: _TopBar()),
                ],
              ),
            ),
          ),
          SliverPersistentHeader(pinned: true, delegate: _TabsHeader(background: c.bgApp, padding: const EdgeInsets.fromLTRB(20, 4, 20, 8))),
          if (filter == FloorFilter.casa)
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.fromLTRB(20, 8, 20, 0), child: _Tiles())),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, filter == FloorFilter.casa ? 28 : 12, 20, 4),
              child: SectionTitle(filter.title),
            ),
          ),
          const _Rows(padding: EdgeInsets.fromLTRB(20, 0, 20, 24)),
        ],
      ),
    );
  }
}

/// Il tablet a muro (e il PC): in alto «Casa» e i pulsanti; sotto, a sinistra la casa (su «Casa» i piani
/// tagliati, dove si tocca una stanza qualsiasi; su un piano solo quel piano), a destra le schede, le
/// carte su «Casa» e le luci.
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
                        SliverPersistentHeader(pinned: true, delegate: _TabsHeader(background: c.bgApp, padding: const EdgeInsets.only(top: 12, bottom: 8))),
                        if (filter == FloorFilter.casa)
                          const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.only(top: 8), child: _Tiles())),
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(top: filter == FloorFilter.casa ? 28 : 12, bottom: 4),
                            child: SectionTitle(filter.title),
                          ),
                        ),
                        const _Rows(padding: EdgeInsets.only(bottom: 24)),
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
        const ThemeButton(),
        const SizedBox(width: 8),
        CasaIconButton(icon: Icons.settings_outlined, tooltip: 'Impostazioni', outline: true, onPressed: () => openSettings(context)),
      ],
    );
  }
}

/// Passa dal tema chiaro allo scuro e viceversa; la scelta resta in questo browser.
class ThemeButton extends ConsumerWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Casa.of(context).dark;
    return CasaIconButton(
      icon: dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: dark ? 'Passa al tema chiaro' : 'Passa al tema scuro',
      outline: true,
      onPressed: () => ref.read(themeChoiceProvider.notifier).choose(dark ? ThemeChoice.light : ThemeChoice.dark),
    );
  }
}

/// La casa 3D sulla pagina, senza carta. Sul telefono la casa da fuori, che sfuma in basso con il suo
/// giardino: toccando una finestra accesa si apre la scheda del suo piano. Sullo schermo largo i piani
/// tagliati, dove si tocca una stanza qualsiasi.
class _House extends ConsumerWidget {
  const _House({required this.wide});

  final bool wide;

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

/// Le carte sotto la casa: lo stato e le luci accese, poi le azioni e, se il server ne ha una, la TV.
class _Tiles extends ConsumerWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(tvProvider.select((t) => t.configured));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: _StatusTile()), SizedBox(width: 12), Expanded(child: _LightsTile())],
          ),
        ),
        const SizedBox(height: 12),
        const IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Expanded(child: _LeaveTile()), SizedBox(width: 12), Expanded(child: _ArriveTile())],
          ),
        ),
        if (tv) ...[const SizedBox(height: 12), const _TvTile()],
      ],
    );
  }
}

/// Una carta: il titolo e la riga sotto in alto, l'icona (o la rotella mentre lavora) in basso a
/// sinistra e, se c'è, un valore in basso a destra. Le carte di stato hanno il fondo sabbia dei numeri
/// di Sistem; quelle delle azioni il fondo delle carte e si toccano.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.value,
    this.onTap,
    this.onLongPress,
    this.busy = false,
    this.alert = false,
    this.hint,
  });

  final String title, subtitle;
  final IconData icon;
  final Widget? value;
  final VoidCallback? onTap, onLongPress;
  final bool busy;

  /// La riga sotto il titolo nel colore dei guasti.
  final bool alert;

  /// Per lo screen reader: cosa fa toccarla o tenerla premuta.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final action = onTap != null;
    final content = Padding(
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
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: c.text(TextScale.sm, leading: 1.35, color: alert ? c.danger.strong : c.caption),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (busy)
                SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: c.textStrong))
              else
                Icon(icon, size: 22, color: alert ? c.danger.strong : c.textStrong),
              const Spacer(),
              ?value,
            ],
          ),
        ],
      ),
    );
    return Semantics(
      button: action,
      hint: hint,
      child: Material(
        color: action ? c.surfaceCard : c.surfaceKpi,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: action ? BorderSide(color: c.border) : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: action
            ? InkWell(onTap: busy ? null : onTap, onLongPress: onLongPress, hoverColor: c.hover, highlightColor: c.press, child: content)
            : content,
      ),
    );
  }
}

/// «Stato»: tutto bene, quante Shelly non rispondono, o il server che non risponde più.
class _StatusTile extends ConsumerWidget {
  const _StatusTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(homeSummaryProvider);
    final lost = ref.watch(homeProvider.select((s) => s.error != null));
    final (text, alert) = switch (s) {
      _ when lost => ('Il server di casa non risponde', true),
      HomeSummary(total: 0) => ('Nessuna Shelly trovata', false),
      HomeSummary(offline: 0) => ('Tutto bene', false),
      HomeSummary(offline: 1) => ('1 Shelly non risponde', true),
      HomeSummary(:final offline) => ('$offline Shelly non rispondono', true),
    };
    return _Tile(
      title: 'Stato',
      subtitle: text,
      alert: alert,
      icon: alert ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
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

/// «Esco di casa»: spegne le luci delle stanze (quello che il server sa fare di questa scena).
class _LeaveTile extends ConsumerWidget {
  const _LeaveTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(homeProvider.select((s) => s.allOffBusy));
    return _Tile(
      title: 'Esco di casa',
      subtitle: 'Spegne tutte le luci',
      icon: Icons.logout_rounded,
      busy: busy,
      onTap: () async {
        final notice = await ref.read(homeProvider.notifier).allOff();
        if (context.mounted) showToast(context, notice.message, error: notice.error);
      },
    );
  }
}

/// «Entro in casa»: accende le luci scelte su questo telefono. La prima volta, o tenendola premuta, si
/// apre il foglio per sceglierle.
class _ArriveTile extends ConsumerWidget {
  const _ArriveTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lights = ref.watch(arrivalLightsProvider);
    final busy = ref.watch(homeProvider.select((s) => s.arriveBusy));

    Future<void> arrive() async {
      final chosen = ref.read(arrivalLightsProvider);
      if (chosen.isEmpty) return;
      final notice = await ref.read(homeProvider.notifier).turnOn(chosen);
      if (context.mounted) showToast(context, notice.message, error: notice.error);
    }

    return _Tile(
      title: 'Entro in casa',
      subtitle: switch (lights.length) {
        0 => 'Scegli le luci da accendere',
        1 => 'Accende 1 luce',
        final n => 'Accende $n luci',
      },
      icon: Icons.login_rounded,
      busy: busy,
      hint: 'Tieni premuto per scegliere le luci',
      onTap: () async {
        if (lights.isEmpty && !await chooseArrival(context)) return;
        await arrive();
      },
      onLongPress: () => chooseArrival(context),
    );
  }
}

/// «TV»: com'è e l'app aperta; l'interruttore la accende o la spegne, il resto della carta apre il
/// telecomando.
class _TvTile extends ConsumerWidget {
  const _TvTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tv = ref.watch(tvProvider);
    return _Tile(
      title: 'TV',
      subtitle: 'Sala · ${tvStateText(tv)}',
      icon: tv.on ? Icons.tv_rounded : Icons.tv_off_rounded,
      hint: 'Apre il telecomando',
      onTap: () => openTv(context),
      value: tv.ready ? CasaSwitch(value: tv.on, label: 'Accendi o spegni la TV', onChanged: (v) => sendTv(context, ref, {'on': v})) : null,
    );
  }
}

/// Le schede dei piani, ferme in alto mentre scorrono le luci.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.background, required this.padding});

  final Color background;
  final EdgeInsets padding;

  @override
  double get minExtent => 50 + padding.vertical;

  @override
  double get maxExtent => minExtent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      ColoredBox(color: background, child: Padding(padding: padding, child: const _FloorTabs()));

  @override
  bool shouldRebuild(_TabsHeader old) => old.background != background || old.padding != padding;
}

class _FloorTabs extends ConsumerWidget {
  const _FloorTabs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = ref.watch(floorTabsProvider);
    final current = ref.watch(floorFilterProvider);
    return PillTabs(
      labels: [for (final t in tabs) t.label],
      selected: tabs.indexOf(current),
      onSelect: (i) => ref.read(floorFilterProvider.notifier).show(tabs[i]),
    );
  }
}

/// Le righe della scheda scelta, o cosa fare se non ce ne sono.
class _Rows extends ConsumerWidget {
  const _Rows({required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(homeRowsProvider);
    final rooms = ref.watch(homeProvider.select((s) => s.rooms));
    if (rows.isEmpty) {
      final anyRoom = ref.watch(roomGroupsProvider.select((g) => g.isNotEmpty));
      final none = ref.watch(homeProvider.select((s) => s.devices.isEmpty));
      return SliverPadding(
        padding: padding.copyWith(top: padding.top + 16),
        sliver: SliverToBoxAdapter(
          child: _EmptyNote(
            title: anyRoom ? 'Nessuna luce su questo piano' : 'Nessuna luce nelle stanze',
            message: none
                ? 'Il server non ha ancora trovato Shelly sulla rete di casa.'
                : 'In Impostazioni scegli la stanza di ogni luce.',
          ),
        ),
      );
    }
    String roomName(String? id) {
      for (final r in rooms) {
        if (r.id == id) return r.name;
      }
      return '';
    }

    return SliverPadding(
      padding: padding,
      sliver: SliverList.list(
        children: [for (final item in rows) DeviceRow(key: ValueKey(item.key), item: item, roomName: roomName(item.channel.room))],
      ),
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
    final caption = c.text(TextScale.xs, color: online ? c.caption : c.danger.strong);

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
              child: Icon(lit ? Icons.lightbulb_rounded : Icons.lightbulb_outline_rounded, size: 20, color: lit ? c.textStrong : c.caption),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ch.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                  Text.rich(
                    TextSpan(
                      children: [
                        if (roomName.isNotEmpty) TextSpan(text: '$roomName · '),
                        TextSpan(text: state, style: numeric ? c.mono(TextScale.xs, weight: FontWeight.w400, color: caption.color, leading: 1.5) : null),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (ch.isDimmer)
              CasaDimmerSlider(
                on: ch.isOn,
                level: ch.brightness ?? 100,
                label: ch.label,
                onLevel: online ? (v) => sendLevel(context, ref, item, v) : null,
              )
            else
              CasaSwitch(
                value: ch.isOn,
                label: ch.label,
                onChanged: online ? (v) => sendCommand(context, ref, item, {'on': v}, on: v) : null,
              ),
          ],
        ),
      ),
    );
    final openable = online && ch.isDimmer;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
      child: openable
          ? Semantics(hint: 'Apre la luminosità', child: InkWell(onTap: () => openChannel(context, item), child: row))
          : row,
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

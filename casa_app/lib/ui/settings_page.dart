// «Impostazioni», dall'ingranaggio del menu laterale: la bozza «A · Elenco per categorie» (canvas «Impostazioni —
// bozze»). Una pagina corta con le voci sotto la loro categoria, ognuna con scritto com'è impostata; toccandola si apre
// la sua pagina. Su uno schermo largo l'elenco resta a sinistra e la pagina si apre accanto.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/auth.dart';
import '../state/home.dart';
import '../state/notices.dart';
import '../state/settings.dart';
import '../state/view.dart';
import '../theme.dart';
import 'account_sheets.dart';
import 'arrival.dart';
import 'assign_sheet.dart';
import 'home_page.dart' show wideLayout;
import 'notices.dart';
import 'widgets.dart';

/// Le voci di Impostazioni, ognuna con la sua pagina.
enum SettingsTopic {
  lights('Luci e stanze', Icons.lightbulb_outline_rounded),
  arrival('Entro in casa', Icons.login_rounded),
  notices('Avvisi', Icons.notifications_none_rounded),
  look('Aspetto', Icons.dark_mode_outlined),
  account('Account', Icons.person_outline_rounded);

  const SettingsTopic(this.title, this.icon);

  final String title;
  final IconData icon;
}

/// Apre Impostazioni; con [topic] già sulla pagina di quella voce, con l'elenco sotto.
void openSettings(BuildContext context, {SettingsTopic? topic}) {
  final navigator = Navigator.of(context);
  final wide = MediaQuery.sizeOf(context).width >= wideLayout;
  navigator.push(riseRoute<void>((_) => SettingsPage(topic: topic)));
  if (topic != null && !wide) navigator.push(sideRoute<void>((_) => SettingsTopicPage(topic)));
}

/// «Entro in casa» dalla sua tessera nella Casa; true se è stata salvata.
Future<bool> openArrival(BuildContext context) async =>
    await Navigator.of(context).push<bool>(riseRoute<bool>((_) => const SettingsTopicPage(SettingsTopic.arrival))) ?? false;

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.topic});

  /// La voce aperta accanto all'elenco, sullo schermo largo.
  final SettingsTopic? topic;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late SettingsTopic _topic = widget.topic ?? SettingsTopic.lights;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Scaffold(
      backgroundColor: c.bgApp,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth < wideLayout
              ? _TopicList(onOpen: (t) => Navigator.of(context).push(sideRoute<void>((_) => SettingsTopicPage(t))))
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 372, child: _TopicList(selected: _topic, onOpen: (t) => setState(() => _topic = t))),
                    Container(width: 1, color: c.divider),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: const Cubic(0.2, 0.6, 0.2, 1),
                        child: _TopicView(_topic, key: ValueKey(_topic)),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// La pagina di una voce, sul telefono.
class SettingsTopicPage extends StatelessWidget {
  const SettingsTopicPage(this.topic, {super.key});

  final SettingsTopic topic;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Casa.of(context).bgApp,
        body: SafeArea(child: _TopicView(topic, onBack: () => Navigator.of(context).maybePop(), onSaved: () => Navigator.of(context).pop(true))),
      );
}

/// Il titolo di una pagina, con la freccia per tornare: la freccia sta sul filo delle carte sotto.
class _Header extends StatelessWidget {
  const _Header(this.title, {this.onBack, this.back = 'Indietro', this.size = TextScale.xl});

  final String title, back;
  final VoidCallback? onBack;
  final double size;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(onBack == null ? 4 : 0, 0, 0, 20),
        child: Row(
          children: [
            if (onBack != null)
              Transform.translate(offset: const Offset(-12, 0), child: CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: back, onPressed: onBack)),
            Expanded(child: Semantics(container: true, header: true, child: Text(title, style: Casa.of(context).display(size)))),
          ],
        ),
      );
}

/// Il contenuto di una voce, con il suo titolo: nella pagina del telefono e accanto all'elenco.
class _TopicView extends ConsumerWidget {
  const _TopicView(this.topic, {super.key, this.onBack, this.onSaved});

  final SettingsTopic topic;
  final VoidCallback? onBack, onSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final wide = onBack == null;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, wide ? 28 : 12, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(topic.title, onBack: onBack),
                switch (topic) {
                  SettingsTopic.lights => const _LightsSection(),
                  SettingsTopic.arrival => ArrivalSection(onSaved: onSaved),
                  SettingsTopic.notices => const NoticesSection(),
                  SettingsTopic.look => const _LookSection(),
                  SettingsTopic.account => const _AccountSection(),
                },
              ],
            ),
          ),
        ),
      ],
    );
    if (topic != SettingsTopic.lights) return list;
    return RefreshIndicator(color: c.primary, backgroundColor: c.surfaceRaised, onRefresh: () => ref.read(homeProvider.notifier).refresh(), child: list);
  }
}

/// L'elenco: l'account in cima, poi le voci sotto la loro categoria e in fondo come va il server.
class _TopicList extends StatelessWidget {
  const _TopicList({required this.onOpen, this.selected});

  final ValueChanged<SettingsTopic> onOpen;
  final SettingsTopic? selected;

  @override
  Widget build(BuildContext context) {
    Widget group(String name, List<SettingsTopic> topics) => Padding(
          padding: const EdgeInsets.only(top: 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupLabel(name),
              LineCard(lines: [for (final t in topics) _TopicLine(t, selected: t == selected, onTap: () => onOpen(t))]),
            ],
          ),
        );
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 600, minHeight: box.maxHeight),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween, // in fondo allo schermo, se c'è spazio
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header('Impostazioni', back: 'Torna alla casa', onBack: () => Navigator.of(context).maybePop(), size: TextScale.x2l),
                      LineCard(lines: [_TopicLine(SettingsTopic.account, selected: selected == SettingsTopic.account, onTap: () => onOpen(SettingsTopic.account))]),
                      group('Casa', const [SettingsTopic.lights, SettingsTopic.arrival]),
                      group('Questo $thisDevice', const [SettingsTopic.notices, SettingsTopic.look]),
                    ],
                  ),
                  const Padding(padding: EdgeInsets.only(top: 28), child: _Foot()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Una voce dell'elenco, con scritto com'è impostata adesso.
class _TopicLine extends ConsumerWidget {
  const _TopicLine(this.topic, {required this.selected, required this.onTap});

  final SettingsTopic topic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (topic == SettingsTopic.account) {
      final name = ref.watch(userNameProvider);
      return CardLine(leading: const _Face(48), title: name ?? 'Il tuo account', text: name == null ? 'Nome e password' : 'Account, nome e password', selected: selected, onTap: onTap);
    }
    final (text, mood) = switch (topic) {
      SettingsTopic.lights => ref.watch(homeProvider.select((s) => s.loading
          ? ('Un momento…', Mood.neutral)
          : s.error != null && s.devices.isEmpty
              ? ('Il server di casa non risponde', Mood.danger)
              : lightsLine(s.devices))),
      SettingsTopic.arrival => switch (ref.watch(arrivalNamesProvider)) {
          [] => ('Scegli le luci da accendere', Mood.neutral),
          final names => ('Accende ${listed(names)}', Mood.neutral),
        },
      SettingsTopic.notices => (noticesLine(ref.watch(noticesProvider)), Mood.neutral),
      _ => ('Tema ${ref.watch(themeChoiceProvider).label.toLowerCase()}', Mood.neutral),
    };
    return CardLine(icon: topic.icon, title: topic.title, text: text, mood: mood, selected: selected, onTap: onTap);
  }
}

/// La faccia dell'account: l'iniziale del nome, o dell'email.
class _Face extends ConsumerWidget {
  const _Face(this.size);

  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final who = ref.watch(userNameProvider) ?? ref.watch(userIdProvider).value ?? '';
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
        child: who.isEmpty
            ? Icon(Icons.person_outline_rounded, size: size / 2, color: c.onPrimary)
            : Text(who.characters.first.toUpperCase(), style: c.display(size * 0.42, color: c.onPrimary, leading: 1)),
      ),
    );
  }
}

/// In fondo all'elenco: se il server di casa risponde, e di quando è l'app.
class _Foot extends ConsumerWidget {
  const _Foot();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final (text, color) = ref.watch(homeProvider.select((s) => s.loading
        ? ('Cerco il server di casa…', c.textMuted)
        : s.error != null
            ? ('Il server di casa non risponde', c.danger.base)
            : ('Server di casa collegato', c.ok.base)));
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Flexible(child: Text([text, ?versionText(ref.watch(appVersionProvider))].join(' · '), style: c.text(TextScale.xs, color: c.caption))),
      ],
    );
  }
}

/// «Luci e stanze»: tutte le uscite sotto il loro piano; toccandone una se ne cambiano nome e stanza.
class _LightsSection extends ConsumerStatefulWidget {
  const _LightsSection();

  @override
  ConsumerState<_LightsSection> createState() => _LightsSectionState();
}

class _LightsSectionState extends ConsumerState<_LightsSection> {
  bool _data = false;

  Future<void> _search() async {
    final notice = await ref.read(homeProvider.notifier).discover();
    if (notice != null && mounted) showToast(context, notice.message, error: notice.error);
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final (loading, error, rooms, devices, searching) = ref.watch(homeProvider.select((s) => (s.loading, s.error, s.rooms, s.devices, s.searching)));
    if (loading) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
    final search = CasaButton(
      label: searching ? 'Cerco…' : 'Cerca',
      icon: Icons.sync_rounded,
      size: ButtonSize.sm,
      busy: searching,
      tooltip: 'Cerca Shelly sulla rete di casa',
      onPressed: _search,
    );
    if (devices.isEmpty) {
      return error != null
          ? _Problem(
              title: 'Il server di casa non risponde',
              text: error.message,
              action: CasaButton(label: 'Riprova', size: ButtonSize.sm, onPressed: () => ref.read(homeProvider.notifier).retry()),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nessuna luce trovata', style: c.text(TextScale.md, weight: FontWeight.w500, color: c.textStrong)),
                const SizedBox(height: 4),
                Text('Il server cerca le Shelly sulla rete del Raspberry. Controlla che siano accese e collegate al Wi-Fi di casa.', style: c.text(TextScale.sm, color: c.caption)),
                const SizedBox(height: 14),
                search,
              ],
            );
    }
    final faults = lightFaults(devices).length;
    final (word, well) = switch ((faults, devices.length)) {
      (0, 1) => ('Risponde', true),
      (0, 2) => ('Rispondono tutte e due', true),
      (0, 3) => ('Rispondono tutte e tre', true),
      (0, _) => ('Rispondono tutte', true),
      (1, _) => ('Una ha un problema', false),
      _ => ('$faults hanno un problema', false),
    };
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SizedBox(width: 4),
            Icon(well ? Icons.check_rounded : Icons.error_outline_rounded, size: 18, color: well ? c.ok.base : c.danger.base),
            const SizedBox(width: 10),
            Expanded(child: Text(word, style: c.text(TextScale.base, color: c.textBody))),
            search,
          ],
        ),
        for (final d in devices)
          if (!d.online)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _Problem(
                title: d.problem?.text ?? '«${d.title}» non risponde',
                text: d.problem?.remedy ?? 'Controlla che sia accesa e in rete. Se ha una password, mettila in SHELLY_PASSWORD sul Raspberry.',
                since: switch (d.problem?.since) { final at? => sinceText(at, now), _ => null },
              ),
            )
          else
            for (final ch in d.channels)
              if (ch.problem case final p?) Padding(padding: const EdgeInsets.only(top: 12), child: _Problem(title: p.text, text: p.remedy, since: p.since == null ? null : sinceText(p.since!, now))),
        for (final (floor, items) in outputsByFloor(rooms, devices)) ...[
          const SizedBox(height: 22),
          GroupLabel(floor),
          LineCard(lines: [for (final (item, room) in items) _OutputLine(item: item, room: room)]),
        ],
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Toccane una per cambiarle nome e stanza.', style: c.text(TextScale.sm, color: c.caption)),
        ),
        const SizedBox(height: 10),
        Semantics(
          container: true,
          button: true,
          expanded: _data,
          child: InkWell(
            onTap: () => setState(() => _data = !_data),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text('Dati tecnici delle Shelly', style: c.text(TextScale.base, color: c.textBody))),
                  AnimatedRotation(turns: _data ? 0.5 : 0, duration: const Duration(milliseconds: 180), child: Icon(Icons.expand_more_rounded, size: 20, color: c.caption)),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: const Cubic(0.2, 0.6, 0.2, 1),
          alignment: Alignment.topCenter,
          child: !_data
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final d in devices) ...[
                        Text(d.title, style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
                        Text('${_models[d.model] ?? d.model} · ${d.ip}', style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.6)),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

/// I modelli di casa con il loro nome; degli altri si legge il codice.
const _models = {'SHDM-2': 'Dimmer 2', 'SNSW-102P16EU': 'Plus 2PM'};

/// Un'uscita in «Luci e stanze»: il nome, e dove si trova o che cosa non va.
class _OutputLine extends ConsumerWidget {
  const _OutputLine({required this.item, required this.room});

  final DeviceChannel item;
  final Room? room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ch = item.channel;
    final fault = item.device.online ? ch.problem?.word : (item.device.problem?.word ?? 'Non risponde');
    final where = [
      room == null ? 'Shelly ${item.device.title}' : roomText(room!),
      if (ch.isDimmer) 'si regola',
      if (ch.joined > 0) '${ch.joined + 1} uscite insieme',
    ];
    return CardLine(
      icon: outputIcon(item),
      title: outputName(item),
      text: fault ?? where.join(', '),
      mood: fault == null ? Mood.neutral : Mood.danger,
      onTap: () => editChannel(context, ref, item),
    );
  }
}

/// Che cosa non va e che cosa si può fare, su fondo rosso tenue.
class _Problem extends StatelessWidget {
  const _Problem({required this.title, required this.text, this.since, this.action});

  final String title, text;
  final String? since;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 16, 14),
      decoration: BoxDecoration(color: c.danger.soft, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(Icons.warning_amber_rounded, size: 20, color: c.danger.strong)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: c.text(TextScale.base, weight: FontWeight.w600, color: c.danger.strong)),
                if (text.isNotEmpty) Text(text, style: c.text(TextScale.sm, color: c.textBody)),
                if (since != null) Text('$since.', style: c.text(TextScale.sm, color: c.caption)),
                if (action != null) ...[const SizedBox(height: 12), action!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// «Aspetto»: il tema, scelto guardandolo.
class _LookSection extends ConsumerWidget {
  const _LookSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final now = ref.watch(themeChoiceProvider);
    Widget tile(ThemeChoice choice) {
      final on = choice == now;
      return Expanded(
        child: Semantics(
          container: true,
          button: true,
          selected: on,
          label: choice.label,
          excludeSemantics: true,
          child: InkWell(
            onTap: () => ref.read(themeChoiceProvider.notifier).choose(choice),
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                // l'anello sta fuori dal quadro, staccato: si vede anche intorno al tema uguale allo sfondo
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: on ? c.textStrong : c.textStrong.withValues(alpha: 0), width: 2)),
                  child: Container(
                    height: 128,
                    clipBehavior: Clip.antiAlias,
                    foregroundDecoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: c.borderStrong)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
                    child: CustomPaint(painter: _HousePainter(choice), size: Size.infinite),
                  ),
                ),
                const SizedBox(height: 10),
                Text(choice.label, style: c.text(TextScale.base, weight: on ? FontWeight.w600 : FontWeight.w400, color: c.textStrong)),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [for (final (i, t) in ThemeChoice.values.indexed) ...[if (i > 0) const SizedBox(width: 8), tile(t)]]),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Automatico segue il tema del $thisDevice. La scelta vale solo per questo $thisDevice.', style: c.text(TextScale.sm, color: c.caption)),
        ),
      ],
    );
  }
}

/// La casa dell'icona sul fondo di un tema; «Automatico» è metà e metà.
class _HousePainter extends CustomPainter {
  const _HousePainter(this.choice);

  final ThemeChoice choice;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(all, Paint()..color = choice == ThemeChoice.dark ? Neutral.n900 : Neutral.n150);
    if (choice == ThemeChoice.auto) {
      final half = Path()
        ..moveTo(size.width * 0.72, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width * 0.28, size.height)
        ..close();
      canvas.drawPath(half, Paint()..color = Neutral.n900);
    }
    final u = size.shortestSide * 0.58 / 100;
    canvas.translate(size.width / 2 - 50 * u, size.height / 2 - 51 * u);
    canvas.scale(u);
    final wall = switch (choice) { ThemeChoice.auto => Neutral.n400, ThemeChoice.light => Neutral.n000, ThemeChoice.dark => const Color(0xFF373634) };
    final house = Path()
      ..moveTo(22, 84)
      ..lineTo(22, 44)
      ..lineTo(50, 18)
      ..lineTo(78, 44)
      ..lineTo(78, 84)
      ..close();
    canvas.drawPath(house, Paint()..color = wall);
    canvas.drawPath(
        house,
        Paint()
          ..color = wall
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeJoin = StrokeJoin.round);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(41, 52, 18, 18), const Radius.circular(2)), Paint()..color = const Color(0xFFE0A94B));
  }

  @override
  bool shouldRepaint(_HousePainter old) => old.choice != choice;
}

/// «Account»: chi è entrato, il nome e la password, e come uscire.
class _AccountSection extends ConsumerWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final email = ref.watch(userIdProvider).value ?? '';
    final name = ref.watch(userNameProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Center(child: _Face(72)),
        const SizedBox(height: 12),
        if (name != null) Text(name, textAlign: TextAlign.center, style: c.display(TextScale.xl, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(email, textAlign: TextAlign.center, style: c.text(TextScale.base, color: c.caption)),
        const SizedBox(height: 24),
        LineCard(
          lines: [
            CardLine(icon: Icons.person_outline_rounded, title: 'Nome', text: name ?? 'Nessun nome', onTap: () => openNameSheet(context)),
            CardLine(icon: Icons.lock_outline_rounded, title: 'Password', text: 'Cambiandola si chiudono gli altri accessi', onTap: () => openPasswordSheet(context)),
          ],
        ),
        const SizedBox(height: 20),
        CasaButton(
          label: "Esci dall'account",
          icon: Icons.logout_rounded,
          size: ButtonSize.lg,
          expand: true,
          onPressed: () => ref.read(authServiceProvider).signOut(),
        ),
        const SizedBox(height: 10),
        Text('Gli account nuovi si creano sul Raspberry.', textAlign: TextAlign.center, style: c.text(TextScale.sm, color: c.caption)),
      ],
    );
  }
}

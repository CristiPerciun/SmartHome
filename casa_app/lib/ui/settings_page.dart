// «Impostazioni», aperta dal pulsante in alto a destra della Casa: gli avvisi su questo telefono (ui/notices.dart),
// le Shelly trovate dal server con la stanza di ogni uscita, il tema dell'app e l'account. Toccando un'uscita si apre il foglio «nome e
// stanza», con la stanza da toccare sul modello 3D del piano.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/auth.dart';
import '../state/home.dart';
import '../state/scenes.dart';
import '../state/settings.dart';
import '../state/view.dart';
import '../theme.dart';
import 'account_sheets.dart';
import 'arrival_sheet.dart';
import 'house_3d.dart';
import 'notices.dart';
import 'scenes.dart';
import 'widgets.dart';

/// La pagina, sopra la Casa.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      Scaffold(backgroundColor: Casa.of(context).bgApp, body: const SafeArea(child: SettingsScreen()));
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: RefreshIndicator(
          color: c.primary,
          backgroundColor: c.surfaceRaised,
          onRefresh: () => ref.read(homeProvider.notifier).refresh(),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Row(
                children: [
                  CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna alla casa', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Impostazioni', style: c.display(TextScale.x2l)),
                        const SizedBox(height: 2),
                        Text('Avvisi, Shelly e stanze, aspetto, account', style: c.text(TextScale.sm, color: c.caption)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const NoticesSection(), // per prima: le Shelly sono tante, sotto non si vedrebbe
              const SizedBox(height: 32),
              const _ShellySection(),
              const SizedBox(height: 32),
              const _ArrivalSection(),
              const SizedBox(height: 32),
              const _ThemeSection(),
              const SizedBox(height: 32),
              const _AccountSection(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShellySection extends ConsumerWidget {
  const _ShellySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final loading = ref.watch(homeProvider.select((s) => s.loading));
    final error = ref.watch(homeProvider.select((s) => s.error));
    final devices = ref.watch(homeProvider.select((s) => s.devices));
    final searching = ref.watch(homeProvider.select((s) => s.searching));
    final offline = devices.where((d) => !d.online).length;

    Future<void> search() async {
      final notice = await ref.read(homeProvider.notifier).discover();
      if (notice != null && context.mounted) showToast(context, notice.message, error: notice.error);
    }

    final count = devices.length == 1 ? '1 Shelly sulla rete di casa' : '${devices.length} Shelly sulla rete di casa';
    final summary = switch (offline) {
      0 => count,
      1 => '$count · 1 non risponde',
      _ => '$count · $offline non rispondono',
    };

    final children = <Widget>[
      SectionTitle(
        'Shelly e stanze',
        trailing: CasaButton(
          label: searching ? 'Cerco…' : 'Cerca',
          icon: Icons.sync_rounded,
          size: ButtonSize.sm,
          busy: searching,
          tooltip: 'Cerca Shelly sulla rete di casa',
          onPressed: search,
        ),
      ),
    ];
    if (loading) {
      children.add(const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())));
    } else if (error != null && devices.isEmpty) {
      children.addAll([
        const SizedBox(height: 12),
        _Notice(
          mood: Mood.danger,
          title: 'Server di casa non raggiungibile',
          message: error.message,
          action: CasaButton(label: 'Riprova', size: ButtonSize.sm, onPressed: () => ref.read(homeProvider.notifier).retry()),
        ),
      ]);
    } else if (devices.isEmpty) {
      children.addAll([
        const SizedBox(height: 12),
        const _Notice(
          mood: Mood.neutral,
          title: 'Nessuna Shelly trovata',
          message: 'Il server cerca le Shelly sulla rete del Raspberry. Controlla che siano accese e collegate al Wi-Fi '
              'di casa, poi tocca Cerca.',
        ),
      ]);
    } else {
      children.addAll([
        const SizedBox(height: 4),
        Text(summary, style: c.text(TextScale.sm, color: c.textMuted)),
        Text("Tocca un'uscita per sceglierne nome e stanza sul modello 3D.", style: c.text(TextScale.xs, color: c.textMuted)),
        for (final d in devices) ...[const SizedBox(height: 12), _DeviceCard(device: d)],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}

/// Un avviso dentro una sezione: il server che non risponde, nessuna Shelly.
class _Notice extends StatelessWidget {
  const _Notice({required this.mood, required this.title, required this.message, this.action});

  final Mood mood;
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final tone = c.tone(mood);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: tone.soft, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: c.text(TextScale.base, weight: FontWeight.w600, color: tone.strong)),
          const SizedBox(height: 2),
          Text(message, style: c.text(TextScale.sm, color: mood == Mood.neutral ? c.textMuted : tone.strong)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return CasaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(device.title, style: c.display(TextScale.md, weight: FontWeight.w600, leading: 1.3, tracking: -0.01)),
                      const SizedBox(height: 2),
                      Text(
                        '${device.model} · ${device.ip} · Gen${device.gen}',
                        style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.textMuted, leading: 1.5),
                      ),
                    ],
                  ),
                ),
                if (!device.online) Flexible(child: CasaBadge(label: device.problem?.word ?? 'Non risponde', mood: Mood.danger)),
              ],
            ),
          ),
          if (!device.online) ...[
            const CardDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${device.problem?.text ?? 'Non risponde'}. ', style: c.text(TextScale.sm, weight: FontWeight.w600, color: c.danger.strong)),
                    TextSpan(
                      text: device.problem?.remedy ?? 'Controlla che sia accesa e in rete. Se ha una password, mettila in SHELLY_PASSWORD sul Raspberry.',
                    ),
                  ],
                ),
                style: c.text(TextScale.sm, color: c.textMuted),
              ),
            ),
          ],
          for (final ch in device.channels) ...[const CardDivider(), _OutputRow(item: DeviceChannel(device, ch))],
        ],
      ),
    );
  }
}

class _OutputRow extends ConsumerWidget {
  const _OutputRow({required this.item});

  final DeviceChannel item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final ch = item.channel;
    final roomName = ref.watch(homeProvider.select((s) => s.room(ch.room)?.name));
    return InkWell(
      onTap: () => editChannel(context, ref, item),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ch.label, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                    Text('${ch.kindName} · uscita ${ch.id + 1}', style: c.text(TextScale.xs, color: c.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: roomName == null
                    ? const CasaBadge(label: 'Senza stanza', mood: Mood.warn)
                    : _RoomTag(name: roomName),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Il nome della stanza in una pillola con il bordo (il «tag» di Sistem).
class _RoomTag extends StatelessWidget {
  const _RoomTag({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(border: Border.all(color: c.borderStrong), borderRadius: BorderRadius.circular(13)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.home_outlined, size: 14, color: c.textMuted),
          const SizedBox(width: 5),
          Flexible(
            child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, leading: 1.2, color: c.textBody)),
          ),
        ],
      ),
    );
  }
}

/// Le luci che la carta «Entro in casa» accende.
class _ArrivalSection extends ConsumerWidget {
  const _ArrivalSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    // con un server che sa fare le scene, «Entro in casa» è la scena del server, uguale per tutti
    final shared = ref.watch(scenesProvider.select((s) => s.supported ? s.arrival : null));
    final List<String> names;
    if (shared != null) {
      final labels = {
        for (final g in ref.watch(roomGroupsProvider))
          for (final i in g.items) i.key: i.channel.label,
      };
      names = [for (final l in shared.lights) ?labels[l.key]];
    } else {
      names = [for (final i in ref.watch(arrivalLightsProvider)) i.channel.label];
    }
    final list = switch (names.length) {
      0 => '',
      1 => names.single,
      _ => '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'Entro in casa',
          trailing: CasaButton(
            label: 'Scegli le luci',
            size: ButtonSize.sm,
            onPressed: () => shared != null ? openScene(context, scene: shared) : chooseArrival(context),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          names.isEmpty ? 'Nessuna luce scelta: la carta «Entro in casa» te le chiede al primo tocco.' : 'Accende $list.',
          style: c.text(TextScale.sm, color: c.caption),
        ),
        Text(shared != null ? 'Uguale su tutti i telefoni di casa.' : 'La scelta resta su questo telefono.', style: c.text(TextScale.xs, color: c.caption)),
      ],
    );
  }
}

class _ThemeSection extends ConsumerWidget {
  const _ThemeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final choice = ref.watch(themeChoiceProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Aspetto'),
        const SizedBox(height: 12),
        Text('Tema', style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
        const SizedBox(height: 6),
        PillTabs(
          labels: const ['Automatico', 'Chiaro', 'Scuro'],
          selected: choice.index,
          onSelect: (i) => ref.read(themeChoiceProvider.notifier).choose(ThemeChoice.values[i]),
        ),
        const SizedBox(height: 6),
        Text('Automatico segue il tema del telefono. La scelta vale per questo telefono o tablet.', style: c.text(TextScale.xs, color: c.textMuted)),
      ],
    );
  }
}

/// Una riga della carta dell'account: cosa si cambia, il valore di adesso e la freccia.
class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.label, required this.value, required this.onTap});

  final String label, value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: c.divider))),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Text(label, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: c.text(TextScale.sm, color: c.caption)),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.caption),
            ],
          ),
        ),
      ),
    );
  }
}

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
        const SectionTitle('Account'),
        const SizedBox(height: 12),
        CasaCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const IconTile(icon: Icons.person_outline_rounded, active: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name ?? 'Collegato come', style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                          Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.xs, color: c.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _AccountRow(label: 'Cambia nome', value: name ?? 'Nessun nome', onTap: () => openNameSheet(context)),
              _AccountRow(label: 'Cambia password', value: '••••••••', onTap: () => openPasswordSheet(context)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CasaButton(
          label: "Esci dall'account",
          icon: Icons.logout_rounded,
          size: ButtonSize.lg,
          expand: true,
          onPressed: () => ref.read(authServiceProvider).signOut(),
        ),
        const SizedBox(height: 6),
        Text(
          'Nome e password si cambiano qui. Gli account nuovi si creano sul Raspberry, con utenti.py.',
          textAlign: TextAlign.center,
          style: c.text(TextScale.xs, color: c.textMuted),
        ),
      ],
    );
  }
}

/// Apre il foglio «nome e stanza» di un'uscita e, con Salva, lo manda al server.
Future<void> editChannel(BuildContext context, WidgetRef ref, DeviceChannel item) async {
  final choice = await showModalBottomSheet<AssignDraft>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AssignSheet(item: item),
  );
  if (choice == null || !context.mounted) return;
  final notice = await ref.read(homeProvider.notifier).assign(item, room: choice.room, label: choice.label.trim());
  if (context.mounted) showToast(context, notice.message, error: notice.error);
}

/// Il foglio «nome e stanza»: nome, piano, stanza toccata sul modello 3D o con un pulsante.
/// Si chiude con la bozza (Salva) o con null (Annulla).
class AssignSheet extends ConsumerStatefulWidget {
  const AssignSheet({super.key, required this.item});

  final DeviceChannel item;

  @override
  ConsumerState<AssignSheet> createState() => _AssignSheetState();
}

class _AssignSheetState extends ConsumerState<AssignSheet> {
  late final TextEditingController _label = TextEditingController(text: ref.read(assignDraftProvider(widget.item.key)).label);

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final key = widget.item.key;
    final draft = ref.watch(assignDraftProvider(key));
    final edit = ref.read(assignDraftProvider(key).notifier);
    final rooms = ref.watch(homeProvider.select((s) => s.rooms));
    Room? room;
    for (final r in rooms) {
      if (r.id == draft.room) room = r;
    }
    final drawn = room != null && !roomsNotDrawn.contains(room.id) ? room.id : null;
    final title = draft.label.trim().isEmpty ? widget.item.channel.label : draft.label.trim();
    final fieldLabel = c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong);

    Widget extra(String? id, String text) {
      final on = draft.room == id;
      final pill = Material(
        color: on ? c.primary : Colors.transparent,
        shape: StadiumBorder(side: BorderSide(color: on ? c.primary : c.borderStrong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          hoverColor: c.hover,
          highlightColor: c.press,
          onTap: () => edit.pickRoom(id),
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // la pillola è larga quanto il suo nome: con alignment il Container si allargava a tutta la
            // riga e i pulsanti finivano uno sotto l'altro
            child: Center(
              widthFactor: 1,
              child: Text(text, style: c.text(TextScale.base, leading: 1.2, weight: FontWeight.w500, color: on ? c.onPrimary : c.textBody)),
            ),
          ),
        ),
      );
      return Semantics(button: true, selected: on, child: pill);
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Text(title, style: c.display(TextScale.xl)),
          const SizedBox(height: 2),
          Text('Shelly ${widget.item.device.title} · uscita ${widget.item.channel.id + 1}', style: c.text(TextScale.sm, color: c.textMuted)),
          const SizedBox(height: 16),
          Text('Nome della luce', style: fieldLabel),
          const SizedBox(height: 6),
          TextField(
            controller: _label,
            maxLength: 40,
            textInputAction: TextInputAction.done,
            style: c.text(TextScale.md, leading: 1.3, color: c.textBody),
            decoration: const InputDecoration(counterText: ''),
            onChanged: edit.setLabel,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text('Stanza', style: fieldLabel),
              const SizedBox(width: 12),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: room == null
                      ? const CasaBadge(label: 'Nessuna stanza', mood: Mood.neutral)
                      : CasaBadge(label: '${room.name} · ${room.floor}', mood: Mood.ok),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          CasaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                  child: PillTabs(labels: floorTabs, selected: draft.floor, onSelect: edit.showFloor),
                ),
                SizedBox(
                  height: 236,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: House3D(
                          camera: HouseCamera.floor,
                          floor: draft.floor,
                          select: drawn,
                          // scelto l'albero, compare subito nella casa
                          prepare: draft.room == treeRoom ? const [treeRoom] : const [],
                          background: c.surfaceCard,
                          dark: c.dark,
                          fit: 0.92,
                          onPick: (id) {
                            if (rooms.any((r) => r.id == id)) edit.pickRoom(id);
                          },
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 8,
                        child: IgnorePointer(
                          child: Text(
                            'Tocca la stanza dove si trova la luce',
                            textAlign: TextAlign.center,
                            style: c.text(TextScale.xs, color: c.textMuted).copyWith(
                              shadows: [Shadow(color: c.surfaceCard, blurRadius: 6), Shadow(color: c.surfaceCard, blurRadius: 2)],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in rooms)
                if (roomsNotDrawn.contains(r.id)) extra(r.id, r.name),
              extra(null, 'Nessuna stanza'),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: CasaButton(label: 'Annulla', size: ButtonSize.lg, expand: true, onPressed: () => Navigator.of(context).pop()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: CasaButton(
                  label: 'Salva',
                  kind: ButtonKind.primary,
                  size: ButtonSize.lg,
                  expand: true,
                  onPressed: () => Navigator.of(context).pop(draft),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

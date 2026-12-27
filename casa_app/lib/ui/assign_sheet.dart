// Il foglio «nome e stanza» di una luce, da Impostazioni → «Luci e stanze» e dalla pagina di un dimmer: il nome, e la
// stanza da toccare sul modello 3D del piano.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/home.dart';
import '../state/view.dart';
import '../theme.dart';
import 'house_3d.dart';
import 'widgets.dart';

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

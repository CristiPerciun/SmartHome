// «Entro in casa»: le luci da accendere quando si entra, dalla sua tessera nella Casa (la prima volta, o tenendola
// premuta) e da Impostazioni. La scelta sta sul server, uguale su tutti i telefoni ([ArrivalForm]); con un server di
// prima delle scene resta su questo telefono, e si fa nel foglio [ArrivalSheet].
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/heating.dart';
import '../state/home.dart';
import '../state/scenes.dart';
import '../state/settings.dart';
import '../state/view.dart';
import '../theme.dart';
import 'widgets.dart';

/// Le luci delle stanze, nell'ordine della casa.
List<(Room, DeviceChannel)> _lights(WidgetRef ref) => [
      for (final g in ref.watch(roomGroupsProvider))
        for (final i in g.items)
          if (i.channel.isLight) (g.room, i),
    ];

/// La pagina «Entro in casa» di Impostazioni.
class ArrivalSection extends ConsumerWidget {
  const ArrivalSection({super.key, this.onSaved});

  /// Dopo aver salvato: la pagina si chiude, quella accanto all'elenco no.
  final VoidCallback? onSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shared = ref.watch(scenesProvider.select((s) => s.supported ? s.arrival : null));
    if (shared != null) return ArrivalForm(scene: shared, onSaved: onSaved);
    final c = Casa.of(context);
    final names = ref.watch(arrivalNamesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(names.isEmpty ? 'Scegli le luci da accendere quando tocchi «Entro in casa».' : 'Accende ${listed(names)}.', style: c.text(TextScale.base, color: c.textBody)),
        const SizedBox(height: 4),
        Text('La scelta resta su questo telefono.', style: c.text(TextScale.sm, color: c.caption)),
        const SizedBox(height: 20),
        CasaButton(label: 'Scegli le luci', size: ButtonSize.lg, expand: true, onPressed: () => chooseArrival(context)),
      ],
    );
  }
}

/// Le luci che la scena «Entro in casa» del server accende, con la luminosità di quelle che si regolano.
class ArrivalForm extends ConsumerStatefulWidget {
  const ArrivalForm({super.key, required this.scene, this.onSaved});

  final HomeScene scene;
  final VoidCallback? onSaved;

  @override
  ConsumerState<ArrivalForm> createState() => _ArrivalFormState();
}

class _ArrivalFormState extends ConsumerState<ArrivalForm> {
  /// Le luci scelte, con la luminosità di un dimmer.
  late final Map<String, int?> _levels = {for (final l in widget.scene.lights) if (l.on) l.key: l.brightness};
  bool _busy = false;

  Future<void> _save() async {
    if (_levels.isEmpty) return showToast(context, 'Scegli almeno una luce da accendere', error: true);
    setState(() => _busy = true);
    final s = widget.scene;
    final lights = [
      for (final e in _levels.entries)
        if (e.key.split('/') case [final device, final channel]) SceneLight(deviceId: device, channelId: int.tryParse(channel) ?? 0, on: true, brightness: e.value),
    ];
    final error = await ref.read(scenesProvider.notifier).save(HomeScene(id: s.id, name: s.name, icon: s.icon, lights: lights), id: s.id);
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, error ?? '«Entro in casa» salvata per tutti i telefoni', error: error != null);
    if (error == null) widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final lights = _lights(ref);
    final heating = ref.watch(heatingProvider.select((h) => h.configured));
    Widget line(Room room, DeviceChannel item) {
      final ch = item.channel, on = _levels.containsKey(item.key);
      // una luce scelta senza luminosità parte da quella di adesso
      final level = _levels[item.key] ?? (ch.isOn ? ch.brightness : null) ?? 80;
      void set(int? v) => setState(() => _levels[item.key] = v);
      Widget step(IconData icon, String tooltip, int to) => CasaIconButton(
          icon: icon, tooltip: '$tooltip: ${ch.label}', outline: true, size: 36, iconSize: 18, onPressed: to < 5 || to > 100 ? null : () => set(to));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardLine(
            icon: outputIcon(item),
            title: ch.label,
            text: roomText(room),
            control: CasaSwitch(
              value: on,
              label: 'Accende ${ch.label}',
              onChanged: (v) => v ? set(ch.isDimmer ? level : null) : setState(() => _levels.remove(item.key)),
            ),
          ),
          if (ch.isDimmer && on)
            Padding(
              padding: const EdgeInsets.fromLTRB(50, 0, 14, 12),
              child: Row(
                children: [
                  Expanded(child: Text('Luminosità', style: c.text(TextScale.sm, color: c.caption))),
                  step(Icons.remove_rounded, 'Meno luce', level - 5),
                  SizedBox(width: 56, child: Text('$level%', textAlign: TextAlign.center, style: c.mono(TextScale.base))),
                  step(Icons.add_rounded, 'Più luce', level + 5),
                ],
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Le luci che si accendono quando tocchi «Entro in casa». Uguali per tutti i telefoni.', style: c.text(TextScale.sm, color: c.caption)),
        const SizedBox(height: 16),
        if (lights.isEmpty)
          Text('Nessuna luce in una stanza: scegli prima dove sono, in «Luci e stanze».', style: c.text(TextScale.base, color: c.textBody))
        else
          LineCard(lines: [for (final (room, item) in lights) line(room, item)]),
        if (heating) ...[
          const SizedBox(height: 14),
          Text("Anche il riscaldamento riprende la settimana, se «Esco di casa» l'aveva messa in pausa.", style: c.text(TextScale.sm, color: c.caption)),
        ],
        const SizedBox(height: 20),
        CasaButton(label: 'Salva per tutti', kind: ButtonKind.primary, size: ButtonSize.lg, busy: _busy, expand: true, onPressed: _busy || lights.isEmpty ? null : _save),
      ],
    );
  }
}

/// Apre il foglio; true se la scelta è stata salvata.
Future<bool> chooseArrival(BuildContext context) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const ArrivalSheet(),
  );
  return saved ?? false;
}

class ArrivalSheet extends ConsumerStatefulWidget {
  const ArrivalSheet({super.key});

  @override
  ConsumerState<ArrivalSheet> createState() => _ArrivalSheetState();
}

class _ArrivalSheetState extends ConsumerState<ArrivalSheet> {
  late final Set<String> _picked = {...ref.read(arrivalProvider)};

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    final lights = _lights(ref);

    void save() {
      ref.read(arrivalProvider.notifier).choose([
        for (final (_, item) in lights)
          if (_picked.contains(item.key)) item.key,
      ]);
      Navigator.of(context).pop(true);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 36, height: 4, decoration: BoxDecoration(color: c.borderStrong, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 14),
          Text('Entro in casa', style: c.display(TextScale.xl)),
          const SizedBox(height: 2),
          Text('Le luci da accendere quando entri. La scelta resta su questo telefono.', style: c.text(TextScale.sm, color: c.caption)),
          const SizedBox(height: 12),
          if (lights.isEmpty)
            Text('Nessuna luce nelle stanze: in Impostazioni, «Luci e stanze», scegli la stanza di ogni luce.', style: c.text(TextScale.base, color: c.caption))
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (room, item) in lights)
                    _CheckRow(
                      title: item.channel.label,
                      subtitle: room.name,
                      value: _picked.contains(item.key),
                      onTap: () => setState(() => _picked.contains(item.key) ? _picked.remove(item.key) : _picked.add(item.key)),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: CasaButton(label: 'Annulla', size: ButtonSize.lg, expand: true, onPressed: () => Navigator.of(context).pop(false))),
              const SizedBox(width: 8),
              Expanded(
                child: CasaButton(
                  label: 'Salva',
                  kind: ButtonKind.primary,
                  size: ButtonSize.lg,
                  expand: true,
                  onPressed: lights.isEmpty ? null : save,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.title, required this.subtitle, required this.value, required this.onTap});

  final String title, subtitle;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Semantics(
      checked: value,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                    Text(subtitle, style: c.text(TextScale.xs, color: c.caption)),
                  ],
                ),
              ),
              CasaCheck(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

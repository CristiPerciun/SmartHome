// «Entro in casa»: il foglio dove si spuntano le luci da accendere quando si entra. Si apre dalla carta
// nella Casa (la prima volta, o tenendola premuta) e da Impostazioni. La scelta resta su questo telefono.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models.dart';
import '../state/home.dart';
import '../state/settings.dart';
import '../theme.dart';
import 'widgets.dart';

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
    final groups = ref.watch(roomGroupsProvider);
    final lights = <(Room, DeviceChannel)>[
      for (final g in groups)
        for (final i in g.items)
          if (i.channel.isLight) (g.room, i),
    ];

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
            Text('Nessuna luce nelle stanze: in Impostazioni scegli la stanza di ogni luce.', style: c.text(TextScale.base, color: c.caption))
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

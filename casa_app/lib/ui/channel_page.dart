// Un dimmer aperto dalla sua riga nella Casa (design: la pagina «Luci LED» della proposta 6): il numero
// grande, il cursore e le scelte rapide. In fondo il nome e la stanza, che si cambiano con il foglio di
// Impostazioni. Tonalità e automazioni del design restano fuori finché casa-server non le sa fare.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../house.dart';
import '../models.dart';
import '../state/home.dart';
import '../theme.dart';
import 'home_page.dart' show sendCommand;
import 'settings_page.dart' show editChannel;
import 'widgets.dart';

void openChannel(BuildContext context, DeviceChannel item) =>
    Navigator.of(context).push(riseRoute<void>((_) => ChannelPage(channelKey: item.key)));

class ChannelPage extends ConsumerWidget {
  const ChannelPage({super.key, required this.channelKey});

  /// [DeviceChannel.key]: la pagina segue l'uscita mentre le Shelly si aggiornano.
  final String channelKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final home = ref.watch(homeProvider);
    final item = home.channel(channelKey);
    final Widget body;
    if (item == null) {
      body = MessageView(
        icon: Icons.search_off_rounded,
        title: 'Uscita non trovata',
        message: 'La Shelly non è più tra quelle che il server vede sulla rete di casa.',
        actions: [CasaButton(label: 'Torna alla casa', kind: ButtonKind.primary, onPressed: () => Navigator.of(context).maybePop())],
      );
    } else {
      body = _ChannelBody(item: item, room: home.room(item.channel.room));
    }
    return Scaffold(backgroundColor: c.bgApp, body: SafeArea(child: body));
  }
}

class _ChannelBody extends ConsumerWidget {
  const _ChannelBody({required this.item, required this.room});

  final DeviceChannel item;
  final Room? room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Casa.of(context);
    final ch = item.channel;
    final online = item.device.online;
    final state = channelState(item);
    final where = [room?.name ?? 'Senza stanza', 'Shelly ${item.device.title}'].join(' · ');
    final level = ch.brightness ?? 100;
    final lit = online && ch.isOn;

    void setLevel(int v) {
      if (v == 0) {
        sendCommand(context, ref, item, {'on': false}, on: false);
      } else {
        // il cursore e le scelte rapide accendono anche la lampada, come nel design
        sendCommand(context, ref, item, {'on': true, 'brightness': v}, on: true, brightness: v);
      }
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 20, 32),
          children: [
            Row(
              children: [
                CasaIconButton(icon: Icons.arrow_back_rounded, tooltip: 'Torna alla casa', onPressed: () => Navigator.of(context).maybePop()),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(ch.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: c.display(TextScale.xl)),
                      const SizedBox(height: 2),
                      Text(where, maxLines: 1, overflow: TextOverflow.ellipsis, style: c.text(TextScale.sm, color: c.caption)),
                    ],
                  ),
                ),
                CasaSwitch(
                  value: ch.isOn,
                  label: 'Accendi o spegni ${ch.label}',
                  onChanged: online ? (v) => sendCommand(context, ref, item, {'on': v}, on: v) : null,
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (!online) ...[
              _OfflineNote(device: item.device),
              const SizedBox(height: 24),
            ],
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Text(
                          '$level%',
                          maxLines: 1,
                          style: c.mono(TextScale.display, leading: 1, spacing: -0.03 * TextScale.display, color: lit ? c.textStrong : c.textMuted),
                        ),
                      ),
                      // a destra, come nel design
                      Flexible(
                        flex: 2,
                        child: Align(alignment: Alignment.centerRight, child: CasaBadge(label: state.word, mood: state.mood)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('Luminosità', style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
                  const SizedBox(height: 4),
                  CasaSlider(
                    value: level,
                    lit: lit,
                    enabled: online,
                    semantics: (v) => 'Luminosità di ${ch.label}: $v%',
                    onDone: setLevel,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('0%', style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.5)),
                        Text('100%', style: c.mono(TextScale.xs, weight: FontWeight.w400, color: c.caption, leading: 1.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  PillTabs(
                    labels: [for (final p in brightnessPresets) '$p%'],
                    selected: lit ? brightnessPresets.indexOf(level) : -1,
                    onSelect: online ? (i) => setLevel(brightnessPresets[i]) : (_) {},
                  ),
                  const SizedBox(height: 28),
                  const SectionTitle('Nome e stanza'),
                  const SizedBox(height: 8),
                  CasaCard(
                    child: InkWell(
                      onTap: () => editChannel(context, ref, item),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(ch.label, style: c.text(TextScale.base, weight: FontWeight.w500, color: c.textStrong)),
                                  Text(
                                    room == null ? 'Senza stanza' : '${room!.name} · ${room!.floor}',
                                    style: c.text(TextScale.xs, color: c.caption),
                                  ),
                                ],
                              ),
                            ),
                            Text('Cambia', style: c.text(TextScale.sm, weight: FontWeight.w500, color: c.textStrong)),
                            Icon(Icons.chevron_right_rounded, size: 20, color: c.caption),
                          ],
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
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote({required this.device});

  final Device device;

  @override
  Widget build(BuildContext context) {
    final c = Casa.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.danger.soft, borderRadius: BorderRadius.circular(10)),
      child: Text(
        'La Shelly ${device.title} non risponde: controlla che sia accesa e in rete.',
        style: c.text(TextScale.sm, color: c.danger.strong),
      ),
    );
  }
}

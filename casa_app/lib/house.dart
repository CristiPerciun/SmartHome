// La casa come la mostrano la schermata Casa e il modello 3D: i piani, quanto è accesa
// ogni stanza, la stanza mostrata, le frasi di stato, la data e il saluto. Sono funzioni
// pure: i provider in state/ e le schermate le usano.
import 'dart:math' as math;

import 'models.dart';

/// Come si legge uno stato prima ancora della parola (i colori di Sistem): acceso, attenzione,
/// guasto, in movimento, a riposo.
enum Mood { ok, warn, danger, info, neutral }

/// Le scelte rapide della luminosità, in %.
const brightnessPresets = [25, 50, 75, 100];

/// I piani nell'ordine del modello 3D (data-floor 0, 1, 2), con i nomi di casa-server.
const floorNames = ['Piano terra', 'Primo piano', 'Secondo piano'];

/// Le etichette brevi delle schede dei piani.
const floorTabs = ['Terra', 'Primo', 'Secondo'];

/// Il piano di una stanza per il modello 3D; null per «Esterno» (il giardino).
int? floorOf(Room room) {
  final i = floorNames.indexOf(room.floor);
  return i < 0 ? null : i;
}

/// L'albero di Natale, per casa-server una stanza a sé: nel modello 3D c'è finché una luce è assegnata a lui, e le
/// sue lucine seguono quella Shelly.
const treeRoom = 'albero';

/// Posti di casa-server che il modello 3D non disegna come stanze: si scelgono con un pulsante.
const roomsNotDrawn = {'scala', 'giardino', treeRoom};

/// Quanto è accesa ogni stanza, da 0 a 1: conta la luce più forte tra quelle accese.
/// Le Shelly che non rispondono non contano.
Map<String, double> roomLevels(List<Device> devices) {
  final levels = <String, double>{};
  for (final d in devices) {
    if (!d.online) continue;
    for (final c in d.channels) {
      final room = c.room;
      if (room == null || !c.isLight || !c.isOn) continue;
      final level = c.isDimmer ? ((c.brightness ?? 100) / 100).clamp(0.05, 1.0).toDouble() : 1.0;
      levels[room] = math.max(levels[room] ?? 0, level);
    }
  }
  return levels;
}

/// Le stanze accese per l'attributo data-lit del modello 3D: «soggiorno:1,camera-retro:0.6».
String litAttribute(Map<String, double> levels) =>
    [for (final e in levels.entries) '${e.key}:${_short(e.value)}'].join(',');

String _short(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

/// Le luci accese nelle stanze: sono quelle che «Spegni tutto» spegne.
int lightsOn(List<Device> devices) {
  var n = 0;
  for (final d in devices) {
    if (!d.online) continue;
    for (final c in d.channels) {
      if (c.room != null && c.isLight && c.isOn) n++;
    }
  }
  return n;
}

/// Tutte le luci delle stanze, accese o no (anche quelle delle Shelly che non rispondono).
int lightsInRooms(List<Device> devices) {
  var n = 0;
  for (final d in devices) {
    for (final c in d.channels) {
      if (c.room != null && c.isLight) n++;
    }
  }
  return n;
}

String lightsOnText(int n) => n == 0 ? 'Nessuna luce accesa' : (n == 1 ? '1 luce accesa' : '$n luci accese');

/// Le schede dei piani nella Casa: tutta la casa, un piano, o fuori (il giardino).
enum FloorFilter {
  casa('Casa'),
  terra('Terra'),
  primo('Primo'),
  secondo('Secondo'),
  fuori('Fuori');

  const FloorFilter(this.label);

  final String label;

  bool matches(Room room) => this == FloorFilter.casa || this == of(room);

  /// Il piano della casa 3D che la scheda apre (0, 1, 2); null per «Casa» e «Fuori», che guardano la
  /// casa da fuori.
  int? get level => switch (this) { terra => 0, primo => 1, secondo => 2, _ => null };

  /// Il nome per esteso della scheda: il titolo sopra le luci di un piano, e quello che si legge
  /// tenendo premuta la sua icona nella barra in basso.
  String get title => switch (this) {
        casa => 'Casa',
        terra => 'Piano terra',
        primo => 'Primo piano',
        secondo => 'Secondo piano',
        fuori => 'Fuori',
      };

  /// La scheda del piano di una stanza.
  static FloorFilter of(Room room) => switch (floorOf(room)) {
        0 => FloorFilter.terra,
        1 => FloorFilter.primo,
        2 => FloorFilter.secondo,
        _ => FloorFilter.fuori,
      };
}

/// Le uscite della Casa per una scheda, nell'ordine della casa. Non si riordinano accendendo o
/// spegnendo: la riga non deve scappare da sotto il dito.
List<DeviceChannel> homeRows(List<RoomGroup> groups, FloorFilter filter) => [
      for (final g in groups)
        if (filter.matches(g.room)) ...g.items,
    ];

/// Le stanze con una luce accesa, nell'ordine della casa.
List<String> litRoomNames(List<RoomGroup> groups) => [
      for (final g in groups)
        if (g.items.any((i) => i.device.online && i.channel.isLight && i.channel.isOn)) g.room.name,
    ];

/// Una luce è accesa, l'albero di Natale è acceso.
(String, String) _onOff(Channel c) => c.room == treeRoom ? ('Acceso', 'Spento') : ('Accesa', 'Spenta');

/// Lo stato di una luce nella sua riga: «60%», «43 W», «Accesa», «Spenta», «Non risponde».
String rowState(DeviceChannel item) {
  final s = channelState(item);
  return s.value ?? s.word;
}

/// Lo stato di un'uscita sulla sua carta: la parola dell'etichetta, il suo colore e il numero
/// accanto (luminosità, watt o apertura), se c'è.
({String word, Mood mood, String? value}) channelState(DeviceChannel item) {
  final c = item.channel;
  if (!item.device.online) return (word: item.device.problem?.word ?? 'Non risponde', mood: Mood.danger, value: null);
  if (c.problem case final problem?) return (word: problem.word, mood: Mood.danger, value: null);
  if (c.isCover) {
    final p = c.position;
    final value = p == null ? null : '$p%';
    switch (c.state) {
      case 'opening':
        return (word: 'Si alza', mood: Mood.info, value: value);
      case 'closing':
        return (word: 'Si abbassa', mood: Mood.info, value: value);
    }
    final word = p == null
        ? (c.state == 'open' ? 'Aperta' : (c.state == 'closed' ? 'Chiusa' : 'Ferma'))
        : (p >= 100 ? 'Aperta' : (p <= 0 ? 'Chiusa' : 'Ferma'));
    return (word: word, mood: Mood.neutral, value: value);
  }
  final (on, off) = _onOff(c);
  if (!c.isOn) return (word: off, mood: Mood.neutral, value: null);
  if (c.isDimmer) return (word: on, mood: Mood.ok, value: '${c.brightness ?? 100}%');
  final watts = c.power;
  return (word: on, mood: Mood.ok, value: watts != null && watts > 0 ? '${watts.round()} W' : null);
}

/// Seconda riga di un'uscita nella schermata Casa.
String channelStatus(DeviceChannel item) {
  final c = item.channel;
  if (!item.device.online) return item.device.problem?.word ?? 'Non risponde';
  if (c.problem case final problem?) return problem.word;
  if (c.isCover) {
    final p = c.position;
    switch (c.state) {
      case 'opening':
        return p == null ? 'Si alza' : 'Si alza · $p%';
      case 'closing':
        return p == null ? 'Si abbassa' : 'Si abbassa · $p%';
    }
    if (p == null) return c.state == 'open' ? 'Aperta' : (c.state == 'closed' ? 'Chiusa' : 'Ferma');
    return p >= 100 ? 'Aperta' : (p <= 0 ? 'Chiusa' : 'Ferma al $p%');
  }
  final (on, off) = _onOff(c);
  if (!c.isOn) return off;
  if (c.isDimmer) return '$on al ${c.brightness ?? 100}%';
  final watts = c.power;
  return watts != null && watts > 0 ? '$on · ${watts.round()} W' : on;
}

/// Seconda riga di una stanza: quante luci sono accese, o la tapparella.
String roomStatus(List<DeviceChannel> items) {
  final lamps = [for (final i in items) if (i.channel.isLight) i];
  final on = lamps.where((i) => i.device.online && i.channel.isOn).length;
  if (on > 0) return on == 1 ? '1 luce accesa' : '$on luci accese';
  if (lamps.isNotEmpty) return 'Luci spente';
  for (final i in items) {
    final p = i.channel.position;
    if (i.channel.isCover && p != null) return 'Tapparella al $p%';
  }
  return items.isEmpty ? 'Nessuna luce' : 'Tapparella';
}

const _days = ['Lunedì', 'Martedì', 'Mercoledì', 'Giovedì', 'Venerdì', 'Sabato', 'Domenica'];
const _months = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno',
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];

/// «Lunedì 14 dicembre», sopra il saluto.
String longDate(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]}';

/// «LED sala», «LED sala e Faretti», «LED sala, Faretti e Lampada».
String listed(List<String> names) => names.length < 2 ? names.join() : '${names.sublist(0, names.length - 1).join(', ')} e ${names.last}';

String _hour(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';

/// Da quando dura un guasto: «Dalle 15:31» se è di oggi, se no «Dal 26 dicembre alle 9:10».
String sinceText(DateTime since, DateTime now) => since.year == now.year && since.month == now.month && since.day == now.day
    ? 'Dalle ${_hour(since)}'
    : 'Dal ${since.day} ${_months[since.month - 1]} alle ${_hour(since)}';

/// La versione dell'app come la scrive tool/pages.sh («20261227-144622»): «app del 27 dicembre, 14:46»; null se non è una data.
String? versionText(String version) {
  final d = DateTime.tryParse(version.replaceFirst('-', 'T'));
  return d == null ? null : 'app del ${d.day} ${_months[d.month - 1]}, ${_hour(d)}';
}

/// Che cosa non va nelle luci: le Shelly che non si leggono e le uscite con un guasto, il nome e la parola.
List<(String, String)> lightFaults(List<Device> devices) => [
      for (final d in devices)
        if (!d.online)
          (d.title, d.problem?.word ?? 'Non risponde')
        else
          for (final ch in d.channels)
            if (ch.problem case final p?) (ch.label, p.word),
    ];

/// Le luci di casa in una riga, per l'elenco di Impostazioni: «3 luci, rispondono tutte», o che cosa non va.
(String, Mood) lightsLine(List<Device> devices) {
  if (devices.isEmpty) return ('Nessuna luce trovata', Mood.neutral);
  final faults = lightFaults(devices);
  if (faults.length > 1) return ('${faults.length} hanno un problema', Mood.danger);
  if (faults case [(final name, final word)]) return ('$name: ${word[0].toLowerCase()}${word.substring(1)}', Mood.danger);
  return switch (lightsInRooms(devices)) {
    0 => ('Scegli dove sono le luci', Mood.warn),
    1 => ('1 luce, risponde', Mood.neutral),
    final n => ('$n luci, rispondono tutte', Mood.neutral),
  };
}

/// Il nome di un'uscita in Impostazioni: quello che le si è dato, o «Uscita 2» se ha ancora il codice della Shelly.
String outputName(DeviceChannel item) {
  final n = item.channel.id + 1;
  final code = item.device.name.isNotEmpty ? item.device.name : item.device.model;
  return item.channel.label == '$code $n' ? 'Uscita $n' : item.channel.label;
}

/// Il posto di una luce sotto il suo nome; l'albero di Natale si chiama già come il suo posto.
String roomText(Room room) => room.id == treeRoom ? 'Ai piedi della scala' : room.name;

/// Tutte le uscite sotto il nome del loro piano, nell'ordine della casa (anche le tapparelle, che nella Casa non ci
/// sono); in fondo quelle senza stanza.
List<(String, List<(DeviceChannel, Room?)>)> outputsByFloor(List<Room> rooms, List<Device> devices) {
  final all = [for (final d in devices) for (final ch in d.channels) DeviceChannel(d, ch)];
  final known = {for (final r in rooms) r.id};
  final floors = <String, List<(DeviceChannel, Room?)>>{};
  for (final r in rooms) {
    for (final i in all) {
      if (i.channel.room == r.id) floors.putIfAbsent(FloorFilter.of(r).title, () => []).add((i, r));
    }
  }
  final loose = [for (final i in all) if (!known.contains(i.channel.room)) (i, null)];
  return [for (final f in floors.entries) (f.key, f.value), if (loose.isNotEmpty) ('Senza stanza', loose)];
}

/// «Ciao, Cristian» con il nome dell'account (utenti.py), altrimenti solo «Ciao».
String greeting(String? name) {
  final n = name?.trim() ?? '';
  return n.isEmpty ? 'Ciao' : 'Ciao, $n';
}

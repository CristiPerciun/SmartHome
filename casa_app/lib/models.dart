// Dati restituiti da casa-server (/casa/api). Il formato è quello di test/fixtures/*.json,
// generati dal server vero.

import 'errors.dart';

class Room {
  const Room({required this.id, required this.name, required this.floor});

  factory Room.fromJson(Map<String, dynamic> json) => Room(
        id: json['id'] as String,
        name: json['name'] as String,
        floor: json['floor'] as String,
      );

  final String id;
  final String name;
  final String floor;
}

/// Un'uscita di una Shelly: relè ('switch'), dimmer ('light') o tapparella ('cover').
class Channel {
  const Channel({
    required this.id,
    required this.kind,
    required this.label,
    this.name = '',
    this.room,
    this.on,
    this.brightness,
    this.position,
    this.state,
    this.power,
    this.joined = 0,
    this.problem,
  });

  factory Channel.fromJson(Map<String, dynamic> json) => Channel(
        id: (json['id'] as num).toInt(),
        kind: json['kind'] as String,
        label: (json['label'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        room: json['room'] as String?,
        on: json['on'] as bool?,
        brightness: (json['brightness'] as num?)?.toInt(),
        position: (json['position'] as num?)?.toInt(),
        state: json['state'] as String?,
        power: (json['power'] as num?)?.toDouble(),
        joined: (json['insieme'] as List<dynamic>?)?.length ?? 0,
        problem: DeviceProblem.fromJson(json['errore']),
      );

  final int id;
  final String kind;
  final String label;
  final String name;
  final String? room;
  final bool? on;
  final int? brightness;
  final int? position;
  final String? state;
  final double? power;

  /// Quante altre uscite della stessa Shelly si comandano insieme a questa.
  final int joined;

  /// Un guasto che dice la Shelly di questa uscita: troppo calda, troppo carico…
  final DeviceProblem? problem;

  bool get isOn => on ?? false;
  bool get isLight => kind == 'switch' || kind == 'light';
  bool get isDimmer => kind == 'light';
  bool get isCover => kind == 'cover';

  Channel copyWith({bool? on, int? brightness}) => Channel(
        id: id,
        kind: kind,
        label: label,
        name: name,
        room: room,
        on: on ?? this.on,
        brightness: brightness ?? this.brightness,
        position: position,
        state: state,
        power: power,
        joined: joined,
        problem: problem,
      );
}

class Device {
  const Device({
    required this.id,
    required this.ip,
    required this.gen,
    required this.model,
    required this.name,
    required this.online,
    required this.channels,
    this.problem,
  });

  factory Device.fromJson(Map<String, dynamic> json) => Device(
        id: json['id'] as String,
        ip: (json['ip'] as String?) ?? '',
        gen: (json['gen'] as num?)?.toInt() ?? 1,
        model: (json['model'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        online: (json['online'] as bool?) ?? false,
        channels: [
          for (final c in (json['channels'] as List<dynamic>?) ?? const <dynamic>[])
            Channel.fromJson(c as Map<String, dynamic>),
        ],
        problem: DeviceProblem.fromJson(json['errore']),
      );

  final String id;
  final String ip;
  final int gen;
  final String model;
  final String name;
  final bool online;
  final List<Channel> channels;

  /// Perché non si legge, se il server lo dice.
  final DeviceProblem? problem;

  /// Come si chiama per chi usa l'app: il suo nome, quello dato qui alle sue luci, o il modello.
  String get title {
    if (name.isNotEmpty) return name;
    final lights = [for (final c in channels) if (c.room != null) c.label];
    return lights.isEmpty ? model : lights.take(2).join(' e ');
  }

  /// Copia con un'uscita cambiata: serve a muovere subito l'interruttore, prima della risposta.
  Device withChannel(int channelId, {bool? on, int? brightness}) => Device(
        id: id,
        ip: ip,
        gen: gen,
        model: model,
        name: name,
        online: online,
        channels: [
          for (final c in channels) c.id == channelId ? c.copyWith(on: on, brightness: brightness) : c,
        ],
        problem: problem,
      );
}

List<Device> devicesFromJson(Object? list) => [
      for (final d in (list as List<dynamic>?) ?? const <dynamic>[]) Device.fromJson(d as Map<String, dynamic>),
    ];

/// Un'uscita insieme alla sua Shelly.
class DeviceChannel {
  const DeviceChannel(this.device, this.channel);

  final Device device;
  final Channel channel;

  String get key => '${device.id}/${channel.id}';
}

/// Una stanza con le sue luci, per la schermata principale.
class RoomGroup {
  const RoomGroup(this.room, this.items);

  final Room room;
  final List<DeviceChannel> items;
}

/// Le stanze con almeno una luce collegata, nell'ordine dei piani della casa. Le tapparelle restano
/// fuori: in casa non sono automatizzate (si vedono solo in Impostazioni, se il server ne trova).
List<RoomGroup> groupByRoom(List<Room> rooms, List<Device> devices) => [
      for (final room in rooms)
        if (devices.any((d) => d.channels.any((c) => c.room == room.id && !c.isCover)))
          RoomGroup(room, [
            for (final d in devices)
              for (final c in d.channels)
                if (c.room == room.id && !c.isCover) DeviceChannel(d, c),
          ]),
    ];

/// Un'app che la TV sa aprire da casa-server: l'id per il comando e il nome da mostrare.
class TvApp {
  const TvApp(this.id, this.name);

  final String id, name;
}

/// La TV della sala come la vede casa-server (GET tv). [configured] è false se il server non ha una
/// TV (o è una versione senza TV): allora l'app non la mostra.
class TvState {
  const TvState({
    this.configured = false,
    this.paired = true,
    this.available = false,
    this.on = false,
    this.target,
    this.powerError,
    this.app,
    this.volume,
    this.volumeMax,
    this.muted = false,
    this.apps = const [],
  });

  factory TvState.fromJson(Map<String, dynamic> json) {
    final volume = json['volume'] as Map<String, dynamic>?;
    return TvState(
      configured: json['configured'] == true,
      paired: json['paired'] != false,
      available: json['available'] == true,
      on: json['on'] == true,
      target: json['target'] as bool?,
      powerError: json['power_error'] as String?,
      app: json['app'] as String?,
      volume: (volume?['level'] as num?)?.toInt(),
      volumeMax: (volume?['max'] as num?)?.toInt(),
      muted: volume?['muted'] == true,
      apps: [
        for (final a in (json['apps'] as List<dynamic>?) ?? const <dynamic>[])
          TvApp((a as Map<String, dynamic>)['id'] as String, a['name'] as String),
      ],
    );
  }

  final bool configured, paired, available, on, muted;

  /// Accesa o spenta come è stata chiesta, finché la TV non dice di esserci arrivata; null: niente in
  /// corso. [on] è sempre quello che dice la TV.
  final bool? target;

  /// L'ultimo cambio non riuscito («La TV non si è accesa: riprova tra poco»), per un minuto.
  final String? powerError;

  /// Come mostrarla adesso: dove sta andando, se sta cambiando, altrimenti com'è.
  bool get shownOn => target ?? on;

  /// Il nome dell'app aperta, se la TV lo dice.
  final String? app;
  final int? volume, volumeMax;
  final List<TvApp> apps;

  /// Si può comandare adesso.
  bool get ready => configured && paired && available;

  TvState copyWith({bool? on, bool? target}) => TvState(
        configured: configured,
        paired: paired,
        available: available,
        on: on ?? this.on,
        target: target ?? this.target,
        app: app,
        volume: volume,
        volumeMax: volumeMax,
        muted: muted,
        apps: apps,
      );
}

/// Il riscaldamento: i termostati che casa-server legge dal cloud di Finder, gli scenari a orario (la
/// settimana del termostato, sopra la temperatura di base) e la pausa di «Esco di casa».
class HeatingState {
  const HeatingState({
    this.configured = false,
    this.read = false,
    this.error,
    this.problem,
    this.thermostats = const [],
    this.scenarios = const [],
    this.base = 17,
    this.away,
  });

  factory HeatingState.fromJson(Map<String, dynamic> json) => HeatingState(
        configured: json['configured'] == true,
        read: json['read'] == true,
        error: json['error'] as String?,
        problem: DeviceProblem.fromJson(json['errore']),
        thermostats: [
          for (final t in (json['thermostats'] as List<dynamic>?) ?? const <dynamic>[]) Thermostat.fromJson(t as Map<String, dynamic>),
        ],
        scenarios: [
          for (final s in (json['scenari'] as List<dynamic>?) ?? const <dynamic>[]) HeatingScenario.fromJson(s as Map<String, dynamic>),
        ],
        base: _double(json['base']) ?? 17,
        away: json['fuori'] is Map<String, dynamic> ? HeatingAway.fromJson(json['fuori'] as Map<String, dynamic>) : null,
      );

  final bool configured;

  /// La prima lettura dal cloud è arrivata.
  final bool read;

  /// L'ultimo errore del cloud di Finder (le letture riprovano da sole).
  final String? error;

  /// Lo stesso errore con che cosa si può fare, se il server lo dice.
  final DeviceProblem? problem;
  final List<Thermostat> thermostats;

  /// Gli scenari nell'ordine del server: dove due scenari a orario si sovrappongono vale l'ultimo.
  final List<HeatingScenario> scenarios;

  /// °C: la temperatura della settimana nelle ore senza scenari.
  final double base;

  /// «Esco di casa» ha messo in pausa la settimana; null: si è in casa.
  final HeatingAway? away;

  /// Il termostato di casa: ce n'è uno.
  Thermostat? get main => thermostats.isEmpty ? null : thermostats.first;

  /// Gli scenari a orario, anche quelli spenti con il loro interruttore.
  List<HeatingScenario> get timed => [for (final s in scenarios) if (!s.leave) s];

  /// Lo scenario di «Esco di casa», se c'è.
  HeatingScenario? get leaveScenario => scenarios.where((s) => s.leave).firstOrNull;

  /// Lo scenario a orario che vale il giorno [day] (1 lunedì … 7 domenica) al minuto [minute]; null: la
  /// temperatura di base.
  HeatingScenario? scheduledAt(int day, int minute) {
    HeatingScenario? found;
    for (final s in scenarios) {
      if (s.covers(day, minute)) found = s;
    }
    return found;
  }

  /// Il prossimo cambio della settimana nel giorno [day], dopo il minuto [minute]: quando, e lo scenario che
  /// parte (null: si torna alla temperatura di base). Null se quel giorno non cambia più.
  (int, HeatingScenario?)? nextChange(int day, int minute) {
    final now = scheduledAt(day, minute);
    final edges = {
      for (final s in scenarios)
        if (s.enabled && !s.leave && s.days.contains(day)) ...[s.from, s.to],
    }.where((m) => m > minute && m < 1440).toList()
      ..sort();
    for (final m in edges) {
      final next = scheduledAt(day, m);
      if (next?.id != now?.id) return (m, next);
    }
    return null;
  }

  HeatingState copyWith({List<Thermostat>? thermostats, List<HeatingScenario>? scenarios, double? base, bool home = false}) => HeatingState(
        configured: configured,
        read: read,
        error: error,
        problem: problem,
        thermostats: thermostats ?? this.thermostats,
        scenarios: scenarios ?? this.scenarios,
        base: base ?? this.base,
        // una scelta a mano chiude la pausa di «Esco di casa»
        away: home ? null : away,
      );
}

/// La pausa di «Esco di casa»: lo scenario che il termostato tiene, e da quando.
class HeatingAway {
  const HeatingAway({this.scenarioId, this.name = 'Fuori casa', this.since});

  factory HeatingAway.fromJson(Map<String, dynamic> json) {
    final since = (json['dal'] as num?)?.toDouble();
    return HeatingAway(
      scenarioId: json['scenario'] as String?,
      name: json['nome'] as String? ?? 'Fuori casa',
      since: since == null ? null : DateTime.fromMillisecondsSinceEpoch((since * 1000).round()),
    );
  }

  final String? scenarioId;
  final String name;
  final DateTime? since;
}

double? _double(Object? v) => (v as num?)?.toDouble();

/// «06:30» → 390, «24:00» → 1440; 0 se non c'è.
int minutesOf(String? text) {
  final parts = (text ?? '').split(':');
  if (parts.length != 2) return 0;
  return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
}

/// 390 → «06:30», 1440 → «24:00».
String hhmm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

class Thermostat {
  const Thermostat({
    required this.serial,
    this.name = 'Termostato',
    this.temperature,
    this.setpoint,
    this.mode = 'unknown',
    this.heating = false,
    this.battery,
    this.updateMinutes,
    this.lastUpdate,
    this.ageMinutes,
    this.stale = false,
    this.pending = false,
    this.until,
    this.antifreeze = 5,
  });

  factory Thermostat.fromJson(Map<String, dynamic> json) => Thermostat(
        serial: json['serial'] as String? ?? '',
        name: json['name'] as String? ?? 'Termostato',
        temperature: _double(json['temperature']),
        setpoint: _double(json['setpoint']),
        mode: json['mode'] as String? ?? 'unknown',
        heating: json['heating'] == true,
        battery: (json['battery'] as num?)?.toInt(),
        updateMinutes: (json['update_minutes'] as num?)?.toInt(),
        lastUpdate: DateTime.tryParse(json['last_update'] as String? ?? ''),
        ageMinutes: (json['age_minutes'] as num?)?.toInt(),
        stale: json['stale'] == true,
        pending: json['pending'] == true,
        until: DateTime.tryParse(json['until'] as String? ?? ''),
        antifreeze: _double(json['antifreeze']) ?? 5,
      );

  final String serial, name;

  /// °C: quella misurata e quella voluta adesso (dalla settimana, o quella fissata a mano).
  final double? temperature, setpoint;

  /// 'auto' (la settimana), 'manual' (una temperatura fissa, anche a tempo) o 'off' (solo l'antigelo).
  final String mode;

  /// La caldaia è accesa.
  final bool heating;

  /// Le pile, in percentuale.
  final int? battery;

  /// Ogni quanti minuti il termostato si collega al cloud.
  final int? updateMinutes;

  /// L'ultimo collegamento del termostato al cloud (ora locale) e quanti minuti fa.
  final DateTime? lastUpdate;
  final int? ageMinutes;

  /// Non si collega da molto più del solito: i dati sono quelli dell'ultimo collegamento.
  final bool stale;

  /// Un comando è partito ma il termostato non si è ancora collegato per prenderlo.
  final bool pending;

  /// Una temperatura a tempo: fino a quando, poi la settimana.
  final DateTime? until;
  final double antifreeze;

  bool get off => mode == 'off';

  Thermostat copyWith({double? setpoint, String? mode, bool? pending}) => Thermostat(
        serial: serial,
        name: name,
        temperature: temperature,
        setpoint: setpoint ?? this.setpoint,
        mode: mode ?? this.mode,
        heating: heating,
        battery: battery,
        updateMinutes: updateMinutes,
        lastUpdate: lastUpdate,
        ageMinutes: ageMinutes,
        stale: stale,
        pending: pending ?? this.pending,
        until: until,
        antifreeze: antifreeze,
      );
}

/// Uno scenario del riscaldamento: una temperatura (null: spento, resta l'antigelo) nei giorni [days]
/// (1 lunedì … 7 domenica) dalle [from] alle [to] (minuti dalla mezzanotte), oppure, con [leave], quella
/// che tiene «Esco di casa» finché non si torna.
class HeatingScenario {
  const HeatingScenario({
    required this.id,
    required this.name,
    this.icon = 'sole',
    this.temperature,
    this.leave = false,
    this.days = const [],
    this.from = 0,
    this.to = 0,
    this.color,
    this.enabled = true,
  });

  factory HeatingScenario.fromJson(Map<String, dynamic> json) => HeatingScenario(
        id: json['id'] as String? ?? '',
        name: json['nome'] as String? ?? '',
        icon: json['icona'] as String? ?? 'sole',
        temperature: _double(json['temperatura']),
        leave: json['quando'] == 'esco',
        days: [for (final d in (json['giorni'] as List<dynamic>?) ?? const <dynamic>[]) (d as num).toInt()],
        from: minutesOf(json['dalle'] as String?),
        to: minutesOf(json['alle'] as String?),
        color: (json['colore'] as num?)?.toInt(),
        enabled: json['attivo'] != false, // un server di prima dell'interruttore non lo dice
      );

  final String id, name, icon;
  final double? temperature;
  final bool leave;
  final List<int> days;
  final int from, to;

  /// Il colore nella settimana: un indice dei colori degli scenari.
  final int? color;

  /// Il suo interruttore: da spento resta nell'elenco, ma il termostato non lo fa.
  final bool enabled;

  HeatingScenario withEnabled(bool value) =>
      HeatingScenario(id: id, name: name, icon: icon, temperature: temperature, leave: leave, days: days, from: from, to: to, color: color, enabled: value);

  /// Vale il giorno [day] al minuto [minute].
  bool covers(int day, int minute) => enabled && !leave && days.contains(day) && from <= minute && minute < to;

  /// Il corpo per casa-server (nuovo scenario o modifica).
  Map<String, dynamic> toJson() => leave
      ? {'nome': name, 'icona': icon, 'temperatura': temperature, 'quando': 'esco'}
      : {'nome': name, 'icona': icon, 'temperatura': temperature, 'quando': 'orari', 'giorni': days, 'dalle': hhmm(from), 'alle': hhmm(to)};
}

/// Una luce di una scena: accesa (con [brightness] per un dimmer; null: come capita) o spenta.
class SceneLight {
  const SceneLight({required this.deviceId, required this.channelId, required this.on, this.brightness});

  factory SceneLight.fromJson(Map<String, dynamic> json) => SceneLight(
        deviceId: json['dispositivo'] as String? ?? '',
        channelId: (json['uscita'] as num?)?.toInt() ?? 0,
        on: json['accesa'] == true,
        brightness: (json['luminosita'] as num?)?.toInt(),
      );

  final String deviceId;
  final int channelId;
  final bool on;
  final int? brightness;

  /// Come [DeviceChannel.key]: «deviceId/channelId».
  String get key => '$deviceId/$channelId';

  Map<String, dynamic> toJson() => {'dispositivo': deviceId, 'uscita': channelId, 'accesa': on, 'luminosita': on ? brightness : null};
}

/// Quando una scena parte da sola: nei giorni [days] (1 lunedì … 7 domenica), all'ora [at] (minuti
/// dalla mezzanotte) o, con [sunset], al tramonto.
class SceneStart {
  const SceneStart({required this.days, this.at, this.sunset = false});

  factory SceneStart.fromJson(Map<String, dynamic> json) => SceneStart(
        days: [for (final d in (json['giorni'] as List<dynamic>?) ?? const <dynamic>[]) (d as num).toInt()],
        at: json['ora'] == null ? null : minutesOf(json['ora'] as String?),
        sunset: json['tramonto'] == true,
      );

  final List<int> days;
  final int? at;
  final bool sunset;

  Map<String, dynamic> toJson() => {'giorni': days, if (sunset) 'tramonto': true else 'ora': hhmm(at ?? 0)};
}

/// Come una scena vuole il riscaldamento: a una temperatura, spento (resta l'antigelo) o di nuovo la settimana.
enum HeatMode {
  warm('manuale'),
  off('spento'),
  week('auto');

  const HeatMode(this.word);

  /// La parola di casa-server.
  final String word;
}

/// Il riscaldamento di una scena, finché non lo si cambia, per [hours] ore o fino alle [until] (minuti dalla
/// mezzanotte); poi riprende la settimana.
class SceneHeating {
  const SceneHeating({this.mode = HeatMode.warm, this.temperature = 17, this.hours, this.until});

  factory SceneHeating.fromJson(Map<String, dynamic> json) => SceneHeating(
        mode: HeatMode.values.firstWhere((m) => m.word == json['modo'], orElse: () => HeatMode.warm),
        temperature: (json['temperatura'] as num?)?.toDouble() ?? 17,
        hours: (json['ore'] as num?)?.toInt(),
        until: json['fino_a'] == null ? null : minutesOf(json['fino_a'] as String?),
      );

  final HeatMode mode;
  final double temperature;
  final int? hours, until;

  Map<String, dynamic> toJson() => {
        'modo': mode.word,
        'temperatura': mode == HeatMode.warm ? temperature : null,
        'ore': mode == HeatMode.week ? null : hours,
        'fino_a': mode == HeatMode.week || until == null ? null : hhmm(until!),
      };

  /// «a 17,0° fino alle 07:00», «spento per 2 ore», «di nuovo sulla settimana».
  String get text {
    final end = switch ((hours, until)) {
      (_, final int u) => ' fino alle ${hhmm(u)}',
      (1, _) => " per un'ora",
      (final int h, _) => ' per $h ore',
      _ => '',
    };
    return switch (mode) {
      HeatMode.warm => 'a ${temperature.toStringAsFixed(1).replaceAll('.', ',')}°$end',
      HeatMode.off => 'spento$end',
      HeatMode.week => 'di nuovo sulla settimana',
    };
  }
}

/// Una scena della casa, da casa-server: uguale per tutti i telefoni. Le luci che non elenca restano
/// come sono; [tv] null: la TV non la tocca; [heating] null: nemmeno il riscaldamento. «Entro in casa» ([isArrival]) è
/// fissa: cambia solo nelle luci.
class HomeScene {
  const HomeScene({required this.id, required this.name, this.icon = 'divano', this.lights = const [], this.tv, this.heating, this.start, this.fixed = false});

  factory HomeScene.fromJson(Map<String, dynamic> json) => HomeScene(
        id: json['id'] as String? ?? '',
        name: json['nome'] as String? ?? '',
        icon: json['icona'] as String? ?? 'divano',
        lights: [for (final l in (json['luci'] as List<dynamic>?) ?? const <dynamic>[]) SceneLight.fromJson(l as Map<String, dynamic>)],
        tv: json['tv'] as bool?,
        heating: json['riscaldamento'] is Map<String, dynamic> ? SceneHeating.fromJson(json['riscaldamento'] as Map<String, dynamic>) : null,
        start: json['parte'] is Map<String, dynamic> ? SceneStart.fromJson(json['parte'] as Map<String, dynamic>) : null,
        fixed: json['fissa'] == true,
      );

  final String id, name, icon;
  final List<SceneLight> lights;
  final bool? tv;
  final SceneHeating? heating;
  final SceneStart? start;
  final bool fixed;

  bool get isArrival => id == 'entro';

  /// Il corpo per casa-server (nuova scena, modifica o «Prova adesso»).
  Map<String, dynamic> toJson() => {
        'nome': name,
        'icona': icon,
        'luci': [for (final l in lights) l.toJson()],
        'tv': tv,
        'riscaldamento': heating?.toJson(),
        'parte': start?.toJson(),
      };
}

/// Le scene di casa-server (GET scenes).
class ScenesState {
  const ScenesState({this.supported = false, this.loaded = false, this.scenes = const [], this.sunset, this.running});

  factory ScenesState.fromJson(Map<String, dynamic> json) => ScenesState(
        supported: true,
        loaded: true,
        scenes: [for (final s in (json['scene'] as List<dynamic>?) ?? const <dynamic>[]) HomeScene.fromJson(s as Map<String, dynamic>)],
        sunset: json['tramonto'] == null ? null : minutesOf(json['tramonto'] as String?),
      );

  /// Il server sa fare le scene: una versione di prima risponde 404, e l'app fa come prima.
  final bool supported;

  /// La prima lettura è arrivata.
  final bool loaded;
  final List<HomeScene> scenes;

  /// Il tramonto di oggi, in minuti; null se il server non sa dov'è la casa.
  final int? sunset;

  /// La scena che sta partendo, per la rotellina.
  final String? running;

  /// «Entro in casa».
  HomeScene? get arrival => scenes.where((s) => s.isArrival).firstOrNull;

  /// Le scene della carta «Scene»: tutte tranne «Entro in casa», che ha la sua carta.
  List<HomeScene> get others => [for (final s in scenes) if (!s.isArrival) s];

  ScenesState copyWith({List<HomeScene>? scenes, String? running, bool clearRunning = false}) => ScenesState(
        supported: supported,
        loaded: loaded,
        scenes: scenes ?? this.scenes,
        sunset: sunset,
        running: clearRunning ? null : (running ?? this.running),
      );
}

/// Com'è andata una scena: le luci cambiate e quelle che non hanno risposto, le Shelly come sono
/// adesso, e cosa hanno detto la TV e il riscaldamento («Entro in casa» lo riprende).
class SceneRun {
  const SceneRun({
    required this.name,
    this.lights = 0,
    this.failed = 0,
    this.devices = const [],
    this.tvError,
    this.heatingScenario,
    this.heatingError,
    this.heatingDone = false,
  });

  factory SceneRun.fromJson(Map<String, dynamic> json) {
    final heating = json['riscaldamento'] as Map<String, dynamic>?;
    return SceneRun(
      name: json['scena'] as String? ?? '',
      lights: (json['luci'] as num?)?.toInt() ?? 0,
      failed: (json['failed'] as num?)?.toInt() ?? 0,
      devices: devicesFromJson(json['devices']),
      tvError: (json['tv'] as Map<String, dynamic>?)?['error'] as String?,
      heatingScenario: heating?['scenario'] as String?,
      heatingError: heating?['error'] as String?,
      heatingDone: heating?['fatto'] == true,
    );
  }

  final String name;
  final int lights, failed;
  final List<Device> devices;
  final String? tvError, heatingScenario, heatingError;

  /// Il termostato ha preso la temperatura della scena.
  final bool heatingDone;
}

/// Un gruppo di avvisi da scegliere: «Termostato», con quello che dice.
class NoticeKind {
  const NoticeKind({required this.id, required this.name, required this.text});

  factory NoticeKind.fromJson(Map<String, dynamic> json) =>
      NoticeKind(id: json['id'] as String? ?? '', name: json['nome'] as String? ?? '', text: json['testo'] as String? ?? '');

  final String id, name, text;
}

/// Gli avvisi sul telefono come li offre casa-server (GET avvisi). [configured] falso: un server che non li manda ancora.
class NoticesInfo {
  const NoticesInfo({this.configured = false, this.key = '', this.kinds = const [], this.night});

  factory NoticesInfo.fromJson(Map<String, dynamic> json) => NoticesInfo(
        configured: json['configured'] == true,
        key: json['chiave'] as String? ?? '',
        kinds: [for (final k in (json['tipi'] as List<dynamic>?) ?? const <dynamic>[]) NoticeKind.fromJson(k as Map<String, dynamic>)],
        night: switch (json['notte']) { [final String from, final String to] => (from: from, to: to), _ => null },
      );

  final bool configured;

  /// La chiave con cui il Raspberry firma gli avvisi: il telefono si abbona a quella.
  final String key;
  final List<NoticeKind> kinds;

  /// Le ore in cui arriva solo quello che non può aspettare.
  final ({String from, String to})? night;
}

/// Un mese dell'anno del contratto del gas (da giugno a maggio).
class GasMonth {
  const GasMonth({required this.month, required this.smc, required this.source, this.soFar});

  factory GasMonth.fromJson(Map<String, dynamic> json) => GasMonth(
        month: json['mese'] as String,
        smc: (json['smc'] as num?)?.toDouble() ?? 0,
        source: json['fonte'] as String? ?? 'previsione',
        soFar: (json['finora'] as num?)?.toDouble(),
      );

  /// «2026-12».
  final String month;
  final double smc;

  /// 'nen' (letto dal distributore), 'nen_stima' (stimato da NeN), 'app' (stimato dalle ore di
  /// caldaia, il mese in corso) o 'previsione'.
  final String source;

  /// Solo per il mese in corso: quanto se ne è usato fino a ora.
  final double? soFar;
}

/// Un giorno del mese in corso.
class GasDay {
  const GasDay({required this.day, required this.kind, this.smc, this.hours, this.expected});

  factory GasDay.fromJson(Map<String, dynamic> json) => GasDay(
        day: json['giorno'] as String,
        kind: json['tipo'] as String? ?? 'ignoto',
        smc: (json['smc'] as num?)?.toDouble(),
        hours: (json['ore'] as num?)?.toDouble(),
        expected: (json['previsto'] as num?)?.toDouble(),
      );

  /// «2026-12-18».
  final String day;

  /// 'stima' (dalle ore di caldaia), 'ignoto' (termostato fermo), 'oggi', 'previsione' o 'nen'.
  final String kind;

  /// Smc del giorno: per oggi quelli fino a ora, per i giorni che vengono la previsione.
  final double? smc;

  /// Ore di caldaia accesa (per oggi fino a ora).
  final double? hours;

  /// Solo per oggi: i Smc previsti a fine giornata.
  final double? expected;
}

/// Il gas di casa come lo vede casa-server (GET gas): i mesi di NeN, la stima dei giorni dopo e la
/// previsione contro la soglia dell'anno del contratto. [configured] è false se il server non ha
/// l'account di NeN: allora l'app non lo mostra.
/// Per quanto si può ancora tenere accesa la caldaia in un certo tempo (oggi, la settimana, il mese, tutto il contratto).
class HeatingSpan {
  const HeatingSpan({required this.left, required this.smc, this.used = 0, this.until});

  static HeatingSpan? fromJson(Object? json) => json is! Map<String, dynamic>
      ? null
      : HeatingSpan(
          left: (json['restano'] as num?)?.toInt() ?? 0,
          used: (json['usati'] as num?)?.toInt() ?? 0,
          smc: (json['smc'] as num?)?.toDouble() ?? 0,
          until: DateTime.tryParse(json['fino'] as String? ?? ''),
        );

  /// I minuti che restano (sotto zero, quanti se ne sono già fatti in più) e quelli già fatti.
  final int left, used;

  /// Gli Smc che restano.
  final double smc;

  /// L'ultimo giorno che conta.
  final DateTime? until;
}

/// Il tempo di riscaldamento che resta prima della soglia, diviso fra i giorni secondo il freddo previsto.
class HeatingTime {
  const HeatingTime({required this.today, required this.week, required this.month, required this.total, required this.perHour,
      this.days = const [], this.counted = true, this.weather = false, this.base = 0, this.times, this.limit});

  static HeatingTime? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null; // senza soglia, o un server che non lo dice ancora
    final today = HeatingSpan.fromJson(json['oggi']), week = HeatingSpan.fromJson(json['settimana']);
    final month = HeatingSpan.fromJson(json['mese']), total = HeatingSpan.fromJson(json['anno']);
    if (today == null || week == null || month == null || total == null) return null;
    return HeatingTime(
      today: today,
      week: week,
      month: month,
      total: total,
      perHour: (json['smc_ora'] as num?)?.toDouble() ?? 0.57,
      days: [
        for (final d in (json['giorni'] as List<dynamic>?) ?? const <dynamic>[])
          (
            day: DateTime.parse((d as Map<String, dynamic>)['giorno'] as String),
            minutes: (d['minuti'] as num).toInt(),
            outside: (d['fuori'] as num?)?.toDouble(),
          ),
      ],
      counted: json['contato'] != false,
      weather: json['meteo'] == true,
      base: (json['base'] as num?)?.toDouble() ?? 0,
      times: (json['volte'] as num?)?.toDouble(),
      limit: (json['massimo_mese'] as num?)?.toDouble(),
    );
  }

  final HeatingSpan today, week, month, total;

  /// Smc in un'ora di caldaia accesa.
  final double perHour;

  /// Da oggi per una settimana: i minuti che toccano a ogni giorno e la temperatura prevista fuori.
  final List<({DateTime day, int minutes, double? outside})> days;

  /// I minuti di oggi vengono dal termostato; se no sono una stima.
  final bool counted;

  /// Le temperature previste ci sono: se no vale il freddo medio del mese.
  final bool weather;

  /// La simulazione: dando in tutto x Smc a un mese come questo, a fine contratto si arriva a [base] + [times] × x; al
  /// massimo [limit] per stare nella soglia. [times] è null d'estate, quando non si scalda.
  final double base;
  final double? times, limit;
}

/// Quanto gas dare a uno scenario (o alla temperatura di base) in un mese come questo.
class ScenarioShare {
  const ScenarioShare({required this.id, required this.days, required this.minutes, required this.max, required this.smc, this.chosen = false});

  factory ScenarioShare.fromJson(Map<String, dynamic> json) => ScenarioShare(
        id: json['id'] as String,
        days: (json['giorni'] as num?)?.toInt() ?? 0,
        minutes: (json['minuti'] as num?)?.toInt() ?? 0,
        max: (json['massimo'] as num?)?.toDouble() ?? 0,
        smc: (json['smc'] as num?)?.toDouble() ?? 0,
        chosen: json['scelto'] == true,
      );

  final String id;

  /// In quanti giorni del mese comanda, e per quanti minuti al giorno.
  final int days, minutes;

  /// Gli Smc con la caldaia sempre accesa mentre comanda: di più non può usarne.
  final double max;

  /// Gli Smc al mese: scelti nell'app ([chosen]), o la proposta del server.
  final double smc;
  final bool chosen;
}

class GasState {
  const GasState({
    this.configured = false,
    this.read = false,
    this.error,
    this.problem,
    this.thermostat = 'assente',
    this.threshold,
    this.start,
    this.end,
    this.used,
    this.usedComplete = true,
    this.projected,
    this.verdict,
    this.rate,
    this.planRate,
    this.months = const [],
    this.days = const [],
    this.yesterday,
    this.yesterdayHours,
    this.costs = const {},
    this.time,
    this.shares = const [],
    this.kw,
    this.calibrated = false,
    this.yearBefore = false,
    this.readAt,
  });

  factory GasState.fromJson(Map<String, dynamic> json) {
    final yesterday = json['ieri'] as Map<String, dynamic>?;
    final model = json['stima'] as Map<String, dynamic>?;
    return GasState(
      configured: json['configured'] == true,
      read: json['read'] == true,
      error: json['error'] as String?,
      problem: DeviceProblem.fromJson(json['errore']),
      thermostat: json['termostato'] as String? ?? 'assente',
      threshold: (json['soglia'] as num?)?.toDouble(),
      start: DateTime.tryParse(json['inizio'] as String? ?? ''),
      end: DateTime.tryParse(json['fine'] as String? ?? ''),
      used: (json['usati'] as num?)?.toDouble(),
      usedComplete: json['usati_completi'] != false,
      projected: (json['previsti'] as num?)?.toDouble(),
      verdict: json['verdetto'] as String?,
      rate: (json['ritmo'] as num?)?.toDouble(),
      planRate: (json['ritmo_piano'] as num?)?.toDouble(),
      months: [for (final m in (json['mesi'] as List<dynamic>?) ?? const <dynamic>[]) GasMonth.fromJson(m as Map<String, dynamic>)],
      days: [for (final d in (json['giorni'] as List<dynamic>?) ?? const <dynamic>[]) GasDay.fromJson(d as Map<String, dynamic>)],
      yesterday: (yesterday?['smc'] as num?)?.toDouble(),
      yesterdayHours: (yesterday?['ore'] as num?)?.toDouble(),
      costs: {
        for (final s in (json['scenari'] as List<dynamic>?) ?? const <dynamic>[])
          (s as Map<String, dynamic>)['id'] as String: (s['smc_giorno'] as num).toDouble(),
      },
      time: HeatingTime.fromJson(json['tempo']),
      shares: [
        for (final s in (json['simulazione'] as List<dynamic>?) ?? const <dynamic>[]) ScenarioShare.fromJson(s as Map<String, dynamic>),
      ],
      kw: (model?['kw'] as num?)?.toDouble(),
      calibrated: model?['tarata'] == true,
      yearBefore: model?['anno_prima'] == true,
      readAt: (json['read_at'] as num?)?.toDouble(),
    );
  }

  final bool configured, read, usedComplete, calibrated;
  final String? error;
  final DeviceProblem? problem;

  /// 'ok' se casa-server conta le ore di caldaia, 'fermo' se il termostato non si legge, 'assente'.
  final String thermostat;

  /// La soglia dell'anno del contratto, in Smc; null se NeN non la dice.
  final double? threshold;

  /// Il primo e l'ultimo giorno dell'anno del contratto.
  final DateTime? start, end;

  /// Smc usati dall'inizio dell'anno; [usedComplete] è false se una parte è presa dal percorso (giorni
  /// con il termostato fermo).
  final double? used;

  /// Smc previsti a fine anno; null senza soglia.
  final double? projected;

  /// 'linea', 'margine' o 'ridurre'; null senza soglia.
  final String? verdict;

  /// Smc al giorno degli ultimi giorni stimati, e quelli del percorso per oggi.
  final double? rate, planRate;
  final List<GasMonth> months;
  final List<GasDay> days;

  /// Il gas di ieri e le ore di caldaia accesa, se il termostato si è letto tutto il giorno.
  final double? yesterday, yesterdayHours;

  /// Scenario (id, 'base' per la temperatura di base) → Smc in un giorno in cui c'è.
  final Map<String, double> costs;

  /// Per quanto si può ancora scaldare; null senza soglia, fuori dall'anno del contratto o con un server di prima.
  final HeatingTime? time;

  /// La simulazione: quanti Smc al mese a ogni scenario attivo, poi alla base.
  final List<ScenarioShare> shares;

  /// La potenza media della caldaia accesa nella stima, e se è tarata su un mese di NeN.
  final double? kw;

  /// La previsione divide il gas tra i mesi anche come l'anno prima, non solo come il clima medio.
  final bool yearBefore;

  /// Quando casa-server ha letto NeN l'ultima volta, in secondi dal 1970.
  final double? readAt;

  /// Il mese in corso, se è nell'anno del contratto.
  GasMonth? get current => months.where((m) => m.source == 'app' && m.soFar != null).firstOrNull;
}

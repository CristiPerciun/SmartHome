// Dati restituiti da casa-server (/casa/api). Il formato è quello di test/fixtures/*.json,
// generati dal server vero.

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

  bool get isOn => on ?? false;
  bool get isLight => kind == 'switch' || kind == 'light';
  bool get isDimmer => kind == 'light';
  bool get isCover => kind == 'cover';

  /// Il tipo di uscita come lo legge chi usa l'app.
  String get kindName => switch (kind) {
        'light' => 'Dimmer',
        'cover' => 'Tapparella',
        _ => 'Interruttore',
      };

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
      );

  final String id;
  final String ip;
  final int gen;
  final String model;
  final String name;
  final bool online;
  final List<Channel> channels;

  String get title => name.isNotEmpty ? name : model;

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

/// Il riscaldamento: i termostati che casa-server legge dal cloud di Finder, e gli scenari.
class HeatingState {
  const HeatingState({
    this.configured = false,
    this.read = false,
    this.error,
    this.thermostats = const [],
    this.scenarios = const [],
    this.activeScenario,
    this.activeScenarioId,
  });

  factory HeatingState.fromJson(Map<String, dynamic> json) => HeatingState(
        configured: json['configured'] == true,
        read: json['read'] == true,
        error: json['error'] as String?,
        thermostats: [
          for (final t in (json['thermostats'] as List<dynamic>?) ?? const <dynamic>[]) Thermostat.fromJson(t as Map<String, dynamic>),
        ],
        scenarios: [
          for (final s in (json['scenari'] as List<dynamic>?) ?? const <dynamic>[]) HeatingScenario.fromJson(s as Map<String, dynamic>),
        ],
        activeScenario: (json['scenario'] as Map<String, dynamic>?)?['nome'] as String?,
        activeScenarioId: (json['scenario'] as Map<String, dynamic>?)?['id'] as String?,
      );

  final bool configured;

  /// La prima lettura dal cloud è arrivata.
  final bool read;

  /// L'ultimo errore del cloud di Finder (le letture riprovano da sole).
  final String? error;
  final List<Thermostat> thermostats;
  final List<HeatingScenario> scenarios;

  /// L'ultimo scenario usato, finché il termostato fa ancora quello che ha dato.
  final String? activeScenario, activeScenarioId;

  /// Il termostato di casa: ce n'è uno.
  Thermostat? get main => thermostats.isEmpty ? null : thermostats.first;

  HeatingState copyWith({List<Thermostat>? thermostats, List<HeatingScenario>? scenarios}) => HeatingState(
        configured: configured,
        read: read,
        error: error,
        thermostats: thermostats ?? this.thermostats,
        scenarios: scenarios ?? this.scenarios,
        // un comando a mano dall'app: lo scenario di prima non vale più
        activeScenario: thermostats == null ? activeScenario : null,
        activeScenarioId: thermostats == null ? activeScenarioId : null,
      );
}

double? _double(Object? v) => (v as num?)?.toDouble();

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
    this.program = const [],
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
        program: [
          for (final d in (json['program'] as List<dynamic>?) ?? const <dynamic>[]) ProgramDay.fromJson(d as Map<String, dynamic>),
        ],
      );

  final String serial, name;

  /// °C: quella misurata e quella voluta adesso (dal programma, o quella fissata a mano).
  final double? temperature, setpoint;

  /// 'auto' (il programma), 'manual' (una temperatura fissa, anche a tempo) o 'off' (solo l'antigelo).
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

  /// Una temperatura a tempo: fino a quando, poi il programma.
  final DateTime? until;
  final double antifreeze;
  final List<ProgramDay> program;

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
        program: program,
      );
}

/// Un giorno del programma: 1 lunedì … 7 domenica, le fasce in minuti dalla mezzanotte.
class ProgramDay {
  const ProgramDay(this.day, this.segments);

  factory ProgramDay.fromJson(Map<String, dynamic> json) => ProgramDay(
        (json['day'] as num?)?.toInt() ?? 0,
        [
          for (final s in (json['segments'] as List<dynamic>?) ?? const <dynamic>[])
            ProgramSegment(
              ((s as Map<String, dynamic>)['from'] as num?)?.toInt() ?? 0,
              (s['to'] as num?)?.toInt() ?? 1440,
              _double(s['temperature']),
            ),
        ],
      );

  final int day;
  final List<ProgramSegment> segments;
}

class ProgramSegment {
  const ProgramSegment(this.from, this.to, this.temperature);

  final int from, to;
  final double? temperature;
}

/// Quanto dura uno scenario: 'sempre' (finché non si cambia), 'ore' ([hours]) o 'fino_a' ([at], «07:00»).
class ScenarioDuration {
  const ScenarioDuration(this.kind, {this.hours, this.at});

  factory ScenarioDuration.fromJson(Map<String, dynamic>? json) => ScenarioDuration(
        json?['tipo'] as String? ?? 'sempre',
        hours: (json?['ore'] as num?)?.toInt(),
        at: json?['ora'] as String?,
      );

  final String kind;
  final int? hours;
  final String? at;

  Map<String, dynamic> toJson() => {'tipo': kind, 'ore': ?hours, 'ora': ?at};

  @override
  bool operator ==(Object other) => other is ScenarioDuration && other.kind == kind && other.hours == hours && other.at == at;

  @override
  int get hashCode => Object.hash(kind, hours, at);
}

class HeatingScenario {
  const HeatingScenario({
    required this.id,
    required this.name,
    this.icon = 'sole',
    this.temperature,
    this.duration = const ScenarioDuration('sempre'),
    this.withLeave = false,
    this.withArrive = false,
  });

  factory HeatingScenario.fromJson(Map<String, dynamic> json) => HeatingScenario(
        id: json['id'] as String? ?? '',
        name: json['nome'] as String? ?? '',
        icon: json['icona'] as String? ?? 'sole',
        temperature: _double(json['temperatura']),
        duration: ScenarioDuration.fromJson(json['durata'] as Map<String, dynamic>?),
        withLeave: json['con_esco'] == true,
        withArrive: json['con_entro'] == true,
      );

  final String id, name, icon;

  /// °C; null: spento, resta l'antigelo.
  final double? temperature;
  final ScenarioDuration duration;

  /// Lo usano anche «Esco di casa» (il server) ed «Entro in casa» (l'app).
  final bool withLeave, withArrive;

  /// Il corpo per casa-server (nuovo scenario o modifica).
  Map<String, dynamic> toJson() => {
        'nome': name,
        'icona': icon,
        'temperatura': temperature,
        'durata': duration.toJson(),
        'con_esco': withLeave,
        'con_entro': withArrive,
      };
}

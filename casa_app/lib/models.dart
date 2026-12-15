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

  /// Il nome dell'app aperta, se la TV lo dice.
  final String? app;
  final int? volume, volumeMax;
  final List<TvApp> apps;

  /// Si può comandare adesso.
  bool get ready => configured && paired && available;

  TvState copyWith({bool? on}) => TvState(
        configured: configured,
        paired: paired,
        available: available,
        on: on ?? this.on,
        app: app,
        volume: volume,
        volumeMax: volumeMax,
        muted: muted,
        apps: apps,
      );
}

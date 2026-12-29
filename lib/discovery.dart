import 'dart:async';
import 'dart:convert';
import 'dart:io';

const kTcpPort = 45454;
const kBeaconPort = 45455;
const _kAppId = 'offline_talk';

/// This phone's IPv4 addresses (Wi-Fi and hotspot interfaces).
Future<List<String>> localIPv4s() async {
  try {
    final ifs = await NetworkInterface.list(
        type: InternetAddressType.IPv4, includeLoopback: false);
    return [
      for (final i in ifs)
        for (final a in i.addresses) a.address,
    ];
  } catch (_) {
    return [];
  }
}

/// Host side: announces "I'm here" on the local network once a second.
/// Best effort: iOS blocks broadcast without a special Apple entitlement,
/// so joiners also get the gateway-IP and manual-IP options.
class BeaconBroadcaster {
  RawDatagramSocket? _socket;
  Timer? _timer;

  Future<void> start(String name) async {
    stop();
    try {
      _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      _socket!.broadcastEnabled = true;
    } catch (_) {
      _socket = null;
      return;
    }
    final msg = utf8.encode(
        jsonEncode({'app': _kAppId, 'name': name, 'port': kTcpPort}));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final targets = <String>{'255.255.255.255'};
      for (final ip in await localIPv4s()) {
        final parts = ip.split('.');
        if (parts.length == 4) targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
      }
      for (final t in targets) {
        try {
          _socket?.send(msg, InternetAddress(t), kBeaconPort);
        } catch (_) {}
      }
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
  }
}

class DiscoveredHost {
  final String name;
  final String address;
  DateTime lastSeen;
  DiscoveredHost(this.name, this.address) : lastSeen = DateTime.now();
}

/// Join side: listens for host beacons.
class BeaconListener {
  RawDatagramSocket? _socket;
  Timer? _prune;
  final _hosts = <String, DiscoveredHost>{};
  final _ctrl = StreamController<List<DiscoveredHost>>.broadcast();

  Stream<List<DiscoveredHost>> get hosts => _ctrl.stream;

  Future<bool> start() async {
    try {
      _socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4, kBeaconPort,
          reuseAddress: true);
    } catch (_) {
      return false;
    }
    _socket!.listen((event) {
      if (event != RawSocketEvent.read) return;
      final dg = _socket?.receive();
      if (dg == null) return;
      try {
        final data = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
        if (data['app'] != _kAppId) return;
        final addr = dg.address.address;
        final name = (data['name'] as String?) ?? addr;
        final existing = _hosts[addr];
        if (existing != null && existing.name == name) {
          existing.lastSeen = DateTime.now();
        } else {
          _hosts[addr] = DiscoveredHost(name, addr);
          _emit();
        }
      } catch (_) {}
    });
    _prune = Timer.periodic(const Duration(seconds: 2), (_) {
      final cutoff = DateTime.now().subtract(const Duration(seconds: 5));
      final before = _hosts.length;
      _hosts.removeWhere((_, h) => h.lastSeen.isBefore(cutoff));
      if (_hosts.length != before) _emit();
    });
    return true;
  }

  void _emit() => _ctrl.add(_hosts.values.toList());

  void stop() {
    _prune?.cancel();
    _socket?.close();
    _socket = null;
    _ctrl.close();
  }
}

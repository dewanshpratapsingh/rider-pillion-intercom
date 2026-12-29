import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:network_info_plus/network_info_plus.dart';

import '../connection.dart';
import '../discovery.dart';
import 'chat_screen.dart';

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key, required this.myName});
  final String myName;

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _listener = BeaconListener();
  final _manual = TextEditingController();
  StreamSubscription<List<DiscoveredHost>>? _sub;
  List<DiscoveredHost> _hosts = [];
  String? _gateway;
  String? _busyAddr;

  @override
  void initState() {
    super.initState();
    _sub = _listener.hosts.listen((h) {
      if (mounted) setState(() => _hosts = h);
    });
    _listener.start();
    _loadGateway();
  }

  Future<void> _loadGateway() async {
    try {
      final gw = await NetworkInfo().getWifiGatewayIP();
      if (gw != null && gw.isNotEmpty && gw != '0.0.0.0' && mounted) {
        setState(() => _gateway = gw);
      }
    } catch (_) {}
  }

  Future<void> _connect(String address) async {
    address = address.trim();
    if (address.isEmpty || _busyAddr != null) return;
    setState(() => _busyAddr = address);
    try {
      final socket = await Socket.connect(address, kTcpPort,
          timeout: const Duration(seconds: 5));
      final conn = PeerConnection(socket);
      await conn.handshake(widget.myName);
      if (!mounted) {
        await conn.close();
        return;
      }
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (_) => ChatScreen(conn: conn, myName: widget.myName)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text("Couldn't reach $address. Is the other phone on the "
            'Host screen, and are you on its hotspot?'),
      ));
    } finally {
      if (mounted) setState(() => _busyAddr = null);
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _listener.stop();
    _manual.dispose();
    super.dispose();
  }

  Widget _target(IconData icon, String title, String address) {
    final busy = _busyAddr == address;
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(address),
        trailing: busy
            ? const SizedBox(
                width: 24, height: 24, child: CircularProgressIndicator())
            : const Icon(Icons.chevron_right),
        onTap: () => _connect(address),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Join')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Phones found nearby', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (_hosts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Searching… (auto-discovery may not work on '
                  'iPhone; use the options below)'),
            ),
          for (final h in _hosts) _target(Icons.smartphone, h.name, h.address),
          if (_gateway != null) ...[
            const SizedBox(height: 16),
            Text('Hotspot owner', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            _target(Icons.wifi_tethering, 'Phone sharing this hotspot',
                _gateway!),
          ],
          const SizedBox(height: 24),
          Text('Or type their address', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manual,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    hintText: 'e.g. 192.168.43.1',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: _connect,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed:
                    _busyAddr == null ? () => _connect(_manual.text) : null,
                child: const Text('Connect'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'The address is shown on the host phone\'s screen.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

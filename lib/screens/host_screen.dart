import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../connection.dart';
import '../discovery.dart';
import 'chat_screen.dart';

class HostScreen extends StatefulWidget {
  const HostScreen({super.key, required this.myName});
  final String myName;

  @override
  State<HostScreen> createState() => _HostScreenState();
}

class _HostScreenState extends State<HostScreen> {
  ServerSocket? _server;
  final _beacon = BeaconBroadcaster();
  Timer? _ipTimer;
  List<String> _ips = [];
  String? _error;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      _server = await ServerSocket.bind(InternetAddress.anyIPv4, kTcpPort);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not open port $kTcpPort: $e');
      return;
    }
    _server!.listen(_onClient);
    await _beacon.start(widget.myName);
    await _refreshIps();
    // The hotspot may be switched on after this screen opens.
    _ipTimer = Timer.periodic(const Duration(seconds: 3), (_) => _refreshIps());
  }

  Future<void> _refreshIps() async {
    final ips = await localIPv4s();
    if (mounted) setState(() => _ips = ips);
  }

  Future<void> _onClient(Socket socket) async {
    if (_connecting || !mounted) {
      socket.destroy();
      return;
    }
    setState(() => _connecting = true);
    final conn = PeerConnection(socket);
    try {
      await conn.handshake(widget.myName);
    } catch (_) {
      await conn.close();
      if (mounted) setState(() => _connecting = false);
      return;
    }
    _shutdown();
    if (!mounted) {
      await conn.close();
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
          builder: (_) => ChatScreen(conn: conn, myName: widget.myName)),
    );
  }

  void _shutdown() {
    _ipTimer?.cancel();
    _beacon.stop();
    _server?.close();
    _server = null;
  }

  @override
  void dispose() {
    _shutdown();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Hosting')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: _error != null
            ? Center(child: Text(_error!, textAlign: TextAlign.center))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 24),
                  const Center(
                      child: SizedBox(
                          width: 56,
                          height: 56,
                          child: CircularProgressIndicator())),
                  const SizedBox(height: 24),
                  Text(
                    _connecting
                        ? 'Connecting…'
                        : 'Waiting for your friend to tap Join',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 32),
                  Text('Your address (if they need to type it):',
                      style: theme.textTheme.labelLarge),
                  const SizedBox(height: 8),
                  if (_ips.isEmpty)
                    const Text(
                        'No network yet. Turn on your hotspot or join Wi-Fi.')
                  else
                    for (final ip in _ips)
                      SelectableText(ip,
                          style: theme.textTheme.headlineSmall
                              ?.copyWith(fontFamily: 'monospace')),
                  const Spacer(),
                  Text(
                    'Keep this screen open. Your friend must be connected to '
                    'your hotspot (or the same Wi-Fi) before tapping Join.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
      ),
    );
  }
}

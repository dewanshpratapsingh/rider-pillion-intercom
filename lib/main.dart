import 'dart:math';

import 'package:flutter/material.dart';

import 'screens/host_screen.dart';
import 'screens/join_screen.dart';

void main() => runApp(const OfflineTalkApp());

class OfflineTalkApp extends StatelessWidget {
  const OfflineTalkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Offline Talk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: Colors.teal,
          brightness: Brightness.dark,
          useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _name =
      TextEditingController(text: 'Phone ${Random().nextInt(900) + 100}');

  String get _myName =>
      _name.text.trim().isEmpty ? 'Phone' : _name.text.trim();

  void _go(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Offline Talk')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Your name',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _go(HostScreen(myName: _myName)),
              icon: const Icon(Icons.wifi_tethering),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Host (I turned on my hotspot)'),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _go(JoinScreen(myName: _myName)),
              icon: const Icon(Icons.wifi_find),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Join (I connected to their hotspot)'),
              ),
            ),
            const SizedBox(height: 32),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How it works', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    const Text(
                      '1. Phone A turns on its Wi-Fi hotspot in system settings '
                      '(mobile data can stay off — no internet is used).\n'
                      '2. Phone B joins that hotspot in its Wi-Fi settings.\n'
                      '3. Phone A taps Host, Phone B taps Join.\n'
                      '4. Chat, or hold the mic button to talk live.\n\n'
                      'Both phones on the same Wi-Fi router also works.',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

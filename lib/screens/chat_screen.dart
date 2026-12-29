import 'package:flutter/material.dart';

import '../connection.dart';
import '../protocol.dart';
import '../voice.dart';

class ChatMessage {
  final String text;
  final bool fromMe;
  final DateTime time;
  ChatMessage(this.text, {required this.fromMe}) : time = DateTime.now();
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.conn, required this.myName});
  final PeerConnection conn;
  final String myName;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _voice = VoiceEngine();
  final _messages = <ChatMessage>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  bool _peerTalking = false;
  bool _meTalking = false;
  bool _closed = false;

  PeerConnection get _conn => widget.conn;

  @override
  void initState() {
    super.initState();
    _voice.initPlayer().catchError((Object e) {
      _snack('Audio playback unavailable: $e');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _conn.onFrame = _onFrame;
      _conn.onClosed = _onClosed;
    });
  }

  void _onFrame(Frame f) {
    if (!mounted) return;
    switch (f.type) {
      case FrameType.text:
        _addMessage(ChatMessage(f.text, fromMe: false));
      case FrameType.audio:
        _voice.play(f.payload);
      case FrameType.talkStart:
        setState(() => _peerTalking = true);
      case FrameType.talkEnd:
        setState(() => _peerTalking = false);
      case FrameType.hello:
        break;
    }
  }

  void _onClosed() {
    if (!mounted) return;
    _voice.stopTalking();
    setState(() {
      _closed = true;
      _peerTalking = false;
      _meTalking = false;
    });
  }

  void _addMessage(ChatMessage m) {
    setState(() => _messages.add(m));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  void _sendText() {
    final text = _input.text.trim();
    if (text.isEmpty || _closed) return;
    _conn.send(Frame.string(FrameType.text, text));
    _input.clear();
    _addMessage(ChatMessage(text, fromMe: true));
  }

  Future<void> _startTalk() async {
    if (_meTalking || _closed) return;
    setState(() => _meTalking = true);
    _conn.send(Frame(FrameType.talkStart));
    bool ok;
    try {
      ok = await _voice
          .startTalking((chunk) => _conn.send(Frame(FrameType.audio, chunk)));
    } catch (e) {
      ok = false;
    }
    if (!ok) {
      if (mounted) setState(() => _meTalking = false);
      _conn.send(Frame(FrameType.talkEnd));
      _snack('Microphone permission is needed to talk.');
      return;
    }
    // Button released while the mic was still starting.
    if (!_meTalking) await _voice.stopTalking();
  }

  Future<void> _stopTalk() async {
    if (!_meTalking) return;
    setState(() => _meTalking = false);
    await _voice.stopTalking();
    _conn.send(Frame(FrameType.talkEnd));
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  void dispose() {
    _conn.onFrame = null;
    _conn.onClosed = null;
    _conn.close();
    _voice.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_conn.peerName),
            Text(
              _closed ? 'Disconnected' : 'Connected · ${_conn.remoteAddress}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (_closed)
              MaterialBanner(
                content: const Text('The other phone disconnected.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Back'),
                  ),
                ],
              ),
            if (_peerTalking)
              Container(
                width: double.infinity,
                color: scheme.tertiaryContainer,
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.graphic_eq, color: scheme.onTertiaryContainer),
                    const SizedBox(width: 8),
                    Text('${_conn.peerName} is talking…',
                        style: TextStyle(color: scheme.onTertiaryContainer)),
                  ],
                ),
              ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                itemCount: _messages.length,
                itemBuilder: (_, i) => _Bubble(_messages[i]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      enabled: !_closed,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendText(),
                      decoration: const InputDecoration(
                        hintText: 'Message',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _closed ? null : _sendText,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Listener(
              onPointerDown: (_) => _startTalk(),
              onPointerUp: (_) => _stopTalk(),
              onPointerCancel: (_) => _stopTalk(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: _meTalking ? 96 : 80,
                height: _meTalking ? 96 : 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _closed
                      ? scheme.surfaceContainerHighest
                      : (_meTalking ? scheme.error : scheme.primary),
                ),
                child: Icon(Icons.mic,
                    size: 40,
                    color: _meTalking ? scheme.onError : scheme.onPrimary),
              ),
            ),
            const SizedBox(height: 6),
            Text(_meTalking ? 'Talking… release to stop' : 'Hold to talk',
                style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = m.time;
    final hhmm =
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: m.fromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: m.fromMe ? scheme.primaryContainer : scheme.secondaryContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(m.text),
            const SizedBox(height: 2),
            Text(hhmm, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

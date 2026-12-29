import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'protocol.dart';

/// One TCP link to the other phone. Handles the hello handshake and buffers
/// frames until the chat screen attaches its handler.
class PeerConnection {
  final Socket _socket;
  final _decoder = FrameDecoder();
  final _ready = Completer<void>();
  final _queue = Queue<Frame>();

  void Function(Frame)? _onFrame;
  void Function()? _onClosed;
  bool _closed = false;

  String peerName = 'Friend';

  PeerConnection(this._socket) {
    _socket.setOption(SocketOption.tcpNoDelay, true);
    _socket.listen(
      (data) {
        try {
          for (final f in _decoder.add(data)) {
            _dispatch(f);
          }
        } catch (_) {
          close();
        }
      },
      onDone: _handleClosed,
      onError: (_) => _handleClosed(),
      cancelOnError: true,
    );
  }

  String get remoteAddress => _socket.remoteAddress.address;
  bool get isClosed => _closed;

  /// Sends our name and waits for the peer's.
  Future<void> handshake(String myName,
      {Duration timeout = const Duration(seconds: 10)}) {
    send(Frame.string(FrameType.hello, myName));
    return _ready.future.timeout(timeout);
  }

  set onFrame(void Function(Frame)? cb) {
    _onFrame = cb;
    if (cb != null) {
      while (_queue.isNotEmpty) {
        cb(_queue.removeFirst());
      }
    }
  }

  set onClosed(void Function()? cb) {
    _onClosed = cb;
    if (cb != null && _closed) cb();
  }

  void send(Frame f) {
    if (_closed) return;
    try {
      _socket.add(f.encode());
    } catch (_) {
      _handleClosed();
    }
  }

  void _dispatch(Frame f) {
    if (f.type == FrameType.hello) {
      final name = f.text.trim();
      if (name.isNotEmpty) peerName = name;
      if (!_ready.isCompleted) _ready.complete();
      return;
    }
    final cb = _onFrame;
    if (cb != null) {
      cb(f);
    } else {
      _queue.add(f);
    }
  }

  void _handleClosed() {
    if (_closed) return;
    _closed = true;
    if (!_ready.isCompleted) {
      _ready.completeError(const SocketException('Connection closed'));
    }
    _socket.destroy();
    _onClosed?.call();
  }

  Future<void> close() async {
    if (_closed) return;
    try {
      await _socket.flush().timeout(const Duration(milliseconds: 300));
    } catch (_) {}
    _handleClosed();
  }
}

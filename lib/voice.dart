import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_pcm_sound/flutter_pcm_sound.dart';
import 'package:record/record.dart';

/// 16 kHz mono 16-bit PCM: clear speech at ~32 KB/s, easy for any hotspot.
const kSampleRate = 16000;

class VoiceEngine {
  final _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _micSub;
  bool _playerReady = false;

  Future<void> initPlayer() async {
    await FlutterPcmSound.setup(sampleRate: kSampleRate, channelCount: 1);
    _playerReady = true;
  }

  /// Starts streaming the microphone. Returns false if permission is denied.
  Future<bool> startTalking(void Function(Uint8List chunk) onChunk) async {
    if (!await _recorder.hasPermission()) return false;
    final stream = await _recorder.startStream(const RecordConfig(
      encoder: AudioEncoder.pcm16bits,
      sampleRate: kSampleRate,
      numChannels: 1,
      echoCancel: true,
      noiseSuppress: true,
    ));
    _micSub = stream.listen(onChunk);
    return true;
  }

  Future<void> stopTalking() async {
    await _micSub?.cancel();
    _micSub = null;
    if (await _recorder.isRecording()) {
      await _recorder.stop();
    }
  }

  /// Plays a chunk of little-endian PCM16 received from the peer.
  void play(Uint8List pcm) {
    if (!_playerReady) return;
    final even = pcm.lengthInBytes & ~1;
    if (even == 0) return;
    FlutterPcmSound.feed(PcmArrayInt16(bytes: ByteData.sublistView(pcm, 0, even)));
  }

  Future<void> dispose() async {
    await stopTalking();
    await _recorder.dispose();
    if (_playerReady) {
      _playerReady = false;
      await FlutterPcmSound.release();
    }
  }
}

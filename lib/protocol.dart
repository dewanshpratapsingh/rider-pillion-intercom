import 'dart:convert';
import 'dart:typed_data';

/// Wire format over TCP: [1 byte type][4 bytes big-endian length][payload].
enum FrameType { hello, text, audio, talkStart, talkEnd }

class Frame {
  final FrameType type;
  final Uint8List payload;

  Frame(this.type, [Uint8List? payload]) : payload = payload ?? Uint8List(0);

  factory Frame.string(FrameType type, String value) =>
      Frame(type, Uint8List.fromList(utf8.encode(value)));

  String get text => utf8.decode(payload, allowMalformed: true);

  Uint8List encode() {
    final out = Uint8List(5 + payload.length);
    out[0] = type.index;
    ByteData.sublistView(out).setUint32(1, payload.length);
    out.setRange(5, out.length, payload);
    return out;
  }
}

/// Reassembles frames from arbitrary TCP chunks.
class FrameDecoder {
  static const maxFrameBytes = 1 << 20; // 1 MiB

  Uint8List _pending = Uint8List(0);

  List<Frame> add(Uint8List chunk) {
    if (_pending.isEmpty) {
      _pending = chunk;
    } else {
      final merged = Uint8List(_pending.length + chunk.length);
      merged.setRange(0, _pending.length, _pending);
      merged.setRange(_pending.length, merged.length, chunk);
      _pending = merged;
    }

    final frames = <Frame>[];
    var offset = 0;
    while (_pending.length - offset >= 5) {
      final typeIndex = _pending[offset];
      final len = ByteData.sublistView(_pending, offset + 1, offset + 5).getUint32(0);
      if (typeIndex >= FrameType.values.length || len > maxFrameBytes) {
        throw const FormatException('Bad frame from peer');
      }
      if (_pending.length - offset - 5 < len) break;
      final start = offset + 5;
      frames.add(Frame(
        FrameType.values[typeIndex],
        Uint8List.fromList(_pending.sublist(start, start + len)),
      ));
      offset = start + len;
    }
    _pending = offset == 0 ? _pending : Uint8List.fromList(_pending.sublist(offset));
    return frames;
  }
}

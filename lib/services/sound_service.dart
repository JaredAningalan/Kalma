import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

class SoundService {
  final AudioRecorder _rec = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  double level = 0;
  bool running = false;

  Future<bool> start() async {
    try {
      if (!await _rec.hasPermission()) return false;
      final stream = await _rec.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));
      _sub = stream.listen((bytes) {
        final data = ByteData.sublistView(bytes);
        final n = bytes.lengthInBytes ~/ 2;
        if (n == 0) return;
        var sum = 0.0;
        for (var i = 0; i < n; i++) {
          final v = data.getInt16(i * 2, Endian.little) / 32768.0;
          sum += v * v;
        }
        level = math.min(1.0, math.sqrt(sum / n) * 7);
      });
      running = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    try {
      await _rec.stop();
    } catch (_) {}
    running = false;
    level = 0;
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _rec.dispose();
    } catch (_) {}
  }
}

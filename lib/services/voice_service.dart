import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'ai_service.dart';

class VoiceService {
  VoiceService._();

  static final VoiceService instance = VoiceService._();

  final stt.SpeechToText _stt = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool _ttsReady = false;

  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  Timer? _finishTimer;
  int _sessionId = 0;

  static const String _tagalogPrefKey = 'kalma.voice.tagalog';
  bool _preferTagalog = false;
  bool _tagalogPrefLoaded = false;

  bool lastTurnSilent = false;

  final ValueNotifier<bool> transcribing = ValueNotifier(false);
  int _emptyInARow = 0;

  Future<bool> _currentTagalogPref() async {
    if (_tagalogPrefLoaded) return _preferTagalog;
    try {
      final prefs = await SharedPreferences.getInstance();
      _preferTagalog = prefs.getBool(_tagalogPrefKey) ?? false;
    } catch (e) {
      debugPrint('Voice pref load error: $e');
    }
    _tagalogPrefLoaded = true;
    return _preferTagalog;
  }

  Future<void> _saveTagalogPref(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_tagalogPrefKey, value);
    } catch (e) {
      debugPrint('Voice pref save error: $e');
    }
  }

  void noteUserText(String text) {
    final t = text.trim();
    if (t.length < 4) return;

    final tagalog = guessLanguage(t) == 'fil-PH';
    if (_tagalogPrefLoaded && tagalog == _preferTagalog) return;

    _preferTagalog = tagalog;
    _tagalogPrefLoaded = true;
    unawaited(_saveTagalogPref(tagalog));
  }

  bool get isListening => _stt.isListening || _recorderFinishNow != null;

  static const String _recorderPrefKey = 'kalma.voice.recorder';
  final AudioRecorder _rec = AudioRecorder();
  bool _useRecorder = false;
  bool _enginePrefLoaded = false;
  int _instantFailures = 0;
  Future<void> Function()? _recorderFinishNow;
  Future<void> Function()? _recorderAbort;

  Future<bool> _shouldUseRecorder() async {
    if (!_enginePrefLoaded) {
      _enginePrefLoaded = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        _useRecorder = prefs.getBool(_recorderPrefKey) ?? false;
      } catch (e) {
        debugPrint('Voice engine pref load error: $e');
      }
    }
    return _useRecorder;
  }

  Future<void> _saveRecorderPref(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_recorderPrefKey, value);
    } catch (e) {
      debugPrint('Voice engine pref save error: $e');
    }
  }

  static Uint8List _wav(Uint8List pcm, {int sampleRate = 16000}) {
    final h = ByteData(44);

    void tag(int offset, String text) {
      for (var i = 0; i < 4; i++) {
        h.setUint8(offset + i, text.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    h.setUint32(4, 36 + pcm.length, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    h.setUint32(16, 16, Endian.little);
    h.setUint16(20, 1, Endian.little);
    h.setUint16(22, 1, Endian.little);
    h.setUint32(24, sampleRate, Endian.little);
    h.setUint32(28, sampleRate * 2, Endian.little);
    h.setUint16(32, 2, Endian.little);
    h.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    h.setUint32(40, pcm.length, Endian.little);

    final out = BytesBuilder(copy: false)
      ..add(h.buffer.asUint8List())
      ..add(pcm);
    return out.takeBytes();
  }

  Future<bool> _listenWithRecorder({
    required int session,
    required void Function(String text) onPartial,
    required void Function(String text) onFinal,
    required void Function() onStopped,
    void Function(String error)? onError,
    required Duration pauseFor,
  }) async {
    try {
      if (!await _rec.hasPermission()) {
        onError?.call('error_permission');
        return false;
      }

      final stream = await _rec.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
      ));

      if (session != _sessionId) {
        try {
          await _rec.stop();
        } catch (_) {}
        return false;
      }

      debugPrint('Recorder engine: listening');

      final pcm = BytesBuilder(copy: false);
      final clock = Stopwatch()..start();
      var noiseFloor = 1.0;
      var heardSpeech = false;
      var lastLoudMs = 0;
      var done = false;
      Timer? ticker;
      late StreamSubscription<Uint8List> sub;

      Future<void> finish({required bool deliver}) async {
        if (done) return;
        done = true;

        ticker?.cancel();
        await sub.cancel();
        try {
          await _rec.stop();
        } catch (_) {}

        _recorderFinishNow = null;
        _recorderAbort = null;

        if (!deliver || session != _sessionId) return;

        var text = '';
        if (heardSpeech) {
          transcribing.value = true;
          final result =
              await AiService.instance.transcribeAudio(_wav(pcm.takeBytes()));
          if (session != _sessionId) return;
          transcribing.value = false;

          if (result == null) {
            onError?.call('error_transcription_failed');
          } else {
            text = result;
          }
        }

        lastTurnSilent = !heardSpeech;
        _emptyInARow = text.isEmpty ? _emptyInARow + 1 : 0;
        debugPrint(
          'Recorder engine transcript: "$text" (heard speech: $heardSpeech)',
        );

        if (text.isNotEmpty) onPartial(text);
        onFinal(text);
        onStopped();
      }

      sub = stream.listen((bytes) {
        if (done || session != _sessionId) return;

        pcm.add(bytes);

        final n = bytes.lengthInBytes ~/ 2;
        if (n == 0) return;

        final data = ByteData.sublistView(bytes);
        var sum = 0.0;
        for (var i = 0; i < n; i++) {
          final v = data.getInt16(i * 2, Endian.little) / 32768.0;
          sum += v * v;
        }
        final rms = math.sqrt(sum / n);
        final now = clock.elapsedMilliseconds;

        if (now < 500 && rms < noiseFloor) noiseFloor = rms;

        if (rms > math.max(0.02, noiseFloor * 3)) {
          heardSpeech = true;
          lastLoudMs = now;
        }
      });

      _recorderFinishNow = () => finish(deliver: true);
      _recorderAbort = () => finish(deliver: false);

      ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (done) return;

        final now = clock.elapsedMilliseconds;

        if (heardSpeech && now - lastLoudMs >= 1500) {
          finish(deliver: true);
        } else if (!heardSpeech && now >= pauseFor.inMilliseconds) {
          finish(deliver: true);
        } else if (now >= 30000) {
          finish(deliver: true);
        }
      });

      return true;
    } catch (e) {
      debugPrint('Recorder engine error: $e');
      onError?.call(e.toString());
      return false;
    }
  }

  Future<bool> _initStt() async {
    if (_sttReady) return true;

    try {
      _sttReady = await _stt.initialize(
        onStatus: (status) {
          debugPrint('STT status: $status');
          _onStatus?.call(status);
        },
        onError: (error) {
          debugPrint('STT error: ${error.errorMsg}');
          _onError?.call(error.errorMsg);
        },
      );
    } catch (e) {
      debugPrint('STT initialization error: $e');
      _sttReady = false;
    }

    return _sttReady;
  }

  Future<String?> _pickLocale(bool tagalog) async {
    if (!tagalog) return null;

    try {
      final locales = await _stt.locales();

      for (final locale in locales) {
        if (locale.localeId.startsWith('fil') ||
            locale.localeId.startsWith('tl')) {
          return locale.localeId;
        }
      }
    } catch (e) {
      debugPrint('STT locale error: $e');
    }

    return null;
  }

  Future<bool> listen({
    required void Function(String text) onPartial,
    required void Function(String text) onFinal,
    required void Function() onStopped,
    void Function(String error)? onError,
    Duration pauseFor = const Duration(seconds: 8),
    bool? tagalog,
  }) async {
    _finishTimer?.cancel();
    _finishTimer = null;

    _onStatus = null;
    _onError = null;

    final session = ++_sessionId;
    transcribing.value = false;

    await _recorderAbort?.call();

    try {
      await _stt.cancel();
    } catch (e) {
      debugPrint('STT cancel error: $e');
    }

    if (session != _sessionId) return false;

    if (await _shouldUseRecorder()) {
      if (session != _sessionId) return false;
      return _listenWithRecorder(
        session: session,
        onPartial: onPartial,
        onFinal: onFinal,
        onStopped: onStopped,
        onError: onError,
        pauseFor: pauseFor,
      );
    }

    final ready = await _initStt();

    if (!ready || session != _sessionId) return false;

    var delivered = false;
    var lastTranscript = '';

    var levelSamples = 0;
    var minLevel = 0.0;
    var maxLevel = 0.0;

    void finish() {
      if (delivered || session != _sessionId) return;

      delivered = true;
      _finishTimer?.cancel();
      _finishTimer = null;

      _onStatus = null;
      _onError = null;

      final finalText = lastTranscript.trim();
      final levelRange = levelSamples == 0 ? 0.0 : maxLevel - minLevel;

      lastTurnSilent = finalText.isEmpty && (levelSamples < 3 || levelRange < 1.0);
      _emptyInARow = finalText.isEmpty ? _emptyInARow + 1 : 0;

      if (finalText.isEmpty && levelSamples < 3) {
        _instantFailures++;
        if (_instantFailures >= 2 && !_useRecorder) {
          _useRecorder = true;
          unawaited(_saveRecorderPref(true));
          debugPrint('STT keeps failing instantly; using recorder engine.');
        }
      } else if (finalText.isNotEmpty) {
        _instantFailures = 0;
      }

      debugPrint(
        'STT final transcript: "$finalText" '
        '(sound samples: $levelSamples, level range: '
        '${levelRange.toStringAsFixed(1)}, silent: $lastTurnSilent)',
      );

      onFinal(finalText);
      onStopped();
    }

    void scheduleFinish({int milliseconds = 1200}) {
      if (delivered || session != _sessionId) return;

      _finishTimer?.cancel();
      _finishTimer = Timer(
        Duration(milliseconds: milliseconds),
        finish,
      );
    }

    _onStatus = (status) {
      if (session != _sessionId || delivered) return;

      if (status == 'listening') {
        _finishTimer?.cancel();
        _finishTimer = null;
      } else if (status == 'notListening' || status == 'done') {
        scheduleFinish(milliseconds: 1200);
      }
    };

    _onError = (error) {
      if (session != _sessionId || delivered) return;

      debugPrint('STT session error: $error');
      onError?.call(error);

      final normalized = error.toLowerCase();

      if (normalized.contains('timeout') ||
          normalized.contains('no_match')) {
        scheduleFinish(milliseconds: 1200);
      } else {
        finish();
      }
    };

    final useTagalog =
        tagalog ?? (_emptyInARow < 2 && await _currentTagalogPref());
    final localeId = await _pickLocale(useTagalog);
    if (session != _sessionId) return false;
    debugPrint('STT listening with locale: ${localeId ?? 'device default'}');

    try {
      await _stt.listen(
        localeId: localeId,
        listenFor: const Duration(seconds: 60),
        pauseFor: pauseFor,
        onSoundLevelChange: (level) {
          if (session != _sessionId || delivered) return;
          if (levelSamples == 0) {
            minLevel = level;
            maxLevel = level;
          } else {
            if (level < minLevel) minLevel = level;
            if (level > maxLevel) maxLevel = level;
          }
          levelSamples++;
        },
        onResult: (result) {
          if (session != _sessionId || delivered) return;

          final recognized = result.recognizedWords.trim();

          if (recognized.isNotEmpty) {
            lastTranscript = recognized;
            debugPrint('STT transcript: $lastTranscript');
            onPartial(lastTranscript);
          } else if (result.finalResult) {
            debugPrint(
              'STT received an empty final result; '
              'keeping: $lastTranscript',
            );
          }

          if (result.finalResult) {
            finish();
          }
        },
      );

      return session == _sessionId;
    } catch (e) {
      debugPrint('STT listen exception: $e');

      if (session == _sessionId && !delivered) {
        onError?.call(e.toString());
        finish();
      }

      return false;
    }
  }

  Future<void> stopListening() async {
    if (_recorderFinishNow != null) {
      await _recorderFinishNow!();
      return;
    }

    try {
      await _stt.stop();
    } catch (e) {
      debugPrint('STT stop error: $e');
    }
  }

  Future<void> cancelListening() async {
    ++_sessionId;
    transcribing.value = false;

    await _recorderAbort?.call();

    _finishTimer?.cancel();
    _finishTimer = null;

    _onStatus = null;
    _onError = null;

    try {
      await _stt.cancel();
    } catch (e) {
      debugPrint('STT cancel error: $e');
    }
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;

    try {
      await _tts.setSpeechRate(0.46);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);

      _ttsReady = true;
    } catch (e) {
      debugPrint('TTS initialization error: $e');
    }
  }

  Future<void> speak(String text, {String? language}) async {
    await _initTts();

    try {
      await _tts.setLanguage(language ?? guessLanguage(text));

      await _tts.speak(text).timeout(
        const Duration(seconds: 40),
      );
    } catch (e) {
      debugPrint('TTS speak error: $e');
    }
  }

  Future<void> stopSpeaking() async {
    try {
      await _tts.stop();
    } catch (e) {
      debugPrint('TTS stop error: $e');
    }
  }

  static String guessLanguage(String text) {
    final tagalogWords = RegExp(
      r'\b(ako|ikaw|ka|mo|ko|ang|ng|mga|sa|na|po|hindi|kasi|pero|naman|lang|'
      r'talaga|gusto|kailangan|salamat|ngayon|bukas|mamaya|natin|nandito)\b',
      caseSensitive: false,
    );

    return tagalogWords.allMatches(text).length >= 2
        ? 'fil-PH'
        : 'en-US';
  }

  Future<void> dispose() async {
    await cancelListening();
    await stopSpeaking();
  }
}

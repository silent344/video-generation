import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path/path.dart' as p;
import 'package:record/record.dart';

import '../models/video_project.dart';
import 'storage_service.dart';

/// Represents an offline-capable voice installed on the user's device.
class DeviceVoice {
  const DeviceVoice({
    required this.name,
    required this.locale,
    this.isNetworkRequired = false,
  });

  final String name;
  final String locale;
  final bool isNetworkRequired;

  String get displayLabel {
    final cleanedName = name
        .replaceAll(RegExp(r'[-_]'), ' ')
        .replaceAll(RegExp(r'\bx\b', caseSensitive: false), '')
        .trim();
    return '$cleanedName ($locale)';
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeviceVoice && name == other.name && locale == other.locale;

  @override
  int get hashCode => Object.hash(name, locale);
}

/// Unified dual-mode voiceover & audio preview service (100% offline).
/// Handles:
/// 1. AI TTS via `flutter_tts` (`synthesizeToFile` + live preview).
/// 2. Live microphone capture via `record` with real-time amplitude stream.
/// 3. In-studio playback preview of voiceovers & bundled music via `audioplayers`.
class VoiceService {
  VoiceService({required StorageService storageService})
    : _storageService = storageService;

  final StorageService _storageService;
  final FlutterTts _tts = FlutterTts();
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _previewPlayer = AudioPlayer();

  bool _ttsInitialized = false;
  bool _isTtsSpeaking = false;
  StreamSubscription<Amplitude>? _amplitudeSub;
  final StreamController<double> _normalizedAmpController =
      StreamController<double>.broadcast();
  final StreamController<bool> _ttsSpeakingController =
      StreamController<bool>.broadcast();

  Stream<double> get amplitudeStream => _normalizedAmpController.stream;
  Stream<bool> get ttsSpeakingStream => _ttsSpeakingController.stream;
  bool get isTtsSpeaking => _isTtsSpeaking;
  Stream<PlayerState> get playerStateStream =>
      _previewPlayer.onPlayerStateChanged;

  void _setTtsSpeaking(bool speaking) {
    _isTtsSpeaking = speaking;
    if (!_ttsSpeakingController.isClosed) {
      _ttsSpeakingController.add(speaking);
    }
  }

  Future<void> _ensureTtsInit() async {
    if (_ttsInitialized) return;
    await _tts.awaitSpeakCompletion(false);
    await _tts.awaitSynthCompletion(true);

    _tts.setStartHandler(() => _setTtsSpeaking(true));
    _tts.setCompletionHandler(() => _setTtsSpeaking(false));
    _tts.setCancelHandler(() => _setTtsSpeaking(false));
    _tts.setErrorHandler((_) => _setTtsSpeaking(false));
    if (Platform.isIOS) {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playAndRecord,
        [
          IosTextToSpeechAudioCategoryOptions.allowBluetooth,
          IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
          IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
        ],
        IosTextToSpeechAudioMode.spokenAudio,
      );
    }
    _ttsInitialized = true;
  }

  /// Queries locally installed device TTS voices.
  Future<List<DeviceVoice>> getAvailableVoices() async {
    await _ensureTtsInit();
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return const [];

      final voices = <DeviceVoice>[];
      for (final entry in raw) {
        if (entry is Map) {
          final name = entry['name']?.toString() ?? '';
          final locale = entry['locale']?.toString() ?? '';
          final networkReq =
              entry['requiresNetworkConnection'] == true ||
              entry['network_required'] == '1';
          if (name.isNotEmpty && locale.isNotEmpty && !networkReq) {
            voices.add(
              DeviceVoice(
                name: name,
                locale: locale,
                isNetworkRequired: networkReq,
              ),
            );
          }
        }
      }

      // Sort English voices first, then alphabetically by locale & name.
      voices.sort((a, b) {
        final aEn = a.locale.toLowerCase().startsWith('en') ? 0 : 1;
        final bEn = b.locale.toLowerCase().startsWith('en') ? 0 : 1;
        if (aEn != bEn) return aEn.compareTo(bEn);
        final locCmp = a.locale.compareTo(b.locale);
        return locCmp != 0 ? locCmp : a.name.compareTo(b.name);
      });

      return voices;
    } catch (e) {
      debugPrint('Failed to load TTS voices: $e');
      return const [];
    }
  }

  /// Maps UI speed multiplier (`0.75x` – `1.5x`) to `flutter_tts` normalized rate.
  /// Both Android and iOS treat `0.5` as 1.0x normal speaking speed in `flutter_tts`.
  double _mapUiRateToTts(double uiRate) => (uiRate * 0.5).clamp(0.25, 0.9);

  Future<void> _configureTts({
    String? voiceName,
    String? voiceLocale,
    required double speechRate,
    required double pitch,
  }) async {
    await _ensureTtsInit();
    if (voiceLocale != null && voiceLocale.isNotEmpty) {
      await _tts.setLanguage(voiceLocale);
    }
    if (voiceName != null &&
        voiceName.isNotEmpty &&
        voiceLocale != null &&
        voiceLocale.isNotEmpty) {
      await _tts.setVoice({'name': voiceName, 'locale': voiceLocale});
    }
    await _tts.setSpeechRate(_mapUiRateToTts(speechRate));
    await _tts.setPitch(pitch.clamp(0.5, 2.0));
    await _tts.setVolume(1.0);
  }

  Future<void> previewTtsVoice({
    required String text,
    String? voiceName,
    String? voiceLocale,
    required double speechRate,
    required double pitch,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await stopPreviewAudio();
    await _tts.stop();
    await _configureTts(
      voiceName: voiceName,
      voiceLocale: voiceLocale,
      speechRate: speechRate,
      pitch: pitch,
    );
    _setTtsSpeaking(true);
    await _tts.speak(trimmed);
  }

  Future<void> stopTts() async {
    await _tts.stop();
    _setTtsSpeaking(false);
  }

  /// Synthesizes the script completely offline to a local audio file
  /// (`.wav` on Android, `.caf` on iOS) ready for FFmpeg mixing.
  Future<String?> synthesizeToFile({
    required String projectId,
    required String script,
    String? voiceName,
    String? voiceLocale,
    required double speechRate,
    required double pitch,
  }) async {
    final trimmed = script.trim();
    if (trimmed.isEmpty) return null;

    await _configureTts(
      voiceName: voiceName,
      voiceLocale: voiceLocale,
      speechRate: speechRate,
      pitch: pitch,
    );

    final audioDir = await _storageService.getAudioDirectory();
    final ext = Platform.isAndroid ? '.wav' : '.caf';
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = p.join(audioDir.path, 'tts_${projectId}_$timestamp$ext');

    final result = await _tts.synthesizeToFile(trimmed, outputPath, true);
    if (result == 1) {
      final file = File(outputPath);
      if (await file.exists() && await file.length() > 0) {
        return outputPath;
      }
    }
    return null;
  }

  // --- Microphone Recording ---

  Future<bool> hasMicPermission() async {
    return _recorder.hasPermission();
  }

  Future<bool> startMicRecording(String projectId) async {
    final granted = await _recorder.hasPermission();
    if (!granted) return false;

    await stopPreviewAudio();
    await _tts.stop();

    final audioDir = await _storageService.getAudioDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = p.join(audioDir.path, 'mic_${projectId}_$timestamp.m4a');

    const config = RecordConfig(
      encoder: AudioEncoder.aacLc,
      bitRate: 128000,
      sampleRate: 44100,
    );

    await _recorder.start(config, path: path);

    await _amplitudeSub?.cancel();
    _amplitudeSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 80))
        .listen((amp) {
          // Convert dBFS (-60..0) into normalized 0.05..1.0 bar height.
          final clamped = amp.current.clamp(-55.0, 0.0);
          final normalized = ((clamped + 55.0) / 55.0).clamp(0.05, 1.0);
          _normalizedAmpController.add(normalized);
        });

    return true;
  }

  Future<String?> stopMicRecording() async {
    await _amplitudeSub?.cancel();
    _amplitudeSub = null;
    final path = await _recorder.stop();
    if (path != null && await File(path).exists()) {
      return path;
    }
    return null;
  }

  // --- In-App Audio Playback Preview ---

  Future<void> playAudioFile(String filePath) async {
    if (!await File(filePath).exists()) return;
    await stopTts();
    await _previewPlayer.stop();
    await _previewPlayer.play(DeviceFileSource(filePath));
  }

  Future<void> playBundledTrack(BundledMusicTrack track) async {
    await stopTts();
    await _previewPlayer.stop();
    // AudioPlayers AssetSource automatically prepends `assets/`.
    final relativeAsset = track.assetPath.startsWith('assets/')
        ? track.assetPath.substring('assets/'.length)
        : track.assetPath;
    await _previewPlayer.play(AssetSource(relativeAsset));
  }

  Future<void> stopPreviewAudio() async {
    await _previewPlayer.stop();
  }

  Future<void> dispose() async {
    await _amplitudeSub?.cancel();
    await _normalizedAmpController.close();
    await _ttsSpeakingController.close();
    await _recorder.dispose();
    await _previewPlayer.dispose();
    await _tts.stop();
  }
}

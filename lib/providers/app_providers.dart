import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../models/video_project.dart';
import '../services/ai_prompt_service.dart';
import '../services/storage_service.dart';
import '../services/video_render_service.dart';
import '../services/voice_service.dart';

final storageServiceProvider = Provider<StorageService>((ref) {
  throw UnimplementedError(
    'StorageService must be overridden in ProviderScope',
  );
});

final voiceServiceProvider = Provider<VoiceService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  final service = VoiceService(storageService: storage);
  ref.onDispose(service.dispose);
  return service;
});

final videoRenderServiceProvider = Provider<VideoRenderService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return VideoRenderService(storageService: storage);
});

final aiPromptServiceProvider = Provider<AiPromptService>((ref) {
  final storage = ref.watch(storageServiceProvider);
  return AiPromptService(storageService: storage);
});

class GeminiApiKeyNotifier extends Notifier<String> {
  @override
  String build() {
    return ref.watch(storageServiceProvider).getGeminiApiKey();
  }

  Future<void> saveKey(String apiKey) async {
    await ref.read(storageServiceProvider).saveGeminiApiKey(apiKey);
    state = apiKey.trim();
  }
}

final geminiApiKeyProvider = NotifierProvider<GeminiApiKeyNotifier, String>(
  GeminiApiKeyNotifier.new,
);

final ttsVoicesProvider = FutureProvider<List<DeviceVoice>>((ref) async {
  final voiceService = ref.watch(voiceServiceProvider);
  return voiceService.getAvailableVoices();
});

// --- Projects Repository / ViewModel ---

class ProjectsNotifier extends Notifier<List<VideoProject>> {
  @override
  List<VideoProject> build() {
    final storage = ref.watch(storageServiceProvider);
    return storage.getAllProjects();
  }

  void refresh() {
    state = ref.read(storageServiceProvider).getAllProjects();
  }

  Future<void> saveProject(VideoProject project) async {
    await ref.read(storageServiceProvider).saveProject(project);
    refresh();
  }

  Future<VideoProject> duplicateProject(VideoProject source) async {
    final copy = await ref
        .read(storageServiceProvider)
        .duplicateProject(source);
    refresh();
    return copy;
  }

  Future<void> deleteProject(String id) async {
    await ref.read(storageServiceProvider).deleteProject(id);
    refresh();
  }
}

final projectsProvider = NotifierProvider<ProjectsNotifier, List<VideoProject>>(
  ProjectsNotifier.new,
);

// --- Active Brand Kit ViewModel ---

class BrandKitNotifier extends Notifier<BrandKit> {
  @override
  BrandKit build() {
    return ref.watch(storageServiceProvider).getActiveBrandKit();
  }

  Future<void> updateBrandKit(BrandKit updated) async {
    await ref.read(storageServiceProvider).saveBrandKit(updated);
    state = updated;
  }
}

final activeBrandKitProvider = NotifierProvider<BrandKitNotifier, BrandKit>(
  BrandKitNotifier.new,
);

// --- Studio Editor MVVM ViewModel ---

class StudioEditorState {
  const StudioEditorState({
    required this.project,
    this.currentStep = 0,
    this.isSynthesizing = false,
    this.isRecording = false,
    this.recordingSeconds = 0,
    this.isTtsSpeaking = false,
    this.activePreviewId,
    this.isRendering = false,
    this.renderProgress = 0.0,
    this.renderStageLabel = '',
    this.renderError,
  });

  final VideoProject project;
  final int currentStep;
  final bool isSynthesizing;
  final bool isRecording;
  final int recordingSeconds;
  final bool isTtsSpeaking;
  final String? activePreviewId;
  final bool isRendering;
  final double renderProgress;
  final String renderStageLabel;
  final String? renderError;

  StudioEditorState copyWith({
    VideoProject? project,
    int? currentStep,
    bool? isSynthesizing,
    bool? isRecording,
    int? recordingSeconds,
    bool? isTtsSpeaking,
    String? activePreviewId,
    bool clearActivePreviewId = false,
    bool? isRendering,
    double? renderProgress,
    String? renderStageLabel,
    String? renderError,
    bool clearError = false,
  }) {
    return StudioEditorState(
      project: project ?? this.project,
      currentStep: currentStep ?? this.currentStep,
      isSynthesizing: isSynthesizing ?? this.isSynthesizing,
      isRecording: isRecording ?? this.isRecording,
      recordingSeconds: recordingSeconds ?? this.recordingSeconds,
      isTtsSpeaking: isTtsSpeaking ?? this.isTtsSpeaking,
      activePreviewId: clearActivePreviewId
          ? null
          : (activePreviewId ?? this.activePreviewId),
      isRendering: isRendering ?? this.isRendering,
      renderProgress: renderProgress ?? this.renderProgress,
      renderStageLabel: renderStageLabel ?? this.renderStageLabel,
      renderError: clearError ? null : (renderError ?? this.renderError),
    );
  }
}

class StudioEditorNotifier extends Notifier<StudioEditorState> {
  static const _uuid = Uuid();
  final ImagePicker _imagePicker = ImagePicker();
  Timer? _recordTimer;
  StreamSubscription<bool>? _ttsSpeakingSub;
  StreamSubscription<PlayerState>? _playerStateSub;

  @override
  StudioEditorState build() {
    final voiceService = ref.watch(voiceServiceProvider);
    _ttsSpeakingSub?.cancel();
    _ttsSpeakingSub = voiceService.ttsSpeakingStream.listen((speaking) {
      state = state.copyWith(isTtsSpeaking: speaking);
    });
    _playerStateSub?.cancel();
    _playerStateSub = voiceService.playerStateStream.listen((playerState) {
      if (playerState == PlayerState.completed ||
          playerState == PlayerState.stopped) {
        if (state.activePreviewId != null) {
          state = state.copyWith(clearActivePreviewId: true);
        }
      }
    });

    ref.onDispose(() {
      _recordTimer?.cancel();
      _ttsSpeakingSub?.cancel();
      _playerStateSub?.cancel();
    });
    final now = DateTime.now();
    return StudioEditorState(
      project: VideoProject(
        id: _uuid.v4(),
        title: 'Untitled Reel',
        slides: const [],
        createdAt: now,
        updatedAt: now,
      ),
    );
  }

  void createNewProject({ProjectTemplate? template}) {
    final now = DateTime.now();
    final kit = ref.read(activeBrandKitProvider);

    final project = VideoProject(
      id: _uuid.v4(),
      title: template?.title ?? 'New Video Project',
      slides: const [],
      aspectRatio: template?.aspectRatio ?? kit.defaultAspectRatio,
      kenBurnsEffect: template?.kenBurnsEffect ?? KenBurnsEffect.zoomIn,
      transition: template?.transition ?? TransitionType.crossfade,
      colorPreset: template?.colorPreset ?? kit.defaultColorPreset,
      voiceover: VoiceoverConfig(
        mode: VoiceoverMode.aiTts,
        script: template?.sampleScript ?? '',
      ),
      music: MusicConfig(
        bundledTrackId: template?.defaultTrackId ?? 'soft_ambient',
      ),
      textOverlay: TextOverlayConfig(titleText: template?.sampleTitle ?? ''),
      watermarkText: kit.watermarkText,
      templateId: template?.id,
      createdAt: now,
      updatedAt: now,
    );

    state = StudioEditorState(project: project, currentStep: 0);
  }

  void loadProject(VideoProject project) {
    state = StudioEditorState(project: project, currentStep: 0);
  }

  void setStep(int step) {
    HapticFeedback.selectionClick();
    state = state.copyWith(currentStep: step.clamp(0, 3));
  }

  Future<void> _commitProject(VideoProject updated) async {
    final stamped = updated.copyWith(updatedAt: DateTime.now());
    state = state.copyWith(project: stamped);
    if (stamped.slides.isNotEmpty || stamped.voiceover.script.isNotEmpty) {
      await ref.read(projectsProvider.notifier).saveProject(stamped);
    }
  }

  Future<void> updateTitle(String title) async {
    await _commitProject(state.project.copyWith(title: title));
  }

  // --- Step 1: Media & Aspect Ratio ---

  Future<int> pickImagesFromGallery() async {
    final picked = await _imagePicker.pickMultiImage(
      imageQuality: 92,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (picked.isEmpty) return 0;

    final storage = ref.read(storageServiceProvider);
    final newSlides = <SlideItem>[];
    for (final file in picked) {
      final persistedPath = await storage.persistImageFile(
        file.path,
        state.project.id,
      );
      newSlides.add(
        SlideItem(
          id: _uuid.v4(),
          imagePath: persistedPath,
          durationSeconds: 3.5,
        ),
      );
    }

    HapticFeedback.mediumImpact();
    await _commitProject(
      state.project.copyWith(slides: [...state.project.slides, ...newSlides]),
    );
    return newSlides.length;
  }

  /// Generates unique AI scenes & narration script from a text prompt
  /// via Gemini API, populating slides + voiceover script locally.
  Future<void> generateAiStoryboard({
    required String prompt,
    required AspectRatioPreset aspectRatio,
    required int sceneCount,
    required String apiKey,
    required void Function(String status, double progress) onProgress,
  }) async {
    await ref.read(geminiApiKeyProvider.notifier).saveKey(apiKey);

    final storyboard = await ref
        .read(aiPromptServiceProvider)
        .generateStoryboard(
          prompt: prompt,
          projectId: state.project.id,
          aspectRatio: aspectRatio,
          sceneCount: sceneCount,
          apiKey: apiKey,
          onProgress: onProgress,
        );

    final aiSlides = storyboard.imagePaths
        .map(
          (path) => SlideItem(
            id: _uuid.v4(),
            imagePath: path,
            durationSeconds: 3.5,
          ),
        )
        .toList();

    HapticFeedback.heavyImpact();
    await _commitProject(
      state.project.copyWith(
        title: storyboard.title,
        aspectRatio: aspectRatio,
        slides: [...state.project.slides, ...aiSlides],
        voiceover: state.project.voiceover.copyWith(
          mode: VoiceoverMode.aiTts,
          script: storyboard.script,
          clearSynthesized: true,
        ),
        textOverlay: state.project.textOverlay.copyWith(
          titleText: storyboard.title,
          showAutoCaptions: true,
        ),
      ),
    );
  }

  Future<void> reorderSlides(int oldIndex, int newIndex) async {
    final list = [...state.project.slides];
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    HapticFeedback.lightImpact();
    await _commitProject(state.project.copyWith(slides: list));
  }

  Future<void> updateSlideDuration(String slideId, double seconds) async {
    final updated = state.project.slides
        .map((s) => s.id == slideId ? s.copyWith(durationSeconds: seconds) : s)
        .toList();
    await _commitProject(state.project.copyWith(slides: updated));
  }

  Future<void> removeSlide(String slideId) async {
    HapticFeedback.mediumImpact();
    final updated = state.project.slides.where((s) => s.id != slideId).toList();
    await _commitProject(state.project.copyWith(slides: updated));
  }

  Future<void> setAspectRatio(AspectRatioPreset ratio) async {
    HapticFeedback.selectionClick();
    await _commitProject(state.project.copyWith(aspectRatio: ratio));
  }

  Future<void> setBlurredBackgroundFill(bool enabled) async {
    HapticFeedback.selectionClick();
    await _commitProject(
      state.project.copyWith(blurredBackgroundFill: enabled),
    );
  }

  // --- Step 2: Motion, Transitions & Color ---

  Future<void> setKenBurnsEffect(KenBurnsEffect effect) async {
    HapticFeedback.selectionClick();
    await _commitProject(state.project.copyWith(kenBurnsEffect: effect));
  }

  Future<void> setTransition(TransitionType transition) async {
    HapticFeedback.selectionClick();
    await _commitProject(state.project.copyWith(transition: transition));
  }

  Future<void> setColorPreset(ColorPreset preset) async {
    HapticFeedback.selectionClick();
    await _commitProject(state.project.copyWith(colorPreset: preset));
  }

  // --- Step 3: Voiceover & Audio Studio ---

  Future<void> updateVoiceover(VoiceoverConfig config) async {
    await _commitProject(state.project.copyWith(voiceover: config));
  }

  Future<void> previewTtsVoice() async {
    final voiceService = ref.read(voiceServiceProvider);
    if (state.isTtsSpeaking || voiceService.isTtsSpeaking) {
      await voiceService.stopTts();
      state = state.copyWith(isTtsSpeaking: false);
      return;
    }

    final vo = state.project.voiceover;
    final sample = vo.script.trim().isNotEmpty
        ? vo.script.trim()
        : 'Welcome to ReelCraft Studio. Your story sounds great.';
    state = state.copyWith(isTtsSpeaking: true, clearActivePreviewId: true);
    await voiceService.previewTtsVoice(
      text: sample,
      voiceName: vo.voiceName,
      voiceLocale: vo.voiceLocale,
      speechRate: vo.speechRate,
      pitch: vo.pitch,
    );
  }

  Future<bool> synthesizeTtsToProject() async {
    final vo = state.project.voiceover;
    if (vo.script.trim().isEmpty) return false;

    state = state.copyWith(isSynthesizing: true);
    try {
      final path = await ref
          .read(voiceServiceProvider)
          .synthesizeToFile(
            projectId: state.project.id,
            script: vo.script,
            voiceName: vo.voiceName,
            voiceLocale: vo.voiceLocale,
            speechRate: vo.speechRate,
            pitch: vo.pitch,
          );
      if (path != null) {
        await _commitProject(
          state.project.copyWith(
            voiceover: vo.copyWith(
              mode: VoiceoverMode.aiTts,
              synthesizedAudioPath: path,
            ),
          ),
        );
        return true;
      }
      return false;
    } finally {
      state = state.copyWith(isSynthesizing: false);
    }
  }

  Future<bool> startMicRecording() async {
    final started = await ref
        .read(voiceServiceProvider)
        .startMicRecording(state.project.id);
    if (!started) return false;

    HapticFeedback.heavyImpact();
    _recordTimer?.cancel();
    state = state.copyWith(isRecording: true, recordingSeconds: 0);
    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(recordingSeconds: state.recordingSeconds + 1);
    });
    return true;
  }

  Future<void> stopMicRecording() async {
    _recordTimer?.cancel();
    _recordTimer = null;
    final path = await ref.read(voiceServiceProvider).stopMicRecording();
    HapticFeedback.mediumImpact();
    state = state.copyWith(isRecording: false);
    if (path != null) {
      await _commitProject(
        state.project.copyWith(
          voiceover: state.project.voiceover.copyWith(
            mode: VoiceoverMode.microphone,
            recordedAudioPath: path,
          ),
        ),
      );
    }
  }

  Future<void> playVoiceoverFile(String path) async {
    final voiceService = ref.read(voiceServiceProvider);
    if (state.activePreviewId == path) {
      await voiceService.stopPreviewAudio();
      state = state.copyWith(clearActivePreviewId: true);
      return;
    }
    state = state.copyWith(activePreviewId: path, isTtsSpeaking: false);
    await voiceService.playAudioFile(path);
  }

  Future<void> playBundledMusic(BundledMusicTrack track) async {
    final voiceService = ref.read(voiceServiceProvider);
    if (state.activePreviewId == track.id) {
      await voiceService.stopPreviewAudio();
      state = state.copyWith(clearActivePreviewId: true);
      return;
    }
    state = state.copyWith(activePreviewId: track.id, isTtsSpeaking: false);
    await voiceService.playBundledTrack(track);
  }

  Future<void> stopAudioPreview() async {
    await ref.read(voiceServiceProvider).stopPreviewAudio();
    await ref.read(voiceServiceProvider).stopTts();
    state = state.copyWith(isTtsSpeaking: false, clearActivePreviewId: true);
  }

  Future<void> updateMusic(MusicConfig music) async {
    await _commitProject(state.project.copyWith(music: music));
  }

  Future<bool> pickCustomMusicFile() async {
    final file = await FilePicker.pickFile(type: FileType.audio);
    final path = file?.path;
    if (path == null) return false;

    await _commitProject(
      state.project.copyWith(
        music: state.project.music.copyWith(
          customAudioPath: path,
          clearBundled: true,
        ),
      ),
    );
    return true;
  }

  // --- Step 4: Captions & Text Overlays ---

  Future<void> updateTextOverlay(TextOverlayConfig overlay) async {
    await _commitProject(state.project.copyWith(textOverlay: overlay));
  }

  // --- Export & Real-Time Rendering ---

  Future<void> setExportResolution(ExportResolution resolution) async {
    await _commitProject(state.project.copyWith(exportResolution: resolution));
  }

  Future<void> setIncludeWatermark(bool include) async {
    await _commitProject(state.project.copyWith(includeWatermark: include));
  }

  /// Auto-synthesizes AI voiceover if user wrote a script in AI mode without
  /// pressing "Generate Voice", then runs FFmpeg rendering with live progress.
  Future<String?> renderProjectVideo() async {
    state = state.copyWith(
      isRendering: true,
      renderProgress: 0.02,
      renderStageLabel: 'Preparing studio pipeline...',
      clearError: true,
    );

    try {
      await stopAudioPreview();

      var activeProject = state.project;
      if (activeProject.voiceover.mode == VoiceoverMode.aiTts &&
          activeProject.voiceover.script.trim().isNotEmpty &&
          activeProject.voiceover.synthesizedAudioPath == null) {
        state = state.copyWith(
          renderProgress: 0.05,
          renderStageLabel: 'Generating offline AI voiceover...',
        );
        final synthesized = await synthesizeTtsToProject();
        if (synthesized) {
          activeProject = state.project;
        }
      }

      final renderService = ref.read(videoRenderServiceProvider);
      final outputPath = await renderService.renderProject(
        project: activeProject,
        onProgress: (progress) {
          state = state.copyWith(
            renderProgress: progress.progress,
            renderStageLabel: progress.stageLabel,
          );
        },
      );

      final finalized = state.project.copyWith(
        exportedVideoPath: outputPath,
        updatedAt: DateTime.now(),
      );
      state = state.copyWith(
        project: finalized,
        isRendering: false,
        renderProgress: 1.0,
        renderStageLabel: 'Render complete!',
      );
      await ref.read(projectsProvider.notifier).saveProject(finalized);
      return outputPath;
    } catch (e) {
      state = state.copyWith(isRendering: false, renderError: e.toString());
      return null;
    }
  }

  Future<void> cancelActiveRender() async {
    await ref.read(videoRenderServiceProvider).cancelActiveRender();
    state = state.copyWith(
      isRendering: false,
      renderProgress: 0,
      renderStageLabel: '',
    );
  }
}

final studioEditorProvider =
    NotifierProvider<StudioEditorNotifier, StudioEditorState>(
      StudioEditorNotifier.new,
    );

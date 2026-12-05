import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../models/video_project.dart';
import '../providers/app_providers.dart';
import '../services/voice_service.dart';
import '../theme/app_theme.dart';
import '../widgets/aspect_ratio_preview.dart';
import '../widgets/waveform_visualizer.dart';
import 'ai_prompt_sheet.dart';

// ============================================================================
// STEP 1: SMART MEDIA & ASPECT RATIO SELECTOR
// ============================================================================

class MediaStepPanel extends ConsumerWidget {
  const MediaStepPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(studioEditorProvider);
    final notifier = ref.read(studioEditorProvider.notifier);
    final project = editor.project;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Aspect Ratio Presets Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Aspect Ratio',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Row(
                children: AspectRatioPreset.values.map((preset) {
                  final selected = project.aspectRatio == preset;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: preset != AspectRatioPreset.square1x1 ? 8 : 0,
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => notifier.setAspectRatio(preset),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.primaryTint
                                : AppTheme.surfaceMuted,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.primary
                                  : AppTheme.border,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Text(
                                preset.label,
                                style: TextStyle(
                                  color: selected
                                      ? AppTheme.primary
                                      : AppTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                preset.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(
                                  context,
                                ).textTheme.bodyMedium?.copyWith(fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auto Blurred Background Fill',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Replaces black bars with soft FFmpeg boxblur backdrop',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: project.blurredBackgroundFill,
                    onChanged: notifier.setBlurredBackgroundFill,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // Timeline Media Header + Add Photos / AI Generate CTAs
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Scene Timeline',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    'Drag handles to reorder • Adjust duration',
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Generate scenes from AI prompt',
              onPressed: () {
                showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => const AiPromptSheet(createFreshProject: false),
                );
              },
              style: IconButton.styleFrom(
                foregroundColor: AppTheme.primary,
                side: const BorderSide(color: AppTheme.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 19),
            ),
            const SizedBox(width: 6),
            FilledButton.icon(
              onPressed: notifier.pickImagesFromGallery,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
              label: const Text('Add Photos'),
            ),
          ],
        ),
        const SizedBox(height: 12),

        if (project.slides.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 20),
            decoration: AppTheme.cardDecoration,
            child: Column(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryTint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.collections_outlined,
                    color: AppTheme.primary,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Select images to begin',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick multiple photos from your gallery. Everything stays 100% private on your phone.',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: notifier.pickImagesFromGallery,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Choose Photos from Gallery'),
                ),
              ],
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: project.slides.length,
            onReorderItem: notifier.reorderSlides,
            proxyDecorator: (child, index, animation) => Material(
              elevation: 4,
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: child,
            ),
            itemBuilder: (context, index) {
              final slide = project.slides[index];
              final fileExists = File(slide.imagePath).existsSync();
              return Container(
                key: ValueKey(slide.id),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: AppTheme.cardDecoration,
                child: Row(
                  children: [
                    const Icon(
                      Icons.drag_indicator_rounded,
                      color: AppTheme.textMuted,
                    ),
                    const SizedBox(width: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: SizedBox(
                        width: 60,
                        height: 60,
                        child: fileExists
                            ? Image.file(
                                File(slide.imagePath),
                                fit: BoxFit.cover,
                              )
                            : Container(
                                color: AppTheme.surfaceMuted,
                                child: const Icon(Icons.broken_image_outlined),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Scene ${index + 1}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryTint,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${slide.durationSeconds.toStringAsFixed(1)}s',
                                  style: const TextStyle(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Slider(
                            value: slide.durationSeconds.clamp(1.5, 10.0),
                            min: 1.5,
                            max: 10.0,
                            divisions: 17,
                            onChanged: (val) =>
                                notifier.updateSlideDuration(slide.id, val),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => notifier.removeSlide(slide.id),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

// ============================================================================
// STEP 2: MOTION, TRANSITIONS & COLOR GRADING
// ============================================================================

class MotionColorStepPanel extends ConsumerWidget {
  const MotionColorStepPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(studioEditorProvider).project;
    final notifier = ref.read(studioEditorProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AspectRatioPreview(project: project, maxHeight: 200),
        const SizedBox(height: 18),

        // Ken Burns Effect
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ken Burns Motion (zoompan)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Subtle camera movement on static photos',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: KenBurnsEffect.values.map((effect) {
                  final selected = project.kenBurnsEffect == effect;
                  return ChoiceChip(
                    label: Text(effect.label),
                    selected: selected,
                    selectedColor: AppTheme.primaryTint,
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.primary : AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => notifier.setKenBurnsEffect(effect),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Scene Transitions
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Scene Transition (xfade)',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Applied smoothly between consecutive slides',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: TransitionType.values.map((t) {
                  final selected = project.transition == t;
                  return ChoiceChip(
                    label: Text(t.label),
                    selected: selected,
                    selectedColor: AppTheme.primaryTint,
                    labelStyle: TextStyle(
                      color: selected ? AppTheme.primary : AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => notifier.setTransition(t),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Color Presets
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Color Grading Preset',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.35,
                children: ColorPreset.values.map((preset) {
                  final selected = project.colorPreset == preset;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => notifier.setColorPreset(preset),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryTint
                            : AppTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? AppTheme.primary : AppTheme.border,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: preset.swatchColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppTheme.border),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              preset.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selected
                                    ? AppTheme.primary
                                    : AppTheme.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// STEP 3: DUAL VOICEOVER & SMART AUDIO STUDIO
// ============================================================================

class AudioVoiceoverStepPanel extends ConsumerStatefulWidget {
  const AudioVoiceoverStepPanel({super.key});

  @override
  ConsumerState<AudioVoiceoverStepPanel> createState() =>
      _AudioVoiceoverStepPanelState();
}

class _AudioVoiceoverStepPanelState
    extends ConsumerState<AudioVoiceoverStepPanel> {
  late final TextEditingController _scriptController;

  @override
  void initState() {
    super.initState();
    final script = ref.read(studioEditorProvider).project.voiceover.script;
    _scriptController = TextEditingController(text: script);
  }

  @override
  void dispose() {
    _scriptController.dispose();
    super.dispose();
  }

  void _showVoicePickerSheet(List<DeviceVoice> voices, VoiceoverConfig vo) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
            child: Row(
              children: [
                Text(
                  'Offline Device Voices',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: voices.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No offline voices reported by OS. Default device voice will be used.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: voices.length,
                    itemBuilder: (_, index) {
                      final voice = voices[index];
                      final selected =
                          vo.voiceName == voice.name &&
                          vo.voiceLocale == voice.locale;
                      return ListTile(
                        title: Text(voice.displayLabel),
                        subtitle: Text(voice.locale),
                        trailing: selected
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.primary,
                              )
                            : null,
                        onTap: () {
                          ref
                              .read(studioEditorProvider.notifier)
                              .updateVoiceover(
                                vo.copyWith(
                                  voiceName: voice.name,
                                  voiceLocale: voice.locale,
                                  clearSynthesized: true,
                                ),
                              );
                          Navigator.of(ctx).pop();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  String _formatSeconds(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(studioEditorProvider);
    final notifier = ref.read(studioEditorProvider.notifier);
    final project = editor.project;
    final vo = project.voiceover;
    final music = project.music;
    final voicesAsync = ref.watch(ttsVoicesProvider);
    final voiceService = ref.watch(voiceServiceProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        // Dual Mode Selector (Tab 1: AI Voice | Tab 2: Record Voice | Off)
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppTheme.surfaceMuted,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: [
              _VoiceTabButton(
                label: 'AI Voice',
                icon: Icons.record_voice_over_outlined,
                selected: vo.mode == VoiceoverMode.aiTts,
                onTap: () => notifier.updateVoiceover(
                  vo.copyWith(mode: VoiceoverMode.aiTts),
                ),
              ),
              _VoiceTabButton(
                label: 'Record Mic',
                icon: Icons.mic_none_rounded,
                selected: vo.mode == VoiceoverMode.microphone,
                onTap: () => notifier.updateVoiceover(
                  vo.copyWith(mode: VoiceoverMode.microphone),
                ),
              ),
              _VoiceTabButton(
                label: 'Mute VO',
                icon: Icons.volume_off_outlined,
                selected: vo.mode == VoiceoverMode.none,
                onTap: () => notifier.updateVoiceover(
                  vo.copyWith(mode: VoiceoverMode.none),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Tab 1: Offline AI Voiceover
        if (vo.mode == VoiceoverMode.aiTts)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Voiceover Script',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _scriptController,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'Write your narration script here. Used for both offline AI speech & auto-synced captions...',
                  ),
                  onChanged: (text) {
                    notifier.updateVoiceover(
                      vo.copyWith(script: text, clearSynthesized: true),
                    );
                  },
                ),
                const SizedBox(height: 14),
                // Device voice selector
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    final voices = voicesAsync.asData?.value ?? const [];
                    _showVoicePickerSheet(voices, vo);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.spatial_audio_off_rounded,
                          size: 19,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            vo.voiceName != null
                                ? '${vo.voiceName} (${vo.voiceLocale})'
                                : 'Select Installed Device Voice (Auto)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        const Icon(Icons.keyboard_arrow_down_rounded),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // Speed slider
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Speech Speed',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${vo.speechRate.toStringAsFixed(2)}x',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: vo.speechRate.clamp(0.75, 1.5),
                  min: 0.75,
                  max: 1.5,
                  divisions: 15,
                  onChanged: (v) => notifier.updateVoiceover(
                    vo.copyWith(speechRate: v, clearSynthesized: true),
                  ),
                ),
                // Pitch slider
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Voice Pitch',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      vo.pitch.toStringAsFixed(2),
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: vo.pitch.clamp(0.7, 1.3),
                  min: 0.7,
                  max: 1.3,
                  divisions: 12,
                  onChanged: (v) => notifier.updateVoiceover(
                    vo.copyWith(pitch: v, clearSynthesized: true),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: notifier.previewTtsVoice,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          backgroundColor: editor.isTtsSpeaking
                              ? AppTheme.secondaryTint
                              : null,
                          foregroundColor: editor.isTtsSpeaking
                              ? const Color(0xFFB45309)
                              : null,
                          side: editor.isTtsSpeaking
                              ? const BorderSide(color: AppTheme.secondary)
                              : null,
                        ),
                        icon: Icon(
                          editor.isTtsSpeaking
                              ? Icons.stop_rounded
                              : Icons.volume_up_rounded,
                          size: 18,
                        ),
                        label: Text(
                          editor.isTtsSpeaking
                              ? 'Stop Preview'
                              : 'Preview Voice',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed:
                            editor.isSynthesizing || vo.script.trim().isEmpty
                            ? null
                            : () async {
                                final ok = await notifier
                                    .synthesizeTtsToProject();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Offline voiceover audio ready!'
                                            : 'Could not synthesize voiceover.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        icon: editor.isSynthesizing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                vo.synthesizedAudioPath != null
                                    ? Icons.check_circle_rounded
                                    : Icons.audio_file_outlined,
                                size: 18,
                              ),
                        label: Text(
                          vo.synthesizedAudioPath != null
                              ? 'Audio Ready'
                              : 'Generate File',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
        // Tab 2: Live Microphone Recording
        else if (vo.mode == VoiceoverMode.microphone)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppTheme.cardDecoration,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Record Your Voiceover',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: editor.isRecording
                            ? AppTheme.secondaryTint
                            : AppTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _formatSeconds(editor.recordingSeconds),
                        style: TextStyle(
                          color: editor.isRecording
                              ? const Color(0xFFB45309)
                              : AppTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                WaveformVisualizer(
                  amplitudeStream: voiceService.amplitudeStream,
                  isRecording: editor.isRecording,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () async {
                        if (editor.isRecording) {
                          await notifier.stopMicRecording();
                        } else {
                          final ok = await notifier.startMicRecording();
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Microphone permission is required to record.',
                                ),
                              ),
                            );
                          }
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          color: editor.isRecording
                              ? AppTheme.danger
                              : AppTheme.secondary,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  (editor.isRecording
                                          ? AppTheme.danger
                                          : AppTheme.secondary)
                                      .withValues(alpha: 0.35),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Icon(
                          editor.isRecording
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  editor.isRecording
                      ? 'Tap to stop recording'
                      : (vo.recordedAudioPath != null
                            ? 'Recording saved • Tap mic to re-record'
                            : 'Tap mic to start recording'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (vo.recordedAudioPath != null && !editor.isRecording) ...[
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () =>
                            notifier.playVoiceoverFile(vo.recordedAudioPath!),
                        icon: Icon(
                          editor.activePreviewId == vo.recordedAudioPath
                              ? Icons.stop_rounded
                              : Icons.play_arrow_rounded,
                          size: 18,
                        ),
                        label: Text(
                          editor.activePreviewId == vo.recordedAudioPath
                              ? 'Stop'
                              : 'Play Take',
                        ),
                      ),
                      const SizedBox(width: 10),
                      TextButton.icon(
                        onPressed: () => notifier.updateVoiceover(
                          vo.copyWith(clearRecorded: true),
                        ),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: AppTheme.danger,
                        ),
                        label: const Text(
                          'Discard',
                          style: TextStyle(color: AppTheme.danger),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

        const SizedBox(height: 16),

        // Background Music & Auto-Ducking Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Background Music',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  TextButton.icon(
                    onPressed: notifier.pickCustomMusicFile,
                    icon: const Icon(Icons.folder_open_rounded, size: 17),
                    label: const Text('Pick Audio'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Bundled royalty-free tracks
              ...BundledMusicTrack.catalog.map((track) {
                final selected =
                    music.bundledTrackId == track.id &&
                    music.customAudioPath == null;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => notifier.updateMusic(
                      music.copyWith(
                        bundledTrackId: track.id,
                        clearCustom: true,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryTint
                            : AppTheme.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? AppTheme.primary : AppTheme.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => notifier.playBundledMusic(track),
                            icon: Icon(
                              editor.activePreviewId == track.id
                                  ? Icons.stop_circle_rounded
                                  : Icons.play_circle_outline_rounded,
                              color: editor.activePreviewId == track.id
                                  ? AppTheme.secondary
                                  : selected
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${track.mood} • ${track.durationLabel}',
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),

              if (music.customAudioPath != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      tileColor: AppTheme.primaryTint,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppTheme.primary),
                      ),
                      leading: const Icon(
                        Icons.audio_file_rounded,
                        color: AppTheme.primary,
                      ),
                      title: Text(
                        p.basename(music.customAudioPath!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: const Text('Custom local audio file'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => notifier.updateMusic(
                          music.copyWith(clearCustom: true),
                        ),
                      ),
                    ),
                  ),
                ),

              // No Music option
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () {
                    notifier.stopAudioPreview();
                    notifier.updateMusic(
                      music.copyWith(clearBundled: true, clearCustom: true),
                    );
                  },
                  child: Text(
                    music.hasMusic
                        ? 'Remove Background Music'
                        : 'No Music Selected',
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                ),
              ),

              const Divider(),
              const SizedBox(height: 10),

              // Auto-ducking switch
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Smart Auto-Ducking',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Automatically dips music to 15% when voiceover speaks',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: music.autoDucking,
                    onChanged: (val) =>
                        notifier.updateMusic(music.copyWith(autoDucking: val)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Music Volume',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    '${(music.musicVolume * 100).round()}%',
                    style: const TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Slider(
                value: music.musicVolume.clamp(0.05, 1.0),
                min: 0.05,
                max: 1.0,
                onChanged: (v) =>
                    notifier.updateMusic(music.copyWith(musicVolume: v)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VoiceTabButton extends StatelessWidget {
  const _VoiceTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? AppTheme.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected ? AppTheme.cardShadow : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppTheme.primary : AppTheme.textSecondary,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? AppTheme.primary : AppTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// STEP 4: DYNAMIC TEXT OVERLAYS & CAPTIONS
// ============================================================================

class TextOverlayStepPanel extends ConsumerStatefulWidget {
  const TextOverlayStepPanel({super.key});

  @override
  ConsumerState<TextOverlayStepPanel> createState() =>
      _TextOverlayStepPanelState();
}

class _TextOverlayStepPanelState extends ConsumerState<TextOverlayStepPanel> {
  late final TextEditingController _titleOverlayController;

  static const List<int> _textColors = [
    0xFFFFFFFF, // White
    0xFF0F172A, // Deep Slate
    0xFFF59E0B, // Warm Amber
    0xFF6366F1, // Indigo
    0xFF10B981, // Emerald
    0xFFEF4444, // Coral Red
    0xFF0EA5E9, // Sky Blue
    0xFFEC4899, // Pink
  ];

  static const List<int> _backgroundColors = [
    0xFF0F172A, // Deep Slate
    0xFF000000, // Pure Black
    0xFF4F46E5, // Indigo
    0xFFD97706, // Rich Amber
    0xFF059669, // Emerald
    0xFFDC2626, // Crimson
    0xFFFFFFFF, // Pure White
  ];

  String _sizeLabel(double scale) {
    if (scale < 0.85) return 'Small';
    if (scale <= 1.15) return 'Medium';
    if (scale <= 1.38) return 'Large';
    return 'XL';
  }

  @override
  void initState() {
    super.initState();
    final overlay = ref.read(studioEditorProvider).project.textOverlay;
    _titleOverlayController = TextEditingController(text: overlay.titleText);
  }

  @override
  void dispose() {
    _titleOverlayController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = ref.watch(studioEditorProvider).project;
    final notifier = ref.read(studioEditorProvider.notifier);
    final overlay = project.textOverlay;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AspectRatioPreview(project: project, maxHeight: 205),
        const SizedBox(height: 18),

        Container(
          padding: const EdgeInsets.all(16),
          decoration: AppTheme.cardDecoration,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Title Overlay',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _titleOverlayController,
                decoration: const InputDecoration(
                  hintText: 'Optional headline burned onto video (drawtext)...',
                ),
                onChanged: (val) => notifier.updateTextOverlay(
                  overlay.copyWith(titleText: val),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auto-Synced Script Captions',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Splits your voiceover script into timed .ass subtitles',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: overlay.showAutoCaptions,
                    onChanged: (val) => notifier.updateTextOverlay(
                      overlay.copyWith(showAutoCaptions: val),
                    ),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Position Selector
              Text(
                'Overlay Position',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: TextPosition.values.map((pos) {
                  final selected = overlay.position == pos;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: pos != TextPosition.bottom ? 8 : 0,
                      ),
                      child: ChoiceChip(
                        label: Center(child: Text(pos.label)),
                        selected: selected,
                        selectedColor: AppTheme.primaryTint,
                        onSelected: (_) => notifier.updateTextOverlay(
                          overlay.copyWith(position: pos),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Font Style
              Text('Font Style', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: TextFontStyle.values.map((style) {
                  final selected = overlay.fontStyle == style;
                  return ChoiceChip(
                    label: Text(style.label),
                    selected: selected,
                    selectedColor: AppTheme.primaryTint,
                    onSelected: (_) => notifier.updateTextOverlay(
                      overlay.copyWith(fontStyle: style),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Caption & Title Size Slider
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Caption & Text Size',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${_sizeLabel(overlay.fontSizeScale)} (${overlay.fontSizeScale.toStringAsFixed(1)}x)',
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              Slider(
                value: overlay.fontSizeScale.clamp(0.7, 1.6),
                min: 0.7,
                max: 1.6,
                divisions: 9,
                onChanged: (val) => notifier.updateTextOverlay(
                  overlay.copyWith(fontSizeScale: val),
                ),
              ),
              const SizedBox(height: 8),

              // Text Color Swatches
              Text(
                'Caption & Text Color',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _textColors.map((hex) {
                  final selected = overlay.textColorValue == hex;
                  return GestureDetector(
                    onTap: () => notifier.updateTextOverlay(
                      overlay.copyWith(textColorValue: hex),
                    ),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Color(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? AppTheme.primary : AppTheme.border,
                          width: selected ? 2.8 : 1.2,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: AppTheme.primary.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                      child: selected
                          ? Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: hex == 0xFFFFFFFF
                                  ? AppTheme.textPrimary
                                  : Colors.white,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Caption Background Pill',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Solid backdrop behind captions & title for contrast',
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: overlay.hasBackgroundPill,
                    onChanged: (val) => notifier.updateTextOverlay(
                      overlay.copyWith(hasBackgroundPill: val),
                    ),
                  ),
                ],
              ),

              if (overlay.hasBackgroundPill) ...[
                const SizedBox(height: 12),
                Text(
                  'Caption Background Color',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: _backgroundColors.map((hex) {
                    final selected = overlay.backgroundColorValue == hex;
                    return GestureDetector(
                      onTap: () => notifier.updateTextOverlay(
                        overlay.copyWith(backgroundColorValue: hex),
                      ),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Color(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? AppTheme.primary
                                : AppTheme.border,
                            width: selected ? 2.8 : 1.2,
                          ),
                          boxShadow: selected
                              ? [
                                  BoxShadow(
                                    color: AppTheme.primary.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 6,
                                  ),
                                ]
                              : null,
                        ),
                        child: selected
                            ? Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: hex == 0xFFFFFFFF
                                    ? AppTheme.textPrimary
                                    : Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

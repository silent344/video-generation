import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/render_progress_dialog.dart';
import 'export_settings_sheet.dart';
import 'studio_steps.dart';
import 'video_preview_screen.dart';

/// Multi-step Studio Editor screen with smooth step navigation:
/// Step 0: Media & Aspect Ratio
/// Step 1: Motion, Transitions & Color Grading
/// Step 2: Dual Voiceover & Smart Audio Studio
/// Step 3: Dynamic Text Overlays & Captions
class StudioEditorScreen extends ConsumerStatefulWidget {
  const StudioEditorScreen({super.key});

  @override
  ConsumerState<StudioEditorScreen> createState() => _StudioEditorScreenState();
}

class _StudioEditorScreenState extends ConsumerState<StudioEditorScreen> {
  static const _stepLabels = ['Media', 'Motion', 'Audio', 'Text'];
  static const _stepIcons = [
    Icons.photo_library_outlined,
    Icons.auto_awesome_outlined,
    Icons.graphic_eq_rounded,
    Icons.text_fields_rounded,
  ];

  Future<void> _renameProjectDialog(String currentTitle) async {
    final controller = TextEditingController(text: currentTitle);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Project Title'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter project name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      await ref.read(studioEditorProvider.notifier).updateTitle(updated);
    }
  }

  Future<void> _openExportSheet() async {
    HapticFeedback.mediumImpact();
    final slides = ref.read(studioEditorProvider).project.slides;
    if (slides.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add at least one image in Step 1 first.'),
        ),
      );
      ref.read(studioEditorProvider.notifier).setStep(0);
      return;
    }

    final shouldRender = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ExportSettingsSheet(),
    );

    if (shouldRender != true || !mounted) return;
    await _runRenderFlow();
  }

  Future<void> _runRenderFlow() async {
    final notifier = ref.read(studioEditorProvider.notifier);
    final rootNavigator = Navigator.of(context, rootNavigator: true);

    var dialogVisible = true;
    showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => const RenderProgressDialog(),
    ).whenComplete(() {
      dialogVisible = false;
    });

    String? outputPath;
    try {
      outputPath = await notifier.renderProjectVideo();
    } finally {
      if (dialogVisible && rootNavigator.canPop()) {
        rootNavigator.pop();
      }
    }

    if (!mounted) return;

    final latestState = ref.read(studioEditorProvider);
    if (outputPath != null) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VideoPreviewScreen(
            videoPath: outputPath!,
            projectTitle: latestState.project.title,
          ),
        ),
      );
    } else if (latestState.renderError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(latestState.renderError!),
          backgroundColor: AppTheme.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final editor = ref.watch(studioEditorProvider);
    final notifier = ref.read(studioEditorProvider.notifier);
    final project = editor.project;
    final step = editor.currentStep;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19),
          onPressed: () {
            notifier.stopAudioPreview();
            Navigator.of(context).pop();
          },
        ),
        title: GestureDetector(
          onTap: () => _renameProjectDialog(project.title),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  project.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.primaryTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              project.slides.isEmpty
                  ? '0 scenes'
                  : '${project.slides.length} • ${project.formattedDuration}',
              style: const TextStyle(
                color: AppTheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Stepper Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            decoration: const BoxDecoration(
              color: AppTheme.background,
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: List.generate(_stepLabels.length, (i) {
                final active = i == step;
                final completed = i < step;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: i < 3 ? 6 : 0),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => notifier.setStep(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 6,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppTheme.primary
                              : completed
                              ? AppTheme.primaryTint
                              : AppTheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: active
                                ? AppTheme.primary
                                : completed
                                ? AppTheme.primary.withValues(alpha: 0.25)
                                : AppTheme.border,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              completed ? Icons.check_rounded : _stepIcons[i],
                              size: 15,
                              color: active
                                  ? Colors.white
                                  : completed
                                  ? AppTheme.primary
                                  : AppTheme.textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                _stepLabels[i],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: active
                                      ? Colors.white
                                      : completed
                                      ? AppTheme.primary
                                      : AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Active Step Body
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: switch (step) {
                0 => const MediaStepPanel(key: ValueKey('step_0')),
                1 => const MotionColorStepPanel(key: ValueKey('step_1')),
                2 => const AudioVoiceoverStepPanel(key: ValueKey('step_2')),
                _ => const TextOverlayStepPanel(key: ValueKey('step_3')),
              },
            ),
          ),

          // Sticky Studio Footer Navigation
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              border: Border(top: BorderSide(color: AppTheme.border)),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  if (step > 0) ...[
                    SizedBox(
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => notifier.setStep(step - 1),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textPrimary,
                          side: const BorderSide(color: AppTheme.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                        ),
                        child: const Text(
                          'Back',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: step < 3
                        ? GradientButton(
                            label: 'Continue to ${_stepLabels[step + 1]}',
                            icon: Icons.arrow_forward_rounded,
                            onPressed: () => notifier.setStep(step + 1),
                          )
                        : GradientButton(
                            label: 'Export Video',
                            icon: Icons.rocket_launch_rounded,
                            onPressed: _openExportSheet,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

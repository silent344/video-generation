import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../models/video_project.dart';
import '../theme/app_theme.dart';

/// Live interactive studio preview card simulating target aspect ratio,
/// auto-blurred background fill, color grading preset, and text/caption overlay.
class AspectRatioPreview extends StatelessWidget {
  const AspectRatioPreview({
    super.key,
    required this.project,
    this.maxHeight = 220,
  });

  final VideoProject project;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final hasImage =
        project.slides.isNotEmpty &&
        File(project.slides.first.imagePath).existsSync();

    final colorOverlay = switch (project.colorPreset) {
      ColorPreset.natural => Colors.transparent,
      ColorPreset.warmCinematic => const Color(
        0xFFF59E0B,
      ).withValues(alpha: 0.10),
      ColorPreset.crispTech => const Color(0xFF4F46E5).withValues(alpha: 0.08),
      ColorPreset.softVintage => const Color(
        0xFFA855F7,
      ).withValues(alpha: 0.08),
    };

    final overlay = project.textOverlay;
    final previewText = overlay.titleText.trim().isNotEmpty
        ? overlay.titleText.trim()
        : (overlay.showAutoCaptions &&
                  project.voiceover.script.trim().isNotEmpty
              ? project.voiceover.script.trim()
              : null);

    final alignment = switch (overlay.position) {
      TextPosition.top => Alignment.topCenter,
      TextPosition.center => Alignment.center,
      TextPosition.bottom => Alignment.bottomCenter,
    };

    return Container(
      height: maxHeight,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppTheme.border),
      ),
      child: Center(
        child: AspectRatio(
          aspectRatio: project.aspectRatio.ratio,
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (hasImage) ...[
                  if (project.blurredBackgroundFill)
                    ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                      child: Image.file(
                        File(project.slides.first.imagePath),
                        fit: BoxFit.cover,
                      ),
                    ),
                  Image.file(
                    File(project.slides.first.imagePath),
                    fit: BoxFit.contain,
                  ),
                ] else
                  const Center(
                    child: Icon(
                      Icons.add_photo_alternate_outlined,
                      color: Colors.white54,
                      size: 32,
                    ),
                  ),
                // Color preset simulation tint
                Container(color: colorOverlay),
                // Live text overlay preview
                if (previewText != null)
                  Align(
                    alignment: alignment,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Container(
                        padding: overlay.hasBackgroundPill
                            ? const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              )
                            : EdgeInsets.zero,
                        decoration: overlay.hasBackgroundPill
                            ? BoxDecoration(
                                color: overlay.backgroundColor.withValues(
                                  alpha: 0.78,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              )
                            : null,
                        child: Text(
                          previewText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: overlay.textColor,
                            fontSize: 12 * overlay.fontSizeScale,
                            fontWeight: FontWeight.w700,
                            fontFamily: switch (overlay.fontStyle) {
                              TextFontStyle.modernBold => null,
                              TextFontStyle.editorialSerif => 'serif',
                              TextFontStyle.cleanMono => 'monospace',
                            },
                            shadows: overlay.hasBackgroundPill
                                ? null
                                : const [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 4,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                          ),
                        ),
                      ),
                    ),
                  ),
                // Subtle Ken Burns badge
                if (project.kenBurnsEffect != KenBurnsEffect.none)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.motion_photos_on_rounded,
                            size: 11,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            project.kenBurnsEffect.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

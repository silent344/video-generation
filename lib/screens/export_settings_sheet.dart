import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/video_project.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Bottom sheet configuring resolution (720p Fast vs 1080p Full HD) and watermark,
/// then triggering real-time local FFmpeg rendering.
class ExportSettingsSheet extends ConsumerWidget {
  const ExportSettingsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.watch(studioEditorProvider);
    final notifier = ref.read(studioEditorProvider.notifier);
    final project = editor.project;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Export Video',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Processed 100% locally on your device CPU with FFmpeg.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),

          // Summary chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryPill(
                icon: Icons.photo_library_outlined,
                label: '${project.slides.length} scenes',
              ),
              _SummaryPill(
                icon: Icons.timer_outlined,
                label: project.formattedDuration,
              ),
              _SummaryPill(
                icon: Icons.aspect_ratio_rounded,
                label: project.aspectRatio.label,
              ),
              _SummaryPill(
                icon: Icons.palette_outlined,
                label: project.colorPreset.label,
              ),
            ],
          ),
          const SizedBox(height: 20),

          Text(
            'Output Resolution',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: ExportResolution.values.map((res) {
              final selected = project.exportResolution == res;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: res == ExportResolution.hd720p ? 8 : 0,
                    left: res == ExportResolution.fullHd1080p ? 8 : 0,
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => notifier.setExportResolution(res),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: selected
                            ? AppTheme.primaryTint
                            : AppTheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? AppTheme.primary : AppTheme.border,
                          width: selected ? 1.6 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                res.label,
                                style: TextStyle(
                                  color: selected
                                      ? AppTheme.primary
                                      : AppTheme.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const Spacer(),
                              if (selected)
                                const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppTheme.primary,
                                  size: 18,
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            res.description,
                            style: Theme.of(
                              context,
                            ).textTheme.bodyMedium?.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Optional Watermark Toggle
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.verified_outlined,
                  size: 20,
                  color: AppTheme.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Include Brand Watermark',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        project.watermarkText,
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: project.includeWatermark,
                  onChanged: notifier.setIncludeWatermark,
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          GradientButton(
            label: 'Render HD Video',
            icon: Icons.movie_filter_rounded,
            onPressed: project.slides.isEmpty
                ? null
                : () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.textSecondary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

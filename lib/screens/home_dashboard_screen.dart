import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/video_project.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';
import '../widgets/project_card.dart';
import 'ai_prompt_sheet.dart';
import 'studio_editor_screen.dart';
import 'video_preview_screen.dart';

/// Home Dashboard displaying Hero "Create New Video", Quick-Start Templates,
/// and the locally persisted "My Projects" grid from Hive CE.
class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    final brandKit = ref.watch(activeBrandKitProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_motion_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ReelCraft Studio',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: AppTheme.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '100% Offline • On-Device FFmpeg',
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontSize: 12.5),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Brand Kit Defaults',
                      onPressed: () =>
                          _showBrandKitSheet(context, ref, brandKit),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.surface,
                        side: const BorderSide(color: AppTheme.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.tune_rounded, size: 20),
                    ),
                  ],
                ),
              ),
            ),

            // Hero Create Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: AppTheme.cardDecoration.copyWith(
                    gradient: LinearGradient(
                      colors: [
                        AppTheme.surface,
                        AppTheme.primaryTint.withValues(alpha: 0.45),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryTint,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.bolt_rounded,
                              size: 14,
                              color: AppTheme.secondary,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'ZERO CLOUD • ZERO SUBSCRIPTION',
                              style: TextStyle(
                                color: Color(0xFFB45309),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Turn photos & scripts into studio-grade social videos',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Ken Burns motion, blurred backdrops, offline AI & mic voiceovers, and crisp 1080p export.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        label: 'Create New Video',
                        icon: Icons.add_rounded,
                        onPressed: () => _openNewProject(context, ref),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: () => _openAiPromptFlow(context),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppTheme.surface,
                            foregroundColor: AppTheme.primary,
                            side: const BorderSide(color: AppTheme.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Generate from AI Prompt',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Quick-start Templates Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'Quick-Start Templates',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),

            // Quick-start Templates Horizontal List
            SliverToBoxAdapter(
              child: SizedBox(
                height: 122,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  scrollDirection: Axis.horizontal,
                  itemCount: ProjectTemplate.templates.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final tpl = ProjectTemplate.templates[index];
                    return SizedBox(
                      width: 164,
                      child: Container(
                        decoration: AppTheme.cardDecoration,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () =>
                              _openNewProject(context, ref, template: tpl),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: tpl.badgeColor.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    tpl.icon,
                                    color: tpl.badgeColor,
                                    size: 20,
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      tpl.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleSmall,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      tpl.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(fontSize: 11.5),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // My Projects Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'My Projects',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      '${projects.length} saved locally',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),

            // My Projects Grid or Empty State
            if (projects.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 34,
                    ),
                    decoration: AppTheme.cardDecoration,
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppTheme.primaryTint,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.video_library_outlined,
                            color: AppTheme.primary,
                            size: 28,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No saved drafts yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Pick a template above or tap Create New Video to build your first offline reel.',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 230,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.78,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final project = projects[index];
                    return ProjectCard(
                      project: project,
                      onTap: () => _openExistingProject(context, ref, project),
                      onDuplicate: () async {
                        HapticFeedback.lightImpact();
                        await ref
                            .read(projectsProvider.notifier)
                            .duplicateProject(project);
                      },
                      onDelete: () => _confirmDelete(context, ref, project),
                      onPreviewExported:
                          project.exportedVideoPath != null &&
                              File(project.exportedVideoPath!).existsSync()
                          ? () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => VideoPreviewScreen(
                                    videoPath: project.exportedVideoPath!,
                                    projectTitle: project.title,
                                  ),
                                ),
                              );
                            }
                          : null,
                    );
                  }, childCount: projects.length),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openNewProject(
    BuildContext context,
    WidgetRef ref, {
    ProjectTemplate? template,
  }) {
    HapticFeedback.lightImpact();
    ref
        .read(studioEditorProvider.notifier)
        .createNewProject(template: template);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StudioEditorScreen()));
  }

  Future<void> _openAiPromptFlow(BuildContext context) async {
    HapticFeedback.lightImpact();
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const AiPromptSheet(createFreshProject: true),
    );
    if (created == true && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const StudioEditorScreen()),
      );
    }
  }

  void _openExistingProject(
    BuildContext context,
    WidgetRef ref,
    VideoProject project,
  ) {
    HapticFeedback.selectionClick();
    ref.read(studioEditorProvider.notifier).loadProject(project);
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StudioEditorScreen()));
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    VideoProject project,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        title: const Text('Delete Project?'),
        content: Text(
          'Remove "${project.title}" from local storage? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(projectsProvider.notifier).deleteProject(project.id);
    }
  }

  void _showBrandKitSheet(
    BuildContext context,
    WidgetRef ref,
    BrandKit currentKit,
  ) {
    final controller = TextEditingController(text: currentKit.watermarkText);
    var ratio = currentKit.defaultAspectRatio;
    var colorPreset = currentKit.defaultColorPreset;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Local Brand Kit',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Saved locally in Hive CE for new projects.',
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'Default Watermark Text',
                  hintText: 'e.g. @yourhandle',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Default Aspect Ratio',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: AspectRatioPreset.values.map((r) {
                  final selected = r == ratio;
                  return ChoiceChip(
                    label: Text('${r.label} (${r.subtitle})'),
                    selected: selected,
                    onSelected: (_) => setModalState(() => ratio = r),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'Default Color Preset',
                style: Theme.of(ctx).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ColorPreset.values.map((c) {
                  final selected = c == colorPreset;
                  return ChoiceChip(
                    label: Text(c.label),
                    selected: selected,
                    onSelected: (_) => setModalState(() => colorPreset = c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              GradientButton(
                label: 'Save Brand Kit',
                onPressed: () async {
                  await ref
                      .read(activeBrandKitProvider.notifier)
                      .updateBrandKit(
                        currentKit.copyWith(
                          watermarkText: controller.text.trim().isEmpty
                              ? 'Made with ReelCraft'
                              : controller.text.trim(),
                          defaultAspectRatio: ratio,
                          defaultColorPreset: colorPreset,
                        ),
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

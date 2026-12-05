import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/video_project.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Bottom sheet allowing users to generate unique AI scene images + narration script
/// directly from a text prompt using their Gemini API key (Google AI Studio free tier / BYOK).
class AiPromptSheet extends ConsumerStatefulWidget {
  const AiPromptSheet({
    super.key,
    this.createFreshProject = true,
  });

  final bool createFreshProject;

  @override
  ConsumerState<AiPromptSheet> createState() => _AiPromptSheetState();
}

class _AiPromptSheetState extends ConsumerState<AiPromptSheet> {
  late final TextEditingController _promptController;
  late final TextEditingController _apiKeyController;

  late AspectRatioPreset _aspectRatio;
  int _sceneCount = 4;
  bool _showKeyField = false;
  bool _obscureKey = true;
  bool _isGenerating = false;
  double _progress = 0;
  String _statusText = '';
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _promptController = TextEditingController();
    final savedKey = ref.read(geminiApiKeyProvider);
    _apiKeyController = TextEditingController(text: savedKey);
    _showKeyField = savedKey.isEmpty;
    _aspectRatio = widget.createFreshProject
        ? ref.read(activeBrandKitProvider).defaultAspectRatio
        : ref.read(studioEditorProvider).project.aspectRatio;
  }

  @override
  void dispose() {
    _promptController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    HapticFeedback.mediumImpact();
    final prompt = _promptController.text.trim();
    final apiKey = _apiKeyController.text.trim();

    if (prompt.isEmpty) {
      setState(() => _errorText = 'Please describe the video you want to create.');
      return;
    }
    if (apiKey.isEmpty) {
      setState(() {
        _showKeyField = true;
        _errorText =
            'Paste a Gemini API key from aistudio.google.com (free tier supported).';
      });
      return;
    }

    setState(() {
      _isGenerating = true;
      _progress = 0.05;
      _statusText = 'Connecting to Gemini AI...';
      _errorText = null;
    });

    try {
      final notifier = ref.read(studioEditorProvider.notifier);
      if (widget.createFreshProject) {
        notifier.createNewProject();
      }

      await notifier.generateAiStoryboard(
        prompt: prompt,
        aspectRatio: _aspectRatio,
        sceneCount: _sceneCount,
        apiKey: apiKey,
        onProgress: (status, progress) {
          if (!mounted) return;
          setState(() {
            _statusText = status;
            _progress = progress;
          });
        },
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isGenerating = false;
          _errorText = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isGenerating,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          24 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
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
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppTheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AI Prompt to Video',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          'Generates unique scenes & script, then renders locally',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (!_isGenerating)
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              const SizedBox(height: 16),

              TextField(
                controller: _promptController,
                enabled: !_isGenerating,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Describe your video idea',
                  hintText:
                      'e.g. A calm morning coffee ritual in Tokyo, warm sunlight and cozy minimalist vibes',
                ),
              ),
              const SizedBox(height: 14),

              // Scene Count & Aspect Ratio
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Scenes',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [3, 4, 5].map((count) {
                            final selected = _sceneCount == count;
                            return ChoiceChip(
                              label: Text('$count'),
                              selected: selected,
                              selectedColor: AppTheme.primaryTint,
                              onSelected: _isGenerating
                                  ? null
                                  : (_) => setState(() => _sceneCount = count),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aspect Ratio',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: AspectRatioPreset.values.map((r) {
                            final selected = _aspectRatio == r;
                            return ChoiceChip(
                              label: Text(r.label),
                              selected: selected,
                              selectedColor: AppTheme.primaryTint,
                              onSelected: _isGenerating
                                  ? null
                                  : (_) => setState(() => _aspectRatio = r),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // API Key toggle & input
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Gemini API Key (Saved Locally)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  TextButton(
                    onPressed: _isGenerating
                        ? null
                        : () => setState(() => _showKeyField = !_showKeyField),
                    child: Text(_showKeyField ? 'Hide' : 'Edit Key'),
                  ),
                ],
              ),
              if (_showKeyField) ...[
                TextField(
                  controller: _apiKeyController,
                  enabled: !_isGenerating,
                  obscureText: _obscureKey,
                  decoration: InputDecoration(
                    hintText: 'AIza...',
                    helperText:
                        'Get a free-tier key at aistudio.google.com (stored only on your phone)',
                    helperMaxLines: 2,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                      icon: Icon(
                        _obscureKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (_errorText != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.dangerTint,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppTheme.danger.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: AppTheme.danger,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],

              if (_isGenerating) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: _progress.clamp(0.05, 1.0),
                    minHeight: 8,
                    backgroundColor: AppTheme.primaryTint,
                    valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _statusText,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
              ],

              GradientButton(
                label: _isGenerating
                    ? 'Generating AI Scenes...'
                    : 'Generate Scenes & Script',
                icon: Icons.auto_awesome_rounded,
                isLoading: _isGenerating,
                onPressed: _isGenerating ? null : _generate,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

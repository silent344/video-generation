import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/video_project.dart';
import 'storage_service.dart';

class AiPromptException implements Exception {
  AiPromptException(this.message);
  final String message;

  @override
  String toString() => message;
}

class AiGeneratedStoryboard {
  const AiGeneratedStoryboard({
    required this.title,
    required this.script,
    required this.imagePaths,
  });

  final String title;
  final String script;
  final List<String> imagePaths;
}

/// Generates unique scene images + a matching narration script directly from a
/// user prompt via Gemini REST API (Bring-Your-Own-Key / Google AI Studio free tier),
/// saving images locally for the on-device FFmpeg rendering pipeline.
class AiPromptService {
  AiPromptService({required StorageService storageService})
    : _storageService = storageService;

  final StorageService _storageService;

  static const _baseUrl = 'https://generativelanguage.googleapis.com/v1beta';
  static const _textModels = ['gemini-2.5-flash', 'gemini-2.0-flash'];
  static const _imageModels = [
    'gemini-3.1-flash-image-preview',
    'gemini-2.5-flash-image',
    'gemini-2.0-flash-exp',
  ];

  Future<AiGeneratedStoryboard> generateStoryboard({
    required String prompt,
    required String projectId,
    required AspectRatioPreset aspectRatio,
    required int sceneCount,
    required String apiKey,
    required void Function(String status, double progress) onProgress,
  }) async {
    final cleanKey = apiKey.trim();
    final cleanPrompt = prompt.trim();

    if (cleanKey.isEmpty) {
      throw AiPromptException(
        'Enter your free Gemini API key from aistudio.google.com to generate visuals from a prompt.',
      );
    }
    if (cleanPrompt.isEmpty) {
      throw AiPromptException('Please enter a video prompt first.');
    }

    onProgress('Understanding prompt & writing scene plan...', 0.08);
    final plan = await _planScenesAndScript(
      prompt: cleanPrompt,
      aspectRatio: aspectRatio,
      sceneCount: sceneCount,
      apiKey: cleanKey,
    );

    final imagePaths = <String>[];
    final scenes = plan.scenes;
    for (var i = 0; i < scenes.length; i++) {
      final stepProgress = 0.18 + ((i / scenes.length) * 0.78);
      onProgress(
        'Generating AI scene ${i + 1} of ${scenes.length}...',
        stepProgress,
      );

      final imagePath = await _generateSceneImage(
        scenePrompt: scenes[i],
        aspectRatio: aspectRatio,
        projectId: projectId,
        apiKey: cleanKey,
      );
      imagePaths.add(imagePath);
    }

    onProgress('Storyboard ready!', 1.0);
    return AiGeneratedStoryboard(
      title: plan.title,
      script: plan.script,
      imagePaths: imagePaths,
    );
  }

  Future<_PlannedStoryboard> _planScenesAndScript({
    required String prompt,
    required AspectRatioPreset aspectRatio,
    required int sceneCount,
    required String apiKey,
  }) async {
    final orientationHint = switch (aspectRatio) {
      AspectRatioPreset.portrait9x16 => 'vertical 9:16 portrait framing',
      AspectRatioPreset.landscape16x9 => 'widescreen 16:9 cinematic framing',
      AspectRatioPreset.square1x1 => 'square 1:1 balanced framing',
    };

    final instruction = '''
You are a social video director. Turn the user's prompt into a short $sceneCount-scene video plan.
Return ONLY valid JSON with this exact schema:
{
  "title": "Short 2-5 word video title",
  "script": "Engaging 18-35 word narration script matching all scenes cleanly",
  "scenes": [
    "Detailed visual image generation prompt 1 with $orientationHint, no text overlays",
    "Detailed visual image generation prompt 2..."
  ]
}
Provide exactly $sceneCount items in "scenes". Keep each scene visually distinct and faithful to the user's prompt:
"$prompt"
''';

    Exception? lastError;
    for (final model in _textModels) {
      try {
        final uri = Uri.parse('$_baseUrl/models/$model:generateContent');
        final response = await http
            .post(
              uri,
              headers: {
                'x-goog-api-key': apiKey,
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': instruction},
                    ],
                  },
                ],
                'generationConfig': {
                  'responseMimeType': 'application/json',
                  'temperature': 0.7,
                },
              }),
            )
            .timeout(const Duration(seconds: 35));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>? ?? const [];
          if (candidates.isEmpty) {
            throw AiPromptException('No storyboard returned by $model.');
          }
          final content =
              candidates.first['content'] as Map<String, dynamic>? ?? const {};
          final parts = content['parts'] as List<dynamic>? ?? const [];
          final rawText = parts
              .whereType<Map<String, dynamic>>()
              .map((p) => p['text'] as String? ?? '')
              .join()
              .trim();

          final cleanedJson = _stripMarkdownJson(rawText);
          final planJson = jsonDecode(cleanedJson) as Map<String, dynamic>;
          final title = (planJson['title'] as String? ?? '').trim();
          final script = (planJson['script'] as String? ?? '').trim();
          final rawScenes =
              (planJson['scenes'] as List<dynamic>? ?? const [])
                  .map((e) => e.toString().trim())
                  .where((e) => e.isNotEmpty)
                  .toList();

          if (rawScenes.isEmpty) {
            throw AiPromptException('Scene list was empty.');
          }

          return _PlannedStoryboard(
            title: title.isNotEmpty ? title : 'AI Story Reel',
            script: script.isNotEmpty ? script : prompt,
            scenes: rawScenes.take(sceneCount).toList(),
          );
        }

        final errorMsg = _extractApiError(response.body, response.statusCode);
        if (response.statusCode == 400 ||
            response.statusCode == 401 ||
            response.statusCode == 403) {
          throw AiPromptException(errorMsg);
        }
        lastError = AiPromptException(errorMsg);
      } catch (e) {
        if (e is AiPromptException) rethrow;
        lastError = AiPromptException('Network error: $e');
      }
    }

    throw lastError ??
        AiPromptException('Failed to plan scenes from prompt.');
  }

  Future<String> _generateSceneImage({
    required String scenePrompt,
    required AspectRatioPreset aspectRatio,
    required String projectId,
    required String apiKey,
  }) async {
    final fullPrompt =
        '$scenePrompt. High-detail photography/illustration, clean lighting, '
        'no words, no text, no watermarks, composed for ${aspectRatio.label}.';

    Exception? lastError;
    for (final model in _imageModels) {
      try {
        final uri = Uri.parse('$_baseUrl/models/$model:generateContent');
        final response = await http
            .post(
              uri,
              headers: {
                'x-goog-api-key': apiKey,
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': fullPrompt},
                    ],
                  },
                ],
                'generationConfig': {
                  'responseModalities': ['TEXT', 'IMAGE'],
                },
              }),
            )
            .timeout(const Duration(seconds: 60));

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>? ?? const [];
          if (candidates.isNotEmpty) {
            final content =
                candidates.first['content'] as Map<String, dynamic>? ??
                const {};
            final parts = content['parts'] as List<dynamic>? ?? const [];
            for (final part in parts) {
              if (part is Map<String, dynamic> && part['inlineData'] is Map) {
                final inlineData = part['inlineData'] as Map<String, dynamic>;
                final b64 = inlineData['data'] as String? ?? '';
                final mime = inlineData['mimeType'] as String? ?? 'image/png';
                if (b64.isNotEmpty) {
                  final bytes = base64Decode(b64);
                  final ext = mime.contains('jpeg') || mime.contains('jpg')
                      ? '.jpg'
                      : '.png';
                  return _storageService.persistImageBytes(
                    bytes,
                    projectId,
                    extension: ext,
                  );
                }
              }
            }
          }
          lastError = AiPromptException(
            'Model $model returned no image data for scene.',
          );
          continue;
        }

        final errorMsg = _extractApiError(response.body, response.statusCode);
        if (response.statusCode == 401 || response.statusCode == 403) {
          throw AiPromptException(errorMsg);
        }
        lastError = AiPromptException(errorMsg);
      } catch (e) {
        if (e is AiPromptException) rethrow;
        lastError = AiPromptException('Image generation error: $e');
      }
    }

    throw lastError ??
        AiPromptException('Failed to generate image for scene.');
  }

  String _stripMarkdownJson(String text) {
    final trimmed = text.trim();
    if (trimmed.startsWith('```')) {
      final firstNewline = trimmed.indexOf('\n');
      final lastFence = trimmed.lastIndexOf('```');
      if (firstNewline != -1 && lastFence > firstNewline) {
        return trimmed.substring(firstNewline + 1, lastFence).trim();
      }
    }
    return trimmed;
  }

  String _extractApiError(String body, int statusCode) {
    try {
      final json = jsonDecode(body);
      if (json is Map<String, dynamic> && json['error'] is Map) {
        final msg = json['error']['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          return 'Gemini API ($statusCode): $msg';
        }
      }
    } catch (_) {}
    return 'Gemini API request failed (HTTP $statusCode).';
  }
}

class _PlannedStoryboard {
  const _PlannedStoryboard({
    required this.title,
    required this.script,
    required this.scenes,
  });

  final String title;
  final String script;
  final List<String> scenes;
}

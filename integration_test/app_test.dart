import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:reelcraft_studio/main.dart';
import 'package:reelcraft_studio/models/video_project.dart';
import 'package:reelcraft_studio/providers/app_providers.dart';
import 'package:reelcraft_studio/screens/video_preview_screen.dart';
import 'package:reelcraft_studio/services/storage_service.dart';

/// Generates a real valid PNG file on device using `dart:ui` for FFmpeg testing.
Future<String> _createTestPng(String fileName, Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final paint = Paint()..color = color;
  canvas.drawRect(const Rect.fromLTWH(0, 0, 720, 1280), paint);
  final accent = Paint()..color = Colors.white.withValues(alpha: 0.35);
  canvas.drawCircle(const Offset(360, 640), 180, accent);

  final picture = recorder.endRecording();
  final image = await picture.toImage(720, 1280);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  final tempDir = await getTemporaryDirectory();
  final file = File(p.join(tempDir.path, fileName));
  await file.writeAsBytes(byteData!.buffer.asUint8List(), flush: true);
  return file.path;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full end-to-end studio flow + real on-device FFmpeg render', (
    tester,
  ) async {
    final storageService = StorageService();
    await storageService.init();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storageService),
        ],
        child: const ReelCraftApp(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify Home Dashboard
    expect(find.text('ReelCraft Studio'), findsOneWidget);
    expect(find.text('Create New Video'), findsOneWidget);
    expect(find.text('Generate from AI Prompt'), findsOneWidget);
    expect(find.text('App Promo'), findsAtLeastNWidgets(1));

    // 2. Tap App Promo template to enter StudioEditorScreen
    await tester.tap(find.text('App Promo').first);
    await tester.pumpAndSettle();
    expect(find.text('Scene Timeline'), findsOneWidget);

    // 3. Inject 2 real local PNG images into the active project
    final img1 = await _createTestPng('e2e_slide_1.png', const Color(0xFF4F46E5));
    final img2 = await _createTestPng('e2e_slide_2.png', const Color(0xFFF59E0B));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    final notifier = container.read(studioEditorProvider.notifier);
    final currentProject = container.read(studioEditorProvider).project;
    notifier.loadProject(
      currentProject.copyWith(
        slides: [
          SlideItem(id: 'e2e_1', imagePath: img1, durationSeconds: 2.0),
          SlideItem(id: 'e2e_2', imagePath: img2, durationSeconds: 2.0),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Scene 1'), findsOneWidget);
    expect(find.text('Scene 2'), findsOneWidget);

    // 4. Step 2: Motion, Transitions & Color
    await tester.tap(find.text('Continue to Motion'));
    await tester.pumpAndSettle();
    expect(find.text('Ken Burns Motion (zoompan)'), findsOneWidget);

    // Switch Ken Burns to Static for fast E2E verification, keep Crossfade & Crisp Tech
    await tester.tap(find.text('Static'));
    await tester.pumpAndSettle();

    // 5. Step 3: Audio & Voiceover
    await tester.tap(find.text('Continue to Audio'));
    await tester.pumpAndSettle();
    expect(find.text('Voiceover Script'), findsOneWidget);

    // Test Preview Voice -> Stop Preview toggle
    await tester.tap(find.text('Preview Voice'));
    await tester.pump(const Duration(milliseconds: 300));
    if (find.text('Stop Preview').evaluate().isNotEmpty) {
      await tester.tap(find.text('Stop Preview'));
      await tester.pumpAndSettle();
    }

    // Mute VO for fast deterministic E2E FFmpeg render while keeping bundled BGM
    await tester.tap(find.text('Mute VO'));
    await tester.pumpAndSettle();

    // 6. Step 4: Text Overlays, Caption Size & Background Color
    await tester.tap(find.text('Continue to Text'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Caption & Text Size'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Caption & Text Size'), findsOneWidget);
    expect(find.text('Caption & Text Color'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Caption Background Color'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Caption Background Color'), findsOneWidget);

    // Adjust caption size & color via notifier
    final overlay = container.read(studioEditorProvider).project.textOverlay;
    await notifier.updateTextOverlay(
      overlay.copyWith(
        fontSizeScale: 1.3,
        textColorValue: 0xFFF59E0B,
        backgroundColorValue: 0xFF4F46E5,
      ),
    );
    await tester.pumpAndSettle();

    // 7. Open Export Sheet & Render real MP4 on Moto G57
    await tester.tap(find.text('Export Video'));
    await tester.pumpAndSettle();
    expect(find.text('720p Fast'), findsOneWidget);

    await tester.tap(find.text('720p Fast'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Render HD Video'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Rendering HD Video Locally'), findsOneWidget);

    // Wait up to 90 seconds for on-device FFmpeg render to complete and open VideoPreviewScreen
    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (DateTime.now().isBefore(deadline)) {
      await tester.pump(const Duration(milliseconds: 500));
      if (find.byType(VideoPreviewScreen).evaluate().isNotEmpty) {
        break;
      }
      final err = container.read(studioEditorProvider).renderError;
      if (err != null) {
        fail('FFmpeg render failed on device: $err');
      }
    }

    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(VideoPreviewScreen), findsOneWidget);
    expect(find.text('Save to Gallery'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);

    final exportedPath =
        container.read(studioEditorProvider).project.exportedVideoPath;
    expect(exportedPath, isNotNull);
    expect(File(exportedPath!).existsSync(), isTrue);
    expect(File(exportedPath).lengthSync(), greaterThan(1000));
  });
}

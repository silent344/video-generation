import 'package:flutter_test/flutter_test.dart';
import 'package:reelcraft_studio/models/video_project.dart';

void main() {
  test('VideoProject and TextOverlayConfig serialize and restore cleanly', () {
    final now = DateTime(2026, 12, 5, 1, 0);
    final project = VideoProject(
      id: 'proj_1',
      title: 'Launch Teaser',
      slides: const [
        SlideItem(id: 's1', imagePath: '/tmp/a.jpg', durationSeconds: 3.5),
        SlideItem(id: 's2', imagePath: '/tmp/b.jpg', durationSeconds: 4.0),
      ],
      aspectRatio: AspectRatioPreset.portrait9x16,
      kenBurnsEffect: KenBurnsEffect.zoomIn,
      transition: TransitionType.crossfade,
      colorPreset: ColorPreset.crispTech,
      textOverlay: const TextOverlayConfig(
        titleText: 'Hello Studio',
        textColorValue: 0xFFF59E0B,
        backgroundColorValue: 0xFF4F46E5,
        fontSizeScale: 1.4,
      ),
      createdAt: now,
      updatedAt: now,
    );

    final restored = VideoProject.fromMap(project.toMap());
    expect(restored.id, 'proj_1');
    expect(restored.title, 'Launch Teaser');
    expect(restored.slides.length, 2);
    expect(restored.totalDurationSeconds, closeTo(7.0, 0.01));
    expect(restored.aspectRatio, AspectRatioPreset.portrait9x16);
    expect(restored.colorPreset, ColorPreset.crispTech);
    expect(restored.textOverlay.textColorValue, 0xFFF59E0B);
    expect(restored.textOverlay.backgroundColorValue, 0xFF4F46E5);
    expect(restored.textOverlay.fontSizeScale, 1.4);
  });
}

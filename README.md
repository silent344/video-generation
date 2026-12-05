# ReelCraft Studio — 100% Offline Flutter Video Generator

A complete, offline-first Flutter application (Android & iOS) that transforms local photos and scripts into polished HD social media videos with on-device FFmpeg rendering, offline AI TTS, and live microphone voiceovers.

## Folder Structure

```text
├── assets/
│   └── audio/                  # 4 bundled royalty-free MP3 tracks
├── android/app/src/main/
│   └── AndroidManifest.xml     # Microphone, Media/Storage & TTS <queries>
├── ios/Runner/
│   └── Info.plist              # Photo Library, Gallery Add & Microphone usage strings
├── lib/
│   ├── main.dart               # Hive CE init + Riverpod ProviderScope
│   ├── models/
│   │   └── video_project.dart  # Immutable project, slide, audio, overlay, brand kit models
│   ├── providers/
│   │   └── app_providers.dart  # Riverpod ViewModels (Projects, BrandKit, StudioEditor)
│   ├── screens/
│   │   ├── home_dashboard_screen.dart
│   │   ├── studio_editor_screen.dart
│   │   ├── studio_steps.dart
│   │   ├── export_settings_sheet.dart
│   │   └── video_preview_screen.dart
│   ├── services/
│   │   ├── storage_service.dart
│   │   ├── voice_service.dart
│   │   └── video_render_service.dart
│   ├── theme/
│   │   └── app_theme.dart      # Light-mode design tokens & ThemeData
│   └── widgets/
│       ├── aspect_ratio_preview.dart
│       ├── gradient_button.dart
│       ├── project_card.dart
│       ├── render_progress_dialog.dart
│       └── waveform_visualizer.dart
├── analysis_options.yaml
└── pubspec.yaml
```

## Platform Setup Instructions

### 1. Initialize Flutter Runner Scaffolding (if creating from scratch)
Because this workspace contains all Dart source code, assets, `pubspec.yaml`, and native manifest files:
```bash
flutter create . --platforms=android,ios
flutter pub get
```
*(When `flutter create .` runs, verify it does not overwrite `android/app/src/main/AndroidManifest.xml` or `ios/Runner/Info.plist`, or re-apply the permissions below.)*

### 2. Android (`android/app/build.gradle` / `build.gradle.kts`)
- Set `minSdk = 24` (required by `ffmpeg_kit_flutter_new` & `flutter_tts` `synthesizeToFile`).
- Keep `READ_MEDIA_IMAGES`, `READ_MEDIA_AUDIO`, `RECORD_AUDIO`, `WRITE_EXTERNAL_STORAGE (maxSdkVersion="29")`, and the `<queries><intent><action android:name="android.intent.action.TTS_SERVICE" /></intent></queries>` block in `AndroidManifest.xml`.

### 3. iOS (`ios/Podfile` & `Info.plist`)
- Set minimum iOS deployment target to **13.0+** (`platform :ios, '13.0'` in `ios/Podfile`) for `flutter_tts` `synthesizeToFile` and `ffmpeg_kit_flutter_new`.
- Ensure `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, and `NSMicrophoneUsageDescription` are present in `ios/Runner/Info.plist`.

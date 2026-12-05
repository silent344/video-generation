import 'package:flutter/material.dart';

/// Target social media aspect ratio presets.
enum AspectRatioPreset {
  portrait9x16(
    label: '9:16',
    subtitle: 'Reels & Shorts',
    ratio: 9 / 16,
    width720: 720,
    height720: 1280,
    width1080: 1080,
    height1080: 1920,
  ),
  landscape16x9(
    label: '16:9',
    subtitle: 'YouTube',
    ratio: 16 / 9,
    width720: 1280,
    height720: 720,
    width1080: 1920,
    height1080: 1080,
  ),
  square1x1(
    label: '1:1',
    subtitle: 'Square Feed',
    ratio: 1.0,
    width720: 720,
    height720: 720,
    width1080: 1080,
    height1080: 1080,
  );

  const AspectRatioPreset({
    required this.label,
    required this.subtitle,
    required this.ratio,
    required this.width720,
    required this.height720,
    required this.width1080,
    required this.height1080,
  });

  final String label;
  final String subtitle;
  final double ratio;
  final int width720;
  final int height720;
  final int width1080;
  final int height1080;

  Size dimensionsFor(ExportResolution resolution) {
    return switch (resolution) {
      ExportResolution.hd720p => Size(
        width720.toDouble(),
        height720.toDouble(),
      ),
      ExportResolution.fullHd1080p => Size(
        width1080.toDouble(),
        height1080.toDouble(),
      ),
    };
  }
}

/// Ken Burns motion effects applied per static image via FFmpeg `zoompan`.
enum KenBurnsEffect {
  none('Static', 'No camera movement'),
  zoomIn('Zoom In', 'Gentle push into frame'),
  zoomOut('Zoom Out', 'Smooth pull back'),
  panLeft('Pan Left', 'Cinematic horizontal sweep'),
  panRight('Pan Right', 'Smooth reverse sweep');

  const KenBurnsEffect(this.label, this.description);
  final String label;
  final String description;
}

/// Scene transitions applied between consecutive slides via FFmpeg `xfade`.
enum TransitionType {
  crossfade('Crossfade', 'Smooth dissolve', 'fade'),
  slideLeft('Slide', 'Modern horizontal slide', 'slideleft'),
  wipeLeft('Wipe', 'Clean directional wipe', 'wipeleft'),
  fadeBlack('Dip Black', 'Editorial fade through black', 'fadeblack'),
  none('Cut', 'Instant cut', 'none');

  const TransitionType(this.label, this.description, this.ffmpegXfadeName);
  final String label;
  final String description;
  final String ffmpegXfadeName;
}

/// Visual color grading presets implemented via FFmpeg `eq` / `colorbalance`.
enum ColorPreset {
  natural('Natural', 'True-to-life balanced tones', Color(0xFFF8FAFC)),
  warmCinematic(
    'Warm Cinematic',
    'Golden highlights & rich contrast',
    Color(0xFFFEF3C7),
  ),
  crispTech('Crisp Tech', 'Cool clean whites & sharp punch', Color(0xFFE0E7FF)),
  softVintage(
    'Soft Vintage',
    'Muted film fade & warm shadows',
    Color(0xFFF3E8FF),
  );

  const ColorPreset(this.label, this.description, this.swatchColor);
  final String label;
  final String description;
  final Color swatchColor;
}

enum VoiceoverMode { aiTts, microphone, none }

enum TextPosition {
  top('Top'),
  center('Center'),
  bottom('Bottom');

  const TextPosition(this.label);
  final String label;
}

enum TextFontStyle {
  modernBold('Modern Sans'),
  editorialSerif('Editorial'),
  cleanMono('Studio Mono');

  const TextFontStyle(this.label);
  final String label;
}

enum ExportResolution {
  hd720p('720p Fast', 'Smaller file, faster on-device render'),
  fullHd1080p('1080p Full HD', 'Crisp studio quality for social upload');

  const ExportResolution(this.label, this.description);
  final String label;
  final String description;
}

/// Royalty-free bundled music track metadata.
class BundledMusicTrack {
  const BundledMusicTrack({
    required this.id,
    required this.title,
    required this.mood,
    required this.assetPath,
    required this.durationLabel,
  });

  final String id;
  final String title;
  final String mood;
  final String assetPath;
  final String durationLabel;

  static const List<BundledMusicTrack> catalog = [
    BundledMusicTrack(
      id: 'upbeat_tech',
      title: 'Upbeat Tech',
      mood: 'Energetic & Modern',
      assetPath: 'assets/audio/upbeat_tech.mp3',
      durationLabel: '0:15 loop',
    ),
    BundledMusicTrack(
      id: 'soft_ambient',
      title: 'Soft Ambient',
      mood: 'Calm & Minimal',
      assetPath: 'assets/audio/soft_ambient.mp3',
      durationLabel: '0:15 loop',
    ),
    BundledMusicTrack(
      id: 'cinematic',
      title: 'Cinematic Rise',
      mood: 'Bold & Inspiring',
      assetPath: 'assets/audio/cinematic.mp3',
      durationLabel: '0:15 loop',
    ),
    BundledMusicTrack(
      id: 'lofi_warm',
      title: 'Warm Lo-Fi',
      mood: 'Cozy & Story',
      assetPath: 'assets/audio/lofi_warm.mp3',
      durationLabel: '0:15 loop',
    ),
  ];

  static BundledMusicTrack? findById(String? id) {
    if (id == null) return null;
    for (final track in catalog) {
      if (track.id == id) return track;
    }
    return null;
  }
}

/// Individual image slide in the project timeline.
class SlideItem {
  const SlideItem({
    required this.id,
    required this.imagePath,
    this.durationSeconds = 3.5,
    this.caption = '',
  });

  final String id;
  final String imagePath;
  final double durationSeconds;
  final String caption;

  SlideItem copyWith({
    String? id,
    String? imagePath,
    double? durationSeconds,
    String? caption,
  }) {
    return SlideItem(
      id: id ?? this.id,
      imagePath: imagePath ?? this.imagePath,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      caption: caption ?? this.caption,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'imagePath': imagePath,
    'durationSeconds': durationSeconds,
    'caption': caption,
  };

  factory SlideItem.fromMap(Map<dynamic, dynamic> map) => SlideItem(
    id: map['id'] as String? ?? '',
    imagePath: map['imagePath'] as String? ?? '',
    durationSeconds: (map['durationSeconds'] as num?)?.toDouble() ?? 3.5,
    caption: map['caption'] as String? ?? '',
  );
}

/// Voiceover configuration supporting both AI TTS synthesis and live mic recording.
class VoiceoverConfig {
  const VoiceoverConfig({
    this.mode = VoiceoverMode.aiTts,
    this.script = '',
    this.voiceName,
    this.voiceLocale,
    this.speechRate = 1.0,
    this.pitch = 1.0,
    this.synthesizedAudioPath,
    this.recordedAudioPath,
  });

  final VoiceoverMode mode;
  final String script;
  final String? voiceName;
  final String? voiceLocale;
  final double speechRate; // 0.75 to 1.5
  final double pitch; // 0.7 to 1.3
  final String? synthesizedAudioPath;
  final String? recordedAudioPath;

  String? get activeAudioPath {
    return switch (mode) {
      VoiceoverMode.aiTts => synthesizedAudioPath,
      VoiceoverMode.microphone => recordedAudioPath,
      VoiceoverMode.none => null,
    };
  }

  VoiceoverConfig copyWith({
    VoiceoverMode? mode,
    String? script,
    String? voiceName,
    String? voiceLocale,
    double? speechRate,
    double? pitch,
    String? synthesizedAudioPath,
    String? recordedAudioPath,
    bool clearSynthesized = false,
    bool clearRecorded = false,
  }) {
    return VoiceoverConfig(
      mode: mode ?? this.mode,
      script: script ?? this.script,
      voiceName: voiceName ?? this.voiceName,
      voiceLocale: voiceLocale ?? this.voiceLocale,
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      synthesizedAudioPath: clearSynthesized
          ? null
          : (synthesizedAudioPath ?? this.synthesizedAudioPath),
      recordedAudioPath: clearRecorded
          ? null
          : (recordedAudioPath ?? this.recordedAudioPath),
    );
  }

  Map<String, dynamic> toMap() => {
    'mode': mode.name,
    'script': script,
    'voiceName': voiceName,
    'voiceLocale': voiceLocale,
    'speechRate': speechRate,
    'pitch': pitch,
    'synthesizedAudioPath': synthesizedAudioPath,
    'recordedAudioPath': recordedAudioPath,
  };

  factory VoiceoverConfig.fromMap(Map<dynamic, dynamic> map) => VoiceoverConfig(
    mode: VoiceoverMode.values.byName(map['mode'] as String? ?? 'aiTts'),
    script: map['script'] as String? ?? '',
    voiceName: map['voiceName'] as String?,
    voiceLocale: map['voiceLocale'] as String?,
    speechRate: (map['speechRate'] as num?)?.toDouble() ?? 1.0,
    pitch: (map['pitch'] as num?)?.toDouble() ?? 1.0,
    synthesizedAudioPath: map['synthesizedAudioPath'] as String?,
    recordedAudioPath: map['recordedAudioPath'] as String?,
  );
}

/// Background music & auto-ducking configuration.
class MusicConfig {
  const MusicConfig({
    this.bundledTrackId = 'soft_ambient',
    this.customAudioPath,
    this.musicVolume = 0.55,
    this.autoDucking = true,
  });

  final String? bundledTrackId;
  final String? customAudioPath;
  final double musicVolume;
  final bool autoDucking;

  bool get hasMusic =>
      (customAudioPath != null && customAudioPath!.isNotEmpty) ||
      (bundledTrackId != null && bundledTrackId!.isNotEmpty);

  MusicConfig copyWith({
    String? bundledTrackId,
    String? customAudioPath,
    double? musicVolume,
    bool? autoDucking,
    bool clearBundled = false,
    bool clearCustom = false,
  }) {
    return MusicConfig(
      bundledTrackId: clearBundled
          ? null
          : (bundledTrackId ?? this.bundledTrackId),
      customAudioPath: clearCustom
          ? null
          : (customAudioPath ?? this.customAudioPath),
      musicVolume: musicVolume ?? this.musicVolume,
      autoDucking: autoDucking ?? this.autoDucking,
    );
  }

  Map<String, dynamic> toMap() => {
    'bundledTrackId': bundledTrackId,
    'customAudioPath': customAudioPath,
    'musicVolume': musicVolume,
    'autoDucking': autoDucking,
  };

  factory MusicConfig.fromMap(Map<dynamic, dynamic> map) => MusicConfig(
    bundledTrackId: map['bundledTrackId'] as String?,
    customAudioPath: map['customAudioPath'] as String?,
    musicVolume: (map['musicVolume'] as num?)?.toDouble() ?? 0.55,
    autoDucking: map['autoDucking'] as bool? ?? true,
  );
}

/// Dynamic title overlay & auto-synced script caption settings.
class TextOverlayConfig {
  const TextOverlayConfig({
    this.titleText = '',
    this.showAutoCaptions = true,
    this.position = TextPosition.bottom,
    this.fontStyle = TextFontStyle.modernBold,
    this.textColorValue = 0xFFFFFFFF,
    this.backgroundColorValue = 0xFF0F172A,
    this.hasBackgroundPill = true,
    this.fontSizeScale = 1.0,
  });

  final String titleText;
  final bool showAutoCaptions;
  final TextPosition position;
  final TextFontStyle fontStyle;
  final int textColorValue;
  final int backgroundColorValue;
  final bool hasBackgroundPill;
  final double fontSizeScale;

  Color get textColor => Color(textColorValue);
  Color get backgroundColor => Color(backgroundColorValue);

  TextOverlayConfig copyWith({
    String? titleText,
    bool? showAutoCaptions,
    TextPosition? position,
    TextFontStyle? fontStyle,
    int? textColorValue,
    int? backgroundColorValue,
    bool? hasBackgroundPill,
    double? fontSizeScale,
  }) {
    return TextOverlayConfig(
      titleText: titleText ?? this.titleText,
      showAutoCaptions: showAutoCaptions ?? this.showAutoCaptions,
      position: position ?? this.position,
      fontStyle: fontStyle ?? this.fontStyle,
      textColorValue: textColorValue ?? this.textColorValue,
      backgroundColorValue: backgroundColorValue ?? this.backgroundColorValue,
      hasBackgroundPill: hasBackgroundPill ?? this.hasBackgroundPill,
      fontSizeScale: fontSizeScale ?? this.fontSizeScale,
    );
  }

  Map<String, dynamic> toMap() => {
    'titleText': titleText,
    'showAutoCaptions': showAutoCaptions,
    'position': position.name,
    'fontStyle': fontStyle.name,
    'textColorValue': textColorValue,
    'backgroundColorValue': backgroundColorValue,
    'hasBackgroundPill': hasBackgroundPill,
    'fontSizeScale': fontSizeScale,
  };

  factory TextOverlayConfig.fromMap(Map<dynamic, dynamic> map) =>
      TextOverlayConfig(
        titleText: map['titleText'] as String? ?? '',
        showAutoCaptions: map['showAutoCaptions'] as bool? ?? true,
        position: TextPosition.values.byName(
          map['position'] as String? ?? 'bottom',
        ),
        fontStyle: TextFontStyle.values.byName(
          map['fontStyle'] as String? ?? 'modernBold',
        ),
        textColorValue: map['textColorValue'] as int? ?? 0xFFFFFFFF,
        backgroundColorValue: map['backgroundColorValue'] as int? ?? 0xFF0F172A,
        hasBackgroundPill: map['hasBackgroundPill'] as bool? ?? true,
        fontSizeScale: (map['fontSizeScale'] as num?)?.toDouble() ?? 1.0,
      );
}

/// Reusable local Brand Kit saved in Hive CE.
class BrandKit {
  const BrandKit({
    required this.id,
    required this.name,
    this.watermarkText = 'Made with ReelCraft',
    this.accentColorValue = 0xFF4F46E5,
    this.defaultAspectRatio = AspectRatioPreset.portrait9x16,
    this.defaultColorPreset = ColorPreset.natural,
  });

  final String id;
  final String name;
  final String watermarkText;
  final int accentColorValue;
  final AspectRatioPreset defaultAspectRatio;
  final ColorPreset defaultColorPreset;

  BrandKit copyWith({
    String? id,
    String? name,
    String? watermarkText,
    int? accentColorValue,
    AspectRatioPreset? defaultAspectRatio,
    ColorPreset? defaultColorPreset,
  }) {
    return BrandKit(
      id: id ?? this.id,
      name: name ?? this.name,
      watermarkText: watermarkText ?? this.watermarkText,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      defaultAspectRatio: defaultAspectRatio ?? this.defaultAspectRatio,
      defaultColorPreset: defaultColorPreset ?? this.defaultColorPreset,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'watermarkText': watermarkText,
    'accentColorValue': accentColorValue,
    'defaultAspectRatio': defaultAspectRatio.name,
    'defaultColorPreset': defaultColorPreset.name,
  };

  factory BrandKit.fromMap(Map<dynamic, dynamic> map) => BrandKit(
    id: map['id'] as String? ?? 'default_kit',
    name: map['name'] as String? ?? 'Studio Default',
    watermarkText: map['watermarkText'] as String? ?? 'Made with ReelCraft',
    accentColorValue: map['accentColorValue'] as int? ?? 0xFF4F46E5,
    defaultAspectRatio: AspectRatioPreset.values.byName(
      map['defaultAspectRatio'] as String? ?? 'portrait9x16',
    ),
    defaultColorPreset: ColorPreset.values.byName(
      map['defaultColorPreset'] as String? ?? 'natural',
    ),
  );
}

/// Quick-start templates shown in the Home Dashboard hero section.
class ProjectTemplate {
  const ProjectTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.badgeColor,
    required this.aspectRatio,
    required this.kenBurnsEffect,
    required this.transition,
    required this.colorPreset,
    required this.defaultTrackId,
    required this.sampleScript,
    required this.sampleTitle,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color badgeColor;
  final AspectRatioPreset aspectRatio;
  final KenBurnsEffect kenBurnsEffect;
  final TransitionType transition;
  final ColorPreset colorPreset;
  final String defaultTrackId;
  final String sampleScript;
  final String sampleTitle;

  static const List<ProjectTemplate> templates = [
    ProjectTemplate(
      id: 'app_promo',
      title: 'App Promo',
      subtitle: 'Crisp tech pace • 9:16',
      icon: Icons.rocket_launch_rounded,
      badgeColor: Color(0xFF4F46E5),
      aspectRatio: AspectRatioPreset.portrait9x16,
      kenBurnsEffect: KenBurnsEffect.zoomIn,
      transition: TransitionType.slideLeft,
      colorPreset: ColorPreset.crispTech,
      defaultTrackId: 'upbeat_tech',
      sampleTitle: 'Meet Your New Workflow',
      sampleScript:
          'Save hours every week with our newest release. Designed for speed, crafted for clarity.',
    ),
    ProjectTemplate(
      id: 'story_quote',
      title: 'Story / Quote Reel',
      subtitle: 'Warm narrative • 9:16',
      icon: Icons.format_quote_rounded,
      badgeColor: Color(0xFFF59E0B),
      aspectRatio: AspectRatioPreset.portrait9x16,
      kenBurnsEffect: KenBurnsEffect.zoomOut,
      transition: TransitionType.crossfade,
      colorPreset: ColorPreset.warmCinematic,
      defaultTrackId: 'lofi_warm',
      sampleTitle: 'Daily Perspective',
      sampleScript:
          'Small consistent steps build extraordinary outcomes. Start where you are today.',
    ),
    ProjectTemplate(
      id: 'photo_slideshow',
      title: 'Photo Slideshow',
      subtitle: 'Widescreen memories • 16:9',
      icon: Icons.photo_library_rounded,
      badgeColor: Color(0xFF10B981),
      aspectRatio: AspectRatioPreset.landscape16x9,
      kenBurnsEffect: KenBurnsEffect.panRight,
      transition: TransitionType.crossfade,
      colorPreset: ColorPreset.softVintage,
      defaultTrackId: 'soft_ambient',
      sampleTitle: 'Weekend Highlights',
      sampleScript:
          'A quiet look back at our favorite moments, captured in motion.',
    ),
    ProjectTemplate(
      id: 'product_showcase',
      title: 'Product Showcase',
      subtitle: 'Square feed • 1:1',
      icon: Icons.shopping_bag_rounded,
      badgeColor: Color(0xFF6366F1),
      aspectRatio: AspectRatioPreset.square1x1,
      kenBurnsEffect: KenBurnsEffect.zoomIn,
      transition: TransitionType.wipeLeft,
      colorPreset: ColorPreset.natural,
      defaultTrackId: 'cinematic',
      sampleTitle: 'Crafted in Detail',
      sampleScript:
          'Every detail refined from the inside out. Discover the new collection now.',
    ),
  ];
}

/// Complete VideoProject aggregate stored locally in Hive CE.
class VideoProject {
  const VideoProject({
    required this.id,
    required this.title,
    required this.slides,
    this.aspectRatio = AspectRatioPreset.portrait9x16,
    this.blurredBackgroundFill = true,
    this.kenBurnsEffect = KenBurnsEffect.zoomIn,
    this.transition = TransitionType.crossfade,
    this.transitionDuration = 0.5,
    this.colorPreset = ColorPreset.natural,
    this.voiceover = const VoiceoverConfig(),
    this.music = const MusicConfig(),
    this.textOverlay = const TextOverlayConfig(),
    this.exportResolution = ExportResolution.fullHd1080p,
    this.includeWatermark = false,
    this.watermarkText = 'Made with ReelCraft',
    this.exportedVideoPath,
    this.templateId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final List<SlideItem> slides;
  final AspectRatioPreset aspectRatio;
  final bool blurredBackgroundFill;
  final KenBurnsEffect kenBurnsEffect;
  final TransitionType transition;
  final double transitionDuration;
  final ColorPreset colorPreset;
  final VoiceoverConfig voiceover;
  final MusicConfig music;
  final TextOverlayConfig textOverlay;
  final ExportResolution exportResolution;
  final bool includeWatermark;
  final String watermarkText;
  final String? exportedVideoPath;
  final String? templateId;
  final DateTime createdAt;
  final DateTime updatedAt;

  String? get thumbnailPath =>
      slides.isNotEmpty ? slides.first.imagePath : null;

  /// Effective total video duration accounting for transition overlap.
  double get totalDurationSeconds {
    if (slides.isEmpty) return 0;
    final raw = slides.fold<double>(0, (sum, s) => sum + s.durationSeconds);
    if (transition == TransitionType.none || slides.length == 1) {
      return raw;
    }
    final overlap = (slides.length - 1) * transitionDuration;
    return (raw - overlap).clamp(1.0, 600.0);
  }

  String get formattedDuration {
    final total = totalDurationSeconds.round();
    final mins = total ~/ 60;
    final secs = total % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  VideoProject copyWith({
    String? id,
    String? title,
    List<SlideItem>? slides,
    AspectRatioPreset? aspectRatio,
    bool? blurredBackgroundFill,
    KenBurnsEffect? kenBurnsEffect,
    TransitionType? transition,
    double? transitionDuration,
    ColorPreset? colorPreset,
    VoiceoverConfig? voiceover,
    MusicConfig? music,
    TextOverlayConfig? textOverlay,
    ExportResolution? exportResolution,
    bool? includeWatermark,
    String? watermarkText,
    String? exportedVideoPath,
    String? templateId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VideoProject(
      id: id ?? this.id,
      title: title ?? this.title,
      slides: slides ?? this.slides,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      blurredBackgroundFill:
          blurredBackgroundFill ?? this.blurredBackgroundFill,
      kenBurnsEffect: kenBurnsEffect ?? this.kenBurnsEffect,
      transition: transition ?? this.transition,
      transitionDuration: transitionDuration ?? this.transitionDuration,
      colorPreset: colorPreset ?? this.colorPreset,
      voiceover: voiceover ?? this.voiceover,
      music: music ?? this.music,
      textOverlay: textOverlay ?? this.textOverlay,
      exportResolution: exportResolution ?? this.exportResolution,
      includeWatermark: includeWatermark ?? this.includeWatermark,
      watermarkText: watermarkText ?? this.watermarkText,
      exportedVideoPath: exportedVideoPath ?? this.exportedVideoPath,
      templateId: templateId ?? this.templateId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'title': title,
    'slides': slides.map((s) => s.toMap()).toList(),
    'aspectRatio': aspectRatio.name,
    'blurredBackgroundFill': blurredBackgroundFill,
    'kenBurnsEffect': kenBurnsEffect.name,
    'transition': transition.name,
    'transitionDuration': transitionDuration,
    'colorPreset': colorPreset.name,
    'voiceover': voiceover.toMap(),
    'music': music.toMap(),
    'textOverlay': textOverlay.toMap(),
    'exportResolution': exportResolution.name,
    'includeWatermark': includeWatermark,
    'watermarkText': watermarkText,
    'exportedVideoPath': exportedVideoPath,
    'templateId': templateId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory VideoProject.fromMap(Map<dynamic, dynamic> map) {
    final rawSlides = map['slides'] as List<dynamic>? ?? const [];
    return VideoProject(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? 'Untitled Project',
      slides: rawSlides
          .whereType<Map<dynamic, dynamic>>()
          .map(SlideItem.fromMap)
          .toList(),
      aspectRatio: AspectRatioPreset.values.byName(
        map['aspectRatio'] as String? ?? 'portrait9x16',
      ),
      blurredBackgroundFill: map['blurredBackgroundFill'] as bool? ?? true,
      kenBurnsEffect: KenBurnsEffect.values.byName(
        map['kenBurnsEffect'] as String? ?? 'zoomIn',
      ),
      transition: TransitionType.values.byName(
        map['transition'] as String? ?? 'crossfade',
      ),
      transitionDuration:
          (map['transitionDuration'] as num?)?.toDouble() ?? 0.5,
      colorPreset: ColorPreset.values.byName(
        map['colorPreset'] as String? ?? 'natural',
      ),
      voiceover: map['voiceover'] is Map
          ? VoiceoverConfig.fromMap(map['voiceover'] as Map<dynamic, dynamic>)
          : const VoiceoverConfig(),
      music: map['music'] is Map
          ? MusicConfig.fromMap(map['music'] as Map<dynamic, dynamic>)
          : const MusicConfig(),
      textOverlay: map['textOverlay'] is Map
          ? TextOverlayConfig.fromMap(
              map['textOverlay'] as Map<dynamic, dynamic>,
            )
          : const TextOverlayConfig(),
      exportResolution: ExportResolution.values.byName(
        map['exportResolution'] as String? ?? 'fullHd1080p',
      ),
      includeWatermark: map['includeWatermark'] as bool? ?? false,
      watermarkText: map['watermarkText'] as String? ?? 'Made with ReelCraft',
      exportedVideoPath: map['exportedVideoPath'] as String?,
      templateId: map['templateId'] as String?,
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

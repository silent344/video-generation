import 'dart:async';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../models/video_project.dart';
import 'storage_service.dart';

class RenderProgress {
  const RenderProgress({required this.progress, required this.stageLabel});

  /// Normalized progress from `0.0` to `1.0`.
  final double progress;
  final String stageLabel;
}

class VideoRenderException implements Exception {
  VideoRenderException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 100% on-device FFmpeg video generation engine built on `ffmpeg_kit_flutter_new`.
/// Supports:
/// - Auto blurred background fill (`boxblur`) to eliminate black bars
/// - Ken Burns camera motion (`zoompan`)
/// - Scene transitions (`xfade`)
/// - Color grading presets (`eq` + `colorbalance`)
/// - Dynamic title overlays (`drawtext`) & auto-synced script captions (`.ass`)
/// - Dual audio mixing with voiceover auto-ducking (`sidechaincompress` / `amix`)
/// - Real-time progress reporting via `FFmpegKitConfig.enableStatisticsCallback`
class VideoRenderService {
  VideoRenderService({required StorageService storageService})
    : _storageService = storageService;

  final StorageService _storageService;

  static const int _fps = 30;
  bool _isCancelled = false;

  Future<void> cancelActiveRender() async {
    _isCancelled = true;
    await FFmpegKit.cancel();
  }

  /// Renders the complete [project] into a local H.264/AAC MP4 file.
  Future<String> renderProject({
    required VideoProject project,
    required void Function(RenderProgress progress) onProgress,
  }) async {
    if (project.slides.isEmpty) {
      throw VideoRenderException('Add at least one image before rendering.');
    }

    _isCancelled = false;
    final tempDir = await _storageService.getRenderTempDirectory(project.id);
    final outputDir = await _storageService.getVideosDirectory();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final finalOutputPath = p.join(
      outputDir.path,
      'reelcraft_${project.id}_$timestamp.mp4',
    );

    try {
      await _configureSystemFonts();

      final targetSize = project.aspectRatio.dimensionsFor(
        project.exportResolution,
      );
      final width = targetSize.width.toInt();
      final height = targetSize.height.toInt();

      // Stage 1 (0% - 45%): Render each slide with blurred background fill,
      // color preset, and Ken Burns motion into normalized intermediate clips.
      final slideClipPaths = <String>[];
      final slideCount = project.slides.length;

      for (var i = 0; i < slideCount; i++) {
        if (_isCancelled) {
          throw VideoRenderException('Rendering cancelled.');
        }

        final slide = project.slides[i];
        final clipPath = p.join(tempDir.path, 'slide_$i.mp4');
        final slideStartFraction = (i / slideCount) * 0.45;
        final slideSpanFraction = (1 / slideCount) * 0.45;

        onProgress(
          RenderProgress(
            progress: slideStartFraction,
            stageLabel: 'Preparing scene ${i + 1} of $slideCount...',
          ),
        );

        await _renderSingleSlideClip(
          slide: slide,
          outputPath: clipPath,
          width: width,
          height: height,
          blurredBackgroundFill: project.blurredBackgroundFill,
          kenBurns: project.kenBurnsEffect,
          colorPreset: project.colorPreset,
          onSlideProgress: (pRatio) {
            onProgress(
              RenderProgress(
                progress: slideStartFraction + (pRatio * slideSpanFraction),
                stageLabel:
                    'Applying motion & color to scene ${i + 1}/$slideCount...',
              ),
            );
          },
        );

        slideClipPaths.add(clipPath);
      }

      if (_isCancelled) {
        throw VideoRenderException('Rendering cancelled.');
      }

      // Stage 2 (45% - 100%): Concatenate clips with `xfade`, burn captions/titles,
      // mix voiceover + ducked background music, and encode final H.264 MP4.
      onProgress(
        const RenderProgress(
          progress: 0.46,
          stageLabel: 'Composing transitions, captions & audio...',
        ),
      );

      final bundledMusicPath = await _materializeBundledMusic(
        project.music,
        tempDir.path,
      );

      final subtitleAssPath = await _generateAutoCaptionsAss(
        project: project,
        width: width,
        height: height,
        tempDirPath: tempDir.path,
      );

      final fontFile = _resolveAvailableFontPath();

      await _composeFinalVideo(
        project: project,
        slideClipPaths: slideClipPaths,
        musicFilePath: bundledMusicPath ?? project.music.customAudioPath,
        subtitleAssPath: subtitleAssPath,
        fontFilePath: fontFile,
        width: width,
        height: height,
        finalOutputPath: finalOutputPath,
        onComposeProgress: (composeRatio) {
          onProgress(
            RenderProgress(
              progress: (0.46 + composeRatio * 0.54).clamp(0.46, 0.99),
              stageLabel: composeRatio > 0.85
                  ? 'Finalizing HD MP4...'
                  : 'Rendering transitions & audio mix...',
            ),
          );
        },
      );

      onProgress(
        const RenderProgress(progress: 1.0, stageLabel: 'Export complete!'),
      );

      return finalOutputPath;
    } finally {
      // Automatically clean up temporary files after rendering finishes or fails.
      await _storageService.cleanupRenderTemp(project.id);
    }
  }

  Future<void> _configureSystemFonts() async {
    final fontDirs = <String>[
      if (Platform.isAndroid) '/system/fonts',
      if (Platform.isIOS) '/System/Library/Fonts',
      if (Platform.isMacOS) '/System/Library/Fonts',
    ];
    if (fontDirs.isNotEmpty) {
      await FFmpegKitConfig.setFontDirectoryList(fontDirs);
    }
  }

  String? _resolveAvailableFontPath() {
    const candidates = [
      '/system/fonts/Roboto-Bold.ttf',
      '/system/fonts/Roboto-Regular.ttf',
      '/system/fonts/NotoSans-Regular.ttf',
      '/system/fonts/DroidSans.ttf',
      '/System/Library/Fonts/Supplemental/Arial.ttf',
      '/System/Library/Fonts/Helvetica.ttc',
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  /// Stage A: Renders a single static image into an intermediate MP4 clip with:
  /// - Auto blurred background fill (`boxblur`) OR black padding
  /// - Color grading (`eq` / `colorbalance`)
  /// - Ken Burns (`zoompan`)
  Future<void> _renderSingleSlideClip({
    required SlideItem slide,
    required String outputPath,
    required int width,
    required int height,
    required bool blurredBackgroundFill,
    required KenBurnsEffect kenBurns,
    required ColorPreset colorPreset,
    required void Function(double ratio) onSlideProgress,
  }) async {
    final duration = slide.durationSeconds.clamp(1.5, 20.0);
    final totalFrames = (duration * _fps).round();
    final totalMs = (duration * 1000).round();

    final colorFilter = _buildColorFilter(colorPreset);
    final kbFilter = _buildKenBurnsFilter(
      kenBurns: kenBurns,
      width: width,
      height: height,
      totalFrames: totalFrames,
    );

    final String filterGraph;
    if (blurredBackgroundFill) {
      // Split input into blurred cover background + aspect-preserved foreground.
      filterGraph =
          '[0:v]split=2[bg_src][fg_src];'
          '[bg_src]scale=$width:$height:force_original_aspect_ratio=increase,'
          'crop=$width:$height,boxblur=24:4[bg];'
          '[fg_src]scale=$width:$height:force_original_aspect_ratio=decrease[fg];'
          '[bg][fg]overlay=(W-w)/2:(H-h)/2,setsar=1'
          '${colorFilter.isNotEmpty ? ',$colorFilter' : ''}'
          '${kbFilter.isNotEmpty ? ',$kbFilter' : ''}'
          ',fps=$_fps,format=yuv420p[vout]';
    } else {
      filterGraph =
          '[0:v]scale=$width:$height:force_original_aspect_ratio=decrease,'
          'pad=$width:$height:(ow-iw)/2:(oh-ih)/2:color=black,setsar=1'
          '${colorFilter.isNotEmpty ? ',$colorFilter' : ''}'
          '${kbFilter.isNotEmpty ? ',$kbFilter' : ''}'
          ',fps=$_fps,format=yuv420p[vout]';
    }

    final inputPrefix = kenBurns == KenBurnsEffect.none
        ? '-loop 1 -t ${duration.toStringAsFixed(2)} -framerate $_fps'
        : '-loop 1 -t ${duration.toStringAsFixed(2)}';

    final command =
        '-y $inputPrefix -i "${_escapeCli(slide.imagePath)}" '
        '-filter_complex "$filterGraph" -map "[vout]" '
        '-t ${duration.toStringAsFixed(2)} '
        '-c:v libx264 -preset ultrafast -crf 18 -pix_fmt yuv420p '
        '"${_escapeCli(outputPath)}"';

    await _executeWithProgress(
      command: command,
      expectedDurationMs: totalMs,
      onProgress: onSlideProgress,
    );
  }

  String _buildColorFilter(ColorPreset preset) {
    return switch (preset) {
      ColorPreset.natural => 'eq=contrast=1.02:saturation=1.04',
      ColorPreset.warmCinematic =>
        'eq=contrast=1.08:saturation=1.12:brightness=0.01,'
            'colorbalance=rs=0.06:gs=0.02:bs=-0.05',
      ColorPreset.crispTech =>
        'eq=contrast=1.10:saturation=1.06:brightness=0.02,'
            'colorbalance=rs=-0.04:gs=0.01:bs=0.06',
      ColorPreset.softVintage =>
        'eq=contrast=0.92:saturation=0.80:brightness=0.03,'
            'colorbalance=rs=0.05:gs=0.02:bs=-0.03',
    };
  }

  String _buildKenBurnsFilter({
    required KenBurnsEffect kenBurns,
    required int width,
    required int height,
    required int totalFrames,
  }) {
    if (kenBurns == KenBurnsEffect.none) return '';

    // Pre-upscale slightly before zoompan so sub-pixel interpolation stays crisp.
    final upW = width * 2;
    final upH = height * 2;
    final scalePrefix = 'scale=$upW:$upH';

    final zoomExpr = switch (kenBurns) {
      KenBurnsEffect.zoomIn =>
        "zoompan=z='min(zoom+0.0014,1.18)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
            ':d=$totalFrames:s=${width}x$height:fps=$_fps',
      KenBurnsEffect.zoomOut =>
        "zoompan=z='if(lte(on,1),1.18,max(1.0,zoom-0.0014))':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)'"
            ':d=$totalFrames:s=${width}x$height:fps=$_fps',
      KenBurnsEffect.panLeft =>
        "zoompan=z='1.14':x='(iw-iw/zoom)*(1-on/$totalFrames)':y='ih/2-(ih/zoom/2)'"
            ':d=$totalFrames:s=${width}x$height:fps=$_fps',
      KenBurnsEffect.panRight =>
        "zoompan=z='1.14':x='(iw-iw/zoom)*(on/$totalFrames)':y='ih/2-(ih/zoom/2)'"
            ':d=$totalFrames:s=${width}x$height:fps=$_fps',
      KenBurnsEffect.none => '',
    };

    return '$scalePrefix,$zoomExpr';
  }

  /// Stage B: Joins normalized clips with `xfade`, burns `.ass` captions and
  /// `drawtext` titles/watermarks, and mixes voiceover + auto-ducked music.
  Future<void> _composeFinalVideo({
    required VideoProject project,
    required List<String> slideClipPaths,
    required String? musicFilePath,
    required String? subtitleAssPath,
    required String? fontFilePath,
    required int width,
    required int height,
    required String finalOutputPath,
    required void Function(double ratio) onComposeProgress,
  }) async {
    final inputs = StringBuffer();
    for (final clip in slideClipPaths) {
      inputs.write('-i "${_escapeCli(clip)}" ');
    }

    final voicePath = project.voiceover.activeAudioPath;
    final hasVoice = voicePath != null && File(voicePath).existsSync();
    final hasMusic = musicFilePath != null && File(musicFilePath).existsSync();

    int? voiceInputIndex;
    int? musicInputIndex;
    var nextIndex = slideClipPaths.length;

    if (hasVoice) {
      voiceInputIndex = nextIndex++;
      inputs.write('-i "${_escapeCli(voicePath)}" ');
    }
    if (hasMusic) {
      musicInputIndex = nextIndex++;
      inputs.write('-stream_loop -1 -i "${_escapeCli(musicFilePath)}" ');
    }

    final filterParts = <String>[];
    final totalDuration = project.totalDurationSeconds;

    // 1. Video transitions chain (`xfade` or direct pass-through for 1 clip)
    var currentVideoLabel = '0:v';
    if (slideClipPaths.length > 1) {
      if (project.transition == TransitionType.none) {
        final concatInputs = List.generate(
          slideClipPaths.length,
          (i) => '[$i:v]',
        ).join();
        filterParts.add(
          '${concatInputs}concat=n=${slideClipPaths.length}:v=1:a=0[v_joined]',
        );
        currentVideoLabel = 'v_joined';
      } else {
        final transDur = project.transitionDuration.clamp(0.2, 1.0);
        var cumulative = project.slides[0].durationSeconds;
        var prevLabel = '[0:v]';

        for (var i = 1; i < slideClipPaths.length; i++) {
          final offset = (cumulative - transDur).clamp(0.1, 600.0);
          final outLabel = i == slideClipPaths.length - 1
              ? '[v_joined]'
              : '[vx$i]';
          filterParts.add(
            '$prevLabel[$i:v]xfade=transition=${project.transition.ffmpegXfadeName}:'
            'duration=${transDur.toStringAsFixed(2)}:offset=${offset.toStringAsFixed(2)}$outLabel',
          );
          prevLabel = outLabel;
          cumulative = offset + project.slides[i].durationSeconds;
        }
        currentVideoLabel = 'v_joined';
      }
    } else {
      filterParts.add('[0:v]copy[v_joined]');
      currentVideoLabel = 'v_joined';
    }

    // 2. Burn auto-synced captions (`.ass`) if present
    if (subtitleAssPath != null) {
      final escapedAss = _escapeFilterPath(subtitleAssPath);
      filterParts.add("[$currentVideoLabel]ass='$escapedAss'[v_sub]");
      currentVideoLabel = 'v_sub';
    }

    // 3. Burn customizable title overlay (`drawtext`)
    final titleText = project.textOverlay.titleText.trim();
    if (titleText.isNotEmpty) {
      final drawText = _buildDrawTextFilter(
        text: titleText,
        config: project.textOverlay,
        width: width,
        height: height,
        fontFilePath: fontFilePath,
      );
      filterParts.add('[$currentVideoLabel]$drawText[v_title]');
      currentVideoLabel = 'v_title';
    }

    // 4. Optional subtle brand watermark
    if (project.includeWatermark && project.watermarkText.trim().isNotEmpty) {
      final wmText = _escapeDrawtext(project.watermarkText.trim());
      final fontArg = fontFilePath != null
          ? "fontfile='${_escapeFilterPath(fontFilePath)}':"
          : '';
      final wmSize = (width * 0.028).round().clamp(16, 36);
      filterParts.add(
        "[$currentVideoLabel]drawtext=${fontArg}text='$wmText':"
        'fontsize=$wmSize:fontcolor=white@0.6:x=w-tw-28:y=h-th-28[v_wm]',
      );
      currentVideoLabel = 'v_wm';
    }

    // Normalize final video label
    filterParts.add('[$currentVideoLabel]format=yuv420p[v_final]');

    // 5. Smart Audio Mixing & Auto-Ducking
    String? audioMapLabel;
    final durStr = totalDuration.toStringAsFixed(2);
    final fadeStart = (totalDuration - 1.5).clamp(0.0, totalDuration);

    if (voiceInputIndex != null && musicInputIndex != null) {
      final musicVol = project.music.musicVolume.clamp(0.05, 1.0);
      if (project.music.autoDucking) {
        // Duck background music cleanly whenever voiceover signal is active.
        filterParts.add(
          '[$musicInputIndex:a]atrim=0:$durStr,asetpts=PTS-STARTPTS,'
          'volume=${musicVol.toStringAsFixed(2)},'
          'afade=t=out:st=${fadeStart.toStringAsFixed(2)}:d=1.5[bgm_pre]',
        );
        filterParts.add(
          '[$voiceInputIndex:a]aresample=44100,asetpts=PTS-STARTPTS,'
          'apad=whole_dur=$durStr,atrim=0:$durStr,asplit=2[vo_sc][vo_mix]',
        );
        filterParts.add(
          '[bgm_pre][vo_sc]sidechaincompress=threshold=0.02:ratio=6:'
          'attack=80:release=450:level_sc=1[bgm_ducked]',
        );
        filterParts.add(
          '[bgm_ducked][vo_mix]amix=inputs=2:duration=first:normalize=0[a_final]',
        );
      } else {
        // Constant reduced background music level (15% when voiceover active).
        final duckedVol = (musicVol * 0.15).clamp(0.03, 0.35);
        filterParts.add(
          '[$musicInputIndex:a]atrim=0:$durStr,asetpts=PTS-STARTPTS,'
          'volume=${duckedVol.toStringAsFixed(2)},'
          'afade=t=out:st=${fadeStart.toStringAsFixed(2)}:d=1.5[bgm_low]',
        );
        filterParts.add(
          '[$voiceInputIndex:a]aresample=44100,asetpts=PTS-STARTPTS,'
          'apad=whole_dur=$durStr,atrim=0:$durStr[vo_pad]',
        );
        filterParts.add(
          '[bgm_low][vo_pad]amix=inputs=2:duration=first:normalize=0[a_final]',
        );
      }
      audioMapLabel = '[a_final]';
    } else if (voiceInputIndex != null) {
      filterParts.add(
        '[$voiceInputIndex:a]aresample=44100,asetpts=PTS-STARTPTS,'
        'apad=whole_dur=$durStr,atrim=0:$durStr[a_final]',
      );
      audioMapLabel = '[a_final]';
    } else if (musicInputIndex != null) {
      final musicVol = project.music.musicVolume.clamp(0.05, 1.0);
      filterParts.add(
        '[$musicInputIndex:a]atrim=0:$durStr,asetpts=PTS-STARTPTS,'
        'volume=${musicVol.toStringAsFixed(2)},'
        'afade=t=out:st=${fadeStart.toStringAsFixed(2)}:d=1.5[a_final]',
      );
      audioMapLabel = '[a_final]';
    }

    final filterComplex = filterParts.join(';');
    final crf = project.exportResolution == ExportResolution.fullHd1080p
        ? 20
        : 23;
    final preset = project.exportResolution == ExportResolution.fullHd1080p
        ? 'medium'
        : 'veryfast';

    final audioMaps = audioMapLabel != null
        ? '-map "$audioMapLabel" -c:a aac -b:a 192k -ar 44100'
        : '-an';

    final command =
        '-y ${inputs.toString()}'
        '-filter_complex "$filterComplex" '
        '-map "[v_final]" $audioMaps '
        '-t $durStr -c:v libx264 -preset $preset -crf $crf '
        '-pix_fmt yuv420p -movflags +faststart '
        '"${_escapeCli(finalOutputPath)}"';

    await _executeWithProgress(
      command: command,
      expectedDurationMs: (totalDuration * 1000).round(),
      onProgress: onComposeProgress,
    );
  }

  String _buildDrawTextFilter({
    required String text,
    required TextOverlayConfig config,
    required int width,
    required int height,
    required String? fontFilePath,
  }) {
    final escaped = _escapeDrawtext(text);
    final baseFontSize = (width * 0.052 * config.fontSizeScale).round().clamp(
      24,
      96,
    );
    final hexColor =
        '0x${config.textColorValue.toRadixString(16).padLeft(8, '0').substring(2)}';
    final bgHexColor =
        '0x${config.backgroundColorValue.toRadixString(16).padLeft(8, '0').substring(2)}';

    final yExpr = switch (config.position) {
      TextPosition.top => '${(height * 0.10).round()}',
      TextPosition.center => '(h-text_h)/2',
      TextPosition.bottom => '${(height * 0.80).round()}-text_h',
    };

    final fontArg = fontFilePath != null
        ? "fontfile='${_escapeFilterPath(fontFilePath)}':"
        : '';

    final boxArg = config.hasBackgroundPill
        ? ':box=1:boxcolor=$bgHexColor@0.75:boxborderw=20'
        : ':shadowcolor=black@0.65:shadowx=2:shadowy=2';

    return "drawtext=${fontArg}text='$escaped':"
        'fontsize=$baseFontSize:fontcolor=$hexColor:'
        'x=(w-text_w)/2:y=$yExpr$boxArg';
  }

  /// Generates an `.ass` subtitle script for auto-synced script captions
  /// distributed cleanly across the project timeline.
  Future<String?> _generateAutoCaptionsAss({
    required VideoProject project,
    required int width,
    required int height,
    required String tempDirPath,
  }) async {
    if (!project.textOverlay.showAutoCaptions) return null;
    final script = project.voiceover.script.trim();
    if (script.isEmpty) return null;

    final chunks = _splitScriptIntoCaptionChunks(script);
    if (chunks.isEmpty) return null;

    final totalDuration = project.totalDurationSeconds;
    final totalWords = chunks.fold<int>(
      0,
      (sum, c) => sum + c.split(RegExp(r'\s+')).length,
    );

    final fontSize = (width * 0.044 * project.textOverlay.fontSizeScale)
        .round()
        .clamp(22, 110);
    final alignment = switch (project.textOverlay.position) {
      TextPosition.top => 8,
      TextPosition.center => 5,
      TextPosition.bottom => 2,
    };
    final marginV = switch (project.textOverlay.position) {
      TextPosition.top => (height * 0.14).round(),
      TextPosition.center => 0,
      TextPosition.bottom => (height * 0.11).round(),
    };

    final assColor = _colorToAssBgr(project.textOverlay.textColorValue);
    final borderStyle = project.textOverlay.hasBackgroundPill ? 3 : 1;
    final pillAssColor = _colorToAssBgr(
      project.textOverlay.backgroundColorValue,
      alphaHex: '40',
    );
    final outlineColour = project.textOverlay.hasBackgroundPill
        ? pillAssColor
        : '&H400F172A';
    final backColour = project.textOverlay.hasBackgroundPill
        ? pillAssColor
        : '&H80000000';
    final outlineSize = project.textOverlay.hasBackgroundPill
        ? (12 * project.textOverlay.fontSizeScale).round().clamp(8, 22)
        : 3;

    final fontName = switch (project.textOverlay.fontStyle) {
      TextFontStyle.modernBold => 'Sans',
      TextFontStyle.editorialSerif => 'Serif',
      TextFontStyle.cleanMono => 'Monospace',
    };

    final buffer = StringBuffer()
      ..writeln('[Script Info]')
      ..writeln('ScriptType: v4.00+')
      ..writeln('PlayResX: $width')
      ..writeln('PlayResY: $height')
      ..writeln('')
      ..writeln('[V4+ Styles]')
      ..writeln(
        'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
        'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
        'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
        'Alignment, MarginL, MarginR, MarginV, Encoding',
      )
      ..writeln(
        'Style: Default,$fontName,$fontSize,$assColor,&H000000FF,'
        '$outlineColour,$backColour,1,0,0,0,100,100,0,0,$borderStyle,'
        '$outlineSize,0,$alignment,48,48,$marginV,1',
      )
      ..writeln('')
      ..writeln('[Events]')
      ..writeln(
        'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
      );

    var cursorSec = 0.0;
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final words = chunk.split(RegExp(r'\s+')).length;
      final weight = totalWords > 0 ? words / totalWords : 1 / chunks.length;
      final chunkDur = (totalDuration * weight).clamp(
        0.9,
        totalDuration - cursorSec,
      );
      final endSec = (i == chunks.length - 1)
          ? totalDuration
          : (cursorSec + chunkDur);

      buffer.writeln(
        'Dialogue: 0,${_formatAssTime(cursorSec)},${_formatAssTime(endSec)},'
        'Default,,0,0,0,,$chunk',
      );
      cursorSec = endSec;
    }

    final assPath = p.join(tempDirPath, 'captions.ass');
    await File(assPath).writeAsString(buffer.toString());
    return assPath;
  }

  List<String> _splitScriptIntoCaptionChunks(String script) {
    final words = script
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return const [];
    final chunks = <String>[];
    const wordsPerChunk = 5;
    for (var i = 0; i < words.length; i += wordsPerChunk) {
      final end = (i + wordsPerChunk).clamp(0, words.length);
      chunks.add(words.sublist(i, end).join(' '));
    }
    return chunks;
  }

  String _colorToAssBgr(int argb, {String alphaHex = '00'}) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    return '&H$alphaHex'
        '${b.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${g.toRadixString(16).padLeft(2, '0').toUpperCase()}'
        '${r.toRadixString(16).padLeft(2, '0').toUpperCase()}';
  }

  String _formatAssTime(double seconds) {
    final clamped = seconds.clamp(0.0, 35999.0);
    final hrs = clamped ~/ 3600;
    final mins = (clamped % 3600) ~/ 60;
    final secs = clamped % 60;
    final wholeSecs = secs.floor();
    final centis = ((secs - wholeSecs) * 100).round().clamp(0, 99);
    return '$hrs:${mins.toString().padLeft(2, '0')}:'
        '${wholeSecs.toString().padLeft(2, '0')}.${centis.toString().padLeft(2, '0')}';
  }

  Future<String?> _materializeBundledMusic(
    MusicConfig music,
    String tempDirPath,
  ) async {
    final track = BundledMusicTrack.findById(music.bundledTrackId);
    if (track == null) return null;

    final byteData = await rootBundle.load(track.assetPath);
    final destPath = p.join(tempDirPath, '${track.id}.mp3');
    final file = File(destPath);
    await file.writeAsBytes(
      byteData.buffer.asUint8List(
        byteData.offsetInBytes,
        byteData.lengthInBytes,
      ),
    );
    return destPath;
  }

  Future<void> _executeWithProgress({
    required String command,
    required int expectedDurationMs,
    required void Function(double ratio) onProgress,
  }) async {
    final completer = Completer<void>();

    // Register real-time statistics callback via FFmpegKitConfig.
    FFmpegKitConfig.enableStatisticsCallback((statistics) {
      if (expectedDurationMs > 0) {
        final processedMs = statistics.getTime();
        if (processedMs > 0) {
          final ratio = (processedMs / expectedDurationMs).clamp(0.0, 0.99);
          onProgress(ratio);
        }
      }
    });

    await FFmpegKit.executeAsync(
      command,
      (session) async {
        final returnCode = await session.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          onProgress(1.0);
          if (!completer.isCompleted) completer.complete();
        } else if (ReturnCode.isCancel(returnCode)) {
          if (!completer.isCompleted) {
            completer.completeError(
              VideoRenderException('Render cancelled by user.'),
            );
          }
        } else {
          final logs = await session.getOutput();
          if (!completer.isCompleted) {
            completer.completeError(
              VideoRenderException(
                'FFmpeg render failed (code ${returnCode?.getValue()}): '
                '${_tailLogs(logs)}',
              ),
            );
          }
        }
      },
      null,
      (statistics) {
        if (expectedDurationMs > 0) {
          final processedMs = statistics.getTime();
          if (processedMs > 0) {
            onProgress((processedMs / expectedDurationMs).clamp(0.0, 0.99));
          }
        }
      },
    );

    return completer.future;
  }

  String _tailLogs(String? logs) {
    if (logs == null || logs.isEmpty) return 'No logs available';
    final lines = logs.trim().split('\n');
    final start = (lines.length - 5).clamp(0, lines.length);
    return lines.sublist(start).join(' | ');
  }

  String _escapeCli(String path) => path.replaceAll('"', '\\"');

  String _escapeFilterPath(String path) =>
      path.replaceAll('\\', '/').replaceAll(':', '\\:').replaceAll("'", "\\'");

  String _escapeDrawtext(String text) => text
      .replaceAll('\\', '\\\\')
      .replaceAll(':', '\\:')
      .replaceAll("'", "\\'")
      .replaceAll('%', '\\%');
}

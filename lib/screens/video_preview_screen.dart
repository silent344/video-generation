import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../theme/app_theme.dart';
import '../widgets/gradient_button.dart';

/// Final Export & Preview Screen featuring full-bleed `video_player`,
/// scrubbing controls, one-tap Save to Phone Gallery (`gal`), and native Share (`share_plus`).
class VideoPreviewScreen extends StatefulWidget {
  const VideoPreviewScreen({
    super.key,
    required this.videoPath,
    required this.projectTitle,
  });

  final String videoPath;
  final String projectTitle;

  @override
  State<VideoPreviewScreen> createState() => _VideoPreviewScreenState();
}

class _VideoPreviewScreenState extends State<VideoPreviewScreen> {
  late final VideoPlayerController _controller;
  bool _initialized = false;
  bool _isSaving = false;
  bool _savedToGallery = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    _controller = VideoPlayerController.file(File(widget.videoPath));
    try {
      await _controller.initialize();
      await _controller.setLooping(true);
      await _controller.play();
      _controller.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) {
        setState(() => _initialized = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadError = 'Unable to load rendered video: $e');
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _saveToGallery() async {
    setState(() => _isSaving = true);
    try {
      var hasPermission = await Gal.hasPermission();
      if (!hasPermission) {
        hasPermission = await Gal.requestPermission();
      }
      if (!hasPermission) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Photo library permission is required to save.'),
            ),
          );
        }
        return;
      }

      await Gal.putVideo(widget.videoPath);
      HapticFeedback.heavyImpact();
      if (mounted) {
        setState(() => _savedToGallery = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved HD MP4 to your Phone Gallery!'),
            backgroundColor: AppTheme.success,
          ),
        );
      }
    } on GalException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gallery export error: ${e.type.message}'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareVideo() async {
    HapticFeedback.lightImpact();
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset.zero) & box.size
        : null;

    await SharePlus.instance.share(
      ShareParams(
        text: '${widget.projectTitle} — created offline with ReelCraft Studio',
        files: [XFile(widget.videoPath)],
        sharePositionOrigin: origin,
      ),
    );
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final fileSizeMb = File(widget.videoPath).existsSync()
        ? (File(widget.videoPath).lengthSync() / (1024 * 1024)).toStringAsFixed(
            1,
          )
        : '0.0';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.projectTitle),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.successTint,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'MP4 • $fileSizeMb MB',
              style: const TextStyle(
                color: Color(0xFF047857),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Video Preview Stage
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _loadError != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _loadError!,
                              style: const TextStyle(color: Colors.white),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      : !_initialized
                      ? const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      : GestureDetector(
                          onTap: () {
                            if (_controller.value.isPlaying) {
                              _controller.pause();
                            } else {
                              _controller.play();
                            }
                          },
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Center(
                                child: AspectRatio(
                                  aspectRatio: _controller.value.aspectRatio,
                                  child: VideoPlayer(_controller),
                                ),
                              ),
                              AnimatedOpacity(
                                duration: const Duration(milliseconds: 180),
                                opacity: _controller.value.isPlaying
                                    ? 0.0
                                    : 1.0,
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(32),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 38,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Playback Scrubber Card
              if (_initialized)
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: AppTheme.cardDecoration,
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (_controller.value.isPlaying) {
                            _controller.pause();
                          } else {
                            _controller.play();
                          }
                        },
                        icon: Icon(
                          _controller.value.isPlaying
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          color: AppTheme.primary,
                        ),
                      ),
                      Text(
                        _formatDuration(_controller.value.position),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                      Expanded(
                        child: Slider(
                          value: _controller.value.position.inMilliseconds
                              .toDouble()
                              .clamp(
                                0,
                                _controller.value.duration.inMilliseconds
                                    .toDouble()
                                    .clamp(1, double.infinity),
                              ),
                          max: _controller.value.duration.inMilliseconds
                              .toDouble()
                              .clamp(1, double.infinity),
                          onChanged: (ms) {
                            _controller.seekTo(
                              Duration(milliseconds: ms.round()),
                            );
                          },
                        ),
                      ),
                      Text(
                        _formatDuration(_controller.value.duration),
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),

              // Export Actions
              Row(
                children: [
                  Expanded(
                    child: GradientButton(
                      label: _savedToGallery
                          ? 'Saved to Gallery'
                          : 'Save to Gallery',
                      icon: _savedToGallery
                          ? Icons.check_circle_rounded
                          : Icons.download_rounded,
                      isLoading: _isSaving,
                      onPressed: _saveToGallery,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _shareVideo,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppTheme.surface,
                        foregroundColor: AppTheme.textPrimary,
                        side: const BorderSide(color: AppTheme.border),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.ios_share_rounded, size: 19),
                      label: const Text(
                        'Share',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

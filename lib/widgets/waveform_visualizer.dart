import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Live animated audio waveform bars driven by `record`'s amplitude stream.
class WaveformVisualizer extends StatefulWidget {
  const WaveformVisualizer({
    super.key,
    required this.amplitudeStream,
    required this.isRecording,
    this.barCount = 28,
  });

  final Stream<double> amplitudeStream;
  final bool isRecording;
  final int barCount;

  @override
  State<WaveformVisualizer> createState() => _WaveformVisualizerState();
}

class _WaveformVisualizerState extends State<WaveformVisualizer> {
  late final List<double> _levels;
  StreamSubscription<double>? _sub;

  @override
  void initState() {
    super.initState();
    _levels = List<double>.filled(widget.barCount, 0.12);
    _sub = widget.amplitudeStream.listen((value) {
      if (!mounted || !widget.isRecording) return;
      setState(() {
        _levels.removeAt(0);
        _levels.add(value.clamp(0.08, 1.0));
      });
    });
  }

  @override
  void didUpdateWidget(covariant WaveformVisualizer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isRecording && oldWidget.isRecording) {
      setState(() {
        for (var i = 0; i < _levels.length; i++) {
          _levels[i] = 0.12;
        }
      });
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: widget.isRecording
            ? AppTheme.secondaryTint.withValues(alpha: 0.45)
            : AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: widget.isRecording
              ? AppTheme.secondary.withValues(alpha: 0.4)
              : AppTheme.border,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: List.generate(widget.barCount, (index) {
          final level = _levels[index];
          return AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: 4,
            height: 8 + (level * 36),
            decoration: BoxDecoration(
              color: widget.isRecording
                  ? AppTheme.secondary
                  : AppTheme.textMuted.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(4),
            ),
          );
        }),
      ),
    );
  }
}

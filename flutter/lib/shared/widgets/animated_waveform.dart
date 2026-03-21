import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Animated waveform visualiser for the Now Playing screen.
/// Bars animate with sinusoidal motion while playing; freeze when paused.
class AnimatedWaveform extends StatefulWidget {
  final bool isPlaying;
  final Color color;
  final int barCount;
  final double height;

  const AnimatedWaveform({
    super.key,
    required this.isPlaying,
    this.color = const Color(0xFFFF9500),
    this.barCount = 28,
    this.height = 36,
  });

  @override
  State<AnimatedWaveform> createState() => _AnimatedWaveformState();
}

class _AnimatedWaveformState extends State<AnimatedWaveform>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.isPlaying) _controller.repeat();
  }

  @override
  void didUpdateWidget(AnimatedWaveform old) {
    super.didUpdateWidget(old);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => CustomPaint(
        size: Size(double.infinity, widget.height),
        painter: _WaveformPainter(
          progress: _controller.value,
          isPlaying: widget.isPlaying,
          barCount: widget.barCount,
          color: widget.color,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  final double progress;
  final bool isPlaying;
  final int barCount;
  final Color color;

  const _WaveformPainter({
    required this.progress,
    required this.isPlaying,
    required this.barCount,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = (size.width / barCount) * 0.55;

    final spacing = size.width / barCount;
    final midY = size.height / 2;
    final maxAmp = size.height * 0.45;
    final minAmp = size.height * 0.06;

    for (int i = 0; i < barCount; i++) {
      double amp;
      if (isPlaying) {
        // Each bar has a distinct phase offset to create a flowing wave
        final phase = (i / barCount) * math.pi * 2;
        final wave1 = math.sin(progress * math.pi * 2 + phase);
        final wave2 = math.sin(progress * math.pi * 4 + phase * 1.3) * 0.4;
        final combined = ((wave1 + wave2) / 1.4).abs();
        amp = minAmp + combined * (maxAmp - minAmp);
      } else {
        // Paused — static low bars
        amp = minAmp + (math.sin(i * 0.8) * 0.5 + 0.5) * (maxAmp * 0.3 - minAmp);
      }

      final x = spacing * i + spacing / 2;
      canvas.drawLine(
        Offset(x, midY - amp),
        Offset(x, midY + amp),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.progress != progress || old.isPlaying != isPlaying;
}

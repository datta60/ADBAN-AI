import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/adban_theme.dart';

enum VoiceOrbMode { idle, listening, thinking, speaking, error }

class VoiceOrb extends StatefulWidget {
  const VoiceOrb({super.key, required this.mode, this.size = 220, this.onTap});

  final VoiceOrbMode mode;
  final double size;
  final VoidCallback? onTap;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (primary, secondary) = switch (widget.mode) {
      VoiceOrbMode.listening => (
        AdbanColors.emerald,
        theme.colorScheme.primary,
      ),
      VoiceOrbMode.thinking => (
        theme.colorScheme.secondary,
        theme.colorScheme.primary,
      ),
      VoiceOrbMode.speaking => (
        theme.colorScheme.primary,
        theme.colorScheme.secondary,
      ),
      VoiceOrbMode.error => (AdbanColors.crimson, AdbanColors.amber),
      VoiceOrbMode.idle => (
        theme.colorScheme.primary,
        theme.colorScheme.secondary,
      ),
    };

    return Semantics(
      button: widget.onTap != null,
      label: 'ADBAN AI Voice Orb',
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                painter: _VoiceOrbPainter(
                  progress: _controller.value,
                  mode: widget.mode,
                  primary: primary,
                  secondary: secondary,
                  surface: theme.colorScheme.surface,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VoiceOrbPainter extends CustomPainter {
  _VoiceOrbPainter({
    required this.progress,
    required this.mode,
    required this.primary,
    required this.secondary,
    required this.surface,
  });

  final double progress;
  final VoiceOrbMode mode;
  final Color primary;
  final Color secondary;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width * 0.46;
    final theta = progress * math.pi * 2;

    final amplitude = switch (mode) {
      VoiceOrbMode.idle => 0.04,
      VoiceOrbMode.listening => 0.14,
      VoiceOrbMode.thinking => 0.10,
      VoiceOrbMode.speaking => 0.19,
      VoiceOrbMode.error => 0.05,
    };

    // Subtle outer resonance rings
    for (var i = 0; i < 3; i++) {
      final phase = theta + i * (math.pi * 2 / 3);
      final ringScale = 0.72 + (i * 0.11) + math.sin(phase) * amplitude * 0.35;
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = (i.isEven ? primary : secondary).withValues(
          alpha: 0.28 - i * 0.06,
        );
      canvas.drawCircle(center, maxR * ringScale, ringPaint);
    }

    // Core harmonic wave ring
    final wavePath = Path();
    const segments = 72;
    for (var i = 0; i <= segments; i++) {
      final angle = (i / segments) * math.pi * 2;
      final waveFreq = mode == VoiceOrbMode.thinking
          ? 6
          : mode == VoiceOrbMode.speaking
          ? 5
          : 4;
      final harmonic =
          math.sin(angle * waveFreq + theta * 2) *
          math.cos(angle * 2 - theta) *
          amplitude;
      final r = maxR * (0.58 + harmonic);
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        wavePath.moveTo(pt.dx, pt.dy);
      } else {
        wavePath.lineTo(pt.dx, pt.dy);
      }
    }
    wavePath.close();

    final orbFill = Paint()
      ..shader = RadialGradient(
        colors: [
          primary.withValues(alpha: 0.36),
          secondary.withValues(alpha: 0.24),
          surface.withValues(alpha: 0.9),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: maxR * 0.7));

    final orbStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..shader = SweepGradient(
        colors: [primary, secondary, primary],
        transform: GradientRotation(theta),
      ).createShader(Rect.fromCircle(center: center, radius: maxR * 0.65));

    canvas.drawPath(wavePath, orbFill);
    canvas.drawPath(wavePath, orbStroke);

    // Center core pulse
    final coreR = maxR * (0.16 + math.sin(theta * 2) * amplitude * 0.18);
    canvas.drawCircle(
      center,
      coreR,
      Paint()..color = primary.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(covariant _VoiceOrbPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.mode != mode ||
        oldDelegate.primary != primary;
  }
}

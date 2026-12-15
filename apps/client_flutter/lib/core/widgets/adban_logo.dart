import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class AdbanLogo extends StatelessWidget {
  const AdbanLogo({
    super.key,
    this.size = 36,
    this.showText = true,
    this.subtitle,
  });

  final double size;
  final bool showText;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    final secondary = theme.colorScheme.secondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _AdbanEmblemPainter(
              primary: primary,
              secondary: secondary,
              surface: theme.colorScheme.surface,
            ),
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'ADBAN AI',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _AdbanEmblemPainter extends CustomPainter {
  _AdbanEmblemPainter({
    required this.primary,
    required this.secondary,
    required this.surface,
  });

  final Color primary;
  final Color secondary;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.45;

    final hexPath = Path();
    for (var i = 0; i < 6; i++) {
      final angle = (math.pi / 3) * i - math.pi / 2;
      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        hexPath.moveTo(point.dx, point.dy);
      } else {
        hexPath.lineTo(point.dx, point.dy);
      }
    }
    hexPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          primary.withValues(alpha: 0.22),
          secondary.withValues(alpha: 0.26),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, size.width * 0.055)
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [primary, secondary],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawPath(hexPath, fillPaint);
    canvas.drawPath(hexPath, strokePaint);

    // Inner neural core ("A" apex + intelligence node)
    final corePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.6, size.width * 0.06)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = primary;

    final aPath = Path()
      ..moveTo(center.dx - radius * 0.34, center.dy + radius * 0.32)
      ..lineTo(center.dx, center.dy - radius * 0.38)
      ..lineTo(center.dx + radius * 0.34, center.dy + radius * 0.32);

    canvas.drawPath(aPath, corePaint);
    canvas.drawCircle(
      Offset(center.dx, center.dy + radius * 0.08),
      radius * 0.12,
      Paint()..color = secondary,
    );
  }

  @override
  bool shouldRepaint(covariant _AdbanEmblemPainter oldDelegate) {
    return oldDelegate.primary != primary || oldDelegate.secondary != secondary;
  }
}

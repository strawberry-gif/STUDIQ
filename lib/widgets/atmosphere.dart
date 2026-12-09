import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/design.dart';

class Atmosphere extends StatelessWidget {
  const Atmosphere({
    super.key,
    required this.child,
    this.showDots = true,
    this.glow = true,
  });

  final Widget child;
  final bool showDots;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            palette.backgroundTop,
            palette.background,
            palette.backgroundBottom,
          ],
          stops: const [0, 0.46, 1],
        ),
      ),
      child: Stack(
        children: [
          if (glow) ...[
            Positioned(
              top: -150,
              right: -90,
              child: _Glow(
                size: 340,
                color: palette.accent,
                opacity: palette.isDark ? 0.20 : 0.14,
              ),
            ),
            Positioned(
              top: 250,
              left: -150,
              child: _Glow(
                size: 300,
                color: palette.isDark
                    ? const Color(0xFF2F6D5B)
                    : const Color(0xFFE4B97A),
                opacity: palette.isDark ? 0.14 : 0.11,
              ),
            ),
          ],
          if (showDots)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _DotPainter(
                    color: palette.ink.withValues(
                      alpha: palette.isDark ? 0.035 : 0.028,
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color, required this.opacity});

  final double size;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: opacity * 0.4),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    const gap = 26.0;
    for (var y = 14.0; y < size.height; y += gap) {
      for (var x = 14.0; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter oldDelegate) => oldDelegate.color != color;
}

class ScreenBody extends StatelessWidget {
  const ScreenBody({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
    this.bottomPadding = 128,
  });

  final Widget child;
  final EdgeInsets padding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(
          padding: padding.copyWith(bottom: bottomPadding),
          child: child,
        ),
      ),
    );
  }
}

class SoftDivider extends StatelessWidget {
  const SoftDivider({super.key, this.indent = 0, this.endIndent = 0});

  final double indent;
  final double endIndent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent, right: endIndent),
      child: Divider(
        height: 1,
        thickness: 1,
        color: context.palette.border.withValues(alpha: 0.75),
      ),
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40, this.showWordmark = false});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [palette.accent, palette.accentDeep],
            ),
            borderRadius: BorderRadius.circular(size * 0.32),
            boxShadow: [
              BoxShadow(
                color: palette.accent.withValues(alpha: 0.28),
                blurRadius: 16,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: CustomPaint(painter: _LogoPainter()),
        ),
        if (showWordmark) ...[
          const SizedBox(width: 10),
          Text(
            'STUDIQ',
            style: context.text.titleLarge?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.2,
            ),
          ),
        ],
      ],
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..color = Colors.white;
    final path = Path();
    final cx = w / 2;
    final cy = h / 2;
    path.moveTo(cx, cy - h * 0.25);
    path.quadraticBezierTo(cx + w * 0.06, cy - h * 0.05, cx + w * 0.25, cy);
    path.quadraticBezierTo(cx + w * 0.06, cy + h * 0.05, cx, cy + h * 0.25);
    path.quadraticBezierTo(cx - w * 0.06, cy + h * 0.05, cx - w * 0.25, cy);
    path.quadraticBezierTo(cx - w * 0.06, cy - h * 0.05, cx, cy - h * 0.25);
    canvas.drawPath(path, paint);
    canvas.drawCircle(
      Offset(w * 0.72, h * 0.29),
      w * 0.05,
      paint..color = Colors.white.withValues(alpha: 0.8),
    );
    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(cx, cy), radius: w * 0.35),
      math.pi * 0.2,
      math.pi * 0.55,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

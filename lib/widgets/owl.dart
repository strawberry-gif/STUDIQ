import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/design.dart';
import '../services/companion_engine.dart';
import 'controls.dart';

class CompanionOwl extends StatefulWidget {
  const CompanionOwl({
    super.key,
    required this.mood,
    this.size = 100,
    this.animate = true,
    this.onTap,
  });

  final CompanionMood mood;
  final double size;
  final bool animate;
  final VoidCallback? onTap;

  @override
  State<CompanionOwl> createState() => _CompanionOwlState();
}

class _CompanionOwlState extends State<CompanionOwl>
    with TickerProviderStateMixin {
  late final AnimationController _bob;
  late final AnimationController _blink;
  late final AnimationController _bop;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
    _bop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    if (widget.animate) {
      _bob.repeat();
      _blink.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant CompanionOwl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      if (widget.animate) {
        _bob.repeat();
        _blink.repeat();
      } else {
        _bob.stop();
        _blink.stop();
      }
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    _blink.dispose();
    _bop.dispose();
    super.dispose();
  }

  void _handleTap() {
    HapticFeedback.lightImpact();
    _bop.forward(from: 0);
    widget.onTap?.call();
  }

  double get _blinkValue {
    final t = _blink.value;
    if (t > 0.94 || t < 0.02) return 0.08;
    if (t > 0.92 || t < 0.04) return 0.45;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: 'Quill, your study companion. ${widget.mood.label}.',
      button: widget.onTap != null,
      child: GestureDetector(
        onTap: _handleTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_bob, _blink, _bop]),
            builder: (context, _) {
              final bob = widget.animate
                  ? math.sin(_bob.value * math.pi * 2) * widget.size * 0.012
                  : 0.0;
              final bop = math.sin(_bop.value * math.pi) * -widget.size * 0.035;
              return Transform.translate(
                offset: Offset(0, bob + bop),
                child: CustomPaint(
                  painter: _OwlPainter(
                    mood: widget.mood,
                    blink: _blinkValue,
                    bodyTop: palette.isDark
                        ? const Color(0xFF6C5AB0)
                        : const Color(0xFF5A489C),
                    bodyBottom: palette.isDark
                        ? const Color(0xFF3E2F72)
                        : const Color(0xFF392A69),
                    accent: palette.accent,
                    face: const Color(0xFFF7EBD8),
                    faceShadow: const Color(0xFFEADBC3),
                    beak: const Color(0xFFE0A84A),
                    dark: const Color(0xFF2B2145),
                    isDark: palette.isDark,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OwlPainter extends CustomPainter {
  _OwlPainter({
    required this.mood,
    required this.blink,
    required this.bodyTop,
    required this.bodyBottom,
    required this.accent,
    required this.face,
    required this.faceShadow,
    required this.beak,
    required this.dark,
    required this.isDark,
  });

  final CompanionMood mood;
  final double blink;
  final Color bodyTop;
  final Color bodyBottom;
  final Color accent;
  final Color face;
  final Color faceShadow;
  final Color beak;
  final Color dark;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 100;
    canvas.save();
    canvas.scale(scale, scale);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 90), width: 46, height: 8),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
    );

    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bodyTop, bodyBottom],
      ).createShader(const Rect.fromLTWH(20, 20, 60, 70));

    // Ear tufts
    final tuftPaint = Paint()..color = bodyBottom;
    final leftTuft = Path()
      ..moveTo(30, 27)
      ..quadraticBezierTo(23, 15, 36, 20)
      ..quadraticBezierTo(34, 24, 38, 31)
      ..close();
    final rightTuft = Path()
      ..moveTo(70, 27)
      ..quadraticBezierTo(77, 15, 64, 20)
      ..quadraticBezierTo(66, 24, 62, 31)
      ..close();
    canvas.drawPath(leftTuft, tuftPaint);
    canvas.drawPath(rightTuft, tuftPaint);

    // Wings behind body
    canvas.save();
    canvas.translate(27, 58);
    canvas.rotate(0.18);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 15, height: 33),
      Paint()..color = bodyBottom.withValues(alpha: 0.95),
    );
    canvas.restore();
    canvas.save();
    canvas.translate(73, 58);
    canvas.rotate(-0.18);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 15, height: 33),
      Paint()..color = bodyBottom.withValues(alpha: 0.95),
    );
    canvas.restore();

    // Body
    final body = Path()
      ..moveTo(50, 22)
      ..cubicTo(29, 22, 21, 38, 22, 57)
      ..cubicTo(23, 77, 36, 87, 50, 87)
      ..cubicTo(64, 87, 77, 77, 78, 57)
      ..cubicTo(79, 38, 71, 22, 50, 22)
      ..close();
    canvas.drawPath(body, bodyPaint);

    // Belly
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 64), width: 33, height: 35),
      Paint()..color = face.withValues(alpha: 0.95),
    );
    final bellyMark = Paint()
      ..color = faceShadow.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = 60.0 + i * 5.5;
      canvas.drawArc(
        Rect.fromCenter(center: Offset(45, y), width: 8, height: 5),
        0.2,
        2.6,
        false,
        bellyMark,
      );
      canvas.drawArc(
        Rect.fromCenter(center: Offset(55, y), width: 8, height: 5),
        0.2,
        2.6,
        false,
        bellyMark,
      );
    }

    // Face discs
    final discPaint = Paint()..color = face;
    canvas.drawCircle(const Offset(39, 42), 15.5, discPaint);
    canvas.drawCircle(const Offset(61, 42), 15.5, discPaint);
    final discShadow = Paint()..color = faceShadow.withValues(alpha: 0.6);
    canvas.drawCircle(
      const Offset(39, 42),
      15.5,
      Paint()
        ..color = faceShadow.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(
      const Offset(61, 42),
      15.5,
      Paint()
        ..color = faceShadow.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    canvas.drawCircle(const Offset(50, 33), 8, discShadow..color = face);

    // Eyes
    _paintEyes(canvas);

    // Beak
    final beakPath = Path()
      ..moveTo(46.5, 49)
      ..lineTo(53.5, 49)
      ..lineTo(50, 55.5)
      ..close();
    canvas.drawPath(beakPath, Paint()..color = beak);

    // Feet
    final footPaint = Paint()
      ..color = beak
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(43, 85), const Offset(43, 89), footPaint);
    canvas.drawLine(const Offset(57, 85), const Offset(57, 89), footPaint);
    canvas.drawLine(const Offset(40, 89), const Offset(46, 89), footPaint);
    canvas.drawLine(const Offset(54, 89), const Offset(60, 89), footPaint);

    // Scarf
    final scarfPaint = Paint()..color = accent;
    final scarf = RRect.fromRectAndRadius(
      const Rect.fromLTWH(35, 73, 30, 6.5),
      const Radius.circular(3),
    );
    canvas.drawRRect(scarf, scarfPaint);
    final tail = Path()
      ..moveTo(62, 76)
      ..lineTo(71, 81)
      ..lineTo(68, 85)
      ..lineTo(61, 80)
      ..close();
    canvas.drawPath(tail, scarfPaint);

    // Accessories
    _paintAccessory(canvas);

    canvas.restore();
  }

  void _paintEyes(Canvas canvas) {
    final happy =
        mood == CompanionMood.happy ||
        mood == CompanionMood.celebrating ||
        mood == CompanionMood.greeting;
    final resting = mood == CompanionMood.resting;
    final studying = mood == CompanionMood.studying;
    final thinking = mood == CompanionMood.thinking;

    if (happy) {
      final paint = Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(39, 43), width: 10, height: 8),
        math.pi * 0.1,
        math.pi * 0.8,
        false,
        paint,
      );
      canvas.drawArc(
        Rect.fromCenter(center: const Offset(61, 43), width: 10, height: 8),
        math.pi * 0.1,
        math.pi * 0.8,
        false,
        paint,
      );
      return;
    }

    if (resting) {
      final paint = Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(34, 43), const Offset(44, 43), paint);
      canvas.drawLine(const Offset(56, 43), const Offset(66, 43), paint);
      return;
    }

    final eyeHeight = 12.5 * blink.clamp(0.08, 1.0);
    for (final x in [39.0, 61.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, 42.5),
          width: 12.5,
          height: eyeHeight,
        ),
        Paint()..color = dark,
      );
      if (blink > 0.4) {
        final pupilOffset = thinking
            ? const Offset(1.2, -1.6)
            : studying
            ? const Offset(0, 1.2)
            : Offset.zero;
        canvas.drawCircle(
          Offset(x, 42) + pupilOffset,
          5.1,
          Paint()..color = const Color(0xFF5B4A9A).withValues(alpha: 0.55),
        );
        canvas.drawCircle(
          Offset(x, 43) + pupilOffset,
          2.6,
          Paint()..color = Colors.white.withValues(alpha: 0.9),
        );
        canvas.drawCircle(
          Offset(x - 2.6, 39.5) + pupilOffset,
          1.6,
          Paint()..color = Colors.white,
        );
      }
    }

    if (studying) {
      final browPaint = Paint()
        ..color = dark
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        const Offset(33, 34.5),
        const Offset(44, 35.5),
        browPaint,
      );
      canvas.drawLine(
        const Offset(56, 35.5),
        const Offset(67, 34.5),
        browPaint,
      );
    }
  }

  void _paintAccessory(Canvas canvas) {
    switch (mood) {
      case CompanionMood.studying:
        final bookPaint = Paint()..color = const Color(0xFFF4E7D3);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(32, 73, 36, 14),
            const Radius.circular(3),
          ),
          bookPaint,
        );
        final pageLine = Paint()
          ..color = accent.withValues(alpha: 0.6)
          ..strokeWidth = 1;
        canvas.drawLine(const Offset(50, 74), const Offset(50, 86), pageLine);
        canvas.drawLine(const Offset(36, 78), const Offset(46, 78), pageLine);
        canvas.drawLine(const Offset(54, 78), const Offset(64, 78), pageLine);
        break;
      case CompanionMood.thinking:
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(75 + i * 5.2, 26 - i * 4.5),
            2.2 + i * 0.9,
            Paint()..color = accent.withValues(alpha: 0.55 - i * 0.1),
          );
        }
        break;
      case CompanionMood.reminding:
        final bellPaint = Paint()..color = beak;
        final bell = Path()
          ..moveTo(76, 31)
          ..quadraticBezierTo(71, 28, 73, 21)
          ..quadraticBezierTo(75, 16, 79, 17)
          ..quadraticBezierTo(84, 19, 82, 27)
          ..quadraticBezierTo(85, 30, 76, 31)
          ..close();
        canvas.drawPath(bell, bellPaint);
        canvas.drawCircle(const Offset(78, 33), 1.6, bellPaint);
        break;
      case CompanionMood.celebrating:
        final colors = [accent, beak, const Color(0xFF68C99B), face];
        for (var i = 0; i < 8; i++) {
          final angle = i * math.pi / 4 + 0.4;
          final center = Offset(
            50 + math.cos(angle) * 40,
            42 + math.sin(angle) * 38,
          );
          canvas.drawCircle(
            center,
            1.5 + (i % 3),
            Paint()..color = colors[i % colors.length].withValues(alpha: 0.8),
          );
        }
        _star(canvas, const Offset(82, 22), 3.2, beak);
        _star(canvas, const Offset(20, 30), 2.4, accent);
        break;
      case CompanionMood.happy:
        _star(canvas, const Offset(20, 29), 2.8, beak);
        _star(canvas, const Offset(82, 34), 2.2, accent);
        break;
      case CompanionMood.encouraging:
        final heart = Paint()..color = const Color(0xFFD9664F);
        final path = Path()
          ..moveTo(82, 30)
          ..cubicTo(78, 26, 76, 32, 82, 37)
          ..cubicTo(88, 32, 86, 26, 82, 30);
        canvas.drawPath(path, heart);
        break;
      case CompanionMood.resting:
        _z(canvas, const Offset(78, 24), 1.0);
        _z(canvas, const Offset(85, 17), 0.7);
        break;
      case CompanionMood.greeting:
        _star(canvas, const Offset(81, 27), 2.6, beak);
        break;
      case CompanionMood.idle:
        break;
    }
  }

  void _star(Canvas canvas, Offset center, double radius, Color color) {
    final paint = Paint()..color = color;
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2;
      path.moveTo(center.dx, center.dy);
      path.lineTo(
        center.dx + math.cos(angle) * radius,
        center.dy + math.sin(angle) * radius,
      );
      path.lineTo(
        center.dx + math.cos(angle + math.pi / 4) * radius * 0.36,
        center.dy + math.sin(angle + math.pi / 4) * radius * 0.36,
      );
    }
    canvas.drawPath(path, paint);
  }

  void _z(Canvas canvas, Offset offset, double scale) {
    final painter = TextPainter(
      text: TextSpan(
        text: 'z',
        style: TextStyle(
          color: accent.withValues(alpha: 0.75),
          fontFamily: AppTheme.font,
          fontWeight: FontWeight.w800,
          fontSize: 13 * scale,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_OwlPainter oldDelegate) =>
      oldDelegate.mood != mood ||
      oldDelegate.blink != blink ||
      oldDelegate.accent != accent ||
      oldDelegate.bodyTop != bodyTop;
}

class CompanionCard extends StatelessWidget {
  const CompanionCard({
    super.key,
    required this.moment,
    this.onTap,
    this.onAction,
    this.compact = false,
  });

  final CompanionMoment moment;
  final VoidCallback? onTap;
  final VoidCallback? onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              palette.accentSoft.withValues(
                alpha: palette.isDark ? 0.85 : 0.72,
              ),
              palette.surface.withValues(alpha: 0.94),
            ],
          ),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: palette.accent.withValues(alpha: 0.16)),
          boxShadow: context.softShadow,
        ),
        child: Row(
          children: [
            CompanionOwl(
              mood: moment.mood,
              size: compact ? 76 : 92,
              onTap: onTap,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'Quill',
                        style: context.text.titleMedium?.copyWith(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          moment.mood.label,
                          style: context.text.labelSmall?.copyWith(
                            fontSize: 8.5,
                            letterSpacing: 0.3,
                            color: palette.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    moment.message,
                    maxLines: compact ? 3 : 4,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(
                      fontSize: 12.4,
                      height: 1.45,
                      color: palette.ink.withValues(alpha: 0.86),
                    ),
                  ),
                  if (moment.actionLabel != null && onAction != null) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: onAction,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceStrong,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: palette.accent.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              moment.actionLabel!,
                              style: context.text.labelMedium?.copyWith(
                                fontSize: 11,
                                color: palette.accent,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 12,
                              color: palette.accent,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/design.dart';
import '../core/utils.dart';
import '../state/app_state.dart';

class RingProgress extends StatelessWidget {
  const RingProgress({
    super.key,
    required this.value,
    this.size = 92,
    this.stroke = 9,
    this.color,
    this.trackColor,
    this.child,
    this.gradientEnd,
  });

  final double value;
  final double size;
  final double stroke;
  final Color? color;
  final Color? trackColor;
  final Widget? child;
  final Color? gradientEnd;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            value: animated,
            stroke: stroke,
            color: color ?? palette.accent,
            endColor: gradientEnd ?? palette.accentDeep,
            trackColor: trackColor ?? palette.surfaceMuted,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.stroke,
    required this.color,
    required this.endColor,
    required this.trackColor,
  });

  final double value;
  final double stroke;
  final Color color;
  final Color endColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - stroke) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = trackColor;
    canvas.drawCircle(center, radius, track);
    if (value <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: -math.pi / 2,
        endAngle: -math.pi / 2 + math.pi * 2,
        colors: [color, endColor],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, paint);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

class MiniBars extends StatelessWidget {
  const MiniBars({
    super.key,
    required this.values,
    this.labels,
    this.height = 98,
    this.color,
    this.showValues = false,
    this.suffix = '',
    this.highlightLast = false,
  });

  final List<double> values;
  final List<String>? labels;
  final double height;
  final Color? color;
  final bool showValues;
  final String suffix;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maxValue = values.isEmpty ? 0.0 : values.reduce(math.max);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (showValues && values[i] > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '${values[i].round()}$suffix',
                              style: context.text.labelSmall?.copyWith(
                                fontSize: 9,
                                letterSpacing: 0,
                                color: palette.muted,
                              ),
                            ),
                          ),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: values[i] / safeMax),
                          duration: Duration(milliseconds: 420 + i * 45),
                          curve: Curves.easeOutCubic,
                          builder: (context, fraction, _) {
                            final active =
                                highlightLast &&
                                i == values.length - 1 &&
                                values[i] > 0;
                            return Container(
                              height: math.max(
                                4,
                                (height - (showValues ? 20 : 0)) * fraction,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: active
                                      ? [palette.accent, palette.accentDeep]
                                      : [
                                          (color ?? palette.accent).withValues(
                                            alpha: 0.85,
                                          ),
                                          (color ?? palette.accent).withValues(
                                            alpha: 0.35,
                                          ),
                                        ],
                                ),
                                borderRadius: BorderRadius.circular(7),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (labels != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < labels!.length; i++)
                Expanded(
                  child: Text(
                    labels![i],
                    textAlign: TextAlign.center,
                    style: context.text.labelSmall?.copyWith(
                      fontSize: 9.5,
                      letterSpacing: 0.1,
                      color: highlightLast && i == labels!.length - 1
                          ? palette.accent
                          : palette.muted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class GradeLineChart extends StatelessWidget {
  const GradeLineChart({
    super.key,
    required this.values,
    this.height = 168,
    this.lowerBound = 50,
    this.upperBound = 100,
    this.labels,
  });

  final List<double> values;
  final double height;
  final double lowerBound;
  final double upperBound;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LinePainter(
              values: values,
              gridColor: palette.border.withValues(alpha: 0.7),
              lineColor: palette.accent,
              fillColor: palette.accent,
              textColor: palette.muted,
              lowerBound: lowerBound,
              upperBound: upperBound,
            ),
          ),
        ),
        if (labels != null) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in labels!)
                Text(
                  label,
                  style: context.text.labelSmall?.copyWith(
                    fontSize: 9.5,
                    letterSpacing: 0.1,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.gridColor,
    required this.lineColor,
    required this.fillColor,
    required this.textColor,
    required this.lowerBound,
    required this.upperBound,
  });

  final List<double> values;
  final Color gridColor;
  final Color lineColor;
  final Color fillColor;
  final Color textColor;
  final double lowerBound;
  final double upperBound;

  @override
  void paint(Canvas canvas, Size size) {
    const left = 30.0;
    const right = 8.0;
    const top = 8.0;
    const bottom = 20.0;
    final chart = Rect.fromLTRB(
      left,
      top,
      size.width - right,
      size.height - bottom,
    );
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    final textStyle = TextStyle(
      color: textColor,
      fontSize: 9,
      fontFamily: AppTheme.font,
      fontWeight: FontWeight.w600,
    );
    for (var i = 0; i <= 2; i++) {
      final y = chart.top + chart.height * (i / 2);
      canvas.drawLine(Offset(chart.left, y), Offset(chart.right, y), gridPaint);
      final value = upperBound - (upperBound - lowerBound) * (i / 2);
      final painter = TextPainter(
        text: TextSpan(text: value.round().toString(), style: textStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        Offset(chart.left - painter.width - 6, y - painter.height / 2),
      );
    }
    if (values.isEmpty) return;

    final range = math.max(1.0, upperBound - lowerBound);
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? chart.center.dx
          : chart.left + chart.width * (i / (values.length - 1));
      final normalized = ((values[i] - lowerBound) / range).clamp(0.0, 1.0);
      final y = chart.bottom - chart.height * normalized;
      points.add(Offset(x, y));
    }

    final path = Path();
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final current = points[i];
      final next = points[i + 1];
      final midX = (current.dx + next.dx) / 2;
      path.cubicTo(midX, current.dy, midX, next.dy, next.dx, next.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, chart.bottom)
      ..lineTo(points.first.dx, chart.bottom)
      ..close();
    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            fillColor.withValues(alpha: 0.28),
            fillColor.withValues(alpha: 0.02),
          ],
        ).createShader(chart),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < points.length; i++) {
      final isLast = i == points.length - 1;
      canvas.drawCircle(
        points[i],
        isLast ? 4.5 : 2.5,
        Paint()..color = isLast ? lineColor : lineColor.withValues(alpha: 0.7),
      );
      if (isLast) {
        canvas.drawCircle(points[i], 2, Paint()..color = Colors.white);
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}

class StudyHeatmap extends StatelessWidget {
  const StudyHeatmap({super.key, required this.days});

  final List<StudyDay> days;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final maxMinutes = days.isEmpty
        ? 1
        : days.map((d) => d.minutes).reduce(math.max);
    final safeMax = math.max(1, maxMinutes);
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(
                  Dates.weekdayShort(i + 1).substring(0, 1),
                  textAlign: TextAlign.center,
                  style: context.text.labelSmall?.copyWith(
                    fontSize: 9.5,
                    letterSpacing: 0,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 1.25,
          ),
          itemCount: days.length,
          itemBuilder: (context, index) {
            final day = days[index];
            final intensity = (day.minutes / safeMax).clamp(0.0, 1.0);
            final color = day.minutes == 0
                ? palette.surfaceMuted
                : Color.lerp(
                    palette.accent.withValues(alpha: 0.22),
                    palette.accent,
                    intensity,
                  )!;
            return Tooltip(
              message:
                  '${Dates.shortDate(day.date)} · ${Dates.minutesLabel(day.minutes)}',
              child: Container(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: palette.border.withValues(alpha: 0.4),
                    width: 0.6,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class CountPill extends StatelessWidget {
  const CountPill({super.key, required this.count, this.color, this.label});

  final int count;
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.palette.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: context.isDark ? 0.2 : 0.11),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label ?? '$count',
        style: context.text.labelSmall?.copyWith(
          fontSize: 10,
          letterSpacing: 0.2,
          color: tone,
        ),
      ),
    );
  }
}

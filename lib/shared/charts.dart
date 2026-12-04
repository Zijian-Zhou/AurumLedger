import 'dart:math' as math;

import 'package:accounting_app/app/theme.dart';
import 'package:flutter/material.dart';

/// Compact per-day bars for the home hero card.
class SparkBars extends StatelessWidget {
  const SparkBars({
    required this.values,
    required this.color,
    this.highlightIndex,
    this.height = 44,
    super.key,
  });

  final List<int> values;
  final Color color;
  final int? highlightIndex;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparkPainter(values, color, highlightIndex)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.highlight);

  final List<int> values;
  final Color color;
  final int? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxValue = values.fold<int>(0, math.max);
    final slot = size.width / values.length;
    final barWidth = math.max(2.0, slot * 0.56);
    for (var index = 0; index < values.length; index++) {
      final ratio = maxValue == 0 ? 0.0 : values[index] / maxValue;
      final height = math.max(2.0, ratio * size.height);
      final paint = Paint()
        ..color = index == highlight
            ? color
            : color.withValues(alpha: values[index] == 0 ? 0.18 : 0.5);
      final left = index * slot + (slot - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, size.height - height, barWidth, height),
          Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.values != values || old.color != color || old.highlight != highlight;
}

class DonutSegment {
  const DonutSegment({required this.value, required this.color});

  final int value;
  final Color color;
}

/// Category share donut with an optional selected segment and center content.
class DonutChart extends StatelessWidget {
  const DonutChart({
    required this.segments,
    required this.center,
    this.selectedIndex,
    this.onSelect,
    this.size = 200,
    super.key,
  });

  final List<DonutSegment> segments;
  final Widget center;
  final int? selectedIndex;
  final ValueChanged<int?>? onSelect;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox.square(
      dimension: size,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: onSelect == null
            ? null
            : (details) => onSelect!(_hit(details.localPosition)),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) => CustomPaint(
                size: Size.square(size),
                painter: _DonutPainter(
                  segments,
                  selectedIndex,
                  progress,
                  palette.hairline,
                ),
              ),
            ),
            Padding(padding: EdgeInsets.all(size * 0.2), child: center),
          ],
        ),
      ),
    );
  }

  int? _hit(Offset position) {
    final centerPoint = Offset(size / 2, size / 2);
    final delta = position - centerPoint;
    final radius = delta.distance;
    if (radius < size * 0.3 || radius > size / 2) return null;
    var angle = math.atan2(delta.dy, delta.dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;
    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    if (total == 0) return null;
    var start = 0.0;
    for (var index = 0; index < segments.length; index++) {
      final sweep = segments[index].value / total * 2 * math.pi;
      if (angle >= start && angle < start + sweep) {
        return index == selectedIndex ? null : index;
      }
      start += sweep;
    }
    return null;
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.selected, this.progress, this.track);

  final List<DonutSegment> segments;
  final int? selected;
  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.12;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 - stroke * 0.75,
    );
    final total = segments.fold<int>(0, (sum, s) => sum + s.value);
    if (total == 0) {
      canvas.drawArc(
        rect,
        0,
        2 * math.pi,
        false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke,
      );
      return;
    }
    final gap = segments.length > 1 ? 0.025 : 0.0;
    var start = -math.pi / 2;
    for (var index = 0; index < segments.length; index++) {
      final sweep = segments[index].value / total * 2 * math.pi * progress;
      final isSelected = index == selected;
      final paint = Paint()
        ..color = selected == null || isSelected
            ? segments[index].color
            : segments[index].color.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? stroke * 1.3 : stroke;
      if (sweep > gap) {
        canvas.drawArc(rect, start + gap / 2, sweep - gap, false, paint);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.segments != segments ||
      old.selected != selected ||
      old.progress != progress;
}

/// Labelled vertical bars with an average line; tap a bar to inspect it.
class TrendBars extends StatelessWidget {
  const TrendBars({
    required this.values,
    required this.labels,
    required this.color,
    required this.selectedIndex,
    required this.onSelect,
    this.height = 160,
    this.labelEvery = 1,
    super.key,
  });

  final List<int> values;
  final List<String> labels;
  final Color color;
  final int? selectedIndex;
  final ValueChanged<int?> onSelect;
  final double height;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final labelStyle = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: palette.muted);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slot = constraints.maxWidth / math.max(1, values.length);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final index = (details.localPosition.dx / slot).floor();
            if (index < 0 || index >= values.length) return;
            onSelect(index == selectedIndex ? null : index);
          },
          child: Column(
            children: <Widget>[
              SizedBox(
                height: height,
                width: double.infinity,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey<int>(values.length),
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (context, progress, _) => CustomPaint(
                    painter: _TrendPainter(
                      values: values,
                      color: color,
                      selected: selectedIndex,
                      progress: progress,
                      grid: palette.hairline,
                      average: palette.gold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Each shown label may use the width of its whole label
              // interval, centred on its bar, so dense ranges stay legible.
              SizedBox(
                height: 18,
                width: double.infinity,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    for (var index = 0; index < labels.length; index++)
                      if (_showsLabel(index))
                        Positioned(
                          left: _labelLeft(index, slot, constraints.maxWidth),
                          width: _labelWidth(slot, constraints.maxWidth),
                          top: 0,
                          child: Text(
                            labels[index],
                            textAlign: _labelAlign(
                              index,
                              slot,
                              constraints.maxWidth,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: index == selectedIndex
                                ? labelStyle?.copyWith(color: color)
                                : labelStyle,
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

extension on TrendBars {
  bool _showsLabel(int index) {
    if (selectedIndex != null) {
      // Keep neighbours of the selected label from overlapping it.
      if (index == selectedIndex) return true;
      if ((index - selectedIndex!).abs() < labelEvery) return false;
    }
    return index % labelEvery == 0;
  }

  double _labelWidth(double slot, double maxWidth) =>
      math.min(maxWidth, math.max(slot, slot * labelEvery));

  /// Labels pushed against an edge hug that edge instead of centring, so
  /// they stay under their own bar rather than drifting into a neighbour.
  TextAlign _labelAlign(int index, double slot, double maxWidth) {
    final width = _labelWidth(slot, maxWidth);
    final centre = index * slot + slot / 2;
    if (centre - width / 2 < 0) return TextAlign.left;
    if (centre + width / 2 > maxWidth) return TextAlign.right;
    return TextAlign.center;
  }

  double _labelLeft(int index, double slot, double maxWidth) {
    final width = _labelWidth(slot, maxWidth);
    final centre = index * slot + slot / 2;
    return (centre - width / 2).clamp(0.0, math.max(0.0, maxWidth - width));
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({
    required this.values,
    required this.color,
    required this.selected,
    required this.progress,
    required this.grid,
    required this.average,
  });

  final List<int> values;
  final Color color;
  final int? selected;
  final double progress;
  final Color grid;
  final Color average;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var line = 0; line <= 3; line++) {
      final y = size.height * line / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    if (values.isEmpty) return;
    final maxValue = values.fold<int>(0, math.max);
    if (maxValue <= 0) return;
    final slot = size.width / values.length;
    final barWidth = math.min(28.0, math.max(3.0, slot * 0.6));
    for (var index = 0; index < values.length; index++) {
      if (values[index] <= 0) continue;
      final height = values[index] / maxValue * size.height * progress;
      final left = index * slot + (slot - barWidth) / 2;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, size.height - height, barWidth, height),
          topLeft: Radius.circular(math.min(6, barWidth / 2)),
          topRight: Radius.circular(math.min(6, barWidth / 2)),
        ),
        Paint()
          ..color = selected == null || selected == index
              ? color
              : color.withValues(alpha: 0.35),
      );
    }
    final nonZero = values.where((value) => value > 0).length;
    if (nonZero > 1) {
      final mean = values.fold<int>(0, (a, b) => a + b) / values.length;
      final y = size.height - mean / maxValue * size.height * progress;
      final dash = Paint()
        ..color = average.withValues(alpha: 0.8)
        ..strokeWidth = 1.2;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, size.width), y),
          dash,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      old.values != values ||
      old.selected != selected ||
      old.progress != progress ||
      old.color != color;
}

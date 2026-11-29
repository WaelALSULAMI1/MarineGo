import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// One slice of a [StatusDonut], identified by [id] (for example a listing status).
class DonutSegment<T> {
  const DonutSegment({required this.id, required this.label, required this.value, required this.color});

  final T id;
  final String label;
  final int value;
  final Color color;
}

/// Whole-number share of [value] in [total], 0 when there is nothing to share.
int percentOf(int value, int total) => total == 0 ? 0 : (value * 100 / total).round();

/// A donut chart. The centre shows the total, or the details of the slice under the pointer or the selected
/// one. Tapping a slice calls [onSelect]; the legend beside it offers the same choices to keyboard and
/// screen reader users, so the chart itself is one labelled image for assistive technology.
class StatusDonut<T> extends StatefulWidget {
  const StatusDonut({
    super.key,
    required this.segments,
    required this.selected,
    required this.onSelect,
    required this.totalLabel,
    required this.semanticLabel,
    required this.percentLabel,
    this.size = 200,
  });

  final List<DonutSegment<T>> segments;
  final T? selected;
  final ValueChanged<T> onSelect;
  final String totalLabel;
  final String semanticLabel;
  final String Function(int percent) percentLabel;
  final double size;

  @override
  State<StatusDonut<T>> createState() => _StatusDonutState<T>();
}

class _StatusDonutState<T> extends State<StatusDonut<T>> {
  int? _hovered;

  int get _total => widget.segments.fold(0, (sum, segment) => sum + segment.value);

  double get _stroke => widget.size * 0.13;

  /// The slice at [position], or null for the hole, the outside, or an empty chart.
  int? _segmentAt(Offset position) {
    final total = _total;
    if (total == 0) {
      return null;
    }
    final center = Offset(widget.size / 2, widget.size / 2);
    final delta = position - center;
    final radius = (widget.size - _stroke) / 2;
    if ((delta.distance - radius).abs() > _stroke * 0.75) {
      return null;
    }
    // Angle from 12 o'clock, clockwise, in [0, 2π).
    final angle = (math.atan2(delta.dy, delta.dx) + math.pi / 2) % (2 * math.pi);
    var start = 0.0;
    for (final (index, segment) in widget.segments.indexed) {
      final sweep = segment.value / total * 2 * math.pi;
      if (segment.value > 0 && angle >= start && angle < start + sweep) {
        return index;
      }
      start += sweep;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = _total;
    final selectedIndex = widget.segments.indexWhere((segment) => segment.id == widget.selected);
    // With nothing to show, the centre always shows the total.
    final focus = total == 0 ? null : _hovered ?? (selectedIndex >= 0 ? selectedIndex : null);
    final focused = focus == null ? null : widget.segments[focus];
    return Semantics(
      container: true,
      image: true,
      label: widget.semanticLabel,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: _hovered == null ? MouseCursor.defer : SystemMouseCursors.click,
        onHover: (event) {
          final index = _segmentAt(event.localPosition);
          if (index != _hovered) {
            setState(() => _hovered = index);
          }
        },
        onExit: (_) => setState(() => _hovered = null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final index = _segmentAt(details.localPosition);
            if (index != null) {
              widget.onSelect(widget.segments[index].id);
            }
          },
          child: SizedBox.square(
            dimension: widget.size,
            child: CustomPaint(
              painter: _DonutPainter(
                segments: widget.segments,
                stroke: _stroke,
                highlighted: focus,
                dimOthers: selectedIndex >= 0 || _hovered != null,
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(_stroke + 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${focused?.value ?? total}',
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: focused?.color ?? AppColors.ink,
                          ),
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: widget.size * 0.5),
                          child: Text(
                            focused?.label ?? widget.totalLabel,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
                          ),
                        ),
                        if (focused != null)
                          Text(
                            widget.percentLabel(percentOf(focused.value, total)),
                            style: textTheme.titleSmall?.copyWith(color: focused.color, fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.segments, required this.stroke, required this.highlighted, required this.dimOthers});

  final List<DonutSegment<Object?>> segments;
  final double stroke;
  final int? highlighted;
  final bool dimOthers;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: (size.width - stroke) / 2);
    final total = segments.fold(0, (sum, segment) => sum + segment.value);
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.outline,
    );
    if (total == 0) {
      return;
    }
    final visible = segments.where((segment) => segment.value > 0).length;
    // A small gap between slices, none when one slice fills the ring.
    final gap = visible > 1 ? 0.03 : 0.0;
    var start = -math.pi / 2;
    for (final (index, segment) in segments.indexed) {
      final sweep = segment.value / total * 2 * math.pi;
      if (segment.value > 0) {
        final isHighlighted = index == highlighted;
        canvas.drawArc(
          isHighlighted ? rect.inflate(2) : rect,
          start + gap / 2,
          math.max(sweep - gap, 0.001),
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isHighlighted ? stroke + 6 : stroke
            ..strokeCap = StrokeCap.butt
            ..color = dimOthers && !isHighlighted ? segment.color.withValues(alpha: 0.35) : segment.color,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.segments != segments ||
      oldDelegate.highlighted != highlighted ||
      oldDelegate.dimOthers != dimOthers ||
      oldDelegate.stroke != stroke;
}

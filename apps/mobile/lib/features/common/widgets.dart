import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';

/// A titled band that opens a section, with an optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.count,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.digitStyle = DigitStyle.persian,
    super.key,
  });

  final String title;
  final int? count;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: RavaalTokens.space24,
        bottom: RavaalTokens.space8,
      ),
      child: Row(
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: 20, color: context.scheme.onSurfaceVariant),
            ),
            const SizedBox(width: RavaalTokens.space8),
          ],
          Flexible(
            child: Text(
              title,
              style: context.typography.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (count != null) ...[
            const SizedBox(width: RavaalTokens.space8),
            _CountBadge(count: count!, digitStyle: digitStyle),
          ],
          const Spacer(),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count, required this.digitStyle});

  final int count;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: context.palette.subtle,
        borderRadius: BorderRadius.circular(RavaalTokens.radius8),
      ),
      child: Text(
        formatDigits(count, digitStyle),
        style: context.typography.labelMedium,
      ),
    );
  }
}

/// The flat, bordered container the design system uses instead of elevation.
class RavaalCard extends StatelessWidget {
  const RavaalCard({
    required this.child,
    this.padding = const EdgeInsets.all(RavaalTokens.space16),
    this.onTap,
    this.color,
    this.borderColor,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(RavaalTokens.radius16);
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? context.scheme.surface,
        borderRadius: radius,
        border: Border.all(color: borderColor ?? context.scheme.outlineVariant),
      ),
      child: child,
    );
    final card = onTap == null
        ? content
        : Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: content,
            ),
          );
    return semanticLabel == null
        ? card
        : Semantics(container: true, label: semanticLabel, child: card);
  }
}

/// A small, self-labelling piece of metadata (time, project, repeat rule).
class MetaChip extends StatelessWidget {
  const MetaChip({
    required this.label,
    this.icon,
    this.color,
    this.textDirection,
    super.key,
  });

  final String label;
  final IconData? icon;
  final Color? color;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? context.scheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          ExcludeSemantics(child: Icon(icon, size: 15, color: tone)),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          textDirection: textDirection,
          style: context.typography.bodySmall?.copyWith(color: tone),
        ),
      ],
    );
  }
}

/// Priority never relies on colour alone: it always carries an icon and word.
class PriorityBadge extends StatelessWidget {
  const PriorityBadge({required this.priority, this.compact = false, super.key});

  final int priority;
  final bool compact;

  static const labels = <String>['عادی', 'مهم', 'فوری'];
  static const icons = <IconData>[
    Icons.remove_rounded,
    Icons.flag_outlined,
    Icons.priority_high_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    if (priority <= 0) return const SizedBox.shrink();
    final index = priority.clamp(0, labels.length - 1);
    final tone = index == 2
        ? context.scheme.error
        : context.palette.onWarning;
    final background = index == 2
        ? context.scheme.errorContainer
        : context.palette.warning;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(RavaalTokens.radius8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(child: Icon(icons[index], size: 14, color: tone)),
          const SizedBox(width: 4),
          Text(
            labels[index],
            style: context.typography.labelMedium?.copyWith(color: tone),
          ),
        ],
      ),
    );
  }
}

/// A dot in a project's colour; paired with its title everywhere it appears.
class ProjectDot extends StatelessWidget {
  const ProjectDot({required this.colorIndex, this.size = 10, super.key});

  final int colorIndex;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: context.palette.accent(colorIndex),
        shape: BoxShape.circle,
      ),
    );
  }
}

/// The day's completion, drawn as a ring with a readable centre label.
class ProgressRing extends StatelessWidget {
  const ProgressRing({
    required this.done,
    required this.total,
    this.size = 64,
    this.digitStyle = DigitStyle.persian,
    super.key,
  });

  final int done;
  final int total;
  final double size;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context) {
    final value = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Semantics(
      label:
          '${formatDigits(done, digitStyle)} از ${formatDigits(total, digitStyle)} کار امروز تکمیل شده',
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _RingPainter(
              value: value.toDouble(),
              track: context.palette.rail,
              progress: context.scheme.primary,
              stroke: size / 10,
            ),
            child: Center(
              child: Text(
                total == 0
                    ? '—'
                    : '${formatDigits(done, digitStyle)}/${formatDigits(total, digitStyle)}',
                textDirection: TextDirection.ltr,
                style: context.typography.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.track,
    required this.progress,
    required this.stroke,
  });

  final double value;
  final Color track;
  final Color progress;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);
    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      -2 * math.pi * value,
      false,
      base..color = progress,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.track != track ||
      oldDelegate.progress != progress;
}

/// A compact figure with its caption, used across review and focus screens.
class StatTile extends StatelessWidget {
  const StatTile({
    required this.value,
    required this.caption,
    this.icon,
    super.key,
  });

  final String value;
  final String caption;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return RavaalCard(
      padding: const EdgeInsets.symmetric(
        horizontal: RavaalTokens.space16,
        vertical: RavaalTokens.space12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: 20, color: context.scheme.primary),
            ),
            const SizedBox(height: RavaalTokens.space8),
          ],
          Text(value, style: context.typography.titleLarge),
          const SizedBox(height: 2),
          Text(caption, style: context.typography.bodySmall),
        ],
      ),
    );
  }
}

/// The seven-day selector used by Today and the planner.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    required this.start,
    required this.selected,
    required this.today,
    required this.onSelected,
    this.markers = const <String, int>{},
    this.digitStyle = DigitStyle.persian,
    super.key,
  });

  final DateTime start;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelected;

  /// Count of items per local date key, drawn as up to three dots.
  final Map<String, int> markers;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < 7; index++)
          Expanded(
            child: _WeekStripCell(
              date: start.add(Duration(days: index)),
              weekdayIndex: index,
              selected: selected,
              today: today,
              markers: markers,
              digitStyle: digitStyle,
              onSelected: onSelected,
            ),
          ),
      ],
    );
  }
}

class _WeekStripCell extends StatelessWidget {
  const _WeekStripCell({
    required this.date,
    required this.weekdayIndex,
    required this.selected,
    required this.today,
    required this.markers,
    required this.digitStyle,
    required this.onSelected,
  });

  final DateTime date;
  final int weekdayIndex;
  final DateTime selected;
  final DateTime today;
  final Map<String, int> markers;
  final DigitStyle digitStyle;
  final ValueChanged<DateTime> onSelected;

  static const _shortNames = <String>['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

  @override
  Widget build(BuildContext context) {
    final key = localDateKey(date);
    final isSelected = key == localDateKey(selected);
    final isToday = key == localDateKey(today);
    final count = markers[key] ?? 0;
    final background = isSelected
        ? context.scheme.primary
        : isToday
        ? context.scheme.primaryContainer
        : Colors.transparent;
    final foreground = isSelected
        ? context.scheme.onPrimary
        : isToday
        ? context.scheme.onPrimaryContainer
        : context.scheme.onSurface;
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${formatJalaliFull(date, digitStyle: digitStyle)}'
          '${isToday ? '، امروز' : ''}'
          '${count == 0 ? '' : '، ${formatDigits(count, digitStyle)} مورد'}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => onSelected(date),
          borderRadius: BorderRadius.circular(RavaalTokens.radius12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(RavaalTokens.radius12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _shortNames[weekdayIndex],
                  style: context.typography.labelMedium?.copyWith(
                    color: isSelected
                        ? foreground
                        : context.scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  formatJalaliDayNumber(date, digitStyle: digitStyle),
                  style: context.typography.titleMedium?.copyWith(
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  height: 5,
                  child: count == 0
                      ? null
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var dot = 0; dot < math.min(count, 3); dot++)
                              Container(
                                width: 4,
                                height: 4,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? foreground
                                      : context.scheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A labelled bar for the weekly review chart, readable without colour.
class ReviewBar extends StatelessWidget {
  const ReviewBar({
    required this.label,
    required this.value,
    required this.max,
    required this.caption,
    this.highlighted = false,
    super.key,
  });

  final String label;
  final int value;
  final int max;
  final String caption;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final ratio = max == 0 ? 0.0 : value / max;
    return Semantics(
      label: caption,
      child: ExcludeSemantics(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(caption.split('،').last.trim(), style: context.typography.bodySmall),
            const SizedBox(height: 4),
            Expanded(
              child: FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                heightFactor: ratio == 0 ? 0.02 : ratio,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: highlighted
                        ? context.scheme.primary
                        : context.scheme.primary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(RavaalTokens.radius8),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: context.typography.labelMedium),
          ],
        ),
      ),
    );
  }
}

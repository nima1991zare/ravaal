import 'package:flutter/material.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:shamsi_date/shamsi_date.dart';

/// A Jalali month laid out as six weeks of seven days, Saturday first.
///
/// Cells outside the displayed month are still rendered — a planner that hides
/// them makes the grid jump around as the user pages through months.
class JalaliMonthGrid extends StatelessWidget {
  const JalaliMonthGrid({
    required this.month,
    required this.selected,
    required this.today,
    required this.onSelected,
    this.markers = const <String, int>{},
    this.digitStyle = DigitStyle.persian,
    this.dense = false,
    super.key,
  });

  /// Any day inside the month to display.
  final DateTime month;
  final DateTime? selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelected;
  final Map<String, int> markers;
  final DigitStyle digitStyle;
  final bool dense;

  /// The Gregorian day the 42-cell grid for [month] starts on.
  static DateTime gridStart(DateTime month) {
    final jalali = Jalali.fromDateTime(month.toLocal());
    final first = Jalali(jalali.year, jalali.month).toDateTime();
    return first.subtract(Duration(days: first.jalaliWeekdayIndex));
  }

  @override
  Widget build(BuildContext context) {
    final jalali = Jalali.fromDateTime(month.toLocal());
    final start = gridStart(month);
    return Column(
      children: [
        Row(
          children: [
            for (final name in persianWeekdayShortNames)
              Expanded(
                child: Center(
                  child: ExcludeSemantics(
                    child: Text(name, style: context.typography.labelMedium),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: RavaalTokens.space8),
        for (var week = 0; week < 6; week++)
          Row(
            children: [
              for (var day = 0; day < 7; day++)
                Expanded(
                  child: _DayCell(
                    date: start.add(Duration(days: week * 7 + day)),
                    inMonth:
                        Jalali.fromDateTime(
                          start.add(Duration(days: week * 7 + day)),
                        ).month ==
                        jalali.month,
                    selected: selected,
                    today: today,
                    markers: markers,
                    digitStyle: digitStyle,
                    dense: dense,
                    onSelected: onSelected,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.inMonth,
    required this.selected,
    required this.today,
    required this.markers,
    required this.digitStyle,
    required this.dense,
    required this.onSelected,
  });

  final DateTime date;
  final bool inMonth;
  final DateTime? selected;
  final DateTime today;
  final Map<String, int> markers;
  final DigitStyle digitStyle;
  final bool dense;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final key = localDateKey(date);
    final isSelected = selected != null && key == localDateKey(selected!);
    final isToday = key == localDateKey(today);
    final isHoliday = persianWeekday(date) == 6;
    final count = markers[key] ?? 0;
    final foreground = isSelected
        ? context.scheme.onPrimary
        : !inMonth
        ? context.scheme.onSurfaceVariant.withValues(alpha: 0.45)
        : isHoliday
        ? context.scheme.error
        : context.scheme.onSurface;
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${formatJalaliFull(date, digitStyle: digitStyle)}'
          '${isToday ? '، امروز' : ''}'
          '${isHoliday ? '، تعطیل' : ''}'
          '${count == 0 ? '' : '، ${formatDigits(count, digitStyle)} مورد'}',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: InkWell(
            onTap: () => onSelected(date),
            borderRadius: BorderRadius.circular(RavaalTokens.radius12),
            child: Container(
              height: dense ? 44 : 52,
              decoration: BoxDecoration(
                color: isSelected
                    ? context.scheme.primary
                    : isToday
                    ? context.scheme.primaryContainer
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(RavaalTokens.radius12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    formatJalaliDayNumber(date, digitStyle: digitStyle),
                    style: context.typography.bodyMedium?.copyWith(
                      color: isSelected
                          ? foreground
                          : isToday
                          ? context.scheme.onPrimaryContainer
                          : foreground,
                      fontWeight: isToday || isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 4,
                    child: count == 0
                        ? null
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var dot = 0; dot < (count > 3 ? 3 : count); dot++)
                                Container(
                                  width: 4,
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? context.scheme.onPrimary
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
      ),
    );
  }
}

extension _JalaliWeekday on DateTime {
  /// Saturday is `0`, matching [persianWeekday].
  int get jalaliWeekdayIndex => persianWeekday(this);
}

/// A Jalali calendar dialog. Returns the chosen day, or `null` on dismissal.
Future<DateTime?> showJalaliDatePicker(
  BuildContext context, {
  DateTime? initial,
  DigitStyle digitStyle = DigitStyle.persian,
  String title = 'انتخاب تاریخ',
  bool allowClear = false,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (dialogContext) => _JalaliPickerDialog(
      initial: initial,
      digitStyle: digitStyle,
      title: title,
      allowClear: allowClear,
    ),
  );
}

/// Returned by the picker when the user clears the date.
final clearedDate = DateTime.utc(1000);

class _JalaliPickerDialog extends StatefulWidget {
  const _JalaliPickerDialog({
    required this.initial,
    required this.digitStyle,
    required this.title,
    required this.allowClear,
  });

  final DateTime? initial;
  final DigitStyle digitStyle;
  final String title;
  final bool allowClear;

  @override
  State<_JalaliPickerDialog> createState() => _JalaliPickerDialogState();
}

class _JalaliPickerDialogState extends State<_JalaliPickerDialog> {
  late DateTime _month;
  late DateTime? _selected;
  final _today = DateTime.now();

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
    _month = widget.initial ?? DateTime.now();
  }

  void _shiftMonth(int delta) {
    final jalali = Jalali.fromDateTime(_month).addMonths(delta);
    setState(() => _month = Jalali(jalali.year, jalali.month).toDateTime());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: RavaalTokens.space16,
      ),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'ماه بعد',
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                  Expanded(
                    child: Text(
                      formatJalaliMonthYear(
                        _month,
                        digitStyle: widget.digitStyle,
                      ),
                      textAlign: TextAlign.center,
                      style: context.typography.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'ماه قبل',
                    onPressed: () => _shiftMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                ],
              ),
              const SizedBox(height: RavaalTokens.space8),
              JalaliMonthGrid(
                month: _month,
                selected: _selected,
                today: _today,
                digitStyle: widget.digitStyle,
                dense: true,
                onSelected: (date) => setState(() {
                  _selected = date;
                  _month = date;
                }),
              ),
              const SizedBox(height: RavaalTokens.space8),
              Wrap(
                spacing: RavaalTokens.space8,
                children: [
                  for (final entry in <(String, int)>[
                    ('امروز', 0),
                    ('فردا', 1),
                    ('هفته بعد', 7),
                  ])
                    ActionChip(
                      label: Text(entry.$1),
                      onPressed: () {
                        final date = DateTime(
                          _today.year,
                          _today.month,
                          _today.day,
                        ).add(Duration(days: entry.$2));
                        setState(() {
                          _selected = date;
                          _month = date;
                        });
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('لغو'),
        ),
        if (widget.allowClear)
          TextButton(
            onPressed: () => Navigator.of(context).pop(clearedDate),
            child: const Text('بدون تاریخ'),
          ),
        FilledButton(
          onPressed: _selected == null
              ? null
              : () => Navigator.of(context).pop(_selected),
          child: const Text('تأیید'),
        ),
      ],
    );
  }
}

/// A 24-hour time picker that always speaks Persian numerals in its label.
Future<int?> showMinutesPicker(
  BuildContext context, {
  int? initialMinutes,
  String helpText = 'انتخاب ساعت',
}) async {
  final initial = initialMinutes ?? 9 * 60;
  final result = await showTimePicker(
    context: context,
    helpText: helpText,
    cancelText: 'لغو',
    confirmText: 'تأیید',
    initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    builder: (builderContext, child) => MediaQuery(
      data: MediaQuery.of(
        builderContext,
      ).copyWith(alwaysUse24HourFormat: true),
      child: child ?? const SizedBox.shrink(),
    ),
  );
  return result == null ? null : result.hour * 60 + result.minute;
}

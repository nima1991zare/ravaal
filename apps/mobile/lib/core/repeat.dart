/// Recurrence rules, stored on a task as a compact string.
///
/// Supported forms:
/// * `daily`
/// * `weekdays` — Saturday through Wednesday, the Iranian working week
/// * `weekly:0,2,4` — Persian weekday indexes, Saturday is `0`
/// * `monthly` — the same day number of the following month
library;

/// Persian weekday index for [date]: Saturday is `0`, Friday is `6`.
int persianWeekday(DateTime date) => (date.weekday + 1) % 7;

const persianWeekdayNames = <String>[
  'شنبه',
  'یک‌شنبه',
  'دوشنبه',
  'سه‌شنبه',
  'چهارشنبه',
  'پنج‌شنبه',
  'جمعه',
];

const persianWeekdayShortNames = <String>['ش', 'ی', 'د', 'س', 'چ', 'پ', 'ج'];

/// The Saturday that opens the week containing [date].
DateTime startOfPersianWeek(DateTime date) {
  final day = DateTime(date.year, date.month, date.day);
  return day.subtract(Duration(days: persianWeekday(day)));
}

enum RepeatKind { none, daily, weekdays, weekly, monthly }

class RepeatRule {
  const RepeatRule(this.kind, {this.weekdays = const <int>{}});

  static const none = RepeatRule(RepeatKind.none);

  final RepeatKind kind;

  /// Persian weekday indexes, only meaningful for [RepeatKind.weekly].
  final Set<int> weekdays;

  static RepeatRule parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return none;
    final value = raw.trim();
    if (value == 'daily') return const RepeatRule(RepeatKind.daily);
    if (value == 'weekdays') return const RepeatRule(RepeatKind.weekdays);
    if (value == 'monthly') return const RepeatRule(RepeatKind.monthly);
    if (value.startsWith('weekly:')) {
      final days = value
          .substring(7)
          .split(',')
          .map((part) => int.tryParse(part.trim()))
          .whereType<int>()
          .where((day) => day >= 0 && day <= 6)
          .toSet();
      if (days.isEmpty) return none;
      return RepeatRule(RepeatKind.weekly, weekdays: days);
    }
    return none;
  }

  String? encode() => switch (kind) {
    RepeatKind.none => null,
    RepeatKind.daily => 'daily',
    RepeatKind.weekdays => 'weekdays',
    RepeatKind.monthly => 'monthly',
    RepeatKind.weekly =>
      weekdays.isEmpty
          ? null
          : 'weekly:${(weekdays.toList()..sort()).join(',')}',
  };

  String get label => switch (kind) {
    RepeatKind.none => 'بدون تکرار',
    RepeatKind.daily => 'هر روز',
    RepeatKind.weekdays => 'شنبه تا چهارشنبه',
    RepeatKind.monthly => 'هر ماه',
    RepeatKind.weekly =>
      'هفتگی: ${(weekdays.toList()..sort()).map((day) => persianWeekdayNames[day]).join('، ')}',
  };

  /// The first occurrence strictly after [from], or `null` when the rule never
  /// repeats. Weekly rules look at most one full week ahead.
  DateTime? nextAfter(DateTime from) {
    final day = DateTime(from.year, from.month, from.day);
    switch (kind) {
      case RepeatKind.none:
        return null;
      case RepeatKind.daily:
        return day.add(const Duration(days: 1));
      case RepeatKind.weekdays:
        var candidate = day.add(const Duration(days: 1));
        while (persianWeekday(candidate) > 4) {
          candidate = candidate.add(const Duration(days: 1));
        }
        return candidate;
      case RepeatKind.weekly:
        if (weekdays.isEmpty) return null;
        for (var offset = 1; offset <= 7; offset++) {
          final candidate = day.add(Duration(days: offset));
          if (weekdays.contains(persianWeekday(candidate))) return candidate;
        }
        return null;
      case RepeatKind.monthly:
        final month = day.month == 12 ? 1 : day.month + 1;
        final year = day.month == 12 ? day.year + 1 : day.year;
        final lastDay = DateTime(year, month + 1, 0).day;
        return DateTime(year, month, day.day > lastDay ? lastDay : day.day);
    }
  }

  bool matches(DateTime date) => switch (kind) {
    RepeatKind.none => false,
    RepeatKind.daily => true,
    RepeatKind.weekdays => persianWeekday(date) <= 4,
    RepeatKind.weekly => weekdays.contains(persianWeekday(date)),
    RepeatKind.monthly => true,
  };
}

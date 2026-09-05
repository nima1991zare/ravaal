import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/core/repeat.dart';

void main() {
  // 1405-06-06 is a Saturday, the first day of the Persian week.
  final saturday = DateTime(2026, 8, 29);

  test('persian weekday indexes start on Saturday', () {
    expect(persianWeekday(saturday), 0);
    expect(persianWeekday(saturday.add(const Duration(days: 1))), 1);
    expect(persianWeekday(saturday.add(const Duration(days: 6))), 6);
  });

  test('a week starts on the Saturday at or before the day', () {
    expect(startOfPersianWeek(saturday), saturday);
    expect(startOfPersianWeek(saturday.add(const Duration(days: 4))), saturday);
    expect(startOfPersianWeek(saturday.add(const Duration(days: 7))),
        saturday.add(const Duration(days: 7)));
  });

  test('rules round-trip through their stored form', () {
    for (final raw in ['daily', 'weekdays', 'monthly', 'weekly:0,3,5']) {
      expect(RepeatRule.parse(raw).encode(), raw);
    }
    expect(RepeatRule.parse(null).kind, RepeatKind.none);
    expect(RepeatRule.parse('  ').kind, RepeatKind.none);
    expect(RepeatRule.parse('weekly:').kind, RepeatKind.none);
    expect(RepeatRule.parse('weekly:9').kind, RepeatKind.none);
    expect(RepeatRule.parse('nonsense').kind, RepeatKind.none);
  });

  test('weekly weekdays are stored in a stable order', () {
    final rule = RepeatRule(RepeatKind.weekly, weekdays: {5, 1, 3});
    expect(rule.encode(), 'weekly:1,3,5');
  });

  test('daily repeats land on the next calendar day', () {
    expect(
      RepeatRule.parse('daily').nextAfter(saturday),
      saturday.add(const Duration(days: 1)),
    );
  });

  test('the working-week rule skips Thursday and Friday', () {
    final wednesday = saturday.add(const Duration(days: 4));
    expect(
      RepeatRule.parse('weekdays').nextAfter(wednesday),
      saturday.add(const Duration(days: 7)),
    );
  });

  test('weekly repeats find the next selected day within one week', () {
    final rule = RepeatRule(RepeatKind.weekly, weekdays: {0, 2});
    expect(rule.nextAfter(saturday), saturday.add(const Duration(days: 2)));
    expect(
      rule.nextAfter(saturday.add(const Duration(days: 2))),
      saturday.add(const Duration(days: 7)),
    );
  });

  test('monthly repeats clamp to the length of the next month', () {
    expect(
      RepeatRule.parse('monthly').nextAfter(DateTime(2026, 1, 31)),
      DateTime(2026, 2, 28),
    );
    expect(
      RepeatRule.parse('monthly').nextAfter(DateTime(2026, 12, 15)),
      DateTime(2027, 1, 15),
    );
  });

  test('a rule without repetition has no next occurrence', () {
    expect(RepeatRule.none.nextAfter(saturday), isNull);
    expect(RepeatRule.none.matches(saturday), isFalse);
  });

  test('matches answers whether a day belongs to the rule', () {
    final friday = saturday.add(const Duration(days: 6));
    expect(RepeatRule.parse('weekdays').matches(saturday), isTrue);
    expect(RepeatRule.parse('weekdays').matches(friday), isFalse);
    expect(
      RepeatRule(RepeatKind.weekly, weekdays: {6}).matches(friday),
      isTrue,
    );
  });
}

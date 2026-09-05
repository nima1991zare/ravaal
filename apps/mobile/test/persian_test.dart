import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/core/persian.dart';

void main() {
  group('Persian normalization', () {
    test(
      'normalizes Arabic characters, digits, half-space, and whitespace',
      () {
        expect(normalizePersian('  كتاب\u200c ۱۲٣  '), 'کتاب 123');
      },
    );

    test('converts ASCII digits for display', () {
      expect(toPersianDigits('1405/06/05'), '۱۴۰۵/۰۶/۰۵');
    });
  });

  group('Persian date parser', () {
    const parser = PersianDateParser();
    final now = DateTime(2026, 8, 27, 14);

    test('parses an exact relative day and Persian time', () {
      final result = parser.parse('گزارش فردا ساعت ۸:۳۰', now: now);

      expect(result.state, DatePhraseState.exact);
      expect(result.date, DateTime(2026, 8, 28));
      expect(result.minutes, 8 * 60 + 30);
    });

    test('returns choices instead of applying an ambiguous weekday', () {
      final result = parser.parse('جلسه شنبه', now: now);

      expect(result.state, DatePhraseState.ambiguous);
      expect(result.date, isNull);
      expect(result.choices, hasLength(2));
      expect(result.choices.first.date, DateTime(2026, 8, 29));
      expect(result.choices.last.date, DateTime(2026, 9, 5));
    });

    test('does not apply a date when the time is invalid', () {
      final result = parser.parse('فردا ساعت ۲۵', now: now);

      expect(result.state, DatePhraseState.invalid);
      expect(result.date, isNull);
    });

    test('requires complete tokens instead of matching inside words', () {
      final result = parser.parse('گزارش امروزانه', now: now);

      expect(result.state, DatePhraseState.none);
    });

    test('surfaces conflicting date phrases as explicit choices', () {
      final result = parser.parse('امروز یا فردا', now: now);

      expect(result.state, DatePhraseState.ambiguous);
      expect(result.date, isNull);
      expect(result.choices.map((choice) => choice.date), {
        DateTime(2026, 8, 27),
        DateTime(2026, 8, 28),
      });
    });

    test('rejects two conflicting times', () {
      final result = parser.parse('فردا ساعت ۸ یا ساعت ۹', now: now);

      expect(result.state, DatePhraseState.invalid);
      expect(result.message, contains('دو ساعت'));
    });

    test('recognizes a spaced weekday without treating شنبه separately', () {
      final result = parser.parse('پنج شنبه', now: now);

      expect(result.state, DatePhraseState.ambiguous);
      expect(result.choices, hasLength(2));
      expect(result.choices.first.date.weekday, DateTime.thursday);
    });
  });
}

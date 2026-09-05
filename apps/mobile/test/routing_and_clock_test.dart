import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/routes.dart';
import 'package:ravaal/providers.dart';

void main() {
  test('canonical entity routes only accept validated UUID identifiers', () {
    expect(isValidEntityId('01993f3e-cb4d-7e12-8bd2-1ac75288f118'), isTrue);
    expect(isValidEntityId('550e8400-e29b-41d4-a716-446655440000'), isTrue);
    expect(isValidEntityId('../today'), isFalse);
    expect(isValidEntityId(null), isFalse);
  });

  test('midnight delay targets the next local civil day', () {
    expect(
      durationUntilNextLocalDay(DateTime(2026, 8, 27, 23, 59, 59, 500)),
      const Duration(milliseconds: 500),
    );
    expect(
      durationUntilNextLocalDay(DateTime(2026, 8, 27)),
      const Duration(days: 1),
    );
  });

  test('digit preference applies to dates, times, and counters', () {
    expect(formatDigits(123, DigitStyle.latin), '123');
    expect(
      formatJalaliCompact(DateTime(2021, 3, 21), digitStyle: DigitStyle.latin),
      '1 فروردین',
    );
    expect(formatMinutes(8 * 60, digitStyle: DigitStyle.latin), '08:00');
  });
}

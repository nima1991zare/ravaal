import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/core/persian.dart';
import 'package:shamsi_date/shamsi_date.dart';

void main() {
  test('crosses the leap Esfand boundary without losing a day', () {
    final esfand = Jalali(1403, 12, 30);
    final newYear = esfand.addDays(1);

    expect(newYear, Jalali(1404, 1, 1));
    expect(Jalali.fromDateTime(esfand.toDateTime()), esfand);
  });

  test('matches the known 1400 Nowruz Gregorian boundary', () {
    final nowruz = Jalali(1400, 1, 1).toDateTime();

    expect(nowruz, DateTime(2021, 3, 21));
    expect(Jalali.fromDateTime(DateTime(2021, 3, 20)), Jalali(1399, 12, 30));
  });

  test('Jalali formatting uses Persian digits and Persian month name', () {
    expect(formatJalaliCompact(DateTime(2021, 3, 21)), '۱ فروردین');
    expect(formatJalaliFull(DateTime(2021, 3, 21)), contains('۱۴۰۰'));
  });
}

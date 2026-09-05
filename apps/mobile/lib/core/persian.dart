import 'package:ravaal/core/repeat.dart';
import 'package:shamsi_date/shamsi_date.dart';

const _persianDigits = '۰۱۲۳۴۵۶۷۸۹';
const _asciiDigits = '0123456789';

enum DigitStyle { persian, latin }

String toPersianDigits(Object value) {
  var result = value.toString();
  for (var index = 0; index < 10; index++) {
    result = result.replaceAll(_asciiDigits[index], _persianDigits[index]);
  }
  return result;
}

String formatDigits(Object value, DigitStyle style) =>
    style == DigitStyle.persian ? toPersianDigits(value) : value.toString();

String normalizePersian(String value) {
  var result = value
      .replaceAll('ي', 'ی')
      .replaceAll('ى', 'ی')
      .replaceAll('ك', 'ک')
      .replaceAll('\u200c', ' ')
      .replaceAll('\u200f', '')
      .replaceAll('\u200e', '');
  for (var index = 0; index < 10; index++) {
    result = result
        .replaceAll(_persianDigits[index], _asciiDigits[index])
        .replaceAll('٠١٢٣٤٥٦٧٨٩'[index], _asciiDigits[index]);
  }
  return result.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
}

String localDateKey(DateTime date) {
  final local = date.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}

DateTime dateFromLocalKey(String value) {
  final parts = value.split('-').map(int.parse).toList(growable: false);
  if (parts.length != 3) throw const FormatException('Invalid local date');
  return DateTime(parts[0], parts[1], parts[2]);
}

String formatJalaliFull(
  DateTime date, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  final local = date.toLocal();
  final jalali = Jalali.fromDateTime(local);
  // shamsi_date spells weekdays with a space («یک شنبه»); Persian orthography
  // wants a zero-width non-joiner, which persianWeekdayNames already carries.
  final weekday = persianWeekdayNames[persianWeekday(local)];
  return '$weekday، ${formatDigits(jalali.day, digitStyle)} '
      '${jalali.formatter.mN} ${formatDigits(jalali.year, digitStyle)}';
}

String formatJalaliCompact(
  DateTime date, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  final jalali = Jalali.fromDateTime(date.toLocal());
  return '${formatDigits(jalali.day, digitStyle)} ${jalali.formatter.mN}';
}

String formatMinutes(
  int minutes, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return formatDigits('$hour:$minute', digitStyle);
}

enum DatePhraseState { none, exact, ambiguous, invalid }

class DatePhraseChoice {
  const DatePhraseChoice(this.label, this.date);

  final String label;
  final DateTime date;
}

class DatePhraseResult {
  const DatePhraseResult({
    required this.state,
    this.date,
    this.minutes,
    this.message,
    this.choices = const [],
  });

  final DatePhraseState state;
  final DateTime? date;
  final int? minutes;
  final String? message;
  final List<DatePhraseChoice> choices;
}

class PersianDateParser {
  const PersianDateParser();

  static const _weekdays = <String, int>{
    'شنبه': DateTime.saturday,
    'یکشنبه': DateTime.sunday,
    'دوشنبه': DateTime.monday,
    'سهشنبه': DateTime.tuesday,
    'چهارشنبه': DateTime.wednesday,
    'پنجشنبه': DateTime.thursday,
    'جمعه': DateTime.friday,
  };

  DatePhraseResult parse(String input, {DateTime? now}) {
    final normalized = normalizePersian(input);
    final todayValue = (now ?? DateTime.now()).toLocal();
    final today = DateTime(todayValue.year, todayValue.month, todayValue.day);
    final timeResult = _parseTime(normalized);
    if (timeResult.message != null) {
      return DatePhraseResult(
        state: DatePhraseState.invalid,
        message: timeResult.message,
      );
    }

    final tokens = normalized
        .replaceAll(RegExp(r'[،؛,.!?؟]+'), ' ')
        .split(RegExp(r'\s+'))
        .where((token) => token.isNotEmpty)
        .toList(growable: false);
    final groups = <List<DatePhraseChoice>>[];
    for (var index = 0; index < tokens.length; index++) {
      final token = tokens[index];
      final next = index + 1 < tokens.length ? tokens[index + 1] : null;
      if (token == 'پس' && next == 'فردا') {
        final date = today.add(const Duration(days: 2));
        groups.add([
          DatePhraseChoice('پس‌فردا، ${formatJalaliCompact(date)}', date),
        ]);
        index++;
        continue;
      }
      if (token == 'آخر' && next == 'هفته') {
        final thursday = _nextWeekday(today, DateTime.thursday);
        final friday = _nextWeekday(today, DateTime.friday);
        groups.add([
          DatePhraseChoice(
            'پنج‌شنبه، ${formatJalaliCompact(thursday)}',
            thursday,
          ),
          DatePhraseChoice('جمعه، ${formatJalaliCompact(friday)}', friday),
        ]);
        index++;
        continue;
      }
      if (token == 'امروز' || token == 'فردا') {
        final date = today.add(Duration(days: token == 'امروز' ? 0 : 1));
        groups.add([
          DatePhraseChoice('$token، ${formatJalaliCompact(date)}', date),
        ]);
        continue;
      }

      var weekdayToken = token;
      if (next == 'شنبه' &&
          const ['یک', 'دو', 'سه', 'چهار', 'پنج'].contains(token)) {
        weekdayToken = '$token$next';
        index++;
      }
      final weekday = _weekdays[weekdayToken];
      if (weekday != null) {
        final first = _nextWeekday(today, weekday);
        final second = first.add(const Duration(days: 7));
        groups.add([
          DatePhraseChoice(
            '$weekdayToken، ${formatJalaliCompact(first)}',
            first,
          ),
          DatePhraseChoice(
            '$weekdayToken هفته بعد، ${formatJalaliCompact(second)}',
            second,
          ),
        ]);
      }
    }

    if (groups.isEmpty) {
      return const DatePhraseResult(state: DatePhraseState.none);
    }
    if (groups.length == 1 && groups.single.length == 1) {
      return DatePhraseResult(
        state: DatePhraseState.exact,
        date: groups.single.single.date,
        minutes: timeResult.minutes,
      );
    }

    final choices = <DatePhraseChoice>[];
    final seen = <String>{};
    for (final choice in groups.expand((group) => group)) {
      final key = localDateKey(choice.date);
      if (seen.add(key)) choices.add(choice);
    }
    if (choices.length == 1) {
      return DatePhraseResult(
        state: DatePhraseState.exact,
        date: choices.single.date,
        minutes: timeResult.minutes,
      );
    }
    return DatePhraseResult(
      state: DatePhraseState.ambiguous,
      minutes: timeResult.minutes,
      message: groups.length > 1
          ? 'چند عبارت تاریخی متفاوت پیدا شد؛ یک برداشت را انتخاب یا عنوان را اصلاح کن.'
          : 'این عبارت بیش از یک برداشت دارد؛ تاریخ را خودت انتخاب کن.',
      choices: choices,
    );
  }

  DateTime _nextWeekday(DateTime today, int weekday) {
    var difference = (weekday - today.weekday) % 7;
    if (difference == 0) difference = 7;
    return today.add(Duration(days: difference));
  }

  ({int? minutes, String? message}) _parseTime(String input) {
    final matches = RegExp(
      r'(?:^|\s)ساعت\s*(\d{1,2})(?:\s*[:٫]\s*(\d{1,2}))?(?=$|\s|[،؛,.!?؟])',
    ).allMatches(input);
    final values = <int>{};
    for (final match in matches) {
      final hour = int.parse(match.group(1)!);
      final minute = int.tryParse(match.group(2) ?? '0') ?? 0;
      if (hour > 23 || minute > 59) {
        return (
          minutes: null,
          message:
              'ساعت واردشده معتبر نیست؛ عنوان را اصلاح یا فقط عنوان را ذخیره کن.',
        );
      }
      values.add(hour * 60 + minute);
    }
    if (values.length > 1) {
      return (
        minutes: null,
        message:
            'دو ساعت متفاوت پیدا شد؛ عنوان را اصلاح یا فقط عنوان را ذخیره کن.',
      );
    }
    return (minutes: values.firstOrNull, message: null);
  }
}

/// Day and month only, e.g. «۱۲ مرداد» for compact headers.
String formatJalaliDayNumber(
  DateTime date, {
  DigitStyle digitStyle = DigitStyle.persian,
}) => formatDigits(Jalali.fromDateTime(date.toLocal()).day, digitStyle);

String formatJalaliMonthYear(
  DateTime date, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  final jalali = Jalali.fromDateTime(date.toLocal());
  return '${jalali.formatter.mN} ${formatDigits(jalali.year, digitStyle)}';
}

/// «امروز»/«فردا»/«دیروز» when close enough to matter, otherwise the date.
String relativeDayLabel(
  DateTime date,
  DateTime today, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  final days = DateTime(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime(today.year, today.month, today.day)).inDays;
  return switch (days) {
    0 => 'امروز',
    1 => 'فردا',
    2 => 'پس‌فردا',
    -1 => 'دیروز',
    _ => formatJalaliCompact(date, digitStyle: digitStyle),
  };
}

String formatMinutesRange(
  int start,
  int end, {
  DigitStyle digitStyle = DigitStyle.persian,
}) =>
    '${formatMinutes(start, digitStyle: digitStyle)}'
    ' تا '
    '${formatMinutes(end, digitStyle: digitStyle)}';

/// A human duration such as «۱ ساعت و ۳۰ دقیقه».
String formatDurationLabel(
  int minutes, {
  DigitStyle digitStyle = DigitStyle.persian,
}) {
  if (minutes < 60) return '${formatDigits(minutes, digitStyle)} دقیقه';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  final hoursLabel = '${formatDigits(hours, digitStyle)} ساعت';
  if (rest == 0) return hoursLabel;
  return '$hoursLabel و ${formatDigits(rest, digitStyle)} دقیقه';
}

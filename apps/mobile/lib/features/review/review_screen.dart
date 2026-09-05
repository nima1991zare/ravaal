import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/providers.dart';

/// The weekly review: what got done, where the time went, and how the habits
/// held up. Every chart is paired with the same numbers in text.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  var _weekOffset = 0;

  @override
  Widget build(BuildContext context) {
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final weekStart = startOfPersianWeek(
      today,
    ).add(Duration(days: _weekOffset * 7));
    final startKey = localDateKey(weekStart);
    final completions =
        ref.watch(weekCompletionsProvider(startKey)).value ??
        const <String, int>{};
    final weekTasks =
        ref.watch(weekTasksProvider(startKey)).value ?? const <TaskRecord>[];
    final meetings =
        ref.watch(weekMeetingsProvider(startKey)).value ??
        const <MeetingRecord>[];
    final habits = ref.watch(habitsProvider).value ?? const <HabitRecord>[];
    final focusSessions =
        ref.watch(focusSessionsProvider).value ?? const <FocusSessionRecord>[];
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];

    final weekKeys = [
      for (var index = 0; index < 7; index++)
        localDateKey(weekStart.add(Duration(days: index))),
    ];
    final totalDone = weekKeys.fold<int>(
      0,
      (sum, key) => sum + (completions[key] ?? 0),
    );
    final maxDone = weekKeys.fold<int>(
      0,
      (max, key) => (completions[key] ?? 0) > max ? completions[key]! : max,
    );
    final focusSeconds = focusSessions
        .where((session) => weekKeys.contains(session.localDate))
        .fold<int>(0, (sum, session) => sum + session.elapsedSeconds);
    final openMeetings = meetings
        .where((meeting) => meeting.status != 'cancelled')
        .length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مرور هفتگی'),
        actions: [
          if (_weekOffset != 0)
            TextButton(
              onPressed: () => setState(() => _weekOffset = 0),
              child: const Text('این هفته'),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          RavaalTokens.space16,
          RavaalTokens.space8,
          RavaalTokens.space16,
          RavaalTokens.space32,
        ),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'هفته بعد',
                onPressed: _weekOffset >= 0
                    ? null
                    : () => setState(() => _weekOffset++),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
              Expanded(
                child: Text(
                  '${formatJalaliCompact(weekStart, digitStyle: digitStyle)} تا '
                  '${formatJalaliCompact(weekStart.add(const Duration(days: 6)), digitStyle: digitStyle)}',
                  textAlign: TextAlign.center,
                  style: context.typography.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'هفته قبل',
                onPressed: () => setState(() => _weekOffset--),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
            ],
          ),
          const SizedBox(height: RavaalTokens.space16),
          Semantics(
            liveRegion: true,
            child: RavaalCard(
              child: Text(
                totalDone == 0
                    ? 'این هفته هنوز کاری تکمیل نشده؛ هر وقت شروع کنی همین‌جا دیده می‌شود.'
                    : '${formatDigits(totalDone, digitStyle)} کار در این هفته تکمیل شد'
                          '${focusSeconds == 0 ? '' : ' و ${formatDurationLabel(focusSeconds ~/ 60, digitStyle: digitStyle)} تمرکز ثبت شد'}.',
                style: context.typography.bodyLarge,
              ),
            ),
          ),
          const SizedBox(height: RavaalTokens.space16),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.check_circle_outline_rounded,
                  value: formatDigits(totalDone, digitStyle),
                  caption: 'کار تکمیل‌شده',
                ),
              ),
              const SizedBox(width: RavaalTokens.space12),
              Expanded(
                child: StatTile(
                  icon: Icons.groups_2_outlined,
                  value: formatDigits(openMeetings, digitStyle),
                  caption: 'جلسه',
                ),
              ),
              const SizedBox(width: RavaalTokens.space12),
              Expanded(
                child: StatTile(
                  icon: Icons.timer_outlined,
                  value: formatDurationLabel(
                    focusSeconds ~/ 60,
                    digitStyle: digitStyle,
                  ),
                  caption: 'تمرکز',
                ),
              ),
            ],
          ),
          const SectionHeader(
            title: 'روند هفته',
            icon: Icons.bar_chart_rounded,
          ),
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var index = 0; index < 7; index++)
                  Expanded(
                    child: ReviewBar(
                      label: persianWeekdayShortNames[index],
                      value: completions[weekKeys[index]] ?? 0,
                      max: maxDone,
                      highlighted: weekKeys[index] == localDateKey(today),
                      caption:
                          '${persianWeekdayNames[index]}، '
                          '${formatDigits(completions[weekKeys[index]] ?? 0, digitStyle)}',
                    ),
                  ),
              ],
            ),
          ),
          const SectionHeader(
            title: 'جدول داده',
            icon: Icons.table_rows_outlined,
          ),
          for (var index = 0; index < 7; index++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(persianWeekdayNames[index])),
                  Text(
                    '${formatDigits(completions[weekKeys[index]] ?? 0, digitStyle)} کار',
                    style: context.typography.bodySmall,
                  ),
                ],
              ),
            ),
          if (projects.isNotEmpty) ...[
            const SectionHeader(
              title: 'بر اساس دسته',
              icon: Icons.folder_outlined,
            ),
            for (final project in projects)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    ProjectDot(colorIndex: project.colorIndex),
                    const SizedBox(width: RavaalTokens.space8),
                    Expanded(child: Text(project.title)),
                    Text(
                      '${formatDigits(weekTasks.where((task) => task.projectId == project.id).length, digitStyle)} کار برنامه‌ریزی‌شده',
                      style: context.typography.bodySmall,
                    ),
                  ],
                ),
              ),
          ],
          if (habits.isNotEmpty) ...[
            const SectionHeader(
              title: 'عادت‌ها',
              icon: Icons.repeat_rounded,
            ),
            for (final habit in habits)
              _HabitWeekRow(
                habit: habit,
                weekKeys: weekKeys,
                digitStyle: digitStyle,
              ),
          ],
        ],
      ),
    );
  }
}

class _HabitWeekRow extends ConsumerWidget {
  const _HabitWeekRow({
    required this.habit,
    required this.weekKeys,
    required this.digitStyle,
  });

  final HabitRecord habit;
  final List<String> weekKeys;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates =
        ref.watch(habitEntryDatesProvider(habit.id)).value ?? const <String>{};
    final hits = weekKeys.where(dates.contains).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: RavaalTokens.space8),
      child: Semantics(
        container: true,
        label:
            'عادت ${habit.title}، ${formatDigits(hits, digitStyle)} روز از هفت روز',
        child: ExcludeSemantics(
          child: Row(
            children: [
              Expanded(child: Text(habit.title)),
              for (final key in weekKeys)
                Container(
                  width: 16,
                  height: 16,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: dates.contains(key)
                        ? context.palette.accent(habit.colorIndex)
                        : context.palette.rail,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const SizedBox(width: RavaalTokens.space8),
              Text(
                '${formatDigits(hits, digitStyle)}/${formatDigits(7, digitStyle)}',
                style: context.typography.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/jalali_picker.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/meetings/meeting_editor_sheet.dart';
import 'package:ravaal/features/meetings/meeting_tile.dart';
import 'package:ravaal/features/tasks/task_editor_sheet.dart';
import 'package:ravaal/features/tasks/task_tile.dart';
import 'package:ravaal/providers.dart';

enum PlannerView { agenda, day, month }

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  var _view = PlannerView.agenda;
  DateTime? _anchor;

  DateTime get _today => dateFromLocalKey(
    ref.read(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
  );

  DateTime get _selected => _anchor ?? _today;

  void _shift(int days) {
    setState(() => _anchor = _selected.add(Duration(days: days)));
  }

  @override
  Widget build(BuildContext context) {
    final todayKey =
        ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
    final today = dateFromLocalKey(todayKey);
    final selected = _anchor ?? today;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    // Time blocking and the month grid are premium surfaces; when no API is
    // configured the app has no way to sell or verify them, so they stay off.
    final apiEnabled = ref.watch(apiConfigProvider) != null;
    final premium = ref.watch(premiumProvider);
    final canPlan = apiEnabled && premium;
    final view = canPlan ? _view : PlannerView.agenda;
    final weekStart = startOfPersianWeek(selected);

    return Scaffold(
      appBar: AppBar(
        title: Text(switch (view) {
          PlannerView.agenda => 'برنامه هفت‌روزه',
          PlannerView.day => 'برنامه روز',
          PlannerView.month => formatJalaliMonthYear(
            selected,
            digitStyle: digitStyle,
          ),
        }),
        actions: [
          IconButton(
            tooltip: 'انتخاب تاریخ',
            onPressed: () async {
              final picked = await showJalaliDatePicker(
                context,
                initial: selected,
                digitStyle: digitStyle,
                title: 'رفتن به تاریخ',
              );
              if (picked != null && picked != clearedDate) {
                setState(() => _anchor = picked);
              }
            },
            icon: const Icon(Icons.event_outlined),
          ),
          if (localDateKey(selected) != todayKey)
            TextButton(
              onPressed: () => setState(() => _anchor = null),
              child: const Text('امروز'),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTaskEditor(context, initialDate: selected),
        icon: const Icon(Icons.add_rounded),
        label: const Text('کار در این روز'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (canPlan)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  RavaalTokens.space16,
                  RavaalTokens.space8,
                  RavaalTokens.space16,
                  0,
                ),
                child: SegmentedButton<PlannerView>(
                  segments: const [
                    ButtonSegment(
                      value: PlannerView.agenda,
                      icon: Icon(Icons.view_agenda_outlined),
                      label: Text('هفته'),
                    ),
                    ButtonSegment(
                      value: PlannerView.day,
                      icon: Icon(Icons.view_day_outlined),
                      label: Text('روز'),
                    ),
                    ButtonSegment(
                      value: PlannerView.month,
                      icon: Icon(Icons.calendar_month_outlined),
                      label: Text('ماه'),
                    ),
                  ],
                  selected: {view},
                  onSelectionChanged: (value) =>
                      setState(() => _view = value.single),
                ),
              ),
            Expanded(
              child: switch (view) {
                PlannerView.agenda => _AgendaWeek(
                  weekStart: weekStart,
                  selected: selected,
                  today: today,
                  digitStyle: digitStyle,
                  onSelected: (date) => setState(() => _anchor = date),
                  onShiftWeek: (delta) => _shift(delta * 7),
                  showUpsell: apiEnabled && !premium,
                ),
                PlannerView.day => _DayTimeline(
                  date: selected,
                  today: today,
                  digitStyle: digitStyle,
                  onSelected: (date) => setState(() => _anchor = date),
                  weekStart: weekStart,
                ),
                PlannerView.month => _MonthPlanner(
                  month: selected,
                  today: today,
                  digitStyle: digitStyle,
                  onSelected: (date) => setState(() => _anchor = date),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Counts every scheduled item per day so the strip and grid can show dots.
Map<String, int> _markers(List<TaskRecord> tasks, List<MeetingRecord> meetings) {
  final markers = <String, int>{};
  for (final task in tasks) {
    final key = task.dueLocalDate;
    if (key != null) markers[key] = (markers[key] ?? 0) + 1;
  }
  for (final meeting in meetings) {
    markers[meeting.localDate] = (markers[meeting.localDate] ?? 0) + 1;
  }
  return markers;
}

class _AgendaWeek extends ConsumerWidget {
  const _AgendaWeek({
    required this.weekStart,
    required this.selected,
    required this.today,
    required this.digitStyle,
    required this.onSelected,
    required this.onShiftWeek,
    required this.showUpsell,
  });

  final DateTime weekStart;
  final DateTime selected;
  final DateTime today;
  final DigitStyle digitStyle;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<int> onShiftWeek;
  final bool showUpsell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startKey = localDateKey(weekStart);
    final tasks = ref.watch(weekTasksProvider(startKey));
    final meetings =
        ref.watch(weekMeetingsProvider(startKey)).value ??
        const <MeetingRecord>[];
    return tasks.when(
      loading: () => const LoadingState(),
      error: (_, _) =>
          ErrorState(onRetry: () => ref.invalidate(weekTasksProvider(startKey))),
      data: (items) => ListView(
        padding: const EdgeInsets.fromLTRB(
          RavaalTokens.space16,
          RavaalTokens.space8,
          RavaalTokens.space16,
          RavaalTokens.space48 + RavaalTokens.space32,
        ),
        children: [
          _WeekHeader(
            weekStart: weekStart,
            digitStyle: digitStyle,
            onShiftWeek: onShiftWeek,
          ),
          const SizedBox(height: RavaalTokens.space8),
          WeekStrip(
            start: weekStart,
            selected: selected,
            today: today,
            digitStyle: digitStyle,
            markers: _markers(items, meetings),
            onSelected: onSelected,
          ),
          const SizedBox(height: RavaalTokens.space8),
          for (var index = 0; index < 7; index++)
            _AgendaDay(
              date: weekStart.add(Duration(days: index)),
              today: today,
              digitStyle: digitStyle,
              tasks: items
                  .where(
                    (task) =>
                        task.dueLocalDate ==
                        localDateKey(weekStart.add(Duration(days: index))),
                  )
                  .toList(growable: false),
              meetings: meetings
                  .where(
                    (meeting) =>
                        meeting.localDate ==
                        localDateKey(weekStart.add(Duration(days: index))),
                  )
                  .toList(growable: false),
            ),
          if (showUpsell) ...[
            const SizedBox(height: RavaalTokens.space16),
            RavaalCard(
              color: context.palette.subtle,
              onTap: () => context.push('/premium'),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.view_timeline_outlined,
                      color: context.scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: RavaalTokens.space12),
                  Expanded(
                    child: Text(
                      'نمای روز با زمان‌بندی ساعتی و نمای ماهانه در پریمیوم باز می‌شود.',
                      style: context.typography.bodySmall,
                    ),
                  ),
                  const Icon(Icons.chevron_left_rounded),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.weekStart,
    required this.digitStyle,
    required this.onShiftWeek,
  });

  final DateTime weekStart;
  final DigitStyle digitStyle;
  final ValueChanged<int> onShiftWeek;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          tooltip: 'هفته بعد',
          onPressed: () => onShiftWeek(1),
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
          onPressed: () => onShiftWeek(-1),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
      ],
    );
  }
}

class _AgendaDay extends StatelessWidget {
  const _AgendaDay({
    required this.date,
    required this.today,
    required this.digitStyle,
    required this.tasks,
    required this.meetings,
  });

  final DateTime date;
  final DateTime today;
  final DigitStyle digitStyle;
  final List<TaskRecord> tasks;
  final List<MeetingRecord> meetings;

  @override
  Widget build(BuildContext context) {
    final isToday = localDateKey(date) == localDateKey(today);
    return Semantics(
      container: true,
      label:
          '${formatJalaliFull(date, digitStyle: digitStyle)}${isToday ? '، امروز' : ''}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(
              top: RavaalTokens.space24,
              bottom: RavaalTokens.space8,
            ),
            child: Row(
              children: [
                if (isToday) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: context.scheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: RavaalTokens.space8),
                ],
                Expanded(
                  child: Text(
                    formatJalaliFull(date, digitStyle: digitStyle),
                    style: context.typography.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          if (meetings.isEmpty && tasks.isEmpty)
            Text(
              'کاری زمان‌بندی نشده است.',
              style: context.typography.bodySmall,
            ),
          for (final meeting in meetings)
            Padding(
              padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
              child: MeetingTile(meeting: meeting),
            ),
          for (final task in tasks) TaskTile(task: task, dense: true),
          const Divider(),
        ],
      ),
    );
  }
}

/// The premium hour-by-hour view: meetings and timed tasks laid out on a rail.
class _DayTimeline extends ConsumerWidget {
  const _DayTimeline({
    required this.date,
    required this.today,
    required this.digitStyle,
    required this.onSelected,
    required this.weekStart,
  });

  static const _hourHeight = 60.0;

  final DateTime date;
  final DateTime today;
  final DigitStyle digitStyle;
  final ValueChanged<DateTime> onSelected;
  final DateTime weekStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = localDateKey(date);
    final tasks = ref.watch(dateTasksProvider(key)).value ?? const <TaskRecord>[];
    final meetings =
        ref.watch(meetingsForDateProvider(key)).value ?? const <MeetingRecord>[];
    final weekTasks =
        ref.watch(weekTasksProvider(localDateKey(weekStart))).value ??
        const <TaskRecord>[];
    final weekMeetings =
        ref.watch(weekMeetingsProvider(localDateKey(weekStart))).value ??
        const <MeetingRecord>[];
    final timed = tasks.where((task) => task.dueMinutes != null).toList();
    final untimed = tasks.where((task) => task.dueMinutes == null).toList();

    final earliest = <int>[
      ...meetings.map((meeting) => meeting.startMinutes),
      ...timed.map((task) => task.dueMinutes!),
      8 * 60,
    ].reduce((a, b) => a < b ? a : b);
    final startHour = (earliest ~/ 60).clamp(0, 22);
    const endHour = 24;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        RavaalTokens.space16,
        RavaalTokens.space8,
        RavaalTokens.space16,
        RavaalTokens.space48 + RavaalTokens.space32,
      ),
      children: [
        WeekStrip(
          start: weekStart,
          selected: date,
          today: today,
          digitStyle: digitStyle,
          markers: _markers(weekTasks, weekMeetings),
          onSelected: onSelected,
        ),
        const SizedBox(height: RavaalTokens.space16),
        Text(
          formatJalaliFull(date, digitStyle: digitStyle),
          style: context.typography.titleMedium,
        ),
        const SizedBox(height: RavaalTokens.space12),
        SizedBox(
          height: (endHour - startHour) * _hourHeight,
          child: Stack(
            children: [
              for (var hour = startHour; hour < endHour; hour++)
                Positioned(
                  top: (hour - startHour) * _hourHeight,
                  right: 0,
                  left: 0,
                  height: _hourHeight,
                  child: _HourRow(
                    hour: hour,
                    digitStyle: digitStyle,
                    onTap: () => showMeetingEditor(
                      context,
                      initialDate: date,
                      initialStartMinutes: hour * 60,
                    ),
                  ),
                ),
              for (final meeting in meetings)
                Positioned(
                  top:
                      (meeting.startMinutes - startHour * 60) *
                      _hourHeight /
                      60,
                  right: 56,
                  left: 0,
                  height:
                      ((meeting.endMinutes - meeting.startMinutes) *
                              _hourHeight /
                              60)
                          .clamp(28.0, double.infinity),
                  child: _TimelineBlock(
                    label: meeting.title,
                    caption: formatMinutesRange(
                      meeting.startMinutes,
                      meeting.endMinutes,
                      digitStyle: digitStyle,
                    ),
                    color: context.scheme.primary,
                    onTap: () => context.push('/meetings/${meeting.id}'),
                  ),
                ),
              for (final task in timed)
                Positioned(
                  top: (task.dueMinutes! - startHour * 60) * _hourHeight / 60,
                  right: 56,
                  left: 0,
                  height:
                      ((task.durationMinutes ?? 30) * _hourHeight / 60)
                          .clamp(28.0, double.infinity),
                  child: _TimelineBlock(
                    label: task.title,
                    caption: formatMinutes(
                      task.dueMinutes!,
                      digitStyle: digitStyle,
                    ),
                    color: context.scheme.secondary,
                    onTap: () => context.push('/tasks/${task.id}'),
                  ),
                ),
            ],
          ),
        ),
        if (untimed.isNotEmpty) ...[
          SectionHeader(
            title: 'بدون ساعت',
            icon: Icons.checklist_rounded,
            count: untimed.length,
            digitStyle: digitStyle,
          ),
          for (final task in untimed) TaskTile(task: task, dense: true),
        ],
      ],
    );
  }
}

class _HourRow extends StatelessWidget {
  const _HourRow({
    required this.hour,
    required this.digitStyle,
    required this.onTap,
  });

  final int hour;
  final DigitStyle digitStyle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'افزودن جلسه در ساعت ${formatDigits(hour, digitStyle)}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 52,
                child: Text(
                  formatMinutes(hour * 60, digitStyle: digitStyle),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.center,
                  style: context.typography.bodySmall,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Container(height: 1, color: context.palette.rail),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineBlock extends StatelessWidget {
  const _TimelineBlock({
    required this.label,
    required this.caption,
    required this.color,
    required this.onTap,
  });

  final String label;
  final String caption;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(RavaalTokens.radius8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(RavaalTokens.radius8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(RavaalTokens.radius8),
              border: BorderDirectional(
                start: BorderSide(color: color, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.labelLarge,
                ),
                Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.typography.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthPlanner extends ConsumerWidget {
  const _MonthPlanner({
    required this.month,
    required this.today,
    required this.digitStyle,
    required this.onSelected,
  });

  final DateTime month;
  final DateTime today;
  final DigitStyle digitStyle;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gridStart = JalaliMonthGrid.gridStart(month);
    final startKey = localDateKey(gridStart);
    final tasks = ref.watch(monthTasksProvider(startKey)).value ?? const <TaskRecord>[];
    final selectedKey = localDateKey(month);
    final dayTasks =
        ref.watch(dateTasksProvider(selectedKey)).value ?? const <TaskRecord>[];
    final dayMeetings =
        ref.watch(meetingsForDateProvider(selectedKey)).value ??
        const <MeetingRecord>[];
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        RavaalTokens.space16,
        RavaalTokens.space8,
        RavaalTokens.space16,
        RavaalTokens.space48 + RavaalTokens.space32,
      ),
      children: [
        JalaliMonthGrid(
          month: month,
          selected: month,
          today: today,
          digitStyle: digitStyle,
          markers: _markers(tasks, const []),
          onSelected: onSelected,
        ),
        SectionHeader(
          title: formatJalaliFull(month, digitStyle: digitStyle),
          icon: Icons.event_note_outlined,
          count: dayTasks.length + dayMeetings.length,
          digitStyle: digitStyle,
        ),
        if (dayTasks.isEmpty && dayMeetings.isEmpty)
          Text('این روز خالی است.', style: context.typography.bodySmall),
        for (final meeting in dayMeetings)
          Padding(
            padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
            child: MeetingTile(meeting: meeting),
          ),
        for (final task in dayTasks) TaskTile(task: task, dense: true),
      ],
    );
  }
}

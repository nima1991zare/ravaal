import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/meetings/meeting_tile.dart';
import 'package:ravaal/features/tasks/quick_add_sheet.dart';
import 'package:ravaal/features/tasks/task_editor_sheet.dart';
import 'package:ravaal/features/tasks/task_tile.dart';
import 'package:ravaal/providers.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  var _inbox = false;
  String? _projectFilter;

  @override
  Widget build(BuildContext context) {
    final dayKey =
        ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
    final today = dateFromLocalKey(dayKey);
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final tasks = ref.watch(_inbox ? inboxTasksProvider : todayTasksProvider);
    final overdue = ref.watch(overdueTasksProvider).value ?? const <TaskRecord>[];
    final meetings =
        ref.watch(meetingsForDateProvider(dayKey)).value ??
        const <MeetingRecord>[];
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final completed = ref.watch(completedTasksProvider).value ?? const <TaskRecord>[];
    final doneToday = completed
        .where(
          (task) =>
              task.completedAt != null &&
              localDateKey(task.completedAt!.toLocal()) == dayKey,
        )
        .length;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: RavaalTokens.space16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _inbox ? 'Inbox' : 'امروز',
              style: context.typography.titleLarge,
            ),
            Text(
              formatJalaliFull(today, digitStyle: digitStyle),
              style: context.typography.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'جست‌وجو',
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'کارهای تکمیل‌شده',
            onPressed: () => context.push('/archive'),
            icon: const Icon(Icons.inventory_2_outlined),
          ),
          IconButton(
            tooltip: 'زباله‌دان',
            onPressed: () => context.push('/trash'),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: tasks.when(
        loading: () => const LoadingState(),
        error: (_, _) => ErrorState(
          onRetry: () =>
              ref.invalidate(_inbox ? inboxTasksProvider : todayTasksProvider),
        ),
        data: (items) {
          final visible = _projectFilter == null
              ? items
              : items
                    .where((task) => task.projectId == _projectFilter)
                    .toList(growable: false);
          final timed = visible
              .where((task) => task.dueMinutes != null)
              .toList(growable: false);
          final anytime = visible
              .where((task) => task.dueMinutes == null)
              .toList(growable: false);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              RavaalTokens.space16,
              0,
              RavaalTokens.space16,
              RavaalTokens.space32,
            ),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: RavaalTokens.space16),
                child: LocalOnlyBanner(),
              ),
              const _FirstRunCard(),
              _DaySummary(
                done: doneToday,
                remaining: visible.length,
                meetings: meetings.length,
                digitStyle: digitStyle,
              ),
              const SizedBox(height: RavaalTokens.space16),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(
                      value: false,
                      icon: Icon(Icons.today_outlined),
                      label: Text('امروز'),
                    ),
                    ButtonSegment(
                      value: true,
                      icon: Icon(Icons.inbox_outlined),
                      label: Text('Inbox'),
                    ),
                  ],
                  selected: {_inbox},
                  onSelectionChanged: (value) =>
                      setState(() => _inbox = value.single),
                ),
              ),
              if (projects.isNotEmpty) ...[
                const SizedBox(height: RavaalTokens.space12),
                _ProjectFilterBar(
                  projects: projects,
                  selected: _projectFilter,
                  onSelected: (value) => setState(() => _projectFilter = value),
                ),
              ],
              if (!_inbox && overdue.isNotEmpty) ...[
                SectionHeader(
                  title: 'عقب‌افتاده',
                  icon: Icons.history_rounded,
                  count: overdue.length,
                  digitStyle: digitStyle,
                  actionLabel: 'انتقال همه به امروز',
                  onAction: () => _moveAllToToday(overdue, today),
                ),
                for (final task in overdue)
                  TaskTile(task: task, showDate: true),
              ],
              if (!_inbox && meetings.isNotEmpty) ...[
                SectionHeader(
                  title: 'جلسه‌های امروز',
                  icon: Icons.groups_2_outlined,
                  count: meetings.length,
                  digitStyle: digitStyle,
                  actionLabel: 'همه جلسه‌ها',
                  onAction: () => context.push('/meetings'),
                ),
                for (final meeting in meetings)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
                    child: MeetingTile(meeting: meeting),
                  ),
              ],
              if (timed.isNotEmpty) ...[
                SectionHeader(
                  title: 'زمان‌بندی‌شده',
                  icon: Icons.schedule_outlined,
                  count: timed.length,
                  digitStyle: digitStyle,
                ),
                for (final task in timed) TaskTile(task: task),
              ],
              if (anytime.isNotEmpty) ...[
                SectionHeader(
                  title: _inbox ? 'بدون تاریخ' : 'هر وقت امروز',
                  icon: Icons.checklist_rounded,
                  count: anytime.length,
                  digitStyle: digitStyle,
                ),
                for (final task in anytime) TaskTile(task: task),
              ],
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: RavaalTokens.space32),
                  child: EmptyState(
                    title: _inbox
                        ? 'Inbox خالی است'
                        : _projectFilter != null
                        ? 'این دسته امروز کاری ندارد'
                        : 'برای امروز چیزی نچیده‌ای',
                    message: _inbox
                        ? 'کارهای بدون تاریخ اینجا می‌مانند.'
                        : 'یک کار کوچک انتخاب کن و روز را سبک پیش ببر.',
                    actionLabel: 'افزودن کار',
                    onAction: () => showQuickAddSheet(
                      context,
                      ref.read(localRepositoryProvider),
                    ),
                  ),
                ),
              if (!_inbox) const _HabitStrip(),
            ],
          );
        },
      ),
    );
  }

  Future<void> _moveAllToToday(List<TaskRecord> tasks, DateTime today) async {
    final repository = ref.read(localRepositoryProvider);
    final reminders = ref.read(reminderServiceProvider);
    for (final task in tasks) {
      await repository.updateTaskDetails(task.id, dueDate: today);
      final saved = await repository.watchTask(task.id).first;
      if (saved != null) await reminders.syncTask(saved);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('کارهای عقب‌افتاده به امروز منتقل شدند.')),
    );
  }
}

/// A dismissible welcome that settles the two preferences worth asking about
/// on day one. It never blocks the app: everything works if it is ignored.
class _FirstRunCard extends ConsumerWidget {
  const _FirstRunCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = ref.watch(firstRunDoneProvider).value ?? true;
    if (done) return const SizedBox.shrink();
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final repository = ref.read(localRepositoryProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: RavaalTokens.space16),
      child: RavaalCard(
        color: context.palette.subtle,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('خوش آمدی', style: context.typography.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'همه‌چیز روی همین دستگاه ذخیره می‌شود. '
              'دو تنظیم کوتاه تا شروع مانده است.',
            ),
            const SizedBox(height: RavaalTokens.space16),
            Text('شکل ارقام', style: context.typography.labelLarge),
            const SizedBox(height: RavaalTokens.space8),
            SegmentedButton<DigitStyle>(
              segments: const [
                ButtonSegment(value: DigitStyle.persian, label: Text('۱۲۳')),
                ButtonSegment(value: DigitStyle.latin, label: Text('123')),
              ],
              selected: {digitStyle},
              onSelectionChanged: (value) => unawaited(
                repository.setSetting(
                  'digit_style',
                  value.single == DigitStyle.latin ? 'latin' : 'persian',
                ),
              ),
            ),
            const SizedBox(height: RavaalTokens.space16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ref
                        .read(reminderServiceProvider)
                        .requestNotificationPermission(),
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('اجازه اعلان'),
                  ),
                ),
                const SizedBox(width: RavaalTokens.space8),
                Expanded(
                  child: FilledButton(
                    onPressed: () =>
                        unawaited(repository.setSetting('first_run_done', 'true')),
                    child: const Text('شروع کنیم'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DaySummary extends ConsumerWidget {
  const _DaySummary({
    required this.done,
    required this.remaining,
    required this.meetings,
    required this.digitStyle,
  });

  final int done;
  final int remaining;
  final int meetings;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focusSeconds = ref.watch(focusSecondsTodayProvider).value ?? 0;
    final total = done + remaining;
    return RavaalCard(
      child: Row(
        children: [
          ProgressRing(done: done, total: total, digitStyle: digitStyle),
          const SizedBox(width: RavaalTokens.space16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  total == 0
                      ? 'روزت هنوز خالی است'
                      : remaining == 0
                      ? 'همه کارهای امروز تمام شد'
                      : '${formatDigits(remaining, digitStyle)} کار مانده',
                  style: context.typography.titleMedium,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: RavaalTokens.space16,
                  runSpacing: 4,
                  children: [
                    MetaChip(
                      icon: Icons.check_circle_outline_rounded,
                      label: '${formatDigits(done, digitStyle)} تکمیل‌شده',
                    ),
                    if (meetings > 0)
                      MetaChip(
                        icon: Icons.groups_2_outlined,
                        label: '${formatDigits(meetings, digitStyle)} جلسه',
                      ),
                    if (focusSeconds > 0)
                      MetaChip(
                        icon: Icons.timer_outlined,
                        label: formatDurationLabel(
                          focusSeconds ~/ 60,
                          digitStyle: digitStyle,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectFilterBar extends StatelessWidget {
  const _ProjectFilterBar({
    required this.projects,
    required this.selected,
    required this.onSelected,
  });

  final List<ProjectRecord> projects;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('همه'),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final project in projects) ...[
            const SizedBox(width: RavaalTokens.space8),
            ChoiceChip(
              avatar: ProjectDot(colorIndex: project.colorIndex),
              label: Text(project.title),
              selected: selected == project.id,
              onSelected: (_) => onSelected(project.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _HabitStrip extends ConsumerWidget {
  const _HabitStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = ref.watch(habitsProvider).value ?? const <HabitRecord>[];
    if (habits.isEmpty) return const SizedBox.shrink();
    final checked = ref.watch(checkedHabitsProvider).value ?? const <String>{};
    final dayKey =
        ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now());
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'عادت‌های امروز',
          icon: Icons.repeat_rounded,
          count: checked.length,
          digitStyle: digitStyle,
          actionLabel: 'همه',
          onAction: () => context.push('/routines'),
        ),
        for (final habit in habits)
          Padding(
            padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
            child: RavaalCard(
              padding: const EdgeInsets.symmetric(
                horizontal: RavaalTokens.space12,
                vertical: RavaalTokens.space8,
              ),
              onTap: () => ref
                  .read(localRepositoryProvider)
                  .setHabitChecked(
                    habit.id,
                    dateFromLocalKey(dayKey),
                    !checked.contains(habit.id),
                  ),
              semanticLabel:
                  'عادت ${habit.title}، '
                  '${checked.contains(habit.id) ? 'امروز ثبت شده' : 'امروز ثبت نشده'}',
              child: Row(
                children: [
                  Icon(
                    checked.contains(habit.id)
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: checked.contains(habit.id)
                        ? context.palette.onSuccess
                        : context.scheme.outline,
                  ),
                  const SizedBox(width: RavaalTokens.space12),
                  Expanded(child: Text(habit.title)),
                  ProjectDot(colorIndex: habit.colorIndex, size: 8),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class TrashScreen extends ConsumerWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(trashTasksProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('زباله‌دان'),
        actions: [
          if ((tasks.value ?? const []).isNotEmpty)
            TextButton(
              onPressed: () => _confirmPurge(context, ref),
              child: const Text('خالی‌کردن'),
            ),
        ],
      ),
      body: tasks.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(trashTasksProvider)),
        data: (items) => items.isEmpty
            ? const EmptyState(
                title: 'زباله‌دان خالی است',
                message: 'کار حذف‌شده‌ای برای بازیابی وجود ندارد.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(RavaalTokens.space16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final task = items[index];
                  return ListTile(
                    minTileHeight: 64,
                    title: Text(task.title),
                    trailing: TextButton(
                      onPressed: () => ref
                          .read(localRepositoryProvider)
                          .recoverTask(task.id),
                      child: const Text('بازیابی'),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _confirmPurge(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خالی‌کردن زباله‌دان'),
        content: const Text(
          'کارهای داخل زباله‌دان برای همیشه پاک می‌شوند و بازگشتی ندارند.',
        ),
        actions: [
          FilledButton(
            autofocus: true,
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('لغو'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'پاک‌کردن همیشگی',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed ?? false) {
      await ref.read(localRepositoryProvider).purgeTrash();
    }
  }
}

class ArchiveScreen extends ConsumerWidget {
  const ArchiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(completedTasksProvider);
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    return Scaffold(
      appBar: AppBar(title: const Text('کارهای تکمیل‌شده')),
      body: tasks.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(completedTasksProvider)),
        data: (items) => items.isEmpty
            ? const EmptyState(
                title: 'هنوز کاری تکمیل نشده',
                message: 'کارهای تکمیل‌شده اینجا بایگانی می‌شوند.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(RavaalTokens.space16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final task = items[index];
                  return ListTile(
                    minTileHeight: 64,
                    leading: const Icon(Icons.check_circle_outline_rounded),
                    title: Text(task.title),
                    subtitle: task.completedAt == null
                        ? null
                        : Text(
                            formatJalaliCompact(
                              task.completedAt!.toLocal(),
                              digitStyle: digitStyle,
                            ),
                          ),
                    trailing: TextButton(
                      onPressed: () =>
                          ref.read(localRepositoryProvider).reopenTask(task.id),
                      child: const Text('بازگردانی'),
                    ),
                    onTap: () => context.push('/tasks/${task.id}'),
                  );
                },
              ),
      ),
    );
  }
}

class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({required this.taskId, super.key});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(taskProvider(taskId));
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    void back() => context.canPop() ? context.pop() : context.go('/today');
    return PopScope<void>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go('/today');
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'بازگشت',
            onPressed: back,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
          title: const Text('جزئیات کار'),
        ),
        body: task.when(
          loading: () => const LoadingState(),
          error: (_, _) =>
              ErrorState(onRetry: () => ref.invalidate(taskProvider(taskId))),
          data: (item) => item == null
              ? const EmptyState(
                  title: 'کار پیدا نشد',
                  message: 'ممکن است این کار دیگر روی دستگاه موجود نباشد.',
                )
              : _TaskDetailBody(task: item, digitStyle: digitStyle),
        ),
      ),
    );
  }
}

class _TaskDetailBody extends ConsumerWidget {
  const _TaskDetailBody({required this.task, required this.digitStyle});

  final TaskRecord task;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.read(localRepositoryProvider);
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final project = task.projectId == null
        ? null
        : projects.where((item) => item.id == task.projectId).firstOrNull;
    final subtasks =
        ref.watch(subtasksProvider(task.id)).value ?? const <SubtaskRecord>[];
    return ListView(
      padding: const EdgeInsets.all(RavaalTokens.space24),
      children: [
        Text(task.title, style: context.typography.headlineMedium),
        const SizedBox(height: RavaalTokens.space12),
        Wrap(
          spacing: RavaalTokens.space16,
          runSpacing: RavaalTokens.space8,
          children: [
            MetaChip(
              icon: Icons.event_outlined,
              label: task.dueLocalDate == null
                  ? 'بدون تاریخ؛ در Inbox'
                  : formatJalaliFull(
                      dateFromLocalKey(task.dueLocalDate!),
                      digitStyle: digitStyle,
                    ),
            ),
            if (task.dueMinutes != null)
              MetaChip(
                icon: Icons.schedule_outlined,
                label: formatMinutes(task.dueMinutes!, digitStyle: digitStyle),
                textDirection: TextDirection.ltr,
              ),
            if (task.durationMinutes != null)
              MetaChip(
                icon: Icons.timelapse_outlined,
                label: formatDurationLabel(
                  task.durationMinutes!,
                  digitStyle: digitStyle,
                ),
              ),
            if (project != null)
              MetaChip(
                icon: Icons.folder_outlined,
                label: project.title,
                color: context.palette.accent(project.colorIndex),
              ),
            if (task.priority > 0) PriorityBadge(priority: task.priority),
          ],
        ),
        if (task.notes != null && task.notes!.isNotEmpty) ...[
          const SizedBox(height: RavaalTokens.space24),
          RavaalCard(child: Text(task.notes!)),
        ],
        if (subtasks.isNotEmpty) ...[
          SectionHeader(
            title: 'زیرکارها',
            icon: Icons.checklist_rounded,
            count: subtasks.length,
            digitStyle: digitStyle,
          ),
          for (final subtask in subtasks)
            CheckboxListTile(
              value: subtask.done,
              title: Text(subtask.title),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (value) =>
                  repository.setSubtaskDone(subtask.id, value ?? false),
            ),
        ],
        const SizedBox(height: RavaalTokens.space24),
        if (task.status == 'active') ...[
          FilledButton.icon(
            onPressed: () async {
              final next = await repository.completeTask(task.id);
              await ref.read(reminderServiceProvider).cancel(task.id);
              if (next != null) {
                final record = await repository.watchTask(next).first;
                if (record != null) {
                  await ref.read(reminderServiceProvider).syncTask(record);
                }
              }
              if (context.mounted) context.pop();
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('تکمیل کار'),
          ),
          const SizedBox(height: RavaalTokens.space8),
          OutlinedButton.icon(
            onPressed: () => showTaskEditor(context, task: task),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('ویرایش کار'),
          ),
          const SizedBox(height: RavaalTokens.space8),
          OutlinedButton.icon(
            onPressed: () => context.push('/focus?taskId=${task.id}'),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('شروع تمرکز روی این کار'),
          ),
          const SizedBox(height: RavaalTokens.space8),
          TextButton.icon(
            onPressed: () async {
              await repository.trashTask(task.id);
              await ref.read(reminderServiceProvider).cancel(task.id);
              if (context.mounted) context.pop();
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('انتقال به زباله‌دان'),
          ),
        ] else
          FilledButton(
            onPressed: () async {
              if (task.status == 'trashed') {
                await repository.recoverTask(task.id);
              } else {
                await repository.reopenTask(task.id);
              }
              if (context.mounted) context.pop();
            },
            child: const Text('بازگردانی به کارهای فعال'),
          ),
      ],
    );
  }
}

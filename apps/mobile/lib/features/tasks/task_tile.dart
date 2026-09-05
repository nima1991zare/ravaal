import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/jalali_picker.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/tasks/task_editor_sheet.dart';
import 'package:ravaal/providers.dart';

/// One task, everywhere a task is listed.
///
/// Completion, rescheduling and filing all happen inline: the three-dot menu
/// stands in for swipe gestures, which the design system rules out.
class TaskTile extends ConsumerWidget {
  const TaskTile({
    required this.task,
    this.showDate = false,
    this.dense = false,
    super.key,
  });

  final TaskRecord task;
  final bool showDate;
  final bool dense;

  Future<void> _complete(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(localRepositoryProvider);
    final reminders = ref.read(reminderServiceProvider);
    final messenger = ScaffoldMessenger.of(context);
    final nextId = await repository.completeTask(task.id);
    unawaited(reminders.cancel(task.id));
    if (nextId != null) {
      final next = await repository.watchTask(nextId).first;
      if (next != null) unawaited(reminders.syncTask(next));
    }
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          nextId == null ? 'کار تکمیل شد.' : 'تکمیل شد؛ تکرار بعدی ثبت شد.',
        ),
        action: SnackBarAction(
          label: 'بازگردانی',
          onPressed: () async {
            await repository.reopenTask(task.id);
            if (nextId != null) await repository.trashTask(nextId);
          },
        ),
      ),
    );
  }

  Future<void> _reschedule(
    BuildContext context,
    WidgetRef ref,
    DateTime? date,
  ) async {
    final repository = ref.read(localRepositoryProvider);
    await repository.updateTaskDetails(task.id, dueDate: date);
    final saved = await repository.watchTask(task.id).first;
    if (saved != null) await ref.read(reminderServiceProvider).syncTask(saved);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final project = task.projectId == null
        ? null
        : projects.where((item) => item.id == task.projectId).firstOrNull;
    final subtasks =
        ref.watch(subtasksProvider(task.id)).value ?? const <SubtaskRecord>[];
    final done = subtasks.where((item) => item.done).length;
    final completed = task.status == 'completed';
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    final overdue =
        !completed &&
        task.dueLocalDate != null &&
        task.dueLocalDate!.compareTo(localDateKey(today)) < 0;
    final repeat = RepeatRule.parse(task.repeatRule);

    final meta = <Widget>[
      if (task.dueMinutes != null)
        MetaChip(
          icon: Icons.schedule_outlined,
          label: formatMinutes(task.dueMinutes!, digitStyle: digitStyle),
          textDirection: TextDirection.ltr,
          color: overdue ? context.scheme.error : null,
        ),
      if (task.durationMinutes != null)
        MetaChip(
          icon: Icons.timelapse_outlined,
          label: formatDurationLabel(
            task.durationMinutes!,
            digitStyle: digitStyle,
          ),
        ),
      if (showDate && task.dueLocalDate != null)
        MetaChip(
          icon: Icons.event_outlined,
          label: relativeDayLabel(
            dateFromLocalKey(task.dueLocalDate!),
            today,
            digitStyle: digitStyle,
          ),
          color: overdue ? context.scheme.error : null,
        ),
      if (project != null)
        MetaChip(
          icon: Icons.folder_outlined,
          label: project.title,
          color: context.palette.accent(project.colorIndex),
        ),
      if (repeat.kind != RepeatKind.none)
        MetaChip(icon: Icons.repeat_rounded, label: repeat.label),
      if (task.reminderLead != null)
        MetaChip(
          icon: Icons.notifications_active_outlined,
          label: 'یادآور',
        ),
      if (subtasks.isNotEmpty)
        MetaChip(
          icon: Icons.checklist_rounded,
          label:
              '${formatDigits(done, digitStyle)}/${formatDigits(subtasks.length, digitStyle)}',
        ),
    ];

    return Semantics(
      container: true,
      label: 'کار: ${task.title}${overdue ? '، عقب‌افتاده' : ''}',
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: dense ? 56 : 64),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Semantics(
                label: 'تکمیل ${task.title}',
                child: Checkbox(
                  value: completed,
                  onChanged: completed
                      ? null
                      : (_) => _complete(context, ref),
                ),
              ),
            ),
            Expanded(
              child: InkWell(
                onTap: () => context.push('/tasks/${task.id}'),
                borderRadius: BorderRadius.circular(RavaalTokens.radius8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Text(
                              task.title,
                              style: completed
                                  ? TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: context.scheme.onSurfaceVariant,
                                    )
                                  : null,
                            ),
                          ),
                          if (task.priority > 0) ...[
                            const SizedBox(width: RavaalTokens.space8),
                            PriorityBadge(priority: task.priority, compact: true),
                          ],
                        ],
                      ),
                      if (meta.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: RavaalTokens.space12,
                          runSpacing: 4,
                          children: meta,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            _TaskMenu(
              task: task,
              onReschedule: (date) => _reschedule(context, ref, date),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskMenu extends ConsumerWidget {
  const _TaskMenu({required this.task, required this.onReschedule});

  final TaskRecord task;
  final Future<void> Function(DateTime?) onReschedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    return PopupMenuButton<String>(
      tooltip: 'کارهای بیشتر برای ${task.title}',
      onSelected: (value) async {
        final repository = ref.read(localRepositoryProvider);
        final today = DateTime.now();
        switch (value) {
          case 'edit':
            await showTaskEditor(context, task: task);
          case 'open':
            if (context.mounted) await context.push<void>('/tasks/${task.id}');
          case 'today':
            await onReschedule(DateTime(today.year, today.month, today.day));
          case 'tomorrow':
            await onReschedule(
              DateTime(today.year, today.month, today.day + 1),
            );
          case 'pick':
            if (!context.mounted) return;
            final picked = await showJalaliDatePicker(
              context,
              initial: task.dueLocalDate == null
                  ? null
                  : dateFromLocalKey(task.dueLocalDate!),
              digitStyle: digitStyle,
              title: 'زمان‌بندی دوباره',
              allowClear: true,
            );
            if (picked == null) return;
            await onReschedule(picked == clearedDate ? null : picked);
          case 'trash':
            await repository.trashTask(task.id);
            await ref.read(reminderServiceProvider).cancel(task.id);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('به زباله‌دان رفت.'),
                action: SnackBarAction(
                  label: 'بازگردانی',
                  onPressed: () => repository.recoverTask(task.id),
                ),
              ),
            );
        }
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'edit', child: Text('ویرایش')),
        PopupMenuItem(value: 'open', child: Text('جزئیات')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'today', child: Text('انتقال به امروز')),
        PopupMenuItem(value: 'tomorrow', child: Text('انتقال به فردا')),
        PopupMenuItem(value: 'pick', child: Text('انتخاب تاریخ')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'trash', child: Text('انتقال به زباله‌دان')),
      ],
    );
  }
}

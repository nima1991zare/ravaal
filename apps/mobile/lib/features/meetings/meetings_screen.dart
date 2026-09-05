import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/meetings/meeting_editor_sheet.dart';
import 'package:ravaal/features/meetings/meeting_tile.dart';
import 'package:ravaal/providers.dart';

/// Upcoming meetings, grouped by day.
class MeetingsScreen extends ConsumerWidget {
  const MeetingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetings = ref.watch(upcomingMeetingsProvider);
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('جلسه‌ها'),
        actions: [
          IconButton(
            tooltip: 'جلسه جدید',
            onPressed: () => showMeetingEditor(context),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showMeetingEditor(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('جلسه جدید'),
      ),
      body: meetings.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(upcomingMeetingsProvider)),
        data: (items) {
          if (items.isEmpty) {
            return EmptyState(
              title: 'جلسه‌ای پیش رو نیست',
              message:
                  'جلسه‌ها را با ساعت شروع و پایان ثبت کن تا کنار کارهای همان روز دیده شوند.',
              actionLabel: 'ثبت جلسه',
              onAction: () => showMeetingEditor(context),
            );
          }
          final byDay = <String, List<MeetingRecord>>{};
          for (final meeting in items) {
            byDay.putIfAbsent(meeting.localDate, () => []).add(meeting);
          }
          final days = byDay.keys.toList()..sort();
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              RavaalTokens.space16,
              RavaalTokens.space8,
              RavaalTokens.space16,
              RavaalTokens.space48 + RavaalTokens.space32,
            ),
            children: [
              for (final day in days) ...[
                SectionHeader(
                  title:
                      '${relativeDayLabel(dateFromLocalKey(day), today, digitStyle: digitStyle)}'
                      ' — '
                      '${formatJalaliFull(dateFromLocalKey(day), digitStyle: digitStyle)}',
                  icon: Icons.event_outlined,
                  count: byDay[day]!.length,
                  digitStyle: digitStyle,
                ),
                for (final meeting in byDay[day]!)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
                    child: MeetingTile(meeting: meeting),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class MeetingDetailScreen extends ConsumerWidget {
  const MeetingDetailScreen({required this.meetingId, super.key});

  final String meetingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meeting = ref.watch(meetingProvider(meetingId));
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    void back() => context.canPop() ? context.pop() : context.go('/meetings');
    return PopScope<void>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go('/meetings');
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'بازگشت',
            onPressed: back,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
          title: const Text('جزئیات جلسه'),
        ),
        body: meeting.when(
          loading: () => const LoadingState(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(meetingProvider(meetingId)),
          ),
          data: (item) => item == null
              ? const EmptyState(
                  title: 'جلسه پیدا نشد',
                  message: 'این جلسه روی دستگاه موجود نیست.',
                )
              : _MeetingDetailBody(meeting: item, digitStyle: digitStyle),
        ),
      ),
    );
  }
}

class _MeetingDetailBody extends ConsumerWidget {
  const _MeetingDetailBody({required this.meeting, required this.digitStyle});

  final MeetingRecord meeting;
  final DigitStyle digitStyle;

  Future<void> _setStatus(WidgetRef ref, String status) async {
    final repository = ref.read(localRepositoryProvider);
    await repository.updateMeeting(meeting.id, status: status);
    final saved = await repository.watchMeeting(meeting.id).first;
    if (saved != null) {
      await ref.read(reminderServiceProvider).syncMeeting(saved);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attendees = meetingAttendees(meeting);
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final project = meeting.projectId == null
        ? null
        : projects.where((item) => item.id == meeting.projectId).firstOrNull;
    return ListView(
      padding: const EdgeInsets.all(RavaalTokens.space24),
      children: [
        Text(meeting.title, style: context.typography.headlineMedium),
        const SizedBox(height: RavaalTokens.space12),
        Wrap(
          spacing: RavaalTokens.space16,
          runSpacing: RavaalTokens.space8,
          children: [
            MetaChip(
              icon: Icons.event_outlined,
              label: formatJalaliFull(
                dateFromLocalKey(meeting.localDate),
                digitStyle: digitStyle,
              ),
            ),
            MetaChip(
              icon: Icons.schedule_outlined,
              label: formatMinutesRange(
                meeting.startMinutes,
                meeting.endMinutes,
                digitStyle: digitStyle,
              ),
            ),
            MetaChip(
              icon: Icons.timelapse_outlined,
              label: formatDurationLabel(
                meeting.endMinutes - meeting.startMinutes,
                digitStyle: digitStyle,
              ),
            ),
            if (meeting.location != null)
              MetaChip(icon: Icons.place_outlined, label: meeting.location!),
            if (project != null)
              MetaChip(
                icon: Icons.folder_outlined,
                label: project.title,
                color: context.palette.accent(project.colorIndex),
              ),
            MetaChip(
              icon: Icons.info_outline_rounded,
              label: meetingStatuses[meeting.status] ?? meeting.status,
            ),
          ],
        ),
        if (attendees.isNotEmpty) ...[
          SectionHeader(
            title: 'شرکت‌کنندگان',
            icon: Icons.people_alt_outlined,
            count: attendees.length,
            digitStyle: digitStyle,
          ),
          Wrap(
            spacing: RavaalTokens.space8,
            runSpacing: RavaalTokens.space8,
            children: [
              for (final name in attendees)
                Chip(
                  avatar: const Icon(Icons.person_outline_rounded, size: 18),
                  label: Text(name),
                ),
            ],
          ),
        ],
        if (meeting.notes != null && meeting.notes!.isNotEmpty) ...[
          const SectionHeader(title: 'دستور جلسه', icon: Icons.notes_rounded),
          RavaalCard(child: Text(meeting.notes!)),
        ],
        const SizedBox(height: RavaalTokens.space24),
        if (meeting.status != 'confirmed')
          FilledButton.icon(
            onPressed: () => _setStatus(ref, 'confirmed'),
            icon: const Icon(Icons.check_rounded),
            label: const Text('تأیید جلسه'),
          ),
        const SizedBox(height: RavaalTokens.space8),
        OutlinedButton.icon(
          onPressed: () => showMeetingEditor(context, meeting: meeting),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('ویرایش جلسه'),
        ),
        const SizedBox(height: RavaalTokens.space8),
        if (meeting.status != 'cancelled')
          OutlinedButton.icon(
            onPressed: () => _setStatus(ref, 'cancelled'),
            icon: const Icon(Icons.event_busy_outlined),
            label: const Text('لغو جلسه'),
          )
        else
          OutlinedButton.icon(
            onPressed: () => _setStatus(ref, 'planned'),
            icon: const Icon(Icons.undo_rounded),
            label: const Text('بازگرداندن به برنامه'),
          ),
        const SizedBox(height: RavaalTokens.space8),
        TextButton.icon(
          onPressed: () => _confirmDelete(context, ref),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('حذف جلسه'),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف جلسه'),
        content: Text(
          'جلسه «${meeting.title}» و یادآور آن پاک می‌شود و بازگشتی ندارد.',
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
              'حذف جلسه',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    await ref.read(localRepositoryProvider).deleteMeeting(meeting.id);
    await ref.read(reminderServiceProvider).cancel(meeting.id);
    if (context.mounted) context.pop();
  }
}

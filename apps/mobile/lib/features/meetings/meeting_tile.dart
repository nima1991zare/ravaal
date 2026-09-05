import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/providers.dart';

/// The three states a meeting moves through on this device. A meeting is
/// never deleted by a status change — cancelling keeps the record and its
/// history visible.
const meetingStatuses = <String, String>{
  'planned': 'برنامه‌ریزی‌شده',
  'confirmed': 'تأییدشده',
  'cancelled': 'لغوشده',
};

List<String> meetingAttendees(MeetingRecord meeting) => meeting.attendees
    .split(RegExp(r'[،,]'))
    .map((name) => name.trim())
    .where((name) => name.isNotEmpty)
    .toList(growable: false);

class MeetingTile extends ConsumerWidget {
  const MeetingTile({required this.meeting, this.showDate = false, super.key});

  final MeetingRecord meeting;
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final project = meeting.projectId == null
        ? null
        : projects.where((item) => item.id == meeting.projectId).firstOrNull;
    final cancelled = meeting.status == 'cancelled';
    final attendees = meetingAttendees(meeting);
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    final accent = cancelled
        ? context.scheme.outline
        : project == null
        ? context.scheme.primary
        : context.palette.accent(project.colorIndex);
    return RavaalCard(
      onTap: () => context.push('/meetings/${meeting.id}'),
      padding: EdgeInsets.zero,
      semanticLabel:
          'جلسه ${meeting.title}، '
          '${formatMinutesRange(meeting.startMinutes, meeting.endMinutes, digitStyle: digitStyle)}'
          '، ${meetingStatuses[meeting.status] ?? ''}',
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadiusDirectional.horizontal(
                  start: Radius.circular(RavaalTokens.radius16),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(RavaalTokens.space12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            meeting.title,
                            style: context.typography.titleMedium?.copyWith(
                              decoration: cancelled
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: cancelled
                                  ? context.scheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                        if (meeting.status != 'planned')
                          _StatusChip(status: meeting.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: RavaalTokens.space12,
                      runSpacing: 4,
                      children: [
                        MetaChip(
                          icon: Icons.schedule_outlined,
                          label: formatMinutesRange(
                            meeting.startMinutes,
                            meeting.endMinutes,
                            digitStyle: digitStyle,
                          ),
                        ),
                        if (showDate)
                          MetaChip(
                            icon: Icons.event_outlined,
                            label: relativeDayLabel(
                              dateFromLocalKey(meeting.localDate),
                              today,
                              digitStyle: digitStyle,
                            ),
                          ),
                        if (meeting.location != null)
                          MetaChip(
                            icon: Icons.place_outlined,
                            label: meeting.location!,
                          ),
                        if (attendees.isNotEmpty)
                          MetaChip(
                            icon: Icons.people_alt_outlined,
                            label:
                                '${formatDigits(attendees.length, digitStyle)} نفر',
                          ),
                        if (meeting.reminderLead != null)
                          MetaChip(
                            icon: Icons.notifications_active_outlined,
                            label: 'یادآور',
                          ),
                        if (project != null)
                          MetaChip(
                            icon: Icons.folder_outlined,
                            label: project.title,
                            color: context.palette.accent(project.colorIndex),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final cancelled = status == 'cancelled';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: cancelled
            ? context.scheme.errorContainer
            : context.palette.success,
        borderRadius: BorderRadius.circular(RavaalTokens.radius8),
      ),
      child: Text(
        meetingStatuses[status] ?? status,
        style: context.typography.labelMedium?.copyWith(
          color: cancelled
              ? context.scheme.onErrorContainer
              : context.palette.onSuccess,
        ),
      ),
    );
  }
}

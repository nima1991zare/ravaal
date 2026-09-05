import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/jalali_picker.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/meetings/meeting_tile.dart';
import 'package:ravaal/network/reminder_service.dart';
import 'package:ravaal/providers.dart';

/// Opens the meeting form. Returns the saved meeting id, or `null`.
Future<String?> showMeetingEditor(
  BuildContext context, {
  MeetingRecord? meeting,
  DateTime? initialDate,
  int? initialStartMinutes,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MeetingEditorSheet(
      meeting: meeting,
      initialDate: initialDate,
      initialStartMinutes: initialStartMinutes,
    ),
  );
}

class MeetingEditorSheet extends ConsumerStatefulWidget {
  const MeetingEditorSheet({
    this.meeting,
    this.initialDate,
    this.initialStartMinutes,
    super.key,
  });

  final MeetingRecord? meeting;
  final DateTime? initialDate;
  final int? initialStartMinutes;

  @override
  ConsumerState<MeetingEditorSheet> createState() => _MeetingEditorSheetState();
}

class _MeetingEditorSheetState extends ConsumerState<MeetingEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _location;
  late final TextEditingController _attendees;
  late final TextEditingController _notes;

  late DateTime _date;
  late int _start;
  late int _end;
  int? _reminderLead;
  String? _projectId;
  String _status = 'planned';
  bool _saving = false;

  bool get _isEdit => widget.meeting != null;

  String? get _titleError =>
      _title.text.trim().isEmpty ? 'عنوان جلسه را بنویس.' : null;

  @override
  void initState() {
    super.initState();
    final meeting = widget.meeting;
    _title = TextEditingController(text: meeting?.title ?? '');
    _location = TextEditingController(text: meeting?.location ?? '');
    _attendees = TextEditingController(text: meeting?.attendees ?? '');
    _notes = TextEditingController(text: meeting?.notes ?? '');
    _date = meeting == null
        ? (widget.initialDate ?? DateTime.now())
        : dateFromLocalKey(meeting.localDate);
    _start = meeting?.startMinutes ?? widget.initialStartMinutes ?? 10 * 60;
    _end = meeting?.endMinutes ?? (_start + 60);
    _reminderLead = meeting?.reminderLead ?? 30;
    _projectId = meeting?.projectId;
    _status = meeting?.status ?? 'planned';
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _attendees.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final digitStyle = ref.read(digitStyleProvider).value ?? DigitStyle.persian;
    final picked = await showJalaliDatePicker(
      context,
      initial: _date,
      digitStyle: digitStyle,
      title: 'تاریخ جلسه',
    );
    if (picked != null && picked != clearedDate) setState(() => _date = picked);
  }

  Future<void> _pickStart() async {
    final picked = await showMinutesPicker(
      context,
      initialMinutes: _start,
      helpText: 'ساعت شروع',
    );
    if (picked == null) return;
    setState(() {
      final length = _end - _start;
      _start = picked;
      _end = (picked + (length <= 0 ? 60 : length)).clamp(picked + 15, 24 * 60);
    });
  }

  Future<void> _pickEnd() async {
    final picked = await showMinutesPicker(
      context,
      initialMinutes: _end,
      helpText: 'ساعت پایان',
    );
    if (picked == null) return;
    if (picked <= _start) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پایان جلسه باید بعد از شروع باشد.')),
      );
      return;
    }
    setState(() => _end = picked);
  }

  Future<void> _save() async {
    if (_titleError != null || _saving) return;
    setState(() => _saving = true);
    final repository = ref.read(localRepositoryProvider);
    final reminders = ref.read(reminderServiceProvider);
    try {
      final String id;
      if (_isEdit) {
        id = widget.meeting!.id;
        await repository.updateMeeting(
          id,
          title: _title.text,
          date: _date,
          startMinutes: _start,
          endMinutes: _end,
          location: _location.text.trim().isEmpty ? null : _location.text.trim(),
          attendees: _attendees.text.trim(),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          projectId: _projectId,
          status: _status,
          reminderLead: _reminderLead,
        );
      } else {
        id = await repository.createMeeting(
          title: _title.text,
          date: _date,
          startMinutes: _start,
          endMinutes: _end,
          location: _location.text.trim().isEmpty ? null : _location.text.trim(),
          attendees: _attendees.text.trim(),
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          projectId: _projectId,
          reminderLead: _reminderLead,
        );
      }
      final saved = await repository.watchMeeting(id).first;
      if (saved != null) await reminders.syncMeeting(saved);
      if (mounted) Navigator.of(context).pop(id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final error = _title.text.isEmpty ? null : _titleError;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          RavaalTokens.space24,
          RavaalTokens.space8,
          RavaalTokens.space24,
          RavaalTokens.space24 + bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isEdit ? 'ویرایش جلسه' : 'جلسه جدید',
                  style: context.typography.titleLarge,
                ),
                const SizedBox(height: RavaalTokens.space16),
                TextField(
                  controller: _title,
                  autofocus: !_isEdit,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'عنوان جلسه',
                    hintText: 'مثلاً هماهنگی هفتگی تیم',
                    errorText: error,
                  ),
                ),
                const _Label('زمان'),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        formatJalaliCompact(_date, digitStyle: digitStyle),
                      ),
                      onPressed: _pickDate,
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: Text(
                        'شروع ${formatMinutes(_start, digitStyle: digitStyle)}',
                      ),
                      onPressed: _pickStart,
                    ),
                    ActionChip(
                      avatar: const Icon(Icons.stop_rounded, size: 18),
                      label: Text(
                        'پایان ${formatMinutes(_end, digitStyle: digitStyle)}',
                      ),
                      onPressed: _pickEnd,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(top: RavaalTokens.space8),
                  child: Text(
                    'مدت: ${formatDurationLabel(_end - _start, digitStyle: digitStyle)}',
                    style: context.typography.bodySmall,
                  ),
                ),
                const _Label('محل و افراد'),
                TextField(
                  controller: _location,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'محل جلسه (اختیاری)',
                    hintText: 'مثلاً اتاق جلسه ۲ یا لینک تماس',
                  ),
                ),
                const SizedBox(height: RavaalTokens.space12),
                TextField(
                  controller: _attendees,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'شرکت‌کنندگان (اختیاری)',
                    hintText: 'نام‌ها را با ویرگول جدا کن',
                  ),
                ),
                const _Label('یادداشت'),
                TextField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'دستور جلسه (اختیاری)',
                    alignLabelWithHint: true,
                  ),
                ),
                const _Label('دسته‌بندی'),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    ChoiceChip(
                      label: const Text('بدون دسته'),
                      selected: _projectId == null,
                      onSelected: (_) => setState(() => _projectId = null),
                    ),
                    for (final project in projects)
                      ChoiceChip(
                        avatar: ProjectDot(colorIndex: project.colorIndex),
                        label: Text(project.title),
                        selected: _projectId == project.id,
                        onSelected: (_) =>
                            setState(() => _projectId = project.id),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('دسته جدید'),
                      onPressed: () => context.push('/projects'),
                    ),
                  ],
                ),
                const _Label('یادآور'),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    for (final lead in reminderLeadChoices)
                      ChoiceChip(
                        label: Text(reminderLeadLabel(lead)),
                        selected: _reminderLead == lead,
                        onSelected: (_) =>
                            setState(() => _reminderLead = lead),
                      ),
                  ],
                ),
                if (_isEdit) ...[
                  const _Label('وضعیت'),
                  Wrap(
                    spacing: RavaalTokens.space8,
                    children: [
                      for (final entry in meetingStatuses.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _status == entry.key,
                          onSelected: (_) =>
                              setState(() => _status = entry.key),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: RavaalTokens.space24),
                FilledButton.icon(
                  onPressed: _titleError != null || _saving ? null : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.event_available_outlined),
                  label: Text(
                    _saving
                        ? 'در حال ذخیره'
                        : _isEdit
                        ? 'ذخیره تغییرها'
                        : 'ثبت جلسه',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: RavaalTokens.space24,
        bottom: RavaalTokens.space8,
      ),
      child: Text(text, style: context.typography.titleMedium),
    );
  }
}

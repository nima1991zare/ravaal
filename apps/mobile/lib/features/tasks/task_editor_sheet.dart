import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/jalali_picker.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/network/reminder_service.dart';
import 'package:ravaal/providers.dart';

/// Opens the full task form. Returns the saved task id, or `null` if the user
/// backed out without saving.
Future<String?> showTaskEditor(
  BuildContext context, {
  TaskRecord? task,
  String? initialTitle,
  DateTime? initialDate,
  int? initialMinutes,
  String? initialProjectId,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => TaskEditorSheet(
      task: task,
      initialTitle: initialTitle,
      initialDate: initialDate,
      initialMinutes: initialMinutes,
      initialProjectId: initialProjectId,
    ),
  );
}

class TaskEditorSheet extends ConsumerStatefulWidget {
  const TaskEditorSheet({
    this.task,
    this.initialTitle,
    this.initialDate,
    this.initialMinutes,
    this.initialProjectId,
    super.key,
  });

  final TaskRecord? task;
  final String? initialTitle;
  final DateTime? initialDate;
  final int? initialMinutes;
  final String? initialProjectId;

  @override
  ConsumerState<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends ConsumerState<TaskEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  final _subtaskController = TextEditingController();

  DateTime? _date;
  int? _minutes;
  int? _duration;
  int? _reminderLead;
  String? _projectId;
  RepeatRule _repeat = RepeatRule.none;
  int _priority = 0;
  bool _saving = false;
  String? _savedId;

  bool get _isEdit => widget.task != null;

  String? get _titleError {
    final value = _title.text.trim();
    if (value.isEmpty) return 'عنوان کار را بنویس.';
    if (value.length > LocalRepository.taskTitleMaxLength) {
      return 'عنوان حداکثر '
          '${toPersianDigits(LocalRepository.taskTitleMaxLength)} نویسه است.';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final task = widget.task;
    _title = TextEditingController(text: task?.title ?? widget.initialTitle ?? '');
    _notes = TextEditingController(text: task?.notes ?? '');
    _savedId = task?.id;
    _date = task?.dueLocalDate == null
        ? widget.initialDate
        : dateFromLocalKey(task!.dueLocalDate!);
    _minutes = task?.dueMinutes ?? widget.initialMinutes;
    _duration = task?.durationMinutes;
    _reminderLead = task?.reminderLead;
    _projectId = task?.projectId ?? widget.initialProjectId;
    _repeat = RepeatRule.parse(task?.repeatRule);
    _priority = task?.priority ?? 0;
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final digitStyle = ref.read(digitStyleProvider).value ?? DigitStyle.persian;
    final picked = await showJalaliDatePicker(
      context,
      initial: _date,
      digitStyle: digitStyle,
      title: 'تاریخ کار',
      allowClear: true,
    );
    if (picked == null) return;
    setState(() {
      if (picked == clearedDate) {
        _date = null;
        _minutes = null;
        _reminderLead = null;
      } else {
        _date = picked;
      }
    });
  }

  Future<void> _pickTime() async {
    final picked = await showMinutesPicker(
      context,
      initialMinutes: _minutes,
      helpText: 'ساعت کار',
    );
    if (picked == null) return;
    setState(() {
      _minutes = picked;
      _date ??= DateTime.now();
    });
  }

  /// Saves the task, then makes sure exactly one alarm matches what was saved.
  Future<void> _save() async {
    if (_titleError != null || _saving) return;
    setState(() => _saving = true);
    final repository = ref.read(localRepositoryProvider);
    final reminders = ref.read(reminderServiceProvider);
    final premium = ref.read(premiumProvider);
    try {
      final String id;
      if (_isEdit) {
        id = widget.task!.id;
        await repository.updateTaskDetails(
          id,
          title: _title.text,
          dueDate: _date,
          dueMinutes: _minutes,
          projectId: _projectId,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          durationMinutes: _duration,
          reminderLead: _reminderLead,
          repeatRule: _repeat.encode(),
          priority: _priority,
        );
      } else {
        id = await repository.createTask(
          title: _title.text,
          dueDate: _date,
          dueMinutes: _minutes,
          projectId: _projectId,
          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
          durationMinutes: _duration,
          reminderLead: _reminderLead,
          repeatRule: _repeat.encode(),
          priority: _priority,
          premium: premium,
        );
        _savedId = id;
      }
      final saved = await repository.watchTask(id).first;
      if (saved != null) await reminders.syncTask(saved);
      if (mounted) Navigator.of(context).pop(id);
    } on FreeLimitException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      await _showLimitDialog(error);
    } finally {
      if (mounted && _saving) setState(() => _saving = false);
    }
  }

  Future<void> _showLimitDialog(FreeLimitException error) async {
    final apiEnabled = ref.read(apiConfigProvider) != null;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ظرفیت رایگان تکمیل است'),
        content: Text(
          '${toPersianDigits(error.current)} کار فعال داری؛ '
          'پلن رایگان تا ${toPersianDigits(error.limit)} کار جا دارد. '
          'چیزی حذف نمی‌شود و نوشته‌ات همین‌جا می‌ماند.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('متوجه شدم'),
          ),
          if (apiEnabled)
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                context.push('/premium');
              },
              child: const Text('دیدن پریمیوم'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final projects = ref.watch(projectsProvider).value ?? const <ProjectRecord>[];
    final apiEnabled = ref.watch(apiConfigProvider) != null;
    final premium = ref.watch(premiumProvider);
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
                  _isEdit ? 'ویرایش کار' : 'کار جدید',
                  style: context.typography.titleLarge,
                ),
                const SizedBox(height: RavaalTokens.space16),
                TextField(
                  controller: _title,
                  autofocus: !_isEdit,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: LocalRepository.taskTitleMaxLength,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'عنوان کار',
                    hintText: 'مثلاً تماس با تیم پشتیبانی',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: RavaalTokens.space12),
                TextField(
                  controller: _notes,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'یادداشت (اختیاری)',
                    alignLabelWithHint: true,
                  ),
                ),
                const _EditorLabel('زمان‌بندی'),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    _PickerChip(
                      icon: Icons.event_outlined,
                      label: _date == null
                          ? 'بدون تاریخ'
                          : formatJalaliCompact(_date!, digitStyle: digitStyle),
                      selected: _date != null,
                      onPressed: _pickDate,
                    ),
                    _PickerChip(
                      icon: Icons.schedule_outlined,
                      label: _minutes == null
                          ? 'بدون ساعت'
                          : formatMinutes(_minutes!, digitStyle: digitStyle),
                      selected: _minutes != null,
                      onPressed: _pickTime,
                      onCleared: _minutes == null
                          ? null
                          : () => setState(() => _minutes = null),
                    ),
                    _PickerChip(
                      icon: Icons.timelapse_outlined,
                      label: _duration == null
                          ? 'بدون مدت'
                          : formatDurationLabel(
                              _duration!,
                              digitStyle: digitStyle,
                            ),
                      selected: _duration != null,
                      onPressed: _pickDuration,
                      onCleared: _duration == null
                          ? null
                          : () => setState(() => _duration = null),
                    ),
                  ],
                ),
                const _EditorLabel('اولویت'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      icon: Icon(Icons.remove_rounded),
                      label: Text('عادی'),
                    ),
                    ButtonSegment(
                      value: 1,
                      icon: Icon(Icons.flag_outlined),
                      label: Text('مهم'),
                    ),
                    ButtonSegment(
                      value: 2,
                      icon: Icon(Icons.priority_high_rounded),
                      label: Text('فوری'),
                    ),
                  ],
                  selected: {_priority},
                  onSelectionChanged: (value) =>
                      setState(() => _priority = value.single),
                ),
                const _EditorLabel('دسته‌بندی'),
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
                const _EditorLabel('یادآور'),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    for (final lead in reminderLeadChoices)
                      ChoiceChip(
                        label: Text(reminderLeadLabel(lead)),
                        selected: _reminderLead == lead,
                        onSelected: _date == null && lead != null
                            ? null
                            : (_) => setState(() => _reminderLead = lead),
                      ),
                  ],
                ),
                if (_date == null)
                  Padding(
                    padding: const EdgeInsets.only(top: RavaalTokens.space8),
                    child: Text(
                      'برای یادآور، اول یک تاریخ انتخاب کن.',
                      style: context.typography.bodySmall,
                    ),
                  ),
                const _EditorLabel('تکرار'),
                _RepeatPicker(
                  value: _repeat,
                  enabled: _date != null,
                  onChanged: (value) => setState(() => _repeat = value),
                ),
                if (apiEnabled) ...[
                  const _EditorLabel('زیرکارها'),
                  if (premium && _savedId != null)
                    _SubtaskEditor(taskId: _savedId!)
                  else
                    _PremiumHint(
                      message: premium
                          ? 'ابتدا کار را ذخیره کن تا بتوانی زیرکار اضافه کنی.'
                          : 'زیرکارها بخشی از پریمیوم است.',
                      showAction: !premium,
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
                      : Icon(_isEdit ? Icons.save_outlined : Icons.add_task_rounded),
                  label: Text(
                    _saving
                        ? 'در حال ذخیره'
                        : _isEdit
                        ? 'ذخیره تغییرها'
                        : 'ذخیره کار',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickDuration() async {
    final digitStyle = ref.read(digitStyleProvider).value ?? DigitStyle.persian;
    final choice = await showModalBottomSheet<int>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(RavaalTokens.space16),
              child: Text(
                'مدت کار',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            for (final minutes in const [15, 30, 45, 60, 90, 120])
              ListTile(
                minTileHeight: 56,
                title: Text(
                  formatDurationLabel(minutes, digitStyle: digitStyle),
                ),
                onTap: () => Navigator.of(sheetContext).pop(minutes),
              ),
          ],
        ),
      ),
    );
    if (choice != null) setState(() => _duration = choice);
  }
}

class _EditorLabel extends StatelessWidget {
  const _EditorLabel(this.text);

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

class _PickerChip extends StatelessWidget {
  const _PickerChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.onCleared,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onPressed: onPressed,
      onDeleted: onCleared,
      deleteIcon: const Icon(Icons.close_rounded, size: 18),
      deleteButtonTooltipMessage: 'پاک‌کردن $label',
    );
  }
}

class _RepeatPicker extends StatelessWidget {
  const _RepeatPicker({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final RepeatRule value;
  final bool enabled;
  final ValueChanged<RepeatRule> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: RavaalTokens.space8,
          runSpacing: RavaalTokens.space8,
          children: [
            for (final kind in RepeatKind.values)
              ChoiceChip(
                label: Text(
                  kind == RepeatKind.weekly
                      ? 'روزهای هفته'
                      : RepeatRule(kind).label,
                ),
                selected: value.kind == kind,
                onSelected: !enabled
                    ? null
                    : (_) => onChanged(
                        kind == RepeatKind.weekly
                            ? RepeatRule(kind, weekdays: value.weekdays)
                            : RepeatRule(kind),
                      ),
              ),
          ],
        ),
        if (value.kind == RepeatKind.weekly) ...[
          const SizedBox(height: RavaalTokens.space12),
          Wrap(
            spacing: RavaalTokens.space8,
            children: [
              for (var day = 0; day < 7; day++)
                FilterChip(
                  label: Text(persianWeekdayShortNames[day]),
                  tooltip: persianWeekdayNames[day],
                  selected: value.weekdays.contains(day),
                  onSelected: (selected) {
                    final next = {...value.weekdays};
                    if (selected) {
                      next.add(day);
                    } else {
                      next.remove(day);
                    }
                    onChanged(RepeatRule(RepeatKind.weekly, weekdays: next));
                  },
                ),
            ],
          ),
        ],
        if (!enabled)
          Padding(
            padding: const EdgeInsets.only(top: RavaalTokens.space8),
            child: Text(
              'تکرار به یک تاریخ شروع نیاز دارد.',
              style: context.typography.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _PremiumHint extends StatelessWidget {
  const _PremiumHint({required this.message, required this.showAction});

  final String message;
  final bool showAction;

  @override
  Widget build(BuildContext context) {
    return RavaalCard(
      color: context.palette.subtle,
      borderColor: context.scheme.outlineVariant,
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              Icons.workspace_premium_outlined,
              size: 20,
              color: context.scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: RavaalTokens.space12),
          Expanded(child: Text(message, style: context.typography.bodySmall)),
          if (showAction)
            TextButton(
              onPressed: () => context.push('/premium'),
              child: const Text('دیدن'),
            ),
        ],
      ),
    );
  }
}

class _SubtaskEditor extends ConsumerStatefulWidget {
  const _SubtaskEditor({required this.taskId});

  final String taskId;

  @override
  ConsumerState<_SubtaskEditor> createState() => _SubtaskEditorState();
}

class _SubtaskEditorState extends ConsumerState<_SubtaskEditor> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    _controller.clear();
    await ref.read(localRepositoryProvider).addSubtask(widget.taskId, value);
  }

  @override
  Widget build(BuildContext context) {
    final subtasks =
        ref.watch(subtasksProvider(widget.taskId)).value ??
        const <SubtaskRecord>[];
    final repository = ref.read(localRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final subtask in subtasks)
          Row(
            children: [
              Checkbox(
                value: subtask.done,
                onChanged: (value) =>
                    repository.setSubtaskDone(subtask.id, value ?? false),
              ),
              Expanded(
                child: Text(
                  subtask.title,
                  style: subtask.done
                      ? TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: context.scheme.onSurfaceVariant,
                        )
                      : null,
                ),
              ),
              IconButton(
                tooltip: 'حذف ${subtask.title}',
                onPressed: () => repository.deleteSubtask(subtask.id),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                decoration: const InputDecoration(labelText: 'زیرکار تازه'),
              ),
            ),
            const SizedBox(width: RavaalTokens.space8),
            IconButton.filledTonal(
              tooltip: 'افزودن زیرکار',
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
      ],
    );
  }
}

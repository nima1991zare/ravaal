import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/tasks/task_editor_sheet.dart';
import 'package:ravaal/providers.dart';

Future<String?> showQuickAddSheet(
  BuildContext context,
  LocalRepository repository,
) async {
  final draft = await repository.getSetting('quick_add_draft') ?? '';
  if (!context.mounted) return null;
  var latestDraft = draft;
  final draftSaver = _DraftSaver(repository);
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => QuickAddSheet(
      repository: repository,
      initialDraft: draft,
      onDraftChanged: (value) {
        latestDraft = value;
        draftSaver.schedule(value);
      },
      onDisposed: draftSaver.cancelTimer,
    ),
  );
  await draftSaver.flush(result == null ? latestDraft.trim() : '');
  return result;
}

class _DraftSaver {
  _DraftSaver(this.repository);

  final LocalRepository repository;
  Timer? _timer;
  Future<void> _pending = Future.value();

  void schedule(String value) {
    _timer?.cancel();
    _timer = Timer(
      const Duration(milliseconds: 400),
      () => _queue(value.trim()),
    );
  }

  void cancelTimer() => _timer?.cancel();

  Future<void> flush(String value) async {
    _timer?.cancel();
    _queue(value);
    await _pending;
  }

  void _queue(String value) {
    _pending = _pending.then(
      (_) => repository.setLocalSetting('quick_add_draft', value),
    );
  }
}

class QuickAddSheet extends ConsumerStatefulWidget {
  const QuickAddSheet({
    required this.repository,
    required this.initialDraft,
    required this.onDraftChanged,
    required this.onDisposed,
    super.key,
  });

  final LocalRepository repository;
  final String initialDraft;
  final ValueChanged<String> onDraftChanged;
  final VoidCallback onDisposed;

  @override
  ConsumerState<QuickAddSheet> createState() => _QuickAddSheetState();
}

class _QuickAddSheetState extends ConsumerState<QuickAddSheet> {
  late final TextEditingController _controller;
  final _focusNode = FocusNode();
  final _parser = const PersianDateParser();
  DatePhraseResult _preview = const DatePhraseResult(
    state: DatePhraseState.none,
  );
  DateTime? _selectedDate;
  bool _resolutionConfirmed = true;
  bool _saving = false;

  String? get _titleError {
    final title = _controller.text.trim();
    if (title.isEmpty) return 'عنوان کار را بنویس.';
    if (title.length > LocalRepository.taskTitleMaxLength) {
      return 'عنوان حداکثر ${toPersianDigits(LocalRepository.taskTitleMaxLength)} نویسه است.';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialDraft);
    _controller.addListener(_onChanged);
    _parse();
  }

  void _onChanged() {
    widget.onDraftChanged(_controller.text);
    _parse();
  }

  void _parse() {
    final parsed = _parser.parse(_controller.text);
    setState(() {
      _preview = parsed;
      _selectedDate = parsed.state == DatePhraseState.exact
          ? parsed.date
          : null;
      _resolutionConfirmed = switch (parsed.state) {
        DatePhraseState.none || DatePhraseState.exact => true,
        DatePhraseState.ambiguous || DatePhraseState.invalid => false,
      };
    });
  }

  @override
  void dispose() {
    widget.onDisposed();
    _controller.removeListener(_onChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _selectResolution(DateTime? date) {
    setState(() {
      _selectedDate = date;
      _resolutionConfirmed = true;
    });
  }

  void _addPhrase(String phrase) {
    final current = _controller.text.trimRight();
    _controller.text = current.isEmpty ? phrase : '$current $phrase';
    _controller.selection = TextSelection.collapsed(
      offset: _controller.text.length,
    );
  }

  /// Hands the draft to the full editor without losing what was typed.
  Future<void> _openDetails() async {
    final id = await showTaskEditor(
      context,
      initialTitle: _controller.text.trim(),
      initialDate: _selectedDate,
      initialMinutes: _selectedDate == null ? null : _preview.minutes,
    );
    if (id != null && mounted) Navigator.of(context).pop(id);
  }

  Future<void> _save() async {
    if (_titleError != null || !_resolutionConfirmed || _saving) return;
    setState(() => _saving = true);
    try {
      final id = await widget.repository.createTask(
        title: _controller.text,
        dueDate: _selectedDate,
        dueMinutes: _selectedDate == null ? null : _preview.minutes,
      );
      if (mounted) Navigator.of(context).pop(id);
    } on FreeLimitException catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('ظرفیت کارهای رایگان تکمیل است'),
          content: Text(
            '${toPersianDigits(error.current)} کار فعال داری؛ '
            'پلن رایگان تا ${toPersianDigits(error.limit)} کار جا دارد. '
            'عنوانت در پیش‌نویس می‌ماند.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('متوجه شدم'),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final activeCount = ref.watch(activeTaskCountProvider).value;
    final digitStyle =
        ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final error = _controller.text.isEmpty ? null : _titleError;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + bottom),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('ثبت کار', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 16),
                TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 3,
                  maxLength: LocalRepository.taskTitleMaxLength,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _save(),
                  decoration: InputDecoration(
                    labelText: 'عنوان کار',
                    hintText: 'مثلاً گزارش را فردا ساعت ۸ بفرست',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 12),
                _Preview(
                  result: _preview,
                  digitStyle: digitStyle,
                  selectedDate: _selectedDate,
                  resolutionConfirmed: _resolutionConfirmed,
                  onSelected: _selectResolution,
                  onCorrect: _focusNode.requestFocus,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final phrase in const [
                      'امروز',
                      'فردا',
                      'پس‌فردا',
                      'شنبه',
                      'آخر هفته',
                    ])
                      ActionChip(
                        label: Text(phrase),
                        onPressed: () => _addPhrase(phrase),
                      ),
                  ],
                ),
                if (activeCount != null &&
                    activeCount >= LocalRepository.freeTaskLimit * 0.8) ...[
                  const SizedBox(height: 16),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '${formatDigits(activeCount, digitStyle)} کار فعال داری؛ '
                      'پلن رایگان تا '
                      '${formatDigits(LocalRepository.freeTaskLimit, digitStyle)} کار جا دارد.',
                      style: TextStyle(
                        color: activeCount >= LocalRepository.freeTaskLimit
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (!_resolutionConfirmed) ...[
                  const SizedBox(height: 12),
                  Text(
                    'پیش از ذخیره، برداشت تاریخ را مشخص کن.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: RavaalTokens.space24),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _openDetails,
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('جزئیات بیشتر'),
                ),
                const SizedBox(height: RavaalTokens.space8),
                FilledButton.icon(
                  onPressed:
                      _titleError != null || !_resolutionConfirmed || _saving
                      ? null
                      : _save,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_task_rounded),
                  label: Text(_saving ? 'در حال ذخیره' : 'ذخیره روی دستگاه'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.result,
    required this.digitStyle,
    required this.selectedDate,
    required this.resolutionConfirmed,
    required this.onSelected,
    required this.onCorrect,
  });

  final DatePhraseResult result;
  final DigitStyle digitStyle;
  final DateTime? selectedDate;
  final bool resolutionConfirmed;
  final ValueChanged<DateTime?> onSelected;
  final VoidCallback onCorrect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          borderRadius: BorderRadius.circular(RavaalTokens.radius8),
        ),
        child: switch (result.state) {
          DatePhraseState.none => const Text(
            'برداشت تاریخ: تاریخ مشخصی پیدا نشد؛ فقط عنوان ذخیره می‌شود.',
          ),
          DatePhraseState.invalid => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(result.message!, style: TextStyle(color: scheme.error)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('فقط عنوان'),
                    selected: resolutionConfirmed,
                    onSelected: (_) => onSelected(null),
                  ),
                  TextButton(
                    onPressed: onCorrect,
                    child: const Text('اصلاح عنوان'),
                  ),
                ],
              ),
            ],
          ),
          DatePhraseState.exact => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'برداشت تاریخ: '
                '${formatJalaliFull(result.date!, digitStyle: digitStyle)}'
                '${result.minutes == null ? '' : '، ساعت ${formatMinutes(result.minutes!, digitStyle: digitStyle)}'}',
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('اعمال تاریخ'),
                    selected: selectedDate != null,
                    onSelected: (_) => onSelected(result.date),
                  ),
                  ChoiceChip(
                    label: const Text('فقط عنوان'),
                    selected: selectedDate == null,
                    onSelected: (_) => onSelected(null),
                  ),
                ],
              ),
            ],
          ),
          DatePhraseState.ambiguous => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(result.message!),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('فقط عنوان'),
                    selected: resolutionConfirmed && selectedDate == null,
                    onSelected: (_) => onSelected(null),
                  ),
                  for (final choice in result.choices)
                    ChoiceChip(
                      label: Text(choice.label),
                      selected: selectedDate == choice.date,
                      onSelected: (_) => onSelected(choice.date),
                    ),
                  TextButton(
                    onPressed: onCorrect,
                    child: const Text('اصلاح عنوان'),
                  ),
                ],
              ),
            ],
          ),
        },
      ),
    );
  }
}

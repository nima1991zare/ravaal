import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/repeat.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/jalali_picker.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/providers.dart';

/// True when [mask] — a bitmask over Persian weekday indexes — includes [day].
bool habitRunsOn(int mask, int day) => (mask >> day) & 1 == 1;

/// The current streak: consecutive scheduled days, counted back from [today],
/// that carry an entry. A day the habit is not scheduled on never breaks it.
int habitStreak(Set<String> dates, int mask, DateTime today) {
  var streak = 0;
  var cursor = today;
  for (var step = 0; step < 400; step++) {
    if (habitRunsOn(mask, persianWeekday(cursor))) {
      if (dates.contains(localDateKey(cursor))) {
        streak++;
      } else if (step > 0) {
        break;
      }
      // Today being unticked is not yet a miss, so step 0 falls through.
    }
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}

String habitScheduleLabel(int mask) {
  if (mask == 127) return 'هر روز';
  final days = [
    for (var day = 0; day < 7; day++)
      if (habitRunsOn(mask, day)) persianWeekdayNames[day],
  ];
  if (days.isEmpty) return 'بدون برنامه';
  if (days.length > 4) return '${toPersianDigits(days.length)} روز در هفته';
  return days.join('، ');
}

class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habits = ref.watch(allHabitsProvider);
    final checked = ref.watch(checkedHabitsProvider).value ?? const <String>{};
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    return Scaffold(
      appBar: AppBar(
        title: const Text('روال‌ها'),
        actions: [
          IconButton(
            tooltip: 'مرور هفتگی',
            onPressed: () => context.push('/review'),
            icon: const Icon(Icons.insights_outlined),
          ),
          IconButton(
            tooltip: 'افزودن عادت',
            onPressed: () => _create(context, ref),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('عادت جدید'),
      ),
      body: habits.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(allHabitsProvider)),
        data: (items) {
          final active = items.where((habit) => !habit.paused).toList();
          final paused = items.where((habit) => habit.paused).toList();
          if (items.isEmpty) {
            return EmptyState(
              title: 'هنوز عادتی نساخته‌ای',
              message:
                  'عادت‌ها روزهای مشخصی تکرار می‌شوند؛ '
                  'تا ${toPersianDigits(LocalRepository.freeHabitLimit)} عادت فعال در نسخه رایگان در دسترس است.',
              actionLabel: 'ساخت اولین عادت',
              onAction: () => _create(context, ref),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              RavaalTokens.space16,
              RavaalTokens.space8,
              RavaalTokens.space16,
              RavaalTokens.space48 + RavaalTokens.space32,
            ),
            children: [
              SectionHeader(
                title: 'عادت‌های امروز',
                icon: Icons.repeat_rounded,
                count: active.length,
                digitStyle: digitStyle,
              ),
              for (final habit in active)
                Padding(
                  padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
                  child: _HabitCard(
                    habit: habit,
                    checkedToday: checked.contains(habit.id),
                    today: today,
                    digitStyle: digitStyle,
                  ),
                ),
              if (paused.isNotEmpty) ...[
                SectionHeader(
                  title: 'متوقف‌شده',
                  icon: Icons.pause_circle_outline_rounded,
                  count: paused.length,
                  digitStyle: digitStyle,
                ),
                for (final habit in paused)
                  Padding(
                    padding: const EdgeInsets.only(bottom: RavaalTokens.space8),
                    child: _HabitCard(
                      habit: habit,
                      checkedToday: checked.contains(habit.id),
                      today: today,
                      digitStyle: digitStyle,
                    ),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.only(top: RavaalTokens.space16),
                child: Text(
                  '${formatDigits(active.length, digitStyle)} عادت فعال از '
                  '${formatDigits(LocalRepository.freeHabitLimit, digitStyle)} ظرفیت رایگان',
                  style: context.typography.bodySmall,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(localRepositoryProvider);
    final premium = ref.read(premiumProvider);
    final current = await repository.activeHabitCount();
    if (!premium && current >= LocalRepository.freeHabitLimit) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${toPersianDigits(current)} عادت فعال داری؛ '
            'ظرفیت رایگان تکمیل است و داده‌ها دست‌نخورده می‌مانند.',
          ),
        ),
      );
      return;
    }
    if (!context.mounted) return;
    await showHabitEditor(context);
  }
}

class _HabitCard extends ConsumerWidget {
  const _HabitCard({
    required this.habit,
    required this.checkedToday,
    required this.today,
    required this.digitStyle,
  });

  final HabitRecord habit;
  final bool checkedToday;
  final DateTime today;
  final DigitStyle digitStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dates =
        ref.watch(habitEntryDatesProvider(habit.id)).value ?? const <String>{};
    final weekStart = startOfPersianWeek(today);
    final streak = habitStreak(dates, habit.scheduleMask, today);
    final scheduledToday = habitRunsOn(
      habit.scheduleMask,
      persianWeekday(today),
    );
    return RavaalCard(
      onTap: () => context.push('/habits/${habit.id}'),
      semanticLabel:
          'عادت ${habit.title}، ${habitScheduleLabel(habit.scheduleMask)}، '
          '${checkedToday ? 'امروز ثبت شده' : 'امروز ثبت نشده'}، '
          'زنجیره ${formatDigits(streak, digitStyle)} روز',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProjectDot(colorIndex: habit.colorIndex, size: 12),
              const SizedBox(width: RavaalTokens.space8),
              Expanded(
                child: Text(
                  habit.title,
                  style: context.typography.titleMedium,
                ),
              ),
              if (!habit.paused)
                IconButton(
                  tooltip: checkedToday
                      ? 'لغو ثبت ${habit.title}'
                      : 'ثبت امروز ${habit.title}',
                  onPressed: () => ref
                      .read(localRepositoryProvider)
                      .setHabitChecked(habit.id, today, !checkedToday),
                  icon: Icon(
                    checkedToday
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: checkedToday
                        ? context.palette.onSuccess
                        : context.scheme.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: RavaalTokens.space8),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var index = 0; index < 7; index++)
                  Expanded(
                    child: _DayDot(
                      done: dates.contains(
                        localDateKey(weekStart.add(Duration(days: index))),
                      ),
                      scheduled: habitRunsOn(habit.scheduleMask, index),
                      label: persianWeekdayShortNames[index],
                      color: context.palette.accent(habit.colorIndex),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: RavaalTokens.space8),
          Wrap(
            spacing: RavaalTokens.space16,
            runSpacing: 4,
            children: [
              MetaChip(
                icon: Icons.event_repeat_outlined,
                label: habitScheduleLabel(habit.scheduleMask),
              ),
              if (habit.reminderMinutes != null)
                MetaChip(
                  icon: Icons.notifications_active_outlined,
                  label: formatMinutes(
                    habit.reminderMinutes!,
                    digitStyle: digitStyle,
                  ),
                ),
              MetaChip(
                icon: Icons.local_fire_department_outlined,
                label: '${formatDigits(streak, digitStyle)} روز پیاپی',
              ),
              if (habit.paused)
                MetaChip(
                  icon: Icons.pause_rounded,
                  label: 'متوقف',
                  color: context.scheme.onSurfaceVariant,
                )
              else if (!scheduledToday)
                MetaChip(
                  icon: Icons.event_busy_outlined,
                  label: 'امروز برنامه ندارد',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.done,
    required this.scheduled,
    required this.label,
    required this.color,
  });

  final bool done;
  final bool scheduled;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          height: 22,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: done
                ? color
                : scheduled
                ? context.palette.rail
                : Colors.transparent,
            border: scheduled || done
                ? null
                : Border.all(color: context.palette.rail),
            borderRadius: BorderRadius.circular(6),
          ),
          child: done
              ? Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: context.scheme.surface,
                )
              : null,
        ),
        const SizedBox(height: 2),
        Text(label, style: context.typography.bodySmall),
      ],
    );
  }
}

/// Creates or edits a habit. Returns once the sheet closes.
Future<void> showHabitEditor(BuildContext context, {HabitRecord? habit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _HabitEditorSheet(habit: habit),
  );
}

class _HabitEditorSheet extends ConsumerStatefulWidget {
  const _HabitEditorSheet({this.habit});

  final HabitRecord? habit;

  @override
  ConsumerState<_HabitEditorSheet> createState() => _HabitEditorSheetState();
}

class _HabitEditorSheetState extends ConsumerState<_HabitEditorSheet> {
  late final TextEditingController _title;
  late int _mask;
  late int _colorIndex;
  int? _reminderMinutes;
  var _saving = false;

  bool get _isEdit => widget.habit != null;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.habit?.title ?? '');
    _mask = widget.habit?.scheduleMask ?? 127;
    _colorIndex = widget.habit?.colorIndex ?? 0;
    _reminderMinutes = widget.habit?.reminderMinutes;
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _mask == 0 || _saving) return;
    setState(() => _saving = true);
    final repository = ref.read(localRepositoryProvider);
    final reminders = ref.read(reminderServiceProvider);
    try {
      final String id;
      if (_isEdit) {
        id = widget.habit!.id;
        await repository.updateHabit(
          id,
          title: _title.text,
          scheduleMask: _mask,
          colorIndex: _colorIndex,
          reminderMinutes: _reminderMinutes,
        );
      } else {
        id = await repository.createHabit(_title.text);
        await repository.updateHabit(
          id,
          scheduleMask: _mask,
          colorIndex: _colorIndex,
          reminderMinutes: _reminderMinutes,
        );
      }
      final saved = await repository.watchHabit(id).first;
      if (saved != null) {
        await reminders.syncHabit(saved, DateTime.now());
      }
      if (mounted) Navigator.of(context).pop();
    } on FreeLimitException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'پلن رایگان ${toPersianDigits(error.limit)} عادت فعال دارد. '
            'اطلاعات فعلی دست‌نخورده می‌ماند.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final palette = context.palette;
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
                  _isEdit ? 'ویرایش عادت' : 'عادت جدید',
                  style: context.typography.titleLarge,
                ),
                const SizedBox(height: RavaalTokens.space16),
                TextField(
                  controller: _title,
                  autofocus: !_isEdit,
                  maxLength: LocalRepository.habitTitleMaxLength,
                  maxLengthEnforcement: MaxLengthEnforcement.none,
                  decoration: const InputDecoration(
                    labelText: 'عنوان عادت',
                    hintText: 'مثلاً ده دقیقه مطالعه',
                  ),
                ),
                const SizedBox(height: RavaalTokens.space16),
                Text('روزهای هفته', style: context.typography.titleMedium),
                const SizedBox(height: RavaalTokens.space8),
                Wrap(
                  spacing: RavaalTokens.space8,
                  children: [
                    for (var day = 0; day < 7; day++)
                      FilterChip(
                        label: Text(persianWeekdayShortNames[day]),
                        tooltip: persianWeekdayNames[day],
                        selected: habitRunsOn(_mask, day),
                        onSelected: (selected) => setState(() {
                          _mask = selected
                              ? _mask | (1 << day)
                              : _mask & ~(1 << day);
                        }),
                      ),
                  ],
                ),
                if (_mask == 0)
                  Padding(
                    padding: const EdgeInsets.only(top: RavaalTokens.space8),
                    child: Text(
                      'دست‌کم یک روز را انتخاب کن.',
                      style: TextStyle(color: context.scheme.error),
                    ),
                  ),
                const SizedBox(height: RavaalTokens.space16),
                Text('یادآور', style: context.typography.titleMedium),
                const SizedBox(height: RavaalTokens.space8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showMinutesPicker(
                            context,
                            initialMinutes: _reminderMinutes ?? 8 * 60,
                            helpText: 'ساعت یادآور',
                          );
                          if (picked != null) {
                            setState(() => _reminderMinutes = picked);
                          }
                        },
                        icon: const Icon(Icons.notifications_active_outlined),
                        label: Text(
                          _reminderMinutes == null
                              ? 'بدون یادآور'
                              : formatMinutes(
                                  _reminderMinutes!,
                                  digitStyle: digitStyle,
                                ),
                        ),
                      ),
                    ),
                    if (_reminderMinutes != null) ...[
                      const SizedBox(width: RavaalTokens.space8),
                      IconButton(
                        tooltip: 'حذف یادآور',
                        onPressed: () => setState(() => _reminderMinutes = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: RavaalTokens.space16),
                Text('رنگ', style: context.typography.titleMedium),
                const SizedBox(height: RavaalTokens.space8),
                Wrap(
                  spacing: RavaalTokens.space12,
                  runSpacing: RavaalTokens.space12,
                  children: [
                    for (var index = 0; index < palette.accents.length; index++)
                      Semantics(
                        button: true,
                        selected: _colorIndex == index,
                        label: 'رنگ ${toPersianDigits(index + 1)}',
                        child: ExcludeSemantics(
                          child: InkWell(
                            onTap: () => setState(() => _colorIndex = index),
                            borderRadius: BorderRadius.circular(24),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: palette.accent(index),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _colorIndex == index
                                      ? context.scheme.onSurface
                                      : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: _colorIndex == index
                                  ? Icon(
                                      Icons.check_rounded,
                                      color: context.scheme.surface,
                                      size: 20,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: RavaalTokens.space24),
                FilledButton.icon(
                  onPressed: _title.text.trim().isEmpty || _mask == 0 || _saving
                      ? null
                      : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'ذخیره تغییرها' : 'ساخت عادت'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HabitDetailScreen extends ConsumerWidget {
  const HabitDetailScreen({required this.habitId, super.key});

  final String habitId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habit = ref.watch(habitProvider(habitId));
    void back() => context.canPop() ? context.pop() : context.go('/routines');
    return PopScope<void>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go('/routines');
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'بازگشت',
            onPressed: back,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
          title: const Text('جزئیات عادت'),
        ),
        body: habit.when(
          loading: () => const LoadingState(),
          error: (_, _) =>
              ErrorState(onRetry: () => ref.invalidate(habitProvider(habitId))),
          data: (item) => item == null
              ? const EmptyState(
                  title: 'عادت پیدا نشد',
                  message: 'این عادت روی دستگاه موجود نیست.',
                )
              : _HabitDetailBody(habit: item),
        ),
      ),
    );
  }
}

class _HabitDetailBody extends ConsumerStatefulWidget {
  const _HabitDetailBody({required this.habit});

  final HabitRecord habit;

  @override
  ConsumerState<_HabitDetailBody> createState() => _HabitDetailBodyState();
}

class _HabitDetailBodyState extends ConsumerState<_HabitDetailBody> {
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final habit = widget.habit;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final today = dateFromLocalKey(
      ref.watch(currentDayKeyProvider).value ?? localDateKey(DateTime.now()),
    );
    final dates =
        ref.watch(habitEntryDatesProvider(habit.id)).value ?? const <String>{};
    final repository = ref.read(localRepositoryProvider);
    final streak = habitStreak(dates, habit.scheduleMask, today);
    final month = _month ?? today;
    final checkedToday = dates.contains(localDateKey(today));
    return ListView(
      padding: const EdgeInsets.all(RavaalTokens.space24),
      children: [
        Row(
          children: [
            ProjectDot(colorIndex: habit.colorIndex, size: 14),
            const SizedBox(width: RavaalTokens.space8),
            Expanded(
              child: Text(
                habit.title,
                style: context.typography.headlineMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: RavaalTokens.space12),
        Wrap(
          spacing: RavaalTokens.space16,
          runSpacing: RavaalTokens.space8,
          children: [
            MetaChip(
              icon: Icons.event_repeat_outlined,
              label: habitScheduleLabel(habit.scheduleMask),
            ),
            if (habit.reminderMinutes != null)
              MetaChip(
                icon: Icons.notifications_active_outlined,
                label: formatMinutes(
                  habit.reminderMinutes!,
                  digitStyle: digitStyle,
                ),
              ),
            MetaChip(
              icon: Icons.local_fire_department_outlined,
              label: '${formatDigits(streak, digitStyle)} روز پیاپی',
            ),
            MetaChip(
              icon: Icons.done_all_rounded,
              label: '${formatDigits(dates.length, digitStyle)} ثبت',
            ),
          ],
        ),
        const SizedBox(height: RavaalTokens.space24),
        FilledButton.icon(
          onPressed: habit.paused
              ? null
              : () => repository.setHabitChecked(habit.id, today, !checkedToday),
          icon: Icon(checkedToday ? Icons.undo_rounded : Icons.check_rounded),
          label: Text(checkedToday ? 'لغو ثبت امروز' : 'ثبت امروز'),
        ),
        const SectionHeader(
          title: 'تقویم عادت',
          icon: Icons.calendar_month_outlined,
        ),
        Row(
          children: [
            IconButton(
              tooltip: 'ماه بعد',
              onPressed: () => setState(
                () => _month = DateTime(month.year, month.month + 1, 1),
              ),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            Expanded(
              child: Text(
                formatJalaliMonthYear(month, digitStyle: digitStyle),
                textAlign: TextAlign.center,
                style: context.typography.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'ماه قبل',
              onPressed: () => setState(
                () => _month = DateTime(month.year, month.month - 1, 1),
              ),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
          ],
        ),
        JalaliMonthGrid(
          month: month,
          selected: null,
          today: today,
          digitStyle: digitStyle,
          dense: true,
          markers: {for (final key in dates) key: 1},
          onSelected: (date) {
            if (date.isAfter(today)) return;
            repository.setHabitChecked(
              habit.id,
              date,
              !dates.contains(localDateKey(date)),
            );
          },
        ),
        const SizedBox(height: RavaalTokens.space24),
        OutlinedButton.icon(
          onPressed: () => showHabitEditor(context, habit: habit),
          icon: const Icon(Icons.edit_outlined),
          label: const Text('ویرایش عادت'),
        ),
        const SizedBox(height: RavaalTokens.space8),
        OutlinedButton.icon(
          onPressed: () async {
            await repository.updateHabit(habit.id, paused: !habit.paused);
            if (habit.paused) return;
            await ref.read(reminderServiceProvider).cancel(habit.id);
          },
          icon: Icon(
            habit.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          ),
          label: Text(habit.paused ? 'ادامه عادت' : 'توقف موقت'),
        ),
        const SizedBox(height: RavaalTokens.space8),
        TextButton.icon(
          onPressed: () => _confirmDelete(context, habit),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('حذف عادت'),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, HabitRecord habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف عادت'),
        content: Text(
          'عادت «${habit.title}» و همه ثبت‌هایش پاک می‌شود و بازگشتی ندارد.',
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
              'حذف عادت',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    await ref.read(localRepositoryProvider).deleteHabit(habit.id);
    await ref.read(reminderServiceProvider).cancel(habit.id);
    if (context.mounted) context.pop();
  }
}

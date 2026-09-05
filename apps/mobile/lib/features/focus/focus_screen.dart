import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/providers.dart';

/// The setting key holding the session in flight, so a focus run survives the
/// app being killed: elapsed time is rebuilt from wall-clock stamps.
const focusSessionKey = 'focus_session';

/// A focus run, persisted as JSON between launches.
class FocusState {
  const FocusState({
    required this.id,
    required this.plannedMinutes,
    required this.accumulatedSeconds,
    required this.running,
    required this.lastResume,
    this.taskId,
    this.label,
  });

  final String id;
  final int plannedMinutes;
  final int accumulatedSeconds;
  final bool running;
  final DateTime lastResume;
  final String? taskId;
  final String? label;

  int elapsedSeconds({DateTime? now}) {
    if (!running) return accumulatedSeconds;
    final since = (now ?? DateTime.now()).difference(lastResume).inSeconds;
    return accumulatedSeconds + (since < 0 ? 0 : since);
  }

  FocusState copyWith({
    int? accumulatedSeconds,
    bool? running,
    DateTime? lastResume,
  }) {
    return FocusState(
      id: id,
      plannedMinutes: plannedMinutes,
      accumulatedSeconds: accumulatedSeconds ?? this.accumulatedSeconds,
      running: running ?? this.running,
      lastResume: lastResume ?? this.lastResume,
      taskId: taskId,
      label: label,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'plannedMinutes': plannedMinutes,
    'accumulatedSeconds': accumulatedSeconds,
    'running': running,
    'lastResume': lastResume.toIso8601String(),
    'taskId': taskId,
    'label': label,
  };

  static FocusState? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = (jsonDecode(raw) as Map).cast<String, Object?>();
      return FocusState(
        id: map['id']! as String,
        plannedMinutes: (map['plannedMinutes'] as num?)?.toInt() ?? 25,
        accumulatedSeconds: (map['accumulatedSeconds'] as num?)?.toInt() ?? 0,
        running: map['running'] as bool? ?? false,
        lastResume: DateTime.parse(map['lastResume']! as String),
        taskId: map['taskId'] as String?,
        label: map['label'] as String?,
      );
    } on Object {
      return null;
    }
  }
}

class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({this.taskId, super.key});

  final String? taskId;

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  static const _durations = <int>[15, 25, 45, 60];

  Timer? _ticker;
  FocusState? _session;
  var _plannedMinutes = 25;
  var _restored = false;

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _restore() async {
    final raw = await ref
        .read(localRepositoryProvider)
        .getSetting(focusSessionKey);
    final session = FocusState.tryParse(raw);
    if (!mounted) return;
    setState(() {
      _session = session;
      _restored = true;
      if (session != null) _plannedMinutes = session.plannedMinutes;
    });
    if (session?.running ?? false) _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _persist(FocusState? session) async {
    final repository = ref.read(localRepositoryProvider);
    await repository.setLocalSetting(
      focusSessionKey,
      session == null ? '' : jsonEncode(session.toJson()),
    );
  }

  Future<void> _start() async {
    final repository = ref.read(localRepositoryProvider);
    final id = await repository.startFocusSession(
      plannedMinutes: _plannedMinutes,
      taskId: widget.taskId,
    );
    final session = FocusState(
      id: id,
      plannedMinutes: _plannedMinutes,
      accumulatedSeconds: 0,
      running: true,
      lastResume: DateTime.now(),
      taskId: widget.taskId,
    );
    await _persist(session);
    if (!mounted) return;
    setState(() => _session = session);
    _startTicker();
  }

  Future<void> _pause() async {
    final session = _session;
    if (session == null || !session.running) return;
    final paused = session.copyWith(
      accumulatedSeconds: session.elapsedSeconds(),
      running: false,
    );
    _ticker?.cancel();
    await _persist(paused);
    if (mounted) setState(() => _session = paused);
  }

  Future<void> _resume() async {
    final session = _session;
    if (session == null || session.running) return;
    final resumed = session.copyWith(
      running: true,
      lastResume: DateTime.now(),
    );
    await _persist(resumed);
    if (!mounted) return;
    setState(() => _session = resumed);
    _startTicker();
  }

  Future<void> _finish() async {
    final session = _session;
    if (session == null) return;
    _ticker?.cancel();
    final elapsed = session.elapsedSeconds();
    await ref
        .read(localRepositoryProvider)
        .finishFocusSession(session.id, elapsed);
    await _persist(null);
    if (!mounted) return;
    setState(() => _session = null);
    final digitStyle = ref.read(digitStyleProvider).value ?? DigitStyle.persian;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          elapsed < 60
              ? 'جلسه تمرکز ثبت شد.'
              : '${formatDurationLabel(elapsed ~/ 60, digitStyle: digitStyle)} تمرکز ثبت شد.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final sessions =
        ref.watch(focusSessionsProvider).value ?? const <FocusSessionRecord>[];
    final todaySeconds = ref.watch(focusSecondsTodayProvider).value ?? 0;
    final task = widget.taskId == null
        ? null
        : ref.watch(taskProvider(widget.taskId!)).value;
    final session = _session;
    final elapsed = session?.elapsedSeconds() ?? 0;
    final target = (session?.plannedMinutes ?? _plannedMinutes) * 60;
    final remaining = target - elapsed;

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
          title: const Text('تمرکز'),
        ),
        body: !_restored
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(RavaalTokens.space24),
                children: [
                  if (task != null)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: RavaalTokens.space16,
                      ),
                      child: RavaalCard(
                        child: Row(
                          children: [
                            const Icon(Icons.link_rounded, size: 20),
                            const SizedBox(width: RavaalTokens.space12),
                            Expanded(child: Text(task.title)),
                          ],
                        ),
                      ),
                    ),
                  Center(
                    child: Semantics(
                      liveRegion: false,
                      label: session == null
                          ? 'تایمر آماده است'
                          : 'زمان باقی‌مانده '
                                '${formatDigits((remaining / 60).ceil().clamp(0, 999), digitStyle)} دقیقه',
                      child: ExcludeSemantics(
                        child: Text(
                          _clock(remaining < 0 ? -remaining : remaining, digitStyle),
                          textDirection: TextDirection.ltr,
                          style: context.typography.headlineMedium?.copyWith(
                            fontSize: 56,
                            fontWeight: FontWeight.w600,
                            color: remaining < 0
                                ? context.scheme.primary
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: RavaalTokens.space8),
                  Center(
                    child: Text(
                      session == null
                          ? 'یک مدت انتخاب کن و شروع کن.'
                          : remaining < 0
                          ? 'از مدت هدف گذشتی؛ هر وقت خواستی پایان بده.'
                          : session.running
                          ? 'در حال تمرکز'
                          : 'مکث‌شده',
                      style: context.typography.bodySmall,
                    ),
                  ),
                  const SizedBox(height: RavaalTokens.space24),
                  LinearProgressIndicator(
                    value: target == 0
                        ? 0
                        : (elapsed / target).clamp(0.0, 1.0).toDouble(),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(RavaalTokens.radius8),
                  ),
                  const SizedBox(height: RavaalTokens.space24),
                  if (session == null) ...[
                    Text('مدت جلسه', style: context.typography.titleMedium),
                    const SizedBox(height: RavaalTokens.space8),
                    Wrap(
                      spacing: RavaalTokens.space8,
                      children: [
                        for (final minutes in _durations)
                          ChoiceChip(
                            label: Text(
                              formatDurationLabel(
                                minutes,
                                digitStyle: digitStyle,
                              ),
                            ),
                            selected: _plannedMinutes == minutes,
                            onSelected: (_) =>
                                setState(() => _plannedMinutes = minutes),
                          ),
                      ],
                    ),
                    const SizedBox(height: RavaalTokens.space24),
                    FilledButton.icon(
                      onPressed: _start,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('شروع تمرکز'),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: session.running ? _pause : _resume,
                            icon: Icon(
                              session.running
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(session.running ? 'مکث' : 'ادامه'),
                          ),
                        ),
                        const SizedBox(width: RavaalTokens.space12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _finish,
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('پایان'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: RavaalTokens.space24),
                  Row(
                    children: [
                      Expanded(
                        child: StatTile(
                          icon: Icons.today_outlined,
                          value: formatDurationLabel(
                            todaySeconds ~/ 60,
                            digitStyle: digitStyle,
                          ),
                          caption: 'تمرکز امروز',
                        ),
                      ),
                      const SizedBox(width: RavaalTokens.space12),
                      Expanded(
                        child: StatTile(
                          icon: Icons.history_rounded,
                          value: formatDigits(sessions.length, digitStyle),
                          caption: 'جلسه ثبت‌شده',
                        ),
                      ),
                    ],
                  ),
                  if (sessions.isNotEmpty) ...[
                    SectionHeader(
                      title: 'تاریخچه',
                      icon: Icons.history_rounded,
                      digitStyle: digitStyle,
                    ),
                    for (final record in sessions.take(10))
                      ListTile(
                        minTileHeight: 56,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.timer_outlined),
                        title: Text(
                          formatDurationLabel(
                            record.elapsedSeconds ~/ 60,
                            digitStyle: digitStyle,
                          ),
                        ),
                        subtitle: Text(
                          formatJalaliCompact(
                            dateFromLocalKey(record.localDate),
                            digitStyle: digitStyle,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    );
  }

  String _clock(int seconds, DigitStyle digitStyle) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return formatDigits('$minutes:$rest', digitStyle);
  }
}

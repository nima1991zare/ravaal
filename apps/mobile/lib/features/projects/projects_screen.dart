import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/tasks/task_editor_sheet.dart';
import 'package:ravaal/features/tasks/task_tile.dart';
import 'package:ravaal/providers.dart';

/// The icons a project can carry. The stored `iconIndex` points into this
/// list, so entries are only ever appended.
const projectIcons = <IconData>[
  Icons.folder_outlined,
  Icons.work_outline_rounded,
  Icons.home_outlined,
  Icons.school_outlined,
  Icons.favorite_border_rounded,
  Icons.shopping_bag_outlined,
  Icons.fitness_center_rounded,
  Icons.travel_explore_rounded,
];

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    final counts = ref.watch(projectTaskCountsProvider).value ?? const <String, int>{};
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    return Scaffold(
      appBar: AppBar(
        title: const Text('دسته‌بندی‌ها'),
        actions: [
          IconButton(
            tooltip: 'دسته جدید',
            onPressed: () => _create(context, ref),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: projects.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(projectsProvider)),
        data: (items) => items.isEmpty
            ? EmptyState(
                title: 'هنوز دسته‌ای نساخته‌ای',
                message:
                    'دسته‌بندی کارها و جلسه‌ها را از هم جدا می‌کند؛ '
                    'در پلن رایگان یک دسته کنار Inbox در دسترس است.',
                actionLabel: 'ساخت دسته',
                onAction: () => _create(context, ref),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  RavaalTokens.space16,
                  RavaalTokens.space16,
                  RavaalTokens.space16,
                  RavaalTokens.space32,
                ),
                children: [
                  for (final project in items)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: RavaalTokens.space8,
                      ),
                      child: RavaalCard(
                        onTap: () => context.push('/projects/${project.id}'),
                        semanticLabel:
                            'دسته ${project.title}، '
                            '${formatDigits(counts[project.id] ?? 0, digitStyle)} کار فعال',
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: context.palette
                                    .accent(project.colorIndex)
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(
                                  RavaalTokens.radius12,
                                ),
                              ),
                              child: Icon(
                                projectIcons[project.iconIndex %
                                    projectIcons.length],
                                color: context.palette.accent(
                                  project.colorIndex,
                                ),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: RavaalTokens.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    project.title,
                                    style: context.typography.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${formatDigits(counts[project.id] ?? 0, digitStyle)} کار فعال',
                                    style: context.typography.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'ویرایش ${project.title}',
                              onPressed: () =>
                                  _edit(context, ref, project: project),
                              icon: const Icon(Icons.edit_outlined),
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

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(localRepositoryProvider);
    final premium = ref.read(premiumProvider);
    final apiEnabled = ref.read(apiConfigProvider) != null;
    final count = await repository.activeProjectCount();
    if (!premium && count >= LocalRepository.freeProjectLimit) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('ظرفیت دسته‌های رایگان تکمیل است'),
          content: Text(
            'پلن رایگان کنار Inbox '
            '${toPersianDigits(LocalRepository.freeProjectLimit)} دسته دارد. '
            'دسته‌های فعلی و کارهایشان دست‌نخورده می‌مانند.',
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
      return;
    }
    if (!context.mounted) return;
    await _edit(context, ref);
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref, {
    ProjectRecord? project,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ProjectEditorSheet(project: project),
    );
  }
}

class _ProjectEditorSheet extends ConsumerStatefulWidget {
  const _ProjectEditorSheet({this.project});

  final ProjectRecord? project;

  @override
  ConsumerState<_ProjectEditorSheet> createState() =>
      _ProjectEditorSheetState();
}

class _ProjectEditorSheetState extends ConsumerState<_ProjectEditorSheet> {
  late final TextEditingController _title;
  late int _colorIndex;
  late int _iconIndex;
  var _saving = false;

  bool get _isEdit => widget.project != null;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.project?.title ?? '');
    _colorIndex = widget.project?.colorIndex ?? 0;
    _iconIndex = widget.project?.iconIndex ?? 0;
    _title.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _saving) return;
    setState(() => _saving = true);
    final repository = ref.read(localRepositoryProvider);
    try {
      if (_isEdit) {
        await repository.updateProject(
          widget.project!.id,
          title: _title.text,
          colorIndex: _colorIndex,
          iconIndex: _iconIndex,
        );
      } else {
        await repository.createProject(
          title: _title.text,
          colorIndex: _colorIndex,
          iconIndex: _iconIndex,
          premium: ref.read(premiumProvider),
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on FreeLimitException {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ظرفیت دسته‌های رایگان تکمیل است؛ داده‌ها محفوظ‌اند.'),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final project = widget.project!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف دسته'),
        content: Text(
          'دسته «${project.title}» حذف می‌شود. کارها و جلسه‌هایش پاک نمی‌شوند '
          'و فقط بدون دسته می‌مانند.',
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
              'حذف دسته',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false)) return;
    await ref.read(localRepositoryProvider).deleteProject(project.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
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
                  _isEdit ? 'ویرایش دسته' : 'دسته جدید',
                  style: context.typography.titleLarge,
                ),
                const SizedBox(height: RavaalTokens.space16),
                TextField(
                  controller: _title,
                  autofocus: !_isEdit,
                  maxLength: LocalRepository.projectTitleMaxLength,
                  decoration: const InputDecoration(
                    labelText: 'نام دسته',
                    hintText: 'مثلاً کار، خانه، درس',
                  ),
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
                const SizedBox(height: RavaalTokens.space16),
                Text('نشان', style: context.typography.titleMedium),
                const SizedBox(height: RavaalTokens.space8),
                Wrap(
                  spacing: RavaalTokens.space8,
                  runSpacing: RavaalTokens.space8,
                  children: [
                    for (var index = 0; index < projectIcons.length; index++)
                      ChoiceChip(
                        label: Icon(projectIcons[index], size: 20),
                        selected: _iconIndex == index,
                        onSelected: (_) => setState(() => _iconIndex = index),
                      ),
                  ],
                ),
                const SizedBox(height: RavaalTokens.space24),
                FilledButton.icon(
                  onPressed: _title.text.trim().isEmpty || _saving
                      ? null
                      : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_isEdit ? 'ذخیره تغییرها' : 'ساخت دسته'),
                ),
                if (_isEdit) ...[
                  const SizedBox(height: RavaalTokens.space8),
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('حذف دسته'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProjectDetailScreen extends ConsumerWidget {
  const ProjectDetailScreen({required this.projectId, super.key});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(projectProvider(projectId)).value;
    final tasks = ref.watch(projectTasksProvider(projectId));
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
          title: Text(project?.title ?? 'دسته'),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () =>
              showTaskEditor(context, initialProjectId: projectId),
          icon: const Icon(Icons.add_rounded),
          label: const Text('کار در این دسته'),
        ),
        body: tasks.when(
          loading: () => const LoadingState(),
          error: (_, _) => ErrorState(
            onRetry: () => ref.invalidate(projectTasksProvider(projectId)),
          ),
          data: (items) => items.isEmpty
              ? EmptyState(
                  title: 'این دسته خالی است',
                  message: 'اولین کار این دسته را اضافه کن.',
                  actionLabel: 'افزودن کار',
                  onAction: () =>
                      showTaskEditor(context, initialProjectId: projectId),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(
                    RavaalTokens.space16,
                    RavaalTokens.space8,
                    RavaalTokens.space16,
                    RavaalTokens.space48 + RavaalTokens.space32,
                  ),
                  children: [
                    SectionHeader(
                      title: 'کارهای فعال',
                      icon: Icons.checklist_rounded,
                      count: items.length,
                      digitStyle: digitStyle,
                    ),
                    for (final task in items)
                      TaskTile(task: task, showDate: true),
                  ],
                ),
        ),
      ),
    );
  }
}

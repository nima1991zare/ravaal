import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/providers.dart';

class ConflictsScreen extends ConsumerWidget {
  const ConflictsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conflicts = ref.watch(conflictsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('تعارض‌های همگام‌سازی')),
      body: conflicts.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(conflictsProvider)),
        data: (items) => items.isEmpty
            ? const EmptyState(
                title: 'تعارضی وجود ندارد',
                message: 'همه تغییرها بدون بازنویسی متن ادغام شده‌اند.',
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final conflict = items[index];
                  final fields = (jsonDecode(conflict.fieldsJson) as List).join(
                    '، ',
                  );
                  return ListTile(
                    minTileHeight: 64,
                    leading: const Icon(Icons.compare_arrows_rounded),
                    title: Text(_entityLabel(conflict.entityType)),
                    subtitle: Text('فیلدهای نیازمند بررسی: $fields'),
                    trailing: const Icon(Icons.chevron_left_rounded),
                    onTap: () => context.push('/sync/conflicts/${conflict.id}'),
                  );
                },
              ),
      ),
    );
  }
}

class ConflictDetailScreen extends ConsumerStatefulWidget {
  const ConflictDetailScreen({required this.conflictId, super.key});

  final String conflictId;

  @override
  ConsumerState<ConflictDetailScreen> createState() =>
      _ConflictDetailScreenState();
}

class _ConflictDetailScreenState extends ConsumerState<ConflictDetailScreen> {
  final _mergedTitle = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _mergedTitle.dispose();
    super.dispose();
  }

  Future<void> _resolve(
    ConflictRecord conflict,
    String resolution, {
    Map<String, Object?>? payload,
  }) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(syncRepositoryProvider)!
          .resolveConflict(conflict, resolution, payload: payload);
      if (mounted) context.pop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final conflict = ref.watch(conflictProvider(widget.conflictId));
    return Scaffold(
      appBar: AppBar(title: const Text('بررسی تعارض')),
      body: conflict.when(
        loading: () => const LoadingState(),
        error: (_, _) => ErrorState(
          onRetry: () => ref.invalidate(conflictProvider(widget.conflictId)),
        ),
        data: (value) {
          if (value == null) {
            return const EmptyState(
              title: 'تعارض پیدا نشد',
              message: 'ممکن است در دستگاه دیگری حل شده باشد.',
            );
          }
          final local = _json(value.localPayload);
          final remote = _json(value.remotePayload);
          final fields = (jsonDecode(value.fieldsJson) as List)
              .whereType<String>()
              .toList();
          final canMergeTitle = fields.contains('title');
          if (_mergedTitle.text.isEmpty && canMergeTitle) {
            _mergedTitle.text = local['title']?.toString() ?? '';
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _entityLabel(value.entityType),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _VersionCard(title: 'نسخه این دستگاه', payload: local),
              const SizedBox(height: 8),
              _VersionCard(title: 'نسخه سرور', payload: remote),
              if (canMergeTitle) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _mergedTitle,
                  maxLength: 500,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'عنوان ترکیبی'),
                ),
                FilledButton(
                  onPressed: _busy || _mergedTitle.text.trim().isEmpty
                      ? null
                      : () => _resolve(
                          value,
                          'merged',
                          payload: {'title': _mergedTitle.text.trim()},
                        ),
                  child: const Text('ذخیره عنوان ترکیبی'),
                ),
              ],
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _resolve(value, 'local'),
                child: const Text('نگه‌داشتن نسخه این دستگاه'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _busy ? null : () => _resolve(value, 'remote'),
                child: const Text('پذیرفتن نسخه سرور'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _VersionCard extends StatelessWidget {
  const _VersionCard({required this.title, required this.payload});

  final String title;
  final Map<String, Object?> payload;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            for (final entry in payload.entries)
              SelectableText('${entry.key}: ${entry.value ?? 'خالی'}'),
          ],
        ),
      ),
    );
  }
}

Map<String, Object?> _json(String raw) =>
    (jsonDecode(raw) as Map).cast<String, Object?>();

String _entityLabel(String type) => switch (type) {
  'task' => 'کار',
  'habit' => 'عادت',
  'habit_entry' => 'ثبت عادت',
  _ => type,
};

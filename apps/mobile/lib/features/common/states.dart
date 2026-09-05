import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/network/sync_repository.dart';
import 'package:ravaal/providers.dart';

class LocalOnlyBanner extends ConsumerWidget {
  const LocalOnlyBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apiEnabled = ref.watch(apiConfigProvider) != null;
    final session = ref.watch(authSessionProvider).value;
    final sync = ref.watch(syncSnapshotProvider).value;
    final pending = ref.watch(pendingSyncCountProvider).value ?? 0;
    final phase = sync?.phase == SyncPhase.idle && pending > 0
        ? SyncPhase.pending
        : sync?.phase;
    final (icon, label) = !apiEnabled
        ? (
            Icons.phonelink_lock_outlined,
            'حالت محلی؛ تغییرها روی همین دستگاه ذخیره می‌شوند.',
          )
        : session == null
        ? (
            Icons.cloud_off_outlined,
            'روی دستگاه ذخیره شد؛ برای پشتیبان می‌توانی وارد حساب شوی.',
          )
        : switch (phase) {
            SyncPhase.syncing => (Icons.sync_rounded, 'در حال همگام‌سازی'),
            SyncPhase.offline => (
              Icons.cloud_off_rounded,
              'آفلاین؛ تغییرها روی دستگاه محفوظ‌اند.',
            ),
            SyncPhase.pending => (
              Icons.schedule_send_outlined,
              'تغییرها در انتظار همگام‌سازی هستند.',
            ),
            SyncPhase.conflicts => (
              Icons.compare_arrows_rounded,
              'برخی تغییرها نیاز به بررسی دارند.',
            ),
            SyncPhase.error => (
              Icons.sync_problem_rounded,
              'همگام‌سازی انجام نشد؛ تغییرها محفوظ‌اند.',
            ),
            _ => (Icons.cloud_done_outlined, 'همگام شده'),
          };
    return Semantics(
      label: label,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: Theme.of(context).colorScheme.surfaceContainer,
        child: Row(
          children: [
            ExcludeSemantics(child: Icon(icon, size: 20)),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(RavaalTokens.space24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: onAction, child: Text(actionLabel!)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({required this.onRetry, super.key});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      title: 'نمایش اطلاعات ممکن نشد',
      message: 'داده‌ها پاک نشده‌اند. دوباره تلاش کن.',
      actionLabel: 'تلاش دوباره',
      onAction: onRetry,
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        label: 'در حال بارگذاری',
        child: const SizedBox.square(
          dimension: 32,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
      ),
    );
  }
}

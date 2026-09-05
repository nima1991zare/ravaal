import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/sync_repository.dart';
import 'package:ravaal/providers.dart';

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apiEnabled = ref.watch(apiConfigProvider) != null;
    final session = ref.watch(authSessionProvider).value;
    final sync = ref.watch(syncSnapshotProvider).value;
    final pending = ref.watch(pendingSyncCountProvider).value ?? 0;
    final selectedTheme = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final reducedMotion = ref.watch(reducedMotionProvider).value ?? false;
    final repository = ref.read(localRepositoryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('من')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          RavaalTokens.space16,
          RavaalTokens.space8,
          RavaalTokens.space16,
          RavaalTokens.space32,
        ),
        children: [
          Text(
            session == null ? 'روی این دستگاه' : 'حساب متصل',
            style: context.typography.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            session == null
                ? 'اطلاعات محلی بدون حساب در دسترس می‌مانند.'
                : 'همگام‌سازی فقط در پیش‌زمینه و با حساب انجام می‌شود.',
          ),
          if (apiEnabled) ...[
            const SizedBox(height: RavaalTokens.space16),
            Card(
              child: ListTile(
                minTileHeight: 72,
                leading: const Icon(Icons.workspace_premium_outlined),
                title: const Text('پریمیوم'),
                subtitle: const Text(
                  '۳۰ روز، ۹۹٬۰۰۰ تومان — بدون تمدید خودکار',
                ),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => context.push('/premium'),
              ),
            ),
            const SizedBox(height: RavaalTokens.space16),
            Card(
              child: ListTile(
                minTileHeight: 72,
                leading: Icon(
                  session == null
                      ? Icons.account_circle_outlined
                      : sync?.phase == SyncPhase.offline
                      ? Icons.cloud_off_rounded
                      : Icons.manage_accounts_outlined,
                ),
                title: Text(
                  session == null ? 'ورود و همگام‌سازی' : 'مدیریت حساب',
                ),
                subtitle: Text(_syncSummary(session, sync, pending)),
                trailing: const Icon(Icons.chevron_left_rounded),
                onTap: () => context.push('/account'),
              ),
            ),
          ],
          const SectionHeader(title: 'برنامه‌ریزی', icon: Icons.dashboard_outlined),
          Card(
            child: Column(
              children: [
                _NavTile(
                  icon: Icons.folder_outlined,
                  title: 'دسته‌بندی‌ها',
                  subtitle: 'کارها و جلسه‌ها را گروه‌بندی کن',
                  route: '/projects',
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.repeat_rounded,
                  title: 'روال‌ها و عادت‌ها',
                  subtitle: 'برنامه هفتگی، یادآور و زنجیره',
                  route: '/routines',
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.timer_outlined,
                  title: 'تمرکز',
                  subtitle: 'تایمر جلسه‌های تمرکز و تاریخچه',
                  route: '/focus',
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.insights_outlined,
                  title: 'مرور هفتگی',
                  subtitle: 'روند کارها، جلسه‌ها و عادت‌ها',
                  route: '/review',
                ),
              ],
            ),
          ),
          const SectionHeader(title: 'بایگانی', icon: Icons.archive_outlined),
          Card(
            child: Column(
              children: [
                _NavTile(
                  icon: Icons.inventory_2_outlined,
                  title: 'کارهای تکمیل‌شده',
                  route: '/archive',
                ),
                const Divider(height: 1),
                _NavTile(
                  icon: Icons.delete_outline_rounded,
                  title: 'زباله‌دان',
                  route: '/trash',
                ),
              ],
            ),
          ),
          const SectionHeader(
            title: 'یادآورها',
            icon: Icons.notifications_active_outlined,
          ),
          const _ReminderPermissionCard(),
          const SectionHeader(
            title: 'ظاهر و دسترس‌پذیری',
            icon: Icons.palette_outlined,
          ),
          Card(
            child: Column(
              children: [
                RadioGroup<ThemeMode>(
                  groupValue: selectedTheme,
                  onChanged: (value) {
                    if (value == null) return;
                    unawaited(
                      repository.setSetting('theme_mode', switch (value) {
                        ThemeMode.light => 'light',
                        ThemeMode.dark => 'dark',
                        ThemeMode.system => 'system',
                      }),
                    );
                  },
                  child: const Column(
                    children: [
                      RadioListTile(
                        value: ThemeMode.system,
                        title: Text('پوسته طبق دستگاه'),
                      ),
                      RadioListTile(
                        value: ThemeMode.light,
                        title: Text('پوسته روشن'),
                      ),
                      RadioListTile(
                        value: ThemeMode.dark,
                        title: Text('پوسته تاریک'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                RadioGroup<DigitStyle>(
                  groupValue: digitStyle,
                  onChanged: (value) {
                    if (value == null) return;
                    unawaited(
                      repository.setSetting(
                        'digit_style',
                        value == DigitStyle.latin ? 'latin' : 'persian',
                      ),
                    );
                  },
                  child: const Column(
                    children: [
                      RadioListTile(
                        value: DigitStyle.persian,
                        title: Text('ارقام فارسی: ۱۲۳'),
                      ),
                      RadioListTile(
                        value: DigitStyle.latin,
                        title: Text('ارقام لاتین: 123'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  minTileHeight: 64,
                  value: reducedMotion,
                  title: const Text('کاهش حرکت'),
                  subtitle: const Text('گذارهای غیرضروری حذف می‌شوند'),
                  onChanged: (value) {
                    unawaited(
                      repository.setSetting('reduced_motion', value.toString()),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: RavaalTokens.space16),
          Text(
            'پشتیبان‌گیری Android برای پایگاه داده خصوصی برنامه غیرفعال است.',
            style: context.typography.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.route,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String route;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      minTileHeight: 64,
      leading: Icon(icon),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: () => context.push(route),
    );
  }
}

/// Explains what notification access buys the user, and asks for it only when
/// they choose to — records are saved either way.
class _ReminderPermissionCard extends ConsumerStatefulWidget {
  const _ReminderPermissionCard();

  @override
  ConsumerState<_ReminderPermissionCard> createState() =>
      _ReminderPermissionCardState();
}

class _ReminderPermissionCardState
    extends ConsumerState<_ReminderPermissionCard> {
  bool? _notifications;
  bool? _exactAlarm;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final service = ref.read(reminderServiceProvider);
    final notifications = await service.hasNotificationPermission();
    final exact = await service.hasExactAlarmPermission();
    if (!mounted) return;
    setState(() {
      _notifications = notifications;
      _exactAlarm = exact;
    });
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.read(reminderServiceProvider);
    final granted = _notifications ?? false;
    return Card(
      child: Column(
        children: [
          ListTile(
            minTileHeight: 72,
            leading: Icon(
              granted
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
            ),
            title: const Text('اعلان یادآور'),
            subtitle: Text(
              granted
                  ? 'یادآورها در زمان تعیین‌شده نمایش داده می‌شوند.'
                  : 'برای یادآوری در زمان دقیق، اجازه اعلان لازم است. '
                        'بدون آن هم کارها ذخیره می‌شوند.',
            ),
            trailing: granted
                ? null
                : FilledButton(
                    onPressed: () async {
                      await service.requestNotificationPermission();
                      await _refresh();
                    },
                    child: const Text('اجازه'),
                  ),
          ),
          if (granted && !(_exactAlarm ?? true)) ...[
            const Divider(height: 1),
            ListTile(
              minTileHeight: 72,
              leading: const Icon(Icons.alarm_outlined),
              title: const Text('زمان‌بندی دقیق'),
              subtitle: const Text(
                'بدون این اجازه، یادآور ممکن است با کمی تأخیر برسد.',
              ),
              trailing: OutlinedButton(
                onPressed: () async {
                  await service.requestExactAlarmPermission();
                  await _refresh();
                },
                child: const Text('تنظیم'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _syncSummary(AuthSession? session, SyncSnapshot? sync, int pending) {
  if (session == null) return 'ورود با کد یک‌بارمصرف';
  if (sync?.phase == SyncPhase.idle && pending > 0) {
    return 'تغییرهای در انتظار ارسال';
  }
  return switch (sync?.phase) {
    SyncPhase.syncing => 'در حال همگام‌سازی',
    SyncPhase.offline => 'آفلاین؛ تغییرها محفوظ‌اند',
    SyncPhase.pending => 'تغییرهای در انتظار ارسال',
    SyncPhase.conflicts => 'موارد نیازمند بررسی',
    SyncPhase.error => 'نیاز به تلاش دوباره',
    _ => 'همگام شده',
  };
}

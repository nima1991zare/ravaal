import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/network/account_repository.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/sync_repository.dart';
import 'package:ravaal/network/transport.dart';
import 'package:ravaal/providers.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('حساب و همگام‌سازی')),
      body: session.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(onRetry: () => ref.invalidate(authSessionProvider)),
        data: (value) => value == null
            ? const _LoginForm()
            : _AccountContent(session: value),
      ),
    );
  }
}

class _LoginForm extends ConsumerStatefulWidget {
  const _LoginForm();

  @override
  ConsumerState<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends ConsumerState<_LoginForm> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  OtpChallenge? _challenge;
  Timer? _timer;
  var _remaining = 0;
  var _busy = false;
  String? _phoneError;
  String? _codeError;

  @override
  void dispose() {
    _timer?.cancel();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  void _countdown(int seconds) {
    _timer?.cancel();
    setState(() => _remaining = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _remaining <= 1) {
        timer.cancel();
        if (mounted) setState(() => _remaining = 0);
      } else {
        setState(() => _remaining--);
      }
    });
  }

  Future<void> _request() async {
    final auth = ref.read(authRepositoryProvider);
    if (auth == null || _busy) return;
    setState(() {
      _busy = true;
      _phoneError = null;
    });
    try {
      final challenge = await auth.requestOtp(_phone.text);
      if (!mounted) return;
      setState(() => _challenge = challenge);
      _countdown(challenge.retryAfterSeconds);
    } on Object catch (error) {
      if (mounted) setState(() => _phoneError = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final auth = ref.read(authRepositoryProvider);
    final challenge = _challenge;
    if (auth == null || challenge == null || _busy) return;
    setState(() {
      _busy = true;
      _codeError = null;
    });
    try {
      final session = await auth.verifyOtp(
        challenge,
        _code.text,
        publish: false,
      );
      final sync = ref.read(syncRepositoryProvider);
      if (sync == null || !mounted) return;
      if (!await sync.isBoundTo(session.userId)) {
        if (!mounted) return;
        final merge = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: const Text('ادغام اطلاعات این دستگاه'),
            content: const Text(
              'کارها و عادت‌های روی دستگاه به حساب اضافه می‌شوند. '
              'اگر متن روی سرور هم تغییر کرده باشد، هیچ نسخه‌ای بازنویسی نمی‌شود و برای بررسی نمایش داده می‌شود.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('لغو و خروج'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('ادغام امن'),
              ),
            ],
          ),
        );
        if (merge != true) {
          await auth.logout();
          return;
        }
        await sync.prepareLocalMerge(session.userId);
      }
      await sync.syncForeground();
      auth.publishSession();
    } on Object catch (error) {
      if (mounted) setState(() => _codeError = _errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digitStyle =
        ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    return AutofillGroup(
      child: ListView(
        padding: const EdgeInsets.all(RavaalTokens.space24),
        children: [
          Text(
            'ورود با شماره ایران',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          const Text(
            'ورود برای پشتیبان و همگام‌سازی است؛ اطلاعات محلی بدون حساب باقی می‌مانند.',
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _phone,
            enabled: _challenge == null && !_busy,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: InputDecoration(
              labelText: 'شماره موبایل',
              hintText: '۰۹۱۲۱۲۳۴۵۶۷',
              errorText: _phoneError,
            ),
          ),
          if (_challenge == null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _request,
              child: Text(_busy ? 'در حال ارسال' : 'دریافت کد'),
            ),
          ] else ...[
            const SizedBox(height: 16),
            TextField(
              controller: _code,
              autofocus: true,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              autofillHints: const [AutofillHints.oneTimeCode],
              maxLength: 6,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              enableSuggestions: false,
              autocorrect: false,
              onSubmitted: (_) => _verify(),
              decoration: InputDecoration(
                labelText: 'کد شش‌رقمی',
                errorText: _codeError,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _verify,
              child: Text(_busy ? 'در حال بررسی' : 'تأیید و ورود'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _remaining == 0 && !_busy ? _request : null,
              child: Text(
                _remaining == 0
                    ? 'ارسال دوباره کد'
                    : 'ارسال دوباره تا ${formatDigits(_remaining, digitStyle)} ثانیه',
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _challenge = null;
                      _code.clear();
                      _timer?.cancel();
                    }),
              child: const Text('اصلاح شماره'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AccountContent extends ConsumerStatefulWidget {
  const _AccountContent({required this.session});

  final AuthSession session;

  @override
  ConsumerState<_AccountContent> createState() => _AccountContentState();
}

class _AccountContentState extends ConsumerState<_AccountContent> {
  late Future<List<DeviceSession>> _sessions;
  late Future<List<ExportJob>> _exports;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    final auth = ref.read(authRepositoryProvider)!;
    final account = ref.read(accountRepositoryProvider)!;
    _sessions = auth.sessions();
    _exports = account.exports();
  }

  Future<void> _export() async {
    try {
      await ref.read(accountRepositoryProvider)!.requestExport();
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'درخواست خروجی ثبت شد. وضعیت آن در همین صفحه به‌روز می‌شود.',
          ),
        ),
      );
    } on Object catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<void> _deleteAccount() async {
    final auth = ref.read(authRepositoryProvider)!;
    try {
      final challenge = await auth.requestOtp(widget.session.phone);
      if (!mounted) return;
      final code = await _otpDialog(challenge);
      if (code == null || !mounted) return;
      final reason = await _deleteReasonDialog();
      if (reason == null || !mounted) return;
      final result = await ref
          .read(accountRepositoryProvider)!
          .reauthenticateAndDelete(
            challenge: challenge,
            code: code,
            reason: reason,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'درخواست حذف ثبت شد؛ زمان اجرا ${formatJalaliFull(result.executeAfter)} است.',
          ),
        ),
      );
    } on Object catch (error) {
      if (mounted) _showError(error);
    }
  }

  Future<String?> _otpDialog(OtpChallenge challenge) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأیید دوباره هویت'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          textDirection: TextDirection.ltr,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          decoration: const InputDecoration(labelText: 'کد شش‌رقمی'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('لغو'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('تأیید'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  Future<String?> _deleteReasonDialog() {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف حساب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'حساب سرور پس از دوره انتظار حذف می‌شود. داده‌های روی این دستگاه فقط با اقدام جداگانه پاک می‌شوند.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              maxLength: 256,
              decoration: const InputDecoration(labelText: 'دلیل اختیاری'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('لغو'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: const Text('ثبت درخواست حذف'),
          ),
        ],
      ),
    ).whenComplete(controller.dispose);
  }

  void _showError(Object error) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_errorMessage(error))));
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(syncSnapshotProvider).value;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('حساب فعال', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          _maskedPhone(widget.session.phone),
          textDirection: TextDirection.ltr,
        ),
        const SizedBox(height: 16),
        _SyncCard(snapshot: sync),
        const SizedBox(height: 24),
        Text(
          'نشست‌ها و دستگاه‌ها',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        FutureBuilder<List<DeviceSession>>(
          future: _sessions,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const LinearProgressIndicator();
            return Column(
              children: [
                for (final session in snapshot.data!)
                  ListTile(
                    minTileHeight: 64,
                    leading: const Icon(Icons.phone_android_rounded),
                    title: Text(
                      '${session.platform ?? 'دستگاه'} · ${session.appVersion ?? 'نسخه نامشخص'}',
                    ),
                    subtitle: Text(
                      session.isCurrent(widget.session)
                          ? 'نشست فعلی'
                          : 'نشست دیگر',
                    ),
                    trailing:
                        session.revokedAt != null ||
                            session.isCurrent(widget.session)
                        ? null
                        : TextButton(
                            onPressed: () async {
                              await ref
                                  .read(authRepositoryProvider)!
                                  .revokeDevice(session.deviceId);
                              if (mounted) setState(_reload);
                            },
                            child: const Text('لغو دسترسی'),
                          ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                'خروجی حساب',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(onPressed: _export, child: const Text('درخواست JSON')),
          ],
        ),
        FutureBuilder<List<ExportJob>>(
          future: _exports,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const LinearProgressIndicator();
            if (snapshot.data!.isEmpty) {
              return const Text('درخواستی ثبت نشده است.');
            }
            return Column(
              children: [
                for (final job in snapshot.data!)
                  ListTile(
                    minTileHeight: 56,
                    title: Text('خروجی JSON'),
                    subtitle: Text(_exportState(job)),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: () => ref.read(authRepositoryProvider)!.logout(),
          child: const Text('خروج از این نشست'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => ref.read(authRepositoryProvider)!.logoutAll(),
          child: const Text('خروج از همه نشست‌ها'),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _deleteAccount,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: const Text('درخواست حذف حساب با تأیید دوباره'),
        ),
      ],
    );
  }
}

class _SyncCard extends ConsumerWidget {
  const _SyncCard({required this.snapshot});

  final SyncSnapshot? snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = ref.watch(pendingSyncCountProvider).value ?? 0;
    final current = snapshot ?? const SyncSnapshot(phase: SyncPhase.idle);
    final value = current.phase == SyncPhase.idle && pending > 0
        ? SyncSnapshot(
            phase: SyncPhase.pending,
            pendingCount: pending,
            conflictCount: current.conflictCount,
          )
        : current;
    final label = switch (value.phase) {
      SyncPhase.syncing => 'در حال همگام‌سازی',
      SyncPhase.offline => 'آفلاین؛ تغییرها روی دستگاه محفوظ‌اند',
      SyncPhase.pending =>
        '${toPersianDigits(value.pendingCount)} تغییر در انتظار',
      SyncPhase.conflicts =>
        '${toPersianDigits(value.conflictCount)} مورد نیازمند بررسی',
      SyncPhase.error => 'همگام‌سازی انجام نشد: ${value.safeErrorCode}',
      SyncPhase.idle => 'همگام شده',
    };
    return Card(
      child: Column(
        children: [
          ListTile(
            minTileHeight: 64,
            leading: Icon(
              value.phase == SyncPhase.offline
                  ? Icons.cloud_off_rounded
                  : Icons.sync_rounded,
            ),
            title: Text(label),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: value.phase == SyncPhase.syncing
                        ? null
                        : () => ref
                              .read(syncRepositoryProvider)!
                              .syncForeground(),
                    child: const Text('همگام‌سازی اکنون'),
                  ),
                ),
                if (value.conflictCount > 0) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => context.push('/sync/conflicts'),
                      child: const Text('بررسی تعارض‌ها'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _maskedPhone(String phone) =>
    '${phone.substring(0, 5)}***${phone.substring(phone.length - 3)}';

String _exportState(ExportJob job) => switch (job.state) {
  'queued' => 'در صف آماده‌سازی',
  'processing' => 'در حال آماده‌سازی',
  'completed' =>
    job.expiresAt == null
        ? 'آماده دریافت'
        : 'آماده تا ${formatJalaliFull(job.expiresAt!)}',
  'failed' => 'ناموفق: ${job.failureCode ?? 'EXPORT_FAILED'}',
  _ => job.state,
};

String _errorMessage(Object error) {
  final code = switch (error) {
    ApiException() => error.code,
    FormatException() => error.message.toString(),
    _ when isOfflineError(error) => 'NETWORK_UNAVAILABLE',
    _ => 'REQUEST_FAILED',
  };
  return switch (code) {
    'PHONE_INVALID' => 'شماره موبایل معتبر نیست.',
    'OTP_INVALID_OR_EXPIRED' => 'کد نادرست یا منقضی شده است.',
    'OTP_RATE_LIMITED' => 'درخواست‌ها زیاد بوده‌اند؛ کمی بعد دوباره تلاش کن.',
    'OTP_DELIVERY_UNAVAILABLE' => 'ارسال کد فعلاً ممکن نیست.',
    'NETWORK_UNAVAILABLE' => 'اینترنت در دسترس نیست؛ اطلاعات محلی محفوظ‌اند.',
    'REFRESH_TOKEN_REUSE_DETECTED' =>
      'نشست برای امنیت بسته شد؛ دوباره وارد شو.',
    _ => 'درخواست انجام نشد. کد پیگیری: $code',
  };
}

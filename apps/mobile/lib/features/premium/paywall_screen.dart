import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/billing_repository.dart';
import 'package:ravaal/network/entitlement.dart';
import 'package:ravaal/providers.dart';

class PaywallScreen extends ConsumerStatefulWidget {
  const PaywallScreen({super.key});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  bool _loading = false;
  String? _error;
  BillingProduct? _product;
  bool _myketAvailable = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = _billing();
    if (repo == null) return;
    final available = await repo.isMyketAvailable();
    final product = await repo.queryProduct();
    if (!mounted) return;
    setState(() {
      _myketAvailable = available;
      _product = product;
    });
    // analytics: paywall viewed - fire and forget
    unawaited(
      repo.analytics.track(
        AnalyticsEvent.purchaseRestored,
        properties: const {'result': 'success'},
      ),
    );
  }

  BillingRepository? _billing() {
    final auth = ref.read(authRepositoryProvider);
    if (auth == null) return null;
    return BillingRepository(auth, analytics: ref.read(analyticsProvider));
  }

  Future<void> _buy() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = _billing();
      if (repo == null) throw const BillingException('SESSION_REQUIRED');
      // Myket requires account before purchase; redirect if needed.
      final session = ref.read(authSessionProvider).value;
      if (session == null) {
        if (!mounted) return;
        unawaited(context.push('/account'));
        return;
      }
      final result = await repo.launchPurchase();
      final token = result['purchaseToken'] as String?;
      final sku = result['sku'] as String? ?? BillingRepository.skuPremium30d;
      final orderId = result['orderId'] as String? ?? token ?? 'unknown';
      if (token == null) throw const BillingException('PURCHASE_TOKEN_MISSING');
      final idempotency = result['idempotencyKey'] as String? ?? token;
      final verified = await repo.verifyOnServer(
        token: token,
        sku: sku,
        orderId: orderId,
        idempotencyKey: idempotency,
      );
      if (verified.entitled) {
        await repo.consumeIfGranted(token);
      }
      if (!mounted) return;
      ref.invalidate(entitlementProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('دسترسی پریمیوم فعال شد.')));
      context.pop();
    } on BillingException catch (e) {
      setState(() => _error = _message(e.code));
    } on Object catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = _product?.priceText ?? '۹۹٬۰۰۰ تومان / ۳۰ روز';
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'بستن',
          onPressed: () => context.canPop() ? context.pop() : context.go('/me'),
          icon: const Icon(Icons.close_rounded),
        ),
        title: const Text('پریمیوم روال'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            'روالت را بدون محدودیت بساز',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '۳۰ روز، ۹۹٬۰۰۰ تومان',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          const Text(
            'بدون تمدید خودکار. برای ادامه پس از ۳۰ روز دوباره خرید می‌کنی.',
          ),
          const SizedBox(height: 16),
          if (!_myketAvailable)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.store_outlined),
                title: const Text('مایکت در دسترس نیست'),
                subtitle: const Text(
                  'برای خرید، مایکت را نصب و به‌روزرسانی کن و دوباره تلاش کن.',
                ),
              ),
            ),
          const SizedBox(height: 16),
          const _Bullet(text: 'کار، پروژه، عادت و روال نامحدود'),
          const _Bullet(text: 'تقویم کامل، چند یادآور و تکرار پیشرفته'),
          const _Bullet(text: 'پشتیبان ابری، همگام‌سازی و خروجی CSV/PDF'),
          const SizedBox(height: 16),
          Text('قیمت نمایش‌داده‌شده از مایکت دریافت می‌شود: $price'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _buy,
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('خرید دسترسی پریمیوم'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () async {
              final repo = _billing();
              if (repo == null) return;
              setState(() => _loading = true);
              try {
                final owned = await repo.queryOwnedPurchases();
                for (final p in owned) {
                  final token = p['purchaseToken'] as String?;
                  if (token == null) continue;
                  await repo.verifyOnServer(
                    token: token,
                    sku: p['sku'] as String? ?? BillingRepository.skuPremium30d,
                    orderId: p['orderId'] as String? ?? token,
                    idempotencyKey: token,
                  );
                }
                if (!mounted) return;
                ref.invalidate(entitlementProvider);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('بازیابی انجام شد.')),
                );
              } finally {
                if (mounted) setState(() => _loading = false);
              }
            },
            child: const Text('بازیابی خرید'),
          ),
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('فعلاً نه'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          const Text(
            'پرداخت از طریق مایکت انجام می‌شود. خرید پس از تأیید سرور فعال می‌شود و دسترسی محلی به‌تنهایی کافی نیست.',
            style: TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _message(String code) => switch (code) {
    'SESSION_REQUIRED' => 'برای خرید ابتدا وارد حساب شو.',
    'PURCHASE_TOKEN_MISSING' => 'توکن خرید دریافت نشد؛ دوباره تلاش کن.',
    'MYKET_UNAVAILABLE' => 'مایکت در دسترس نیست.',
    _ => 'خرید انجام نشد. دوباره تلاش کن.',
  };
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        const Icon(Icons.check_rounded, size: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:ravaal/network/analytics.dart';
import 'package:ravaal/network/auth_repository.dart';

class BillingProduct {
  const BillingProduct({
    required this.sku,
    required this.title,
    required this.priceText,
    required this.priceAmountMicros,
    required this.currency,
    required this.description,
  });

  final String sku;
  final String title;
  final String priceText;
  final int priceAmountMicros;
  final String currency;
  final String description;
}

class PurchaseVerificationResult {
  const PurchaseVerificationResult({
    required this.entitled,
    required this.expiresAt,
    required this.ledgerId,
  });

  final bool entitled;
  final DateTime? expiresAt;
  final String ledgerId;
}

class BillingRepository {
  BillingRepository(
    this._auth, {
    this.analytics = const NoOpAnalytics(),
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('ir.ravaal.app/billing');

  static const skuPremium30d = 'ravaal_premium_30d';

  final AuthRepository _auth;
  final Analytics analytics;
  final MethodChannel _channel;

  Future<bool> isMyketAvailable() async {
    try {
      final result = await _channel.invokeMethod<bool>('isAvailable');
      return result ?? false;
    } on Object {
      return false;
    }
  }

  Future<BillingProduct?> queryProduct() async {
    try {
      final raw = await _channel.invokeMethod<Map<Object?, Object?>>(
        'querySku',
        {'sku': skuPremium30d},
      );
      if (raw == null) return null;
      final map = raw.cast<String, Object?>();
      return BillingProduct(
        sku: map['sku']! as String,
        title: map['title']! as String,
        priceText: map['priceText']! as String,
        priceAmountMicros:
            (map['priceAmountMicros'] as num?)?.toInt() ?? 990000000,
        currency: map['currency'] as String? ?? 'IRR',
        description: map['description'] as String? ?? '',
      );
    } on Object {
      return null;
    }
  }

  Future<Map<String, Object?>> launchPurchase() async {
    final result = await _channel.invokeMethod<Map<Object?, Object?>>(
      'launchPurchase',
      {'sku': skuPremium30d},
    );
    if (result == null) throw const BillingException('PURCHASE_FAILED');
    return result.cast<String, Object?>();
  }

  Future<List<Map<String, Object?>>> queryOwnedPurchases() async {
    final raw = await _channel.invokeMethod<List<Object?>>('ownedPurchases');
    if (raw == null) return const [];
    return raw.whereType<Map>().map((e) => e.cast<String, Object?>()).toList();
  }

  Future<PurchaseVerificationResult> verifyOnServer({
    required String token,
    required String sku,
    required String orderId,
    required String idempotencyKey,
  }) async {
    final session = _auth.currentSession;
    if (session == null) throw const BillingException('SESSION_REQUIRED');
    final response = _map(
      await _auth.authorizedRequest(
        'POST',
        '/v1/billing/verify',
        body: {
          'sku': sku,
          'token': token,
          'orderId': orderId,
          'idempotencyKey': idempotencyKey,
        },
      ),
    );
    await analytics.track(
      AnalyticsEvent.purchaseSucceeded,
      properties: {'sku': sku},
    );
    return PurchaseVerificationResult(
      entitled: response['entitled'] as bool? ?? true,
      expiresAt: response['expiresAt'] == null
          ? null
          : DateTime.parse(response['expiresAt']! as String),
      ledgerId: response['ledgerId']! as String,
    );
  }

  Future<void> consumeIfGranted(String token) async {
    try {
      await _channel.invokeMethod<void>('consume', {'token': token});
    } on Object {
      // Server already granted; consume failure is retried server-side.
    }
  }
}

class BillingException implements Exception {
  const BillingException(this.code);
  final String code;
}

Map<String, Object?> _map(Object? value) {
  if (value is! Map) throw const FormatException('INVALID_SERVER_RESPONSE');
  return (jsonDecode(jsonEncode(value)) as Map).cast<String, Object?>();
}

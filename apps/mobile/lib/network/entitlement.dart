import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/providers.dart';

class Entitlement {
  const Entitlement({required this.premium, this.expiresAt, this.ledgerId});

  final bool premium;
  final DateTime? expiresAt;
  final String? ledgerId;

  bool get isActive =>
      premium &&
      (expiresAt == null || expiresAt!.isAfter(DateTime.now().toUtc()));
}

final entitlementProvider = FutureProvider<Entitlement>((ref) async {
  final auth = ref.watch(authRepositoryProvider);
  if (auth == null) return const Entitlement(premium: false);
  final session = ref.watch(authSessionProvider).value;
  if (session == null) return const Entitlement(premium: false);
  try {
    final raw = await auth.authorizedRequest('GET', '/v1/billing/entitlement');
    final map = (raw as Map).cast<String, Object?>();
    final premium = map['premium'] as bool? ?? false;
    final expires = map['expiresAt'] as String?;
    return Entitlement(
      premium: premium,
      expiresAt: expires == null ? null : DateTime.parse(expires),
      ledgerId: map['ledgerId'] as String?,
    );
  } on Object {
    return const Entitlement(premium: false);
  }
});

extension EntitlementJson on Entitlement {
  Map<String, Object?> toJson() => {
    'premium': premium,
    'expiresAt': expiresAt?.toIso8601String(),
    'ledgerId': ledgerId,
  };

  static Entitlement fromJson(Map<String, Object?> json) => Entitlement(
    premium: json['premium'] as bool? ?? false,
    expiresAt: json['expiresAt'] == null
        ? null
        : DateTime.parse(json['expiresAt']! as String),
    ledgerId: json['ledgerId'] as String?,
  );
}

const entitlementCacheKey = 'entitlement_cache_v1';

Future<void> cacheEntitlement(Entitlement e, LocalRepository repo) async {
  await repo.setLocalSetting(entitlementCacheKey, jsonEncode(e.toJson()));
}

enum AnalyticsEvent {
  accountLogin,
  accountLogout,
  syncStarted,
  syncCompleted,
  syncConflict,
  exportRequested,
  deletionRequested,
  purchaseSucceeded,
  purchaseRestored,
}

abstract interface class Analytics {
  Future<void> track(
    AnalyticsEvent event, {
    Map<String, Object> properties = const {},
  });
}

class NoOpAnalytics implements Analytics {
  const NoOpAnalytics();

  static const _allowedProperties = {
    'operationCount',
    'changeCount',
    'conflictCount',
    'result',
  };

  @override
  Future<void> track(
    AnalyticsEvent event, {
    Map<String, Object> properties = const {},
  }) async {
    if (properties.keys.any((key) => !_allowedProperties.contains(key)) ||
        properties.values.any(
          (value) => value is! num && value is! bool && value is! String,
        ) ||
        properties.values.whereType<String>().any(
          (value) => !const {
            'success',
            'error',
            'offline',
            'conflict',
          }.contains(value),
        )) {
      throw ArgumentError('Analytics property is not allow-listed');
    }
  }
}

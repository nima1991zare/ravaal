import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/app.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/network/api_config.dart';
import 'package:ravaal/network/auth_repository.dart';
import 'package:ravaal/network/transport.dart';
import 'package:ravaal/providers.dart';

void main() {
  testWidgets('app is RTL, Material 3, and exposes the central add control', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();

      final directionality = tester.widget<Directionality>(
        find.byType(Directionality).first,
      );
      expect(directionality.textDirection, TextDirection.rtl);
      expect(
        Theme.of(tester.element(find.text('امروز').first)).useMaterial3,
        isTrue,
      );
      expect(find.text('افزودن'), findsOneWidget);

      await tester.tap(find.text('افزودن'));
      await tester.pumpAndSettle();
      expect(find.text('ثبت کار'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration?.labelText, 'عنوان کار');
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('persisted dark preference applies the dark semantic canvas', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    await repository.setSetting('theme_mode', 'dark');
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();

      final theme = Theme.of(tester.element(find.text('امروز').first));
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, RavaalTokens.charcoal);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('ambiguous quick add requires a choice and persists its draft', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('افزودن'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'جلسه شنبه');
      await tester.pump(const Duration(milliseconds: 450));
      var save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'ذخیره روی دستگاه'),
      );
      expect(save.onPressed, isNull);

      await tester.tap(find.text('فقط عنوان'));
      await tester.pump();
      save = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'ذخیره روی دستگاه'),
      );
      expect(save.onPressed, isNotNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await repository.getSetting('quick_add_draft'), 'جلسه شنبه');
      expect(await repository.outboxCount(), 0);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('overlong quick-add title shows an inline error', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('افزودن'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        List.filled(LocalRepository.taskTitleMaxLength + 1, 'الف').join(),
      );
      await tester.pump();
      expect(find.textContaining('عنوان حداکثر'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('calendar is a large-text-safe free seven-day agenda', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('تقویم'));
      await tester.pumpAndSettle();

      expect(find.text('برنامه هفت‌روزه'), findsOneWidget);
      // Time blocking and the month grid are premium-only, so the free build
      // never offers the planner view switcher.
      expect(find.text('نمای ماه'), findsNothing);
      expect(find.text('ماه'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('archive navigation works and unavailable surfaces are absent', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    final id = await repository.createTask(title: 'کار انجام‌شده');
    await repository.completeTask(id);
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('کارهای تکمیل‌شده'));
      await tester.pumpAndSettle();
      expect(find.text('کار انجام‌شده'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('من'));
      await tester.pumpAndSettle();
      // Local planning surfaces are always available; only the surfaces that
      // need a server — premium, account, sync — stay hidden without an API.
      expect(find.text('تمرکز'), findsOneWidget);
      expect(find.text('دسته‌بندی‌ها'), findsOneWidget);
      expect(find.text('پریمیوم'), findsNothing);
      expect(find.text('پشتیبان و همگام‌سازی'), findsNothing);
      expect(find.text('حساب و ورود'), findsNothing);
      expect(find.text('ورود و همگام‌سازی'), findsNothing);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('reduced-motion preference is applied through MediaQuery', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    await repository.setSetting('reduced_motion', 'true');
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(database)],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        MediaQuery.of(
          tester.element(find.text('امروز').first),
        ).disableAnimations,
        isTrue,
      );
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });

  testWidgets('account UI exists only when an HTTPS API base is configured', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    try {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(database),
            apiConfigProvider.overrideWithValue(
              ApiConfig.fromValues('https://api.test'),
            ),
            credentialStoreProvider.overrideWithValue(MemoryCredentialStore()),
            httpTransportProvider.overrideWithValue(_UnusedTransport()),
          ],
          child: const RavaalApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('من'));
      await tester.pumpAndSettle();

      expect(find.text('ورود و همگام‌سازی'), findsOneWidget);
      await tester.tap(find.text('ورود و همگام‌سازی'));
      await tester.pumpAndSettle();
      expect(find.text('ورود با شماره ایران'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await database.close();
      await tester.pump();
    }
  });
}

class _UnusedTransport implements HttpTransport {
  @override
  Future<TransportResponse> send(TransportRequest request) {
    throw StateError('Network should not be called while signed out');
  }
}

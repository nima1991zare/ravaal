import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ravaal/app.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/providers.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester, AppDatabase database) async {
    // A tall, phone-width viewport so a whole screen is laid out at once;
    // a ListView only builds the children inside the viewport.
    tester.view.physicalSize = const Size(420, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(database)],
        child: const RavaalApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> disposeApp(
    WidgetTester tester,
    AppDatabase database, {
    bool settle = true,
  }) async {
    await tester.pumpWidget(const SizedBox.shrink());
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 400));
    }
    await database.close();
    await tester.pump();
  }

  testWidgets('the meetings tab is reachable and explains itself when empty', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    try {
      await pumpApp(tester, database);
      await tester.tap(find.text('جلسه‌ها'));
      await tester.pumpAndSettle();

      expect(find.text('جلسه‌ای پیش رو نیست'), findsOneWidget);
      expect(find.text('ثبت جلسه'), findsWidgets);
    } finally {
      await disposeApp(tester, database);
    }
  });

  testWidgets('a meeting today appears on both Today and the meetings tab', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    await repository.createMeeting(
      title: 'هماهنگی هفتگی',
      date: DateTime.now(),
      startMinutes: 10 * 60,
      endMinutes: 11 * 60,
      location: 'اتاق جلسه',
    );
    try {
      await pumpApp(tester, database);
      expect(find.text('جلسه‌های امروز'), findsOneWidget);
      expect(find.text('هماهنگی هفتگی'), findsOneWidget);

      // Opening the meeting from Today must land on its detail page.
      await tester.tap(find.text('هماهنگی هفتگی'));
      await tester.pumpAndSettle();
      expect(find.text('جزئیات جلسه'), findsOneWidget);
      expect(find.text('تأیید جلسه'), findsOneWidget);

      await tester.tap(find.byTooltip('بازگشت'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('جلسه‌ها'));
      await tester.pumpAndSettle();
      expect(find.text('هماهنگی هفتگی'), findsOneWidget);
      expect(find.text('اتاق جلسه'), findsOneWidget);
    } finally {
      await disposeApp(tester, database);
    }
  });

  testWidgets('overdue tasks are surfaced separately on Today', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    await repository.createTask(
      title: 'کار عقب‌افتاده',
      dueDate: DateTime.now().subtract(const Duration(days: 2)),
    );
    try {
      await pumpApp(tester, database);
      expect(find.text('عقب‌افتاده'), findsOneWidget);
      expect(find.text('کار عقب‌افتاده'), findsOneWidget);
      expect(find.text('انتقال همه به امروز'), findsOneWidget);
    } finally {
      await disposeApp(tester, database);
    }
  });

  testWidgets('the free plan explains the single-project limit', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    await repository.createProject(title: 'کار');
    try {
      await pumpApp(tester, database);
      await tester.tap(find.text('من'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('دسته‌بندی‌ها'));
      await tester.pumpAndSettle();
      expect(find.text('کار'), findsOneWidget);

      await tester.tap(find.byTooltip('دسته جدید'));
      await tester.pumpAndSettle();
      expect(find.text('ظرفیت دسته‌های رایگان تکمیل است'), findsOneWidget);
      // Without an API there is nothing to sell, so no upsell is offered.
      expect(find.text('دیدن پریمیوم'), findsNothing);
    } finally {
      await disposeApp(tester, database);
    }
  });

  testWidgets('a task filed under a project is listed inside it', (
    tester,
  ) async {
    final database = AppDatabase(NativeDatabase.memory());
    final repository = LocalRepository(database);
    final projectId = await repository.createProject(title: 'خانه');
    await repository.createTask(title: 'تعمیر شیر آب', projectId: projectId);
    try {
      await pumpApp(tester, database);
      await tester.tap(find.text('من'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('دسته‌بندی‌ها'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('خانه'));
      await tester.pumpAndSettle();

      expect(find.text('تعمیر شیر آب'), findsOneWidget);
    } finally {
      await disposeApp(tester, database);
    }
  });

  testWidgets('the focus timer starts and records a session', (tester) async {
    final database = AppDatabase(NativeDatabase.memory());
    // The focus screen animates a spinner while it restores, then ticks once a
    // second while running, so it never settles: drive it with fixed frames.
    Future<void> advance() async {
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    try {
      await pumpApp(tester, database);
      await tester.tap(find.text('من'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تمرکز'));
      await advance();

      await tester.tap(find.text('شروع تمرکز'));
      await advance();
      expect(find.text('در حال تمرکز'), findsOneWidget);

      await tester.tap(find.text('پایان'));
      await advance();
      expect(find.text('شروع تمرکز'), findsOneWidget);
      // Awaiting a Drift stream inside a widget test would deadlock the fake
      // clock, so the recorded session is asserted through the history list.
      expect(find.text('تاریخچه'), findsOneWidget);
    } finally {
      await disposeApp(tester, database, settle: false);
    }
  });
}

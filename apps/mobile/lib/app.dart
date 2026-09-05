import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/routes.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/features/account/account_screen.dart';
import 'package:ravaal/features/calendar/calendar_screen.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/focus/focus_screen.dart';
import 'package:ravaal/features/habits/routines_screen.dart';
import 'package:ravaal/features/me/me_screen.dart';
import 'package:ravaal/features/meetings/meetings_screen.dart';
import 'package:ravaal/features/premium/paywall_screen.dart';
import 'package:ravaal/features/projects/projects_screen.dart';
import 'package:ravaal/features/review/review_screen.dart';
import 'package:ravaal/features/shell/app_shell.dart';
import 'package:ravaal/features/sync/conflicts_screen.dart';
import 'package:ravaal/features/tasks/search_screen.dart';
import 'package:ravaal/features/tasks/today_screen.dart';
import 'package:ravaal/providers.dart';

class RavaalApp extends ConsumerStatefulWidget {
  const RavaalApp({super.key});

  @override
  ConsumerState<RavaalApp> createState() => _RavaalAppState();
}

class _RavaalAppState extends ConsumerState<RavaalApp>
    with WidgetsBindingObserver {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final apiEnabled = ref.read(apiConfigProvider) != null;
    _router = GoRouter(
      initialLocation: '/today',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) =>
              AppShell(navigationShell: navigationShell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/today',
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: TodayScreen()),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/calendar',
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: CalendarScreen()),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/meetings',
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: MeetingsScreen()),
                  routes: [
                    GoRoute(
                      path: ':meetingId',
                      redirect: (context, state) =>
                          isValidEntityId(state.pathParameters['meetingId'])
                          ? null
                          : '/invalid-link',
                      builder: (context, state) => MeetingDetailScreen(
                        meetingId: state.pathParameters['meetingId']!,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/me',
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: MeScreen()),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/tasks/:taskId',
          redirect: (context, state) =>
              isValidEntityId(state.pathParameters['taskId'])
              ? null
              : '/invalid-link',
          builder: (context, state) =>
              TaskDetailScreen(taskId: state.pathParameters['taskId']!),
        ),
        GoRoute(
          path: '/habits/:habitId',
          redirect: (context, state) =>
              isValidEntityId(state.pathParameters['habitId'])
              ? null
              : '/invalid-link',
          builder: (context, state) =>
              HabitDetailScreen(habitId: state.pathParameters['habitId']!),
        ),
        GoRoute(path: '/trash', builder: (_, _) => const TrashScreen()),
        GoRoute(path: '/archive', builder: (_, _) => const ArchiveScreen()),
        GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
        GoRoute(path: '/review', builder: (_, _) => const ReviewScreen()),
        GoRoute(path: '/routines', builder: (_, _) => const RoutinesScreen()),
        GoRoute(
          path: '/focus',
          builder: (context, state) =>
              FocusScreen(taskId: state.uri.queryParameters['taskId']),
        ),
        GoRoute(
          path: '/projects',
          builder: (_, _) => const ProjectsScreen(),
          routes: [
            GoRoute(
              path: ':projectId',
              redirect: (context, state) =>
                  isValidEntityId(state.pathParameters['projectId'])
                  ? null
                  : '/invalid-link',
              builder: (context, state) => ProjectDetailScreen(
                projectId: state.pathParameters['projectId']!,
              ),
            ),
          ],
        ),
        if (apiEnabled)
          GoRoute(path: '/premium', builder: (_, _) => const PaywallScreen()),
        if (apiEnabled) ...[
          GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
          GoRoute(
            path: '/sync/conflicts',
            builder: (_, _) => const ConflictsScreen(),
          ),
          GoRoute(
            path: '/sync/conflicts/:conflictId',
            redirect: (context, state) =>
                isValidEntityId(state.pathParameters['conflictId'])
                ? null
                : '/invalid-link',
            builder: (context, state) => ConflictDetailScreen(
              conflictId: state.pathParameters['conflictId']!,
            ),
          ),
        ],
        GoRoute(
          path: '/invalid-link',
          builder: (context, state) => Scaffold(
            appBar: AppBar(title: const Text('نشانی نامعتبر')),
            body: EmptyState(
              title: 'این پیوند معتبر نیست',
              message: 'شناسه صفحه ناقص یا نامعتبر است.',
              actionLabel: 'رفتن به امروز',
              onAction: () => context.go('/today'),
            ),
          ),
        ),
      ],
      errorBuilder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('مسیر نامعتبر')),
        body: EmptyState(
          title: 'این صفحه پیدا نشد',
          message: 'نشانی بازشده در این نسخه پشتیبانی نمی‌شود.',
          actionLabel: 'رفتن به امروز',
          onAction: () => context.go('/today'),
        ),
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncForeground();
      unawaited(
        ref
            .read(reminderServiceProvider)
            .restorePendingReminders(ref.read(localRepositoryProvider)),
      );
    });
  }

  void _syncForeground() {
    final sync = ref.read(syncRepositoryProvider);
    if (sync != null) unawaited(sync.syncForeground());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _syncForeground();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<int>>(pendingSyncCountProvider, (previous, next) {
      final count = next.value ?? 0;
      if (count > 0 && count != previous?.value) _syncForeground();
    });
    final themeMode = ref.watch(themeModeProvider).value ?? ThemeMode.system;
    final reduceMotion = ref.watch(reducedMotionProvider).value ?? false;
    return MaterialApp.router(
      title: 'روال',
      debugShowCheckedModeBanner: false,
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ravaalTheme(Brightness.light),
      darkTheme: ravaalTheme(Brightness.dark),
      themeMode: themeMode,
      themeAnimationDuration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            disableAnimations: media.disableAnimations || reduceMotion,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      routerConfig: _router,
    );
  }
}

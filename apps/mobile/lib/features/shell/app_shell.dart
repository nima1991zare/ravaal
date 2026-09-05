import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/features/tasks/quick_add_sheet.dart';
import 'package:ravaal/providers.dart';

class AppShell extends ConsumerWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const _destinations = [
    (Icons.today_outlined, Icons.today_rounded, 'امروز'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'تقویم'),
    (Icons.add_circle_outline_rounded, Icons.add_circle_rounded, 'افزودن'),
    (Icons.groups_2_outlined, Icons.groups_2_rounded, 'جلسه‌ها'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'من'),
  ];

  int get _visibleIndex => navigationShell.currentIndex < 2
      ? navigationShell.currentIndex
      : navigationShell.currentIndex + 1;

  Future<void> _select(BuildContext context, WidgetRef ref, int index) async {
    if (index == 2) {
      final id = await showQuickAddSheet(
        context,
        ref.read(localRepositoryProvider),
      );
      if (id != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('کار روی دستگاه ذخیره شد.')),
        );
      }
      return;
    }
    final branch = index < 2 ? index : index - 1;
    navigationShell.goBranch(
      branch,
      initialLocation: branch == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 600) {
          return Scaffold(
            body: Row(
              textDirection: TextDirection.rtl,
              children: [
                NavigationRail(
                  selectedIndex: _visibleIndex,
                  labelType: NavigationRailLabelType.all,
                  onDestinationSelected: (index) =>
                      _select(context, ref, index),
                  destinations: [
                    for (final destination in _destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.$1),
                        selectedIcon: Icon(destination.$2),
                        label: Text(destination.$3),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }
        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _visibleIndex,
            onDestinationSelected: (index) => _select(context, ref, index),
            destinations: [
              for (final destination in _destinations)
                NavigationDestination(
                  icon: Icon(destination.$1),
                  selectedIcon: Icon(destination.$2),
                  label: destination.$3,
                  tooltip: destination.$3,
                ),
            ],
          ),
        );
      },
    );
  }
}

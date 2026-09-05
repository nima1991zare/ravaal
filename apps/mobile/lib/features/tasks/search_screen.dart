import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ravaal/core/persian.dart';
import 'package:ravaal/core/theme.dart';
import 'package:ravaal/data/app_database.dart';
import 'package:ravaal/features/common/states.dart';
import 'package:ravaal/features/common/widgets.dart';
import 'package:ravaal/features/tasks/task_tile.dart';
import 'package:ravaal/providers.dart';

/// Search across every task on the device, including completed ones.
///
/// Matching runs on the normalised title, so «ي/ی», «ك/ک» and Persian digits
/// all find the same records.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  var _term = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final digitStyle = ref.watch(digitStyleProvider).value ?? DigitStyle.persian;
    final results = _term.trim().isEmpty
        ? const AsyncValue<List<TaskRecord>>.data(<TaskRecord>[])
        : ref.watch(searchResultsProvider(_term.trim()));
    void back() => context.canPop() ? context.pop() : context.go('/today');
    return PopScope<void>(
      canPop: context.canPop(),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) context.go('/today');
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'بازگشت',
            onPressed: back,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
          title: const Text('جست‌وجو'),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(RavaalTokens.space16),
              child: TextField(
                controller: _controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _term = value),
                decoration: InputDecoration(
                  labelText: 'جست‌وجو در کارها',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _term.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'پاک‌کردن',
                          onPressed: () {
                            _controller.clear();
                            setState(() => _term = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            Expanded(
              child: results.when(
                loading: () => const LoadingState(),
                error: (_, _) => ErrorState(
                  onRetry: () =>
                      ref.invalidate(searchResultsProvider(_term.trim())),
                ),
                data: (items) {
                  if (_term.trim().isEmpty) {
                    return const EmptyState(
                      title: 'دنبال چه کاری می‌گردی؟',
                      message:
                          'بخشی از عنوان کار را بنویس؛ کارهای فعال و تکمیل‌شده هر دو جست‌وجو می‌شوند.',
                    );
                  }
                  if (items.isEmpty) {
                    return const EmptyState(
                      title: 'چیزی پیدا نشد',
                      message: 'عبارت دیگری را امتحان کن.',
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(
                      RavaalTokens.space16,
                      0,
                      RavaalTokens.space16,
                      RavaalTokens.space32,
                    ),
                    children: [
                      SectionHeader(
                        title: 'نتیجه‌ها',
                        icon: Icons.search_rounded,
                        count: items.length,
                        digitStyle: digitStyle,
                      ),
                      for (final task in items)
                        TaskTile(task: task, showDate: true),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

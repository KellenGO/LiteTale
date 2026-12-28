import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/history_cubit.dart';
import 'package:wild/pages/home/history_page.dart';
import 'package:wild/pages/local_epub_library_page.dart';
import 'package:wild/pages/search_page.dart';
import 'package:wild/services/epub/local_epub_library.dart';
import 'package:wild/sources/source_api.dart';
import 'package:wild/src/rust/api/wenku8.dart' as rust;
import 'package:wild/src/rust/frb_generated.dart';
import 'package:wild/src/rust/wenku8/models.dart' as models;
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/utils/history_timeline.dart';
import 'package:wild/widgets/platform_controls.dart';

class _MockHistoryApi extends Fake implements RustLibApi {
  _MockHistoryApi(this.items);
  final List<rust.ReadingHistory> items;

  @override
  Future<List<rust.ReadingHistory>> crateApiWenku8ListReadingHistory({
    required int offset,
    required int limit,
  }) async => items.skip(offset).take(limit).toList();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 12, 28, 15, 30);

  rust.ReadingHistory makeHistoryItem(String id, String name, DateTime at) =>
      rust.ReadingHistory(
        novelId: id,
        novelName: name,
        author: '作者',
        cover: '',
        volumeId: 'v1',
        volumeName: '第一卷',
        chapterId: 'c1',
        chapterTitle: '第一章',
        progressPage: 0,
        progress: 0,
        lastReadAt: at.millisecondsSinceEpoch,
      );

  setUpAll(() {
    RustLib.initMock(
      api: _MockHistoryApi([
        makeHistoryItem('1', '今日书', DateTime(2026, 12, 28, 15, 20)),
        makeHistoryItem('2', '昨日书', DateTime(2026, 12, 27, 21, 10)),
        makeHistoryItem('3', '本周书', DateTime(2026, 12, 24, 10, 0)),
        makeHistoryItem('4', '更早书', DateTime(2026, 10, 1, 9, 0)),
      ]),
    );
  });

  Widget wrap({
    required TargetPlatform platform,
    required Widget child,
    double textScale = 1.0,
  }) {
    final theme =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return MaterialApp(
      theme: theme,
      locale: AppStrings.simplified,
      supportedLocales: AppStrings.locales,
      localizationsDelegates: const [
        AppStrings.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, content) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: content ?? const SizedBox.shrink(),
        );
      },
      home: child,
    );
  }

  group('history_timeline helpers', () {
    test('buckets dates accurately across day and year boundaries', () {
      expect(
        historyRecencyBucket(DateTime(2026, 12, 28, 0, 1), fixedNow),
        HistoryRecencyBucket.today,
      );
      expect(
        historyRecencyBucket(DateTime(2026, 12, 27, 23, 59), fixedNow),
        HistoryRecencyBucket.yesterday,
      );
      expect(
        historyRecencyBucket(DateTime(2026, 12, 22, 12, 0), fixedNow),
        HistoryRecencyBucket.thisWeek,
      );
      expect(
        historyRecencyBucket(DateTime(2026, 12, 21, 23, 59), fixedNow),
        HistoryRecencyBucket.earlier,
      );
      expect(
        historyRecencyBucket(
          DateTime(2026, 12, 31, 23, 0),
          DateTime(2027, 1, 1, 0, 10),
        ),
        HistoryRecencyBucket.yesterday,
      );
    });

    test('groupHistoryByRecency groups contiguous items and preserves counts', () {
      final empty = groupHistoryByRecency<DateTime>(
        const [],
        timestampOf: (d) => d,
        now: fixedNow,
      );
      expect(empty, isEmpty);

      final items = [
        DateTime(2026, 12, 28, 15, 0),
        DateTime(2026, 12, 28, 9, 0),
        DateTime(2026, 12, 27, 20, 0),
        DateTime(2026, 12, 24, 18, 0),
        DateTime(2026, 11, 1, 10, 0),
      ];
      final grouped = groupHistoryByRecency(
        items,
        timestampOf: (d) => d,
        now: fixedNow,
      );
      final headers = grouped.whereType<HistoryTimelineHeader<DateTime>>().toList();
      expect(
        headers.map((h) => (h.bucket, h.count)).toList(),
        [
          (HistoryRecencyBucket.today, 2),
          (HistoryRecencyBucket.yesterday, 1),
          (HistoryRecencyBucket.thisWeek, 1),
          (HistoryRecencyBucket.earlier, 1),
        ],
      );
    });

    testWidgets('formatHistoryRelativeTime handles all time ranges', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(
        wrap(
          platform: TargetPlatform.android,
          child: Builder(
            builder: (context) {
              ctx = context;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2026, 12, 28, 15, 29, 30), now: fixedNow),
        '刚刚',
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2026, 12, 28, 15, 18), now: fixedNow),
        '12 分钟前',
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2026, 12, 28, 8, 5), now: fixedNow),
        '今天 08:05',
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2026, 12, 27, 21, 15), now: fixedNow),
        '昨天 21:15',
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2026, 10, 3, 14, 0), now: fixedNow),
        '10-03 14:00',
      );
      expect(
        formatHistoryRelativeTime(ctx, DateTime(2025, 10, 3, 14, 0), now: fixedNow),
        '2025-10-03 14:00',
      );
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform history search combines terms and preserves unfiltered records',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 844);
        addTearDown(tester.view.reset);
        final cubit = HistoryCubit();
        addTearDown(cubit.close);
        await cubit.load();
        final original = cubit.state;
        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: BlocProvider.value(
              value: cubit,
              child: HistoryPage(now: () => fixedNow),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final input = find.descendant(
          of: find.byKey(const ValueKey('history-search')),
          matching: find.byType(EditableText),
        );
        await tester.enterText(input, '  昨日  作者 第一卷 第一章 ');
        await tester.pumpAndSettle();
        expect(find.text('昨日书'), findsOneWidget);
        expect(find.text('今日书'), findsNothing);
        expect(find.byKey(const ValueKey('history-group-today')), findsNothing);
        expect(find.byKey(const ValueKey('history-group-yesterday')), findsOneWidget);
        if (platform == TargetPlatform.android) {
          expect(
            tester.widget<AppIconButton>(find.byWidgetPredicate(
              (w) => w is AppIconButton && w.tooltip == '清空历史',
            )).onPressed,
            isNull,
          );
        }
        final originalSource = historySelectedSource.value;
        addTearDown(() => historySelectedSource.value = originalSource);
        historySelectedSource.value = trySourceOf('1')!.name;
        await tester.pumpAndSettle();
        expect(find.text('昨日书'), findsOneWidget);
        await tester.enterText(input, '没有这本书');
        await tester.pumpAndSettle();
        expect(find.text('没有匹配的阅读记录'), findsOneWidget);
        await tester.tap(find.byWidgetPredicate(
          (w) => w is AppIconButton && w.tooltip == '清除搜索',
        ));
        await tester.pumpAndSettle();
        expect(find.text('今日书'), findsOneWidget);
        expect(find.text('昨日书'), findsOneWidget);
        expect(cubit.state, same(original));
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform HistoryPage renders recency group headers and relative times cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = HistoryCubit();
        addTearDown(cubit.close);
        await cubit.load();

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: BlocProvider.value(
              value: cubit,
              child: HistoryPage(now: () => fixedNow),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('history-group-today')), findsOneWidget);
        expect(find.textContaining('10 分钟前'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('history-group-yesterday')),
          findsOneWidget,
        );
        expect(find.textContaining('昨天 21:10'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('history-group-earlier')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.byKey(const ValueKey('history-group-thisWeek')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('history-group-earlier')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform SearchPage shows recent header, clear button on both platforms, and result summary',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        var searchCalls = 0;
        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: SearchPage(
              historyLoader:
                  () async => const [
                    SearchHistory(
                      searchType: 'articlename',
                      searchKey: '魔女之旅',
                      searchTime: 1,
                    ),
                    SearchHistory(
                      searchType: 'author',
                      searchKey: '白石定规',
                      searchTime: 2,
                    ),
                  ],
              searcher: ({
                required searchType,
                required searchKey,
                required page,
              }) async {
                searchCalls++;
                return const PageStatsNovelCover(
                  currentPage: 1,
                  maxPage: 3,
                  records: [
                    models.NovelCover(
                      aid: '1',
                      title: '魔女之旅',
                      img: '',
                      detailUrl: '',
                    ),
                  ],
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('search-history-header')),
          findsOneWidget,
        );
        expect(find.text('最近搜索'), findsOneWidget);
        expect(find.text('魔女之旅'), findsOneWidget);

        await tester.enterText(find.byType(EditableText), '魔女');
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);

        await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('search-results-summary')),
          findsOneWidget,
        );
        expect(find.text('已找到 1 本 · 第 1/3 页'), findsOneWidget);
        expect(searchCalls, 1);

        // Pull-to-refresh triggers a fresh search call.
        final indicator = tester.widget<RefreshIndicator>(
          find.byType(RefreshIndicator),
        );
        await indicator.onRefresh();
        await tester.pumpAndSettle();
        expect(searchCalls, 2);

        // Clear restores recent searches header.
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('search-history-header')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'iOS LocalEpubLibraryPage renders contextual AppEmptyState in English at 320px @ 1.6x',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: const [
            AppStrings.simplified,
            AppStrings.traditional,
            Locale('en'),
          ],
          localizationsDelegates: const [
            AppStrings.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: iosGlassTheme(Brightness.light),
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            );
          },
          home: LocalEpubLibraryPage(
            library: LocalEpubLibrary(useIsolates: false),
            startInComics: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('No local comics yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

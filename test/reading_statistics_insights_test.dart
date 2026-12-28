import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'package:wild/settings/reading_statistics_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 11, 26, 18, 30);

  Future<ReadingStatisticsCubit> buildCubit(
    List<Map<String, Object?>> events, {
    DateTime? now,
  }) async {
    final payload = jsonEncode({'version': 1, 'events': events});
    final cubit = ReadingStatisticsCubit(
      read: () async => payload,
      write: (_) async {},
      clock: () => now ?? fixedNow,
    );
    await cubit.initialize();
    return cubit;
  }

  List<Map<String, Object?>> sampleEvents() => [
    // Today (11/26): 1h book A at 10:00, 30m book B at 20:00
    {
      'id': 's1:session',
      'sessionId': 's1',
      'bookId': 'bili:101',
      'source': 'bili',
      'title': '电波女与青春男',
      'kind': 'session',
      'occurredAt': '2026-11-26T10:05:00',
      'seconds': 0,
    },
    {
      'id': 's1:20261126:10',
      'sessionId': 's1',
      'bookId': 'bili:101',
      'source': 'bili',
      'title': '电波女与青春男',
      'kind': 'duration',
      'occurredAt': '2026-11-26T10:00:00',
      'seconds': 3600,
    },
    {
      'id': 's2:session',
      'sessionId': 's2',
      'bookId': '1234',
      'source': 'wenku8',
      'title': '冰菓',
      'kind': 'session',
      'occurredAt': '2026-11-26T20:10:00',
      'seconds': 0,
    },
    {
      'id': 's2:20261126:20',
      'sessionId': 's2',
      'bookId': '1234',
      'source': 'wenku8',
      'title': '冰菓',
      'kind': 'duration',
      'occurredAt': '2026-11-26T20:00:00',
      'seconds': 1800,
    },
    // Yesterday (11/25): 20m book B at 21:00
    {
      'id': 's3:session',
      'sessionId': 's3',
      'bookId': '1234',
      'source': 'wenku8',
      'title': '冰菓',
      'kind': 'session',
      'occurredAt': '2026-11-25T21:00:00',
      'seconds': 0,
    },
    {
      'id': 's3:20261125:21',
      'sessionId': 's3',
      'bookId': '1234',
      'source': 'wenku8',
      'title': '冰菓',
      'kind': 'duration',
      'occurredAt': '2026-11-25T21:00:00',
      'seconds': 1200,
    },
    // Earlier 3-day run (11/20, 11/21, 11/22): 10m each
    for (final day in [20, 21, 22]) ...[
      {
        'id': 'r$day:session',
        'sessionId': 'r$day',
        'bookId': 'bili:101',
        'source': 'bili',
        'title': '电波女与青春男',
        'kind': 'session',
        'occurredAt': '2026-11-${day}T09:00:00',
        'seconds': 0,
      },
      {
        'id': 'r$day:202611$day:09',
        'sessionId': 'r$day',
        'bookId': 'bili:101',
        'source': 'bili',
        'title': '电波女与青春男',
        'kind': 'duration',
        'occurredAt': '2026-11-${day}T09:00:00',
        'seconds': 600,
      },
    ],
  ];

  Widget wrap({
    required TargetPlatform platform,
    required ReadingStatisticsCubit cubit,
    required Widget child,
    double textScale = 1.0,
  }) {
    final theme =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return BlocProvider.value(
      value: cubit,
      child: MaterialApp(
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
      ),
    );
  }

  group('ReadingStatisticsSnapshot insights', () {
    test('yesterday follows the local calendar across DST and year boundaries', () async {
      for (final date in ['2026-03-08', '2026-11-01', '2025-12-31']) {
        final day = DateTime.parse(date);
        final today = DateTime(day.year, day.month, day.day + 1);
        final cubit = await buildCubit([
          {
            ...sampleEvents()[1],
            'id': 's1:${date.replaceAll('-', '')}:10',
            'occurredAt': '${date}T10:00:00',
          },
        ], now: today);
        addTearDown(cubit.close);
        expect(cubit.snapshot().currentStreak(today), 1, reason: date);
      }
    });

    test('empty snapshot returns zero streaks, null peak, and empty ranking', () async {
      final cubit = await buildCubit(const []);
      addTearDown(cubit.close);
      final snap = cubit.snapshot();
      expect(snap.currentStreak(fixedNow), 0);
      expect(snap.longestStreak, 0);
      expect(snap.averageDailySeconds, 0);
      expect(snap.peakHourForDay(fixedNow), isNull);
      expect(snap.rankedBooks, isEmpty);
    });

    test('computes currentStreak, yesterday-only streak, longestStreak, peakHour, and rankedBooks', () async {
      final cubit = await buildCubit(sampleEvents());
      addTearDown(cubit.close);
      final snap = cubit.snapshot();
      expect(snap.currentStreak(fixedNow), 2);
      expect(snap.currentStreak(DateTime(2026, 11, 27)), 2); // yesterday-only still active
      expect(snap.currentStreak(DateTime(2026, 11, 28)), 0); // broken streak
      expect(snap.longestStreak, 3); // 11/20..11/22
      expect(snap.activeDays, 5);
      expect(snap.averageDailySeconds, ((3600 + 1800 + 1200 + 1800) / 5).round());
      expect(snap.peakHourForDay(fixedNow), 10);
      expect(snap.rankedBooks.map((e) => e.key).toList(), ['bili:101', '1234']);
      expect(snap.rankedBooks.first.value, 5400);
      expect(snap.rankedBooks.last.value, 3000);
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform day stepper, today pill, and interactive hourly readout work cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = await buildCubit(sampleEvents());
        addTearDown(cubit.close);

        await tester.pumpWidget(
          wrap(
            platform: platform,
            cubit: cubit,
            child: const ReadingStatisticsPage(),
          ),
        );
        await tester.pumpAndSettle();

        // Today: no "回到今天" pill, next button disabled.
        expect(find.byKey(const ValueKey('statistics-day-today')), findsNothing);
        expect(find.text('今天 · 11月26日'), findsNWidgets(2));
        expect(
          find.byKey(const ValueKey('statistics-hourly-readout')),
          findsOneWidget,
        );
        expect(find.textContaining('峰值 10:00–11:00'), findsOneWidget);

        // Tap hour 20 bar (20:00–21:00, 30m) and verify toggle off on second tap.
        final hourlySurface = find.byKey(
          const ValueKey('statistics-hourly-surface'),
        );
        await tester.ensureVisible(hourlySurface);
        await tester.pumpAndSettle();
        final hourlyRect = tester.getRect(hourlySurface);
        final usable = hourlyRect.width - 12;
        final tapX = hourlyRect.left + 6 + (20.5 / 24) * usable;
        final tapY = hourlyRect.center.dy;
        await tester.tapAt(Offset(tapX, tapY));
        await tester.pumpAndSettle();
        expect(find.text('20:00–21:00 · 30 分钟'), findsOneWidget);
        await tester.tapAt(Offset(tapX, tapY));
        await tester.pumpAndSettle();
        expect(find.textContaining('峰值 10:00–11:00'), findsOneWidget);

        // Step to previous day -> shows "昨天 · 11月25日" and "回到今天".
        final prevBtn = find.byKey(const ValueKey('statistics-day-prev'));
        await tester.ensureVisible(prevBtn);
        await tester.pumpAndSettle();
        await tester.tap(prevBtn);
        await tester.pumpAndSettle();
        expect(find.text('昨天 · 11月25日'), findsNWidgets(2));
        expect(find.byKey(const ValueKey('statistics-day-today')), findsOneWidget);

        // Step back via "回到今天".
        await tester.tap(find.byKey(const ValueKey('statistics-day-today')));
        await tester.pumpAndSettle();
        expect(find.text('今天 · 11月26日'), findsNWidgets(2));
        expect(find.byKey(const ValueKey('statistics-day-today')), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform detail page renders rhythm metrics, top books leaderboard, and stacked breakdown',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = await buildCubit(sampleEvents());
        addTearDown(cubit.close);

        await tester.pumpWidget(
          wrap(
            platform: platform,
            cubit: cubit,
            child: ReadingStatisticsDetailPage(date: fixedNow),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll the 7-day stacked chart to reveal today (rightmost bar) and tap it.
        final chartFinder = find.byWidgetPredicate(
          (w) =>
              w is CustomPaint &&
              w.painter.runtimeType.toString() == '_StackedPainter',
        );
        await tester.ensureVisible(chartFinder);
        await tester.pumpAndSettle();
        final chartScroll = find
            .ancestor(
              of: chartFinder,
              matching: find.byType(SingleChildScrollView),
            )
            .first;
        await tester.drag(chartScroll, const Offset(-200, 0));
        await tester.pumpAndSettle();
        final visibleRect = tester.getRect(chartScroll);
        await tester.tapAt(
          Offset(visibleRect.right - 20, visibleRect.center.dy),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('statistics-stacked-breakdown')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('statistics-rhythm-metrics')),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('当前连续'), findsOneWidget);
        expect(find.text('最长连续'), findsOneWidget);
        expect(find.text('日均阅读'), findsOneWidget);
        expect(find.text('2 天'), findsOneWidget);
        expect(find.text('3 天'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('statistics-top-books-card')),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('书籍时长排行'), findsOneWidget);
        expect(find.text('电波女与青春男'), findsWidgets);
        expect(find.text('冰菓'), findsWidgets);
        expect(tester.takeException(), isNull);

        // Narrow 320px @ 1.7x textScale has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            cubit: cubit,
            textScale: 1.7,
            child: ReadingStatisticsDetailPage(date: fixedNow),
          ),
        );
        await tester.pumpAndSettle();
        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'package:wild/settings/reading_statistics_page.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

Future<ReadingStatisticsCubit> sample() async {
  final cubit = ReadingStatisticsCubit(
    read: () async => '',
    write: (_) async {},
    clock: () => DateTime(2026, 2, 2),
  );
  final first = await cubit.startSession(
    '1',
    '雪线',
    at: DateTime(2025, 12, 31, 23, 55),
  );
  await cubit.endSession(first, at: DateTime(2026, 1, 1, 0, 15));
  final second = await cubit.startSession(
    'bili:2',
    '海岸',
    at: DateTime(2026, 2, 1, 10),
  );
  await cubit.endSession(second, at: DateTime(2026, 2, 1, 11, 20));
  final leap = await cubit.startSession(
    '3',
    '冬日',
    at: DateTime(2024, 2, 28, 23, 30),
  );
  await cubit.endSession(leap, at: DateTime(2024, 2, 29, 0, 30));
  return cubit;
}

void main() {
  test(
    'calendar periods split cross-year time and keep leap days and source scope',
    () async {
      final cubit = await sample();
      addTearDown(cubit.close);
      final snapshot = cubit.snapshot();
      final jan = snapshot.calendarPeriod(2026, month: 1);
      expect(jan.totalSeconds, 900);
      expect(jan.sessionCount, 0);
      expect(jan.titlesByBook['1'], '雪线');
      expect(snapshot.calendarPeriod(2025).totalSeconds, 300);
      final leap = snapshot.calendarPeriod(2024);
      expect(leap.secondsForDay(DateTime(2024, 2, 29)), 1800);
      expect(leap.busiestDay, DateTime(2024, 2, 28));
      expect(leap.longestStreak, 2);
      expect(snapshot.calendarPeriod(2026).totalSeconds, 5700);
      expect(snapshot.calendarPeriod(2026, month: 3).busiestDay, isNull);
      expect(
        cubit.snapshot(source: SourceId.bili).calendarPeriod(2026).totalSeconds,
        4800,
      );
      expect(snapshot.totalSeconds, 9600);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform opens an active month, copies its recap and changes years',
      (tester) async {
        final cubit = await sample();
        addTearDown(cubit.close);
        String? copied;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'];
          }
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 780);
        addTearDown(tester.view.reset);
        final apple = platform == TargetPlatform.iOS;
        await tester.pumpWidget(
          BlocProvider.value(
            value: cubit,
            child: MaterialApp(
              locale: apple ? AppStrings.english : AppStrings.simplified,
              supportedLocales: AppStrings.locales,
              localizationsDelegates: const [
                AppStrings.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme:
                  apple
                      ? iosGlassTheme(Brightness.dark)
                      : materialYouTheme(Brightness.light),
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(1.5)),
                    child: child!,
                  ),
              home: const ReadingStatisticsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> tapKey(String key) async {
          final target = find.byKey(ValueKey(key));
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        await tapKey('statistics-review');
        expect(find.text('2026'), findsOneWidget);
        expect(find.text(apple ? '1 hr 35 min' : '1 小时 35 分钟'), findsOneWidget);
        expect(
          tester
              .widget<InkWell>(find.byKey(const ValueKey('review-month-3')))
              .onTap,
          isNull,
        );
        await tapKey('review-month-1');
        expect(find.text('雪线'), findsOneWidget);
        expect(find.text('海岸'), findsNothing);
        expect(copied, isNull);
        await tapKey('review-copy');
        expect(copied, contains('雪线'));
        expect(copied, isNot(contains('海岸')));
        expect(copied, contains(apple ? '15 min' : '15 分钟'));
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tapKey('review-year');
        await tester.tap(find.text('2024'));
        await tester.pumpAndSettle();
        expect(find.text('冬日'), findsOneWidget);
        expect(find.text('海岸'), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

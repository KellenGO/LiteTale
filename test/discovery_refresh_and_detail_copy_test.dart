import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/index_page.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/src/rust/api/wenku8.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/book_details_view.dart';

Widget _wrap(
  Widget child, {
  Locale locale = AppStrings.simplified,
  ThemeData? theme,
  double textScale = 1.0,
}) => MaterialApp(
  locale: locale,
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
  theme: theme ?? materialYouTheme(Brightness.light),
  builder:
      (context, body) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: body!,
      ),
  home: child,
);

void main() {
  group('Wenku8 ToplistPage & ArticlelistPage pull-to-refresh', () {
    testWidgets('ToplistPage empty state supports pull-to-refresh', (
      tester,
    ) async {
      final prev = activeSource.value;
      activeSource.value = SourceId.wenku8;
      addTearDown(() => activeSource.value = prev);

      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ToplistPage(
              preferenceLoader: (_) async => 'lastupdate',
              pageLoader: ({required sort, required page}) async {
                calls++;
                return const PageStatsNovelCover(
                  currentPage: 1,
                  maxPage: 1,
                  records: [],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('暂无排行书目'), findsOneWidget);

      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ArticlelistPage empty state supports pull-to-refresh', (
      tester,
    ) async {
      final prev = activeSource.value;
      activeSource.value = SourceId.wenku8;
      addTearDown(() => activeSource.value = prev);

      var calls = 0;
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ArticlelistPage(
              pageLoader: ({required fullflag, required page}) async {
                calls++;
                return const PageStatsNovelCover(
                  currentPage: 1,
                  maxPage: 1,
                  records: [],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('暂无完结书目'), findsOneWidget);

      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('BookDetailsView long-press copy title & iOS metadata l10n', () {
    testWidgets(
      'long-press copies title to clipboard and localizes Animated / Updated in English',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copied = args['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        const info = NovelInfo(
          title: 'Overnight Craft Story',
          author: 'Kellen',
          imgUrl: '',
          status: 'Serializing',
          finUpdate: '2026-12-28',
          introduce: 'A calm reading story.',
          tags: [],
          heat: '100',
          trending: '10',
          isAnimated: true,
        );

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: BookDetailsView(
                info: info,
                volumes: const [],
                source: SourceId.wenku8,
                onRead: (_) {},
              ),
            ),
            locale: const Locale('en'),
            theme: iosGlassTheme(Brightness.light),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Anime adaptation'), findsOneWidget);
        expect(find.textContaining('Updated 2026-12-28'), findsOneWidget);

        await tester.longPress(find.text('Overnight Craft Story'));
        await tester.pumpAndSettle();
        expect(copied, 'Overnight Craft Story');
        expect(find.text('Title copied'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/models/source_comment.dart';
import 'package:wild/pages/home/category_page.dart';
import 'package:wild/pages/novel/reviews_page.dart';
import 'package:wild/src/rust/api/wenku8.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/reader_chapter_sheet.dart';

Widget _wrapApp(
  Widget child, {
  Locale locale = AppStrings.simplified,
  ThemeData? theme,
  double textScale = 1.0,
}) {
  return MaterialApp(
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
}

void main() {
  group('ReaderChapterPanel quick controls', () {
    final volumes = [
      Volume(
        id: 'v1',
        title: '第一卷 启程',
        chapters: [
          for (var i = 1; i <= 15; i++)
            Chapter(aid: 'bili:1', cid: '1-$i', title: '第$i章 序幕', url: ''),
        ],
      ),
      Volume(
        id: 'v2',
        title: '第二卷 归途',
        chapters: [
          for (var i = 1; i <= 15; i++)
            Chapter(aid: 'bili:1', cid: '2-$i', title: '第$i章 远行', url: ''),
        ],
      ),
    ];

    testWidgets(
      'supports search filtering, empty state reset, reverse order, and locate current chapter',
      (tester) async {
        tester.view.physicalSize = const Size(390, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final controller = ScrollController();
        addTearDown(controller.dispose);
        Chapter? selected;

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: ReaderChapterPanel(
                volumes: volumes,
                currentAid: 'bili:1',
                currentCid: '2-14',
                scrollController: controller,
                onSelect: (c) => selected = c,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Search narrows to matching chapter title.
        await tester.enterText(
          find.byKey(const ValueKey('reader-chapter-search')),
          '第3章 远行',
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('第3章 远行'),
          ),
          findsOneWidget,
        );
        expect(find.text('第二卷 归途'), findsOneWidget);
        expect(find.text('第一卷 启程'), findsNothing);

        // Locate current chapter clears search and scrolls to current chapter.
        await tester.tap(find.byKey(const ValueKey('reader-chapter-locate')));
        await tester.pumpAndSettle();
        expect(find.text('第14章 远行'), findsOneWidget);
        expect(find.text('第15章 远行'), findsOneWidget);

        // Search with no matches shows empty state and reset restores list.
        await tester.enterText(
          find.byKey(const ValueKey('reader-chapter-search')),
          '不存在的章节XYZ',
        );
        await tester.pumpAndSettle();
        expect(find.text('未找到匹配章节'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('reader-chapter-search-reset')),
        );
        await tester.pumpAndSettle();
        expect(find.text('未找到匹配章节'), findsNothing);

        // Reverse order puts v2 / chapter 15 before v1 / chapter 1.
        await tester.tap(find.byKey(const ValueKey('reader-chapter-reverse')));
        await tester.pumpAndSettle();
        controller.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.text('第二卷 归途'), findsOneWidget);
        expect(find.text('第15章 远行'), findsOneWidget);

        await tester.tap(find.text('第15章 远行'));
        expect(selected?.cid, '2-15');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('fits narrow 320px viewport at 1.6x text scale without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final controller = ScrollController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: ReaderChapterPanel(
              volumes: volumes,
              currentAid: 'bili:1',
              currentCid: '1-1',
              scrollController: controller,
              onSelect: (_) {},
            ),
          ),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('ReviewsPage copy action & localization', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform copies comment title+body, hides copy on spoilers, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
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

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrapApp(
              ReviewsPage(
                aid: 'bili:88',
                title: '测试书',
                loader:
                    (
                      _, {
                      int page = 1,
                      CommentFeed feed = CommentFeed.comments,
                      String? threadId,
                      bool refresh = false,
                    }) async => const SourceCommentPage(
                      page: 1,
                      items: [
                        SourceComment(
                          id: 'c1',
                          author: '读者甲',
                          title: '评论标题',
                          content: '评论正文内容',
                        ),
                        SourceComment(
                          id: 'c2',
                          author: '读者乙',
                          content: '隐藏的剧透',
                          spoiler: true,
                        ),
                      ],
                    ),
              ),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const ValueKey('comment-copy-c1')), findsOneWidget);
          expect(find.byKey(const ValueKey('comment-copy-c2')), findsNothing);

          await tester.tap(find.byKey(const ValueKey('comment-copy-c1')));
          await tester.pumpAndSettle();
          expect(copied, '评论标题\n评论正文内容');
          expect(find.text('已复制评论'), findsOneWidget);

          await tester.tap(find.text('含剧透，点击查看'));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('comment-copy-c2')), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );

      testWidgets(
        '$platform localizes reply, expand, and anonymous strings in English',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          await tester.pumpWidget(
            _wrapApp(
              ReviewsPage(
                aid: 'bili:88',
                title: 'Test Book',
                loader:
                    (
                      _, {
                      int page = 1,
                      CommentFeed feed = CommentFeed.comments,
                      String? threadId,
                      bool refresh = false,
                    }) async => SourceCommentPage(
                      page: 1,
                      items: [
                        SourceComment(
                          id: 'en1',
                          author: '',
                          content: 'Long text ' * 60,
                          replyCount: 3,
                          canOpenThread: true,
                          replies: const [
                            SourceComment(
                              id: 'en1-r1',
                              author: '',
                              content: 'Nested reply',
                            ),
                          ],
                        ),
                      ],
                    ),
              ),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('Anonymous'), findsOneWidget);
          expect(find.text('Read more'), findsOneWidget);
          if (platform == TargetPlatform.iOS) {
            expect(find.text('View replies (1)'), findsOneWidget);
            expect(find.text('3 replies'), findsOneWidget);
          } else {
            expect(find.text('View replies / quotes (1)'), findsOneWidget);
            expect(find.text('View replies (3)'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });

  group('CategoryPage pull-to-refresh & iOS l10n', () {
    testWidgets('supports pull-to-refresh on loaded empty category state', (
      tester,
    ) async {
      var loads = 0;
      await tester.pumpWidget(
        _wrapApp(
          Scaffold(
            body: CategoryPage(
              initialTag: '校园',
              tagsLoader:
                  () async => const [
                    TagGroup(title: '分类', tags: ['校园']),
                  ],
              pageLoader: ({
                required tag,
                required v,
                required pageNumber,
              }) async {
                loads++;
                return const PageStatsNovelCover(
                  currentPage: 1,
                  maxPage: 1,
                  records: [],
                );
              },
              preferenceLoader: (_) async => '',
              preferenceSaver: (_, __) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(loads, 1);

      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'localizes iOS view mode labels in English',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        await tester.pumpWidget(
          _wrapApp(
            Scaffold(
              body: CategoryPage(
                initialTag: 'Campus',
                tagsLoader:
                    () async => const [
                      TagGroup(title: 'Tags', tags: ['Campus']),
                    ],
                pageLoader: ({
                  required tag,
                  required v,
                  required pageNumber,
                }) async => const PageStatsNovelCover(
                  currentPage: 1,
                  maxPage: 1,
                  records: [],
                ),
                preferenceLoader: (_) async => '',
                preferenceSaver: (_, __) async {},
              ),
            ),
            locale: const Locale('en'),
            theme: iosGlassTheme(Brightness.light),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Updates'), findsOneWidget);
        expect(find.text('Popular'), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Anime'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });
}

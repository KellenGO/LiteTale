import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/cubits/comics/comic_comments_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/source_settings_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/comics/comic_chapter_comments.dart';
import 'package:wild/widgets/comics/comic_reader_menus.dart';

class _FakeCommentsCubit extends Cubit<ComicCommentsState>
    implements ComicCommentsCubit {
  _FakeCommentsCubit(super.initialState);

  @override
  String get chapterId => 'ch1';

  @override
  String get comicId => 'comic1';

  @override
  Future<void> load({bool refresh = false}) async {}

  @override
  ComicRepository get repository => throw UnimplementedError();
}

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
  group('CacheSettingsPage storage overview', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform renders overview bar, localizes in English, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrap(
              const CacheSettingsPage(),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('cache-storage-overview')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('cache-storage-bar')),
            findsOneWidget,
          );
          expect(find.text('Cache used'), findsOneWidget);
          expect(find.textContaining('Details '), findsOneWidget);
          expect(find.textContaining('Text '), findsOneWidget);
          expect(find.textContaining('Images '), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });

  group('ComicChapterPickerSheet quick controls', () {
    final chapters = List.generate(
      30,
      (i) => ComicChapter(
        site: ComicSite.copy,
        comicId: 'book',
        id: 'c$i',
        groupId: 'main',
        index: i,
        name: '第 $i 话 冒险',
      ),
    );

    testWidgets(
      'supports search filtering, empty state reset, locate current, and reverse order',
      (tester) async {
        tester.view.physicalSize = const Size(390, 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        ComicChapter? picked;
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => TextButton(
                      onPressed: () async {
                        picked = await showComicChapterPickerSheet(
                          context,
                          chapters: chapters,
                          currentChapterId: 'c25',
                          reverseOrder: false,
                        );
                      },
                      child: const Text('open'),
                    ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        // Search filters down to one chapter.
        await tester.enterText(
          find.byKey(const ValueKey('comic-reader-chapter-search')),
          '第 4 话',
        );
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(ListTile),
            matching: find.text('第 4 话 冒险'),
          ),
          findsOneWidget,
        );

        // Locate clears filter and jumps to current chapter c25.
        await tester.tap(
          find.byKey(const ValueKey('comic-reader-chapter-locate')),
        );
        await tester.pumpAndSettle();
        expect(find.text('第 25 话 冒险'), findsOneWidget);

        // Empty search shows empty state and reset button restores list.
        await tester.enterText(
          find.byKey(const ValueKey('comic-reader-chapter-search')),
          '不存在XYZ',
        );
        await tester.pumpAndSettle();
        expect(find.text('未找到匹配章节'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('comic-reader-chapter-search-reset')),
        );
        await tester.pumpAndSettle();
        expect(find.text('未找到匹配章节'), findsNothing);

        // Reverse puts c29 at top.
        await tester.tap(
          find.byKey(const ValueKey('comic-reader-chapter-reverse')),
        );
        await tester.pumpAndSettle();
        final list = tester.widget<ListView>(find.byType(ListView));
        list.controller!.jumpTo(0);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('comic-reader-chapter-0')));
        await tester.pumpAndSettle();
        expect(picked?.id, 'c29');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('fits narrow 320px viewport at 1.6x text scale', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed:
                        () => showComicChapterPickerSheet(
                          context,
                          chapters: chapters,
                          currentChapterId: 'c1',
                          reverseOrder: false,
                        ),
                    child: const Text('open'),
                  ),
            ),
          ),
          textScale: 1.6,
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('ComicChapterCommentsPanel copy action & layout', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform copies comment text and fits 320px @ 1.6x without overflow',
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

          tester.view.physicalSize = const Size(320, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final cubit = _FakeCommentsCubit(
            const ComicCommentsState(
              total: 1,
              items: [
                ComicChapterComment(
                  id: 'k1',
                  userName: '非常长的漫画读者昵称用来测试窄屏换行与截断',
                  createdAt: '2026-12-28 01:30',
                  text: '这一话分镜真棒！',
                ),
              ],
            ),
          );
          addTearDown(cubit.close);

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: ComicChapterCommentsPanel(
                  cubit: cubit,
                  chapterName: '第 1 话',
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

          expect(
            find.byKey(const ValueKey('comic-comment-copy-k1')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('comic-comment-copy-k1')));
          await tester.pumpAndSettle();
          expect(copied, '这一话分镜真棒！');
          expect(find.text('已复制评论'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

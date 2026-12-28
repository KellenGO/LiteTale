import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_marks_panel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const book = 'lns:studio';
  const ch1 = ReaderMarkLocation((aid: book, cid: '1'), '序章', ReaderMarkAxis.text, 0);
  const ch2 = ReaderMarkLocation((aid: book, cid: '2'), '雨夜', ReaderMarkAxis.text, 10);

  group('formatMarksAsMarkdown', () {
    test('formats highlights with/without notes, bookmarks, and encoded quotes', () {
      final marks = [
        ReaderMark(
          id: 'h1',
          location: ch1,
          createdAt: DateTime(2026),
          quote: '星光落进掌心。',
          note: '很温柔的意象',
          color: ReaderMarkColor.yellow,
          pageNumber: 3,
        ),
        ReaderMark(
          id: 'h2',
          location: ch2,
          createdAt: DateTime(2026),
          quote: 'encoded',
          color: ReaderMarkColor.blue,
          encodedQuote: true,
        ),
        ReaderMark(
          id: 'b1',
          location: ch2,
          createdAt: DateTime(2026),
          quote: '屋檐上的雨声渐密。',
          pageNumber: 8,
        ),
      ];
      final md = formatMarksAsMarkdown(marks);
      expect(md, contains('> 星光落进掌心。\n很温柔的意象\n— 序章 · 第 3 页'));
      expect(md, contains('> 原文选区\n— 雨夜'));
      expect(md, contains('- 雨夜 · 第 8 页\n  > 屋檐上的雨声渐密。'));
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform marks studio filters by color/notes, searches, exports markdown, and stays responsive',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        String? copiedText;
        var rejectCopy = false;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            if (rejectCopy) throw PlatformException(code: 'clipboard_unavailable');
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );

        final db = <String, String>{};
        final store = ReaderMarkStore(
          read: (key) async => db[key] ?? '',
          write: (key, value) async => db[key] = value,
        );
        addTearDown(store.dispose);

        await store.saveHighlight(
          book,
          ch1,
          quote: '第一句黄色高亮',
          note: '值得记住',
          color: ReaderMarkColor.yellow,
          pageNumber: 1,
        );
        await store.saveHighlight(
          book,
          ch1.at(20),
          quote: '第二句绿色高亮',
          color: ReaderMarkColor.green,
          pageNumber: 2,
        );
        await store.saveHighlight(
          book,
          ch2,
          quote: '第三句蓝色高亮',
          color: ReaderMarkColor.blue,
          pageNumber: 4,
        );
        await store.saveHighlight(
          book,
          ch2.at(40),
          quote: '第四句粉色高亮',
          note: '雨夜伏笔',
          color: ReaderMarkColor.pink,
          pageNumber: 5,
        );

        final viewport = GlobalKey();
        final selection = ReaderMarkSelection(
          viewport: viewport,
          book: book,
          store: store,
          chapterText: (_, __) => (text: '', encoded: false),
          canSelect: (_) => false,
        );
        addTearDown(selection.dispose);

        final theme =
            platform == TargetPlatform.iOS
                ? iosGlassTheme(Brightness.light)
                : materialYouTheme(Brightness.light);

        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            locale: AppStrings.simplified,
            supportedLocales: AppStrings.locales,
            localizationsDelegates: const [
              AppStrings.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Scaffold(
              body: Builder(
                builder:
                    (context) => Center(
                      child: TextButton(
                        onPressed:
                            () => showReaderMarks(
                              context,
                              selection: selection,
                              current: ch1,
                            ),
                        child: const Text('open'),
                      ),
                    ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        // Switch to Highlights tab.
        await tester.tap(find.text('高亮'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('marks-search-field')), findsOneWidget);
        expect(find.byKey(const ValueKey('marks-filter-bar')), findsOneWidget);
        expect(find.text('第一句黄色高亮'), findsOneWidget);
        expect(find.text('第四句粉色高亮'), findsOneWidget);

        // Filter by green color.
        await tester.tap(find.byKey(const ValueKey('marks-filter-color-green')));
        await tester.pumpAndSettle();
        expect(find.text('第二句绿色高亮'), findsOneWidget);
        expect(find.text('第一句黄色高亮'), findsNothing);

        // Combine with notes-only -> empty filtered state with reset action.
        await tester.ensureVisible(
          find.byKey(const ValueKey('marks-filter-notes')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('marks-filter-notes')));
        await tester.pumpAndSettle();
        expect(find.text('没有符合条件的标记'), findsOneWidget);
        expect(find.byKey(const ValueKey('marks-filter-reset')), findsOneWidget);

        // Reset restores all 4 highlights.
        await tester.tap(find.byKey(const ValueKey('marks-filter-reset')));
        await tester.pumpAndSettle();
        expect(find.text('第一句黄色高亮'), findsOneWidget);
        expect(find.text('第四句粉色高亮'), findsOneWidget);

        // Quick search by note content.
        await tester.enterText(
          find.byKey(const ValueKey('marks-search-field')),
          '伏笔',
        );
        await tester.pumpAndSettle();
        expect(find.text('第四句粉色高亮'), findsOneWidget);
        expect(find.text('第一句黄色高亮'), findsNothing);

        // Export copy copies only filtered visible markdown.
        await tester.tap(find.byKey(const ValueKey('marks-export-copy')));
        await tester.pumpAndSettle();
        expect(copiedText, contains('> 第四句粉色高亮'));
        expect(copiedText, contains('雨夜伏笔'));
        expect(copiedText, isNot(contains('第一句黄色高亮')));

        // Clear search and test single-quote copy action.
        await tester.enterText(
          find.byKey(const ValueKey('marks-search-field')),
          '',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
        expect(find.text('复制摘录'), findsOneWidget);
        await tester.tap(find.text('复制摘录'));
        await tester.pumpAndSettle();
        expect(copiedText, isNotNull);
        expect(copiedText!.isNotEmpty, isTrue);

        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('制作摘录卡片'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('quote-preview')), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('第一句黄色高亮'), findsOneWidget);
        expect(store.marks(book), hasLength(4));

        await tester.longPress(find.text('第三句蓝色高亮'));
        await tester.pumpAndSettle();
        expect(find.text('已选 1 项'), findsOneWidget);
        await tester.tap(find.text('第四句粉色高亮'));
        await tester.pumpAndSettle();
        expect(find.text('已选 2 项'), findsOneWidget);
        final before = copiedText;
        rejectCopy = true;
        await tester.tap(find.text('复制所选'));
        await tester.pumpAndSettle();
        expect(copiedText, before);
        expect(find.text('已选 2 项'), findsOneWidget);
        rejectCopy = false;
        await tester.tap(find.text('复制所选'));
        await tester.pumpAndSettle();
        expect(copiedText, contains('雨夜伏笔'));
        expect(copiedText, isNot(contains('值得记住')));
        expect(copiedText, isNot(contains('第二句绿色高亮')));
        expect(copiedText!.indexOf('第四句'), lessThan(copiedText!.indexOf('第三句')));
        expect(find.text('复制所选'), findsNothing);

        await tester.enterText(find.byKey(const ValueKey('marks-search-field')), '雨夜');
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.more_horiz).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('多选标记'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('全选'));
        await tester.pumpAndSettle();
        expect(find.text('已选 2 项'), findsOneWidget);
        await tester.tap(find.text('取消全选'));
        await tester.pumpAndSettle();
        expect(find.text('已选 0 项'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('marks-search-field')), findsOneWidget);
        expect(find.text('第一句黄色高亮'), findsNothing);
        expect(find.text('第三句蓝色高亮'), findsOneWidget);
        expect(store.marks(book), hasLength(4));

        // Narrow 320px @ 1.6x textScale + disableAnimations has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 800),
              textScaler: TextScaler.linear(1.6),
              disableAnimations: true,
            ),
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
              home: Scaffold(
                body: Builder(
                  builder:
                      (context) => Center(
                        child: TextButton(
                          onPressed:
                              () => showReaderMarks(
                                context,
                                selection: selection,
                                current: ch1,
                              ),
                          child: const Text('open'),
                        ),
                      ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('高亮'));
        await tester.pumpAndSettle();
        for (final confirm in [false, true]) {
          await tester.tap(find.byIcon(Icons.more_horiz).first);
          await tester.pumpAndSettle();
          await tester.tap(find.text('删除'));
          await tester.pumpAndSettle();
          expect(find.text('这段高亮附带的笔记也会删除。'), findsOneWidget);
          expect(store.marks(book).first.note, '雨夜伏笔');
          await tester.tap(find.text(confirm ? '移除高亮' : '取消'));
          await tester.pumpAndSettle();
          expect(store.marks(book), hasLength(confirm ? 3 : 4));
          expect(find.text('第四句粉色高亮'), confirm ? findsNothing : findsOneWidget);
          expect(find.text('第一句黄色高亮'), findsOneWidget);
        }

        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

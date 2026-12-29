import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/models/reader_page.dart';
import 'package:wild/pages/novel/reader_cubit.dart';
import 'package:wild/pages/novel/reader_page.dart' as reader;
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/services/reading_progress.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' as api;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/widgets/reader_cover_view.dart';
import 'package:wild/widgets/reader_illustration.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_marks_panel.dart';
import 'package:wild/widgets/reader_css_marks.dart';

import 'paginated_reader_requests_test.dart' as fixture;
import 'reader_controls_test.dart' show providers;

const _chapter = (aid: 'lns:1', cid: 'a');
const _location = ReaderMarkLocation(_chapter, '甲', ReaderMarkAxis.text, 6);

class _MarkSource implements BookSource {
  const _MarkSource(this.firstChapter, this.secondChapter);
  final String firstChapter, secondChapter;

  @override
  SourceId get id => SourceId.lnovel;

  @override
  Future<SourceChapter> chapter(String bookId, String chapterId) async =>
      SourceChapter(chapterId == 'a' ? firstChapter : secondChapter);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved notes and bookmarks survive reload and a failed write', () async {
    final db = <String, String>{};
    var failWrite = false;
    ReaderMarkStore open() => ReaderMarkStore(
      read: (key) async => db[key] ?? '',
      write: (key, value) async {
        if (failWrite) throw StateError('storage failure');
        db[key] = value;
      },
    );
    final first = open();
    await Future.wait([
      first.addBookmark('lns:1', _location, pageNumber: 3),
      first.saveHighlight(
        'lns:1',
        _location,
        quote: 'beta',
        color: ReaderMarkColor.green,
        pageNumber: 4,
      ),
      first.saveHighlight(
        'lns:1',
        _location,
        quote: 'beta',
        color: ReaderMarkColor.pink,
        note: '笔记',
      ),
    ]);
    final second = open();
    await second.load('lns:1');
    await second.load('lns:2');
    final mark = second.marks('lns:1').singleWhere((m) => !m.isBookmark);
    expect(mark.color, ReaderMarkColor.pink);
    expect(mark.note, '笔记');
    expect(mark.pageNumber, 4);
    expect(
      second.marks('lns:1').singleWhere((m) => m.isBookmark).pageNumber,
      3,
    );
    expect(second.marks('lns:2'), isEmpty);
    failWrite = true;
    await expectLater(second.remove('lns:1', mark.id), throwsStateError);
    expect(second.marks('lns:1'), contains(mark));
    failWrite = false;
    await second.remove('lns:1', mark.id);
    final third = open();
    await third.load('lns:1');
    expect(third.marks('lns:1').single.isBookmark, isTrue);
  });

  testWidgets('highlight and bookmark jump by content after repagination', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(480, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const quote = 'A unique passage to find.';
    final text =
        '${'Opening paragraph with several words. ' * 110}\n'
        '<!--image-->https://example.invalid/p.png<!--image-->\n\n'
        '${'Several lines lead up to the passage. ' * 100}$quote';
    final cubit = fixture.reader(
      ({required aid, required cid}) async =>
          SourceChapter(cid == 'a' ? text : '另一章'),
      ReadingProgressQueue(write: (_) async {}),
    );
    addTearDown(() async {
      if (!cubit.isClosed) await cubit.close();
    });
    await cubit.loadChapter();
    final marked = ReaderMark(
      id: 'a',
      location: _location.at(text.indexOf(quote)),
      createdAt: DateTime(2026),
      quote: quote,
      color: ReaderMarkColor.green,
    );
    expect(await cubit.openMark(marked), isTrue);
    final before = cubit.state as ReaderLoaded;
    expect(before.pages[before.currentPageIndex].content, contains(quote));
    final bookmark = ReaderMark(
      id: 'b',
      location: cubit.markLocation(before),
      createdAt: DateTime(2026),
    );
    tester.view.physicalSize = const Size(680, 870);
    await cubit.reloadCurrentPage();
    await cubit.loadChapter(cid: 'b');
    expect(await cubit.openMark(bookmark), isTrue);
    final bookmarked = cubit.state as ReaderLoaded;
    expect(bookmarked.cid, 'a');
    expect(cubit.markOnPage(bookmarked, bookmark.location), isTrue);
    expect(await cubit.openMark(marked), isTrue);
    final after = cubit.state as ReaderLoaded;
    final page = after.pages[after.currentPageIndex];
    expect(page.markStart, lessThanOrEqualTo(text.indexOf(quote)));
    expect(page.markEnd, greaterThan(text.indexOf(quote)));
    expect(after.pages.length, isNot(before.pages.length));
    expect(cubit.savedMarkPageNumber(marked), after.currentPageIndex + 1);
    await cubit.close();
  });

  testWidgets(
    'iOS reader lists saved marks with their chapter and page and opens them',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 60, bottom: 34);
      addTearDown(tester.view.reset);

      const aid = 'lnv:marks-panel-fixture';
      const quote = 'A unique passage to highlight.';
      final text = '${'Lines before the marked passage.\n' * 60}$quote';
      final secondText = 'Second chapter opening.\n' * 35;
      final oldSource = api.bookSources[SourceId.lnovel]!;
      api.bookSources[SourceId.lnovel] = _MarkSource(text, secondText);
      addTearDown(() => api.bookSources[SourceId.lnovel] = oldSource);

      final memory = <String, String>{};
      ReaderMarkStore openStore() => ReaderMarkStore(
        read: (key) async => memory[key] ?? '',
        write: (key, value) async => memory[key] = value,
      );
      final seed = openStore();
      await seed.saveHighlight(
        aid,
        ReaderMarkLocation(
          (aid: aid, cid: 'a'),
          '甲章',
          ReaderMarkAxis.text,
          text.indexOf(quote),
        ),
        quote: quote,
        note: '原有高亮笔记',
        color: ReaderMarkColor.green,
      );
      await seed.addBookmark(
        aid,
        const ReaderMarkLocation(
          (aid: aid, cid: 'b'),
          '乙章',
          ReaderMarkAxis.text,
          0,
        ),
        quote: 'Second chapter opening.',
        pageNumber: 1,
      );
      seed.dispose();
      final store = openStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(
        providers(
          BlocProvider(
            create: (_) => FontSettingsCubit(),
            child: MaterialApp(
              theme: iosGlassTheme(Brightness.light),
              home: reader.ReaderPage(
                aid: aid,
                cid: 'a',
                initialTitle: '甲章',
                novelInfo: fixture.info,
                markStore: store,
                volumes: const [
                  Volume(
                    id: 'v',
                    title: '卷',
                    chapters: [
                      Chapter(aid: aid, cid: 'a', title: '甲章', url: ''),
                      Chapter(aid: aid, cid: 'b', title: '乙章', url: ''),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cubit =
          tester.element(find.byType(ReaderCoverView)).read<ReaderCubit>();
      final highlight = store
          .marks(aid)
          .singleWhere((mark) => !mark.isBookmark);
      final targetPage = cubit.savedMarkPageNumber(highlight)!;
      expect(targetPage, greaterThan(1));
      if (!cubit.state.showControls) cubit.toggleControls();
      await tester.pumpAndSettle();

      Future<void> openBookmarks() async {
        await tester.tap(find.byKey(const ValueKey('reader-catalog')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('weread-tab-notes')).last);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('weread-drawer-tab-bookmarks')),
        );
        await tester.pumpAndSettle();
      }

      await openBookmarks();
      expect(find.textContaining('乙章').hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('weread-drawer-add-bookmark')));
      await tester.pumpAndSettle();
      expect(find.text('移除当前页书签').hitTestable(), findsOneWidget);
      expect(find.textContaining('甲章 · 第1页').hitTestable(), findsOneWidget);
      expect(store.marks(aid).first.pageNumber, 1);

      await tester.tap(find.byKey(const ValueKey('weread-drawer-tab-notes')));
      await tester.pumpAndSettle();
      expect(find.textContaining('甲章').hitTestable(), findsOneWidget);
      expect(find.text('原有高亮笔记').hitTestable(), findsOneWidget);
      expect(find.textContaining('第$targetPage页').hitTestable(), findsOneWidget);
      await tester.tap(find.text(quote));
      await tester.pumpAndSettle();
      expect((cubit.state as ReaderLoaded).currentPageIndex, targetPage - 1);

      await openBookmarks();
      await tester.tap(find.textContaining('乙章'));
      await tester.pumpAndSettle();
      expect((cubit.state as ReaderLoaded).cid, 'b');
      expect((cubit.state as ReaderLoaded).currentPageIndex, 0);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a saved highlight reopens its full range and can be removed in place',
    (tester) async {
      final hapticsPerSelection =
          defaultTargetPlatform == TargetPlatform.iOS ? 1 : 0;
      final haptics = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      const text = 'Alpha beta gamma.';
      final viewport = GlobalKey();
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (key) async => memory[key] ?? '',
        write: (key, value) async => memory[key] = value,
      );
      final selection = ReaderMarkSelection(
        viewport: viewport,
        book: 'lns:1',
        store: store,
        chapterText: (chapter, axis) => (text: text, encoded: false),
        canSelect: (_) => true,
      );
      addTearDown(selection.dispose);
      final paragraph = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => Stack(
                    key: viewport,
                    children: [
                      Positioned(
                        top: 160,
                        left: 32,
                        child: ReaderMarkedRegion(
                          selection: selection,
                          location: _location.at(0),
                          group: 0,
                          text: text,
                          child: RichText(
                            key: paragraph,
                            text: const TextSpan(
                              text: text,
                              style: TextStyle(
                                fontSize: 22,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 20,
                        left: 20,
                        child: TextButton(
                          onPressed:
                              () => showReaderMarks(
                                context,
                                selection: selection,
                                current: _location,
                              ),
                          child: const Text('打开标记'),
                        ),
                      ),
                      Positioned.fill(
                        child: ReaderMarkLayer(
                          selection: selection,
                          pageNumberAt: (_) => 4,
                        ),
                      ),
                    ],
                  ),
            ),
          ),
        ),
      );
      final glyphs =
          paragraph.currentContext!.findRenderObject()! as RenderParagraph;
      final rect =
          glyphs
              .getBoxesForSelection(
                const TextSelection(baseOffset: 7, extentOffset: 8),
              )
              .single
              .toRect();
      final point = glyphs.localToGlobal(rect.center);
      expect(selection.beginAt(Offset.zero, 0), isFalse);
      expect(haptics, isEmpty);
      await tester.longPressAt(point);
      await tester.pumpAndSettle();
      expect(selection.value?.quote, 'beta');
      expect(
        haptics,
        List.filled(hapticsPerSelection, 'HapticFeedbackType.selectionClick'),
      );
      final isIos = defaultTargetPlatform == TargetPlatform.iOS;
      final highlightLabel = isIos ? '划线' : '高亮';
      final noteLabel = isIos ? '写想法' : '添加笔记';
      final removeLabel = isIos ? '删除划线' : '移除';
      expect(find.text(highlightLabel), findsOneWidget);
      expect(find.text(noteLabel), findsOneWidget);
      expect(find.text('翻译'), findsNothing);
      expect(find.text(removeLabel), findsNothing);
      expect(
        find.byKey(const ValueKey('selection-start-handle')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('selection-end-handle')),
        findsOneWidget,
      );
      final endGrip = tester.getCenter(
        find.byKey(const ValueKey('selection-end-handle')),
      );
      final nextWord =
          glyphs
              .getBoxesForSelection(
                const TextSelection(baseOffset: 11, extentOffset: 16),
              )
              .single
              .toRect();
      final right = glyphs.localToGlobal(nextWord.bottomRight).dx;
      await tester.dragFrom(endGrip, Offset(right - endGrip.dx, 0));
      await tester.pumpAndSettle();
      expect(selection.value?.quote, startsWith('beta gam'));
      expect(haptics, hasLength(hapticsPerSelection));
      final highlighted = selection.value!.quote;
      await tester.tap(find.text(highlightLabel));
      await tester.pumpAndSettle();
      final original = store.marks('lns:1').single;
      expect(original.style, ReaderMarkStyle.highlight);
      expect(original.toJson(), isNot(contains('style')));
      for (final style in [ReaderMarkStyle.underline, ReaderMarkStyle.wavy]) {
        await tester.tap(find.byKey(ValueKey('mark-style-${style.name}')));
        await tester.pumpAndSettle();
        final updated = store.marks('lns:1').single;
        expect(updated.id, original.id);
        expect(ReaderMark.fromJson(updated.toJson()).style, style);
      }
      await tester.tap(find.byTooltip('粉色'));
      await tester.pumpAndSettle();
      expect(haptics, hasLength(hapticsPerSelection));
      expect(store.marks('lns:1').single.color, ReaderMarkColor.pink);
      expect(store.marks('lns:1').single.pageNumber, 4);
      expect(find.text(removeLabel), findsOneWidget);
      selection.clear();
      await tester.pumpAndSettle();
      await tester.longPressAt(point);
      await tester.pumpAndSettle();
      expect(selection.value!.quote, highlighted);
      expect(find.text(removeLabel), findsOneWidget);
      expect(
        haptics,
        List.filled(2 * hapticsPerSelection, 'HapticFeedbackType.selectionClick'),
      );
      await tester.tap(find.text(noteLabel));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '这段值得记下来');
      await tester.pump();
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(store.marks('lns:1').single.note, '这段值得记下来');
      expect(store.marks('lns:1').single.style, ReaderMarkStyle.wavy);
      expect(store.marks('lns:1').single.color, ReaderMarkColor.pink);
      await tester.tap(find.text('打开标记'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加当前位置书签'));
      await tester.pumpAndSettle();
      expect(store.marks('lns:1').where((m) => m.isBookmark), hasLength(1));
      await tester.tap(find.text('移除当前位置书签'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('高亮'));
      await tester.pumpAndSettle();
      expect(find.textContaining('这段值得记下来'), findsOneWidget);
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is AppIconButton && widget.tooltip == '关闭',
        ),
      );
      await tester.pumpAndSettle();
      await store.saveHighlight(
        'lns:1',
        _location.at(0),
        quote: 'Alpha',
        color: ReaderMarkColor.yellow,
      );
      await tester.pump();
      await tester.longPressAt(point);
      await tester.pumpAndSettle();
      await tester.tap(find.text(removeLabel));
      await tester.pumpAndSettle();
      expect(find.text('这段高亮附带的笔记也会删除。'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(store.marks('lns:1'), hasLength(2));
      await tester.tap(find.text(removeLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('移除高亮'));
      await tester.pumpAndSettle();
      expect(store.marks('lns:1').single.quote, 'Alpha');
      expect(selection.value, isNull);
      await tester.longPressAt(point);
      await tester.pumpAndSettle();
      expect(find.text(removeLabel), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('tap only consumes saved text, including curl hit regions', (
    tester,
  ) async {
    const text = 'one two three four five six seven eight';
    final viewport = GlobalKey();
    final paragraph = GlobalKey();
    final hits = ReaderImageHitRegistry(viewport);
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    final store = ReaderMarkStore(read: (_) async => '', write: (_, _) async {});
    addTearDown(store.dispose);
    final selection = ReaderMarkSelection(
      viewport: viewport,
      book: 'sample',
      store: store,
      chapterText: (_, _) => (text: text, encoded: false),
      canSelect: (group) => group == 1,
    );
    addTearDown(selection.dispose);
    var ordinaryTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            onTapUp: (details) {
              if (!selection.handleTap(details.globalPosition, 1)) ordinaryTaps++;
            },
            child: Stack(
              key: viewport,
              children: [
                Positioned(
                  left: 30,
                  top: 180,
                  width: 200,
                  child: ReaderImageHitScope(
                    registry: hits,
                    child: ReaderMarkedRegion(
                      selection: selection,
                      group: 1,
                      location: _location.at(0),
                      text: text,
                      child: RichText(
                        key: paragraph,
                        text: const TextSpan(text: text, style: TextStyle(fontSize: 16)),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(child: ReaderMarkLayer(selection: selection)),
              ],
            ),
          ),
        ),
      ),
    );
    final render = paragraph.currentContext!.findRenderObject()! as RenderParagraph;
    Offset glyph(int offset) => render.localToGlobal(
      render.getBoxesForSelection(
        TextSelection(baseOffset: offset, extentOffset: offset + 1),
      ).single.toRect().center,
    );
    final point = glyph(16);
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(ordinaryTaps, 1);
    expect(hits.serialized, isEmpty);
    for (final style in ReaderMarkStyle.values) {
      await store.saveHighlight(
        'sample',
        _location.at(4),
        quote: 'two three four five',
        note: 'memo',
        color: ReaderMarkColor.purple,
        style: style,
      );
      await tester.pumpAndSettle();
      expect(selection.handleTap(point, 0), isFalse);
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(selection.value?.quote, 'two three four five');
      expect(selection.value!.boxes.length, greaterThan(1));
      expect(find.text('编辑笔记'), findsOneWidget);
      expect(ordinaryTaps, 1);
      await tester.tap(find.text('复制摘录'));
      await tester.pumpAndSettle();
      expect(copied, 'two three four five');
      expect(selection.value, isNull);
      expect(store.marks('sample').single.note, 'memo');
      expect(hits.serialized.every((e) => e['text'] == true), isTrue);
      expect(hits.openAt(Offset(point.dx / 800, point.dy / 600)), isTrue);
      expect(selection.value?.quote, 'two three four five');
      selection.clear();
      await tester.pumpAndSettle();
    }
    await tester.tapAt(glyph(1));
    await tester.pumpAndSettle();
    expect(ordinaryTaps, 2);
    expect(selection.value, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(hits.regions, isEmpty);
  });

  testWidgets('EPUB selection uses the asynchronously loaded DOM glyphs', (
    tester,
  ) async {
    const text = 'previous page / 当前页';
    const start = 16, end = 19;
    final viewport = GlobalKey();
    var geometryReads = 0;
    final store = ReaderMarkStore(
      read: (_) async => '',
      write: (_, _) async {},
    );
    final selection = ReaderMarkSelection(
      viewport: viewport,
      book: 'epub:book',
      store: store,
      chapterText: (chapter, axis) => (text: text, encoded: false),
      canSelect: (group) => group == 1,
    );
    addTearDown(selection.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            key: viewport,
            children: [
              Positioned.fill(
                child: ReaderCssMarks(
                  page: ReaderCssPage(
                    key: 'leaf',
                    index: 1,
                    domStart: start,
                    domEnd: end,
                    markText: text,
                    read: () async => Uint8List(0),
                    readMarkGlyphs: () async {
                      geometryReads++;
                      return const [
                        ReaderCssMarkGlyph(
                          16,
                          17,
                          16,
                          19,
                          Rect.fromLTRB(.1, .25, .14, .31),
                        ),
                        ReaderCssMarkGlyph(
                          17,
                          18,
                          16,
                          19,
                          Rect.fromLTRB(.14, .25, .18, .31),
                        ),
                        ReaderCssMarkGlyph(
                          18,
                          19,
                          16,
                          19,
                          Rect.fromLTRB(.18, .25, .22, .31),
                        ),
                      ];
                    },
                  ),
                  selection: selection,
                  group: 1,
                  location: const ReaderMarkLocation(
                    _chapter,
                    '甲',
                    ReaderMarkAxis.epubDom,
                    start,
                  ),
                ),
              ),
              Positioned.fill(child: ReaderMarkLayer(selection: selection)),
            ],
          ),
        ),
      ),
    );
    expect(geometryReads, 0);
    const point = Offset(98, 168);
    await selection.beginAtWithGeometry(point, 0);
    expect(geometryReads, 0);
    final hold = selection.beginAtWithGeometry(point, 1);
    await tester.pumpAndSettle();
    await hold;
    expect(geometryReads, 1);
    expect(selection.value?.location.offset, start);
    expect(selection.value?.quote, '当前页');
    expect(selection.value?.boxes, hasLength(1));
    selection.clear();
    await tester.pumpAndSettle();
    await tester.longPressAt(point);
    await tester.pumpAndSettle();
    expect(selection.value?.quote, '当前页');
    expect(geometryReads, 1);
    await tester.tap(find.byKey(const ValueKey('mark-style-wavy')));
    await tester.pumpAndSettle();
    selection.clear();
    await tester.pumpAndSettle();
    expect(selection.handleTap(point, 1), isTrue);
    expect(selection.value?.quote, '当前页');
    expect(geometryReads, 1);
  });

  test('bookmark truncates oversized quotes, rejects negative offsets, and offsetIn guards negatives', () async {
    final memory = <String, String>{};
    final store = ReaderMarkStore(
      read: (key) async => memory[key] ?? '',
      write: (key, value) async => memory[key] = value,
    );

    await expectLater(
      store.addBookmark(
        '42',
        const ReaderMarkLocation(_chapter, '甲', ReaderMarkAxis.text, -1),
      ),
      throwsArgumentError,
    );

    await store.addBookmark(
      '42',
      const ReaderMarkLocation(_chapter, '甲', ReaderMarkAxis.text, 5),
      quote: '字' * (ReaderMark.maxQuoteLength + 200),
    );

    final reloaded = ReaderMarkStore(
      read: (key) async => memory[key] ?? '',
      write: (key, value) async => memory[key] = value,
    );
    await reloaded.load('42');
    expect(reloaded.marks('42').single.quote.length, ReaderMark.maxQuoteLength);

    final negative = ReaderMark(
      id: 'neg',
      location: const ReaderMarkLocation(
        _chapter,
        '甲',
        ReaderMarkAxis.text,
        -5,
      ),
      createdAt: DateTime(2026),
      quote: '唯一片段',
      color: ReaderMarkColor.yellow,
    );
    expect(negative.offsetIn('前文 唯一片段 后文'), 3);
  });

  test('ReaderMarkStore rejects non-Map mark entry, preserves surrogate pairs, and guards dispose', () async {
    final memory = <String, String>{};
    final badStore = ReaderMarkStore(
      read: (_) async => jsonEncode({
        'version': 1,
        'book': 'bad',
        'marks': ['not-a-map'],
      }),
      write: (key, value) async => memory[key] = value,
    );
    await expectLater(badStore.load('bad'), throwsFormatException);

    final store = ReaderMarkStore(
      read: (key) async => memory[key] ?? '',
      write: (key, value) async => memory[key] = value,
    );
    final quote = 'a${'😀' * (ReaderMark.maxQuoteLength ~/ 2 + 5)}';
    await store.addBookmark('43', _location, quote: quote);
    final saved = store.marks('43').single.quote;
    expect(saved.length, lessThanOrEqualTo(ReaderMark.maxQuoteLength));
    expect(String.fromCharCodes(saved.runes), saved);

    store.dispose();
    await store.addBookmark('44', _location, quote: 'after dispose');
    expect(store.marks('44'), hasLength(1));
  });
}

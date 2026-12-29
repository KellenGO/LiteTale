import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/services/weread_book_search.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_auto_read_bar.dart';
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';
import 'package:wild/widgets/weread/weread_bottom_bar.dart';
import 'package:wild/widgets/weread/weread_catalog_drawer.dart';
import 'package:wild/widgets/weread/weread_chrome_controller.dart';
import 'package:wild/widgets/weread/weread_eye_care_overlay.dart';
import 'package:wild/widgets/weread/weread_font_panel.dart';
import 'package:wild/widgets/weread/weread_more_sheet.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';
import 'package:wild/widgets/weread/weread_progress_panel.dart';
import 'package:wild/widgets/weread/weread_pull_bookmark_host.dart';
import 'package:wild/widgets/weread/weread_reader_footer.dart';
import 'package:wild/widgets/weread/weread_reader_header.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';
import 'package:wild/widgets/weread/weread_search_sheet.dart';
import 'package:wild/widgets/weread/weread_selection_menu.dart';
import 'package:wild/widgets/weread/weread_theme_panel.dart';
import 'package:wild/widgets/weread/weread_top_bar.dart';

NovelInfo _sampleNovel() => NovelInfo(
  title: '雪国',
  author: '川端康成',
  status: '已完结',
  finUpdate: '2026-01-01',
  imgUrl: '',
  introduce: '穿过县界长长的隧道，便是雪国。',
  tags: const ['文学'],
  heat: '',
  trending: '',
  isAnimated: false,
);

List<Volume> _sampleVolumes(String aid) => [
  Volume(
    id: 'v1',
    title: '第一卷',
    chapters: [
      Chapter(title: '第一章 隧道', url: '', cid: 'c1', aid: aid),
      Chapter(title: '第二章 雪夜', url: '', cid: 'c2', aid: aid),
      Chapter(title: '第三章 星空', url: '', cid: 'c3', aid: aid),
    ],
  ),
];

Widget _buildHost({
  required Widget child,
  ThemeCubit? themeCubit,
  WeReadReaderSettingsCubit? weReadCubit,
  FontSizeCubit? fontSizeCubit,
  FontWeightCubit? fontWeightCubit,
  LineHeightCubit? lineHeightCubit,
  ParagraphSpacingCubit? paragraphSpacingCubit,
  LeftPaddingCubit? leftPaddingCubit,
  RightPaddingCubit? rightPaddingCubit,
  TopBarHeightCubit? topPaddingCubit,
  BottomBarHeightCubit? bottomPaddingCubit,
  ReaderTypeCubit? readerTypeCubit,
  ReaderCurlCubit? curlCubit,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider.value(
        value: themeCubit ?? ThemeCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: weReadCubit ?? WeReadReaderSettingsCubit(read: () async => '', write: (_) async {}),
      ),
      BlocProvider.value(
        value: fontSizeCubit ?? FontSizeCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: fontWeightCubit ?? FontWeightCubit(),
      ),
      BlocProvider.value(
        value: lineHeightCubit ?? LineHeightCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: paragraphSpacingCubit ?? ParagraphSpacingCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: leftPaddingCubit ?? LeftPaddingCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: rightPaddingCubit ?? RightPaddingCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: topPaddingCubit ?? TopBarHeightCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: bottomPaddingCubit ?? BottomBarHeightCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: readerTypeCubit ?? ReaderTypeCubit(read: ({required key}) async => '', write: ({required key, required value}) async {}),
      ),
      BlocProvider.value(
        value: curlCubit ?? ReaderCurlCubit(read: () async => '', write: (_) async {}),
      ),
      BlocProvider(create: (_) => ReaderBackgroundCubit()),
      BlocProvider(create: (_) => FontSettingsCubit()),
    ],
    child: MaterialApp(home: Scaffold(body: child)),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final palette = WeReadChromePalette.resolve(
    paperColor: const Color(0xFFFFFFFF),
    textColor: const Color(0xFF262626),
    isDark: false,
  );

  testWidgets(
    'WeReadTopBar renders all offline actions and handles callbacks',
    (tester) async {
      var back = 0, bookmark = 0, search = 0, more = 0;
      await tester.pumpWidget(
        _buildHost(
          child: WeReadTopBar(
            visible: true,
            title: '雪国',
            palette: palette,
            isBookmarked: false,
            onBack: () => back++,
            onToggleBookmark: () => bookmark++,
            onSearch: () => search++,
            onMore: () => more++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('weread-back')));
      await tester.tap(find.byKey(const ValueKey('weread-bookmark-toggle')));
      await tester.tap(find.byKey(const ValueKey('weread-search')));
      await tester.tap(find.byKey(const ValueKey('weread-more')));
      expect((back, bookmark, search, more), (1, 1, 1, 1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadBottomBar toggles sub-panels, Jump-Back pill, and Notes tab',
    (tester) async {
      final controller = WeReadChromeController();
      var catalog = 0, notes = 0;
      WeReadJumpAnchor? jumpedBack;
      final volumes = _sampleVolumes('100');
      final progress = WeReadBookProgress(
        volumes: volumes,
        currentAid: '100',
        currentCid: 'c2',
        chapterFraction: 0.5,
      );

      await tester.pumpWidget(
        _buildHost(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: WeReadBottomBar(
              visible: true,
              controller: controller,
              palette: palette,
              onCatalog: () => catalog++,
              onNotes: () => notes++,
              onJumpBack: (anchor) => jumpedBack = anchor,
              progressPanelBuilder:
                  (_) => WeReadProgressPanel(
                    palette: palette,
                    bookProgress: progress,
                    chapterTitle: '第二章 雪夜',
                    chapterIndex: 1,
                    chapterCount: 5,
                    chapterUnit: '页',
                    onSeekChapterUnit: (_) {},
                    onSelectChapter: (_) {},
                  ),
              themePanelBuilder:
                  (_) => WeReadThemePanel(
                    palette: palette,
                    settings: const WeReadReaderSettings(),
                    onSelectTheme: (_) {},
                    onUpdateSettings: (_) {},
                  ),
              fontPanelBuilder:
                  (_) => WeReadFontPanel(
                    palette: palette,
                    settings: const WeReadReaderSettings(),
                    onUpdateSettings: (_) {},
                    onLayoutChanged: () async {},
                    onSwitchReaderType: (_) {},
                  ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('reader-catalog')));
      expect(catalog, 1);

      await tester.tap(find.byKey(const ValueKey('weread-tab-notes')));
      expect(notes, 1);

      await tester.tap(find.byKey(const ValueKey('weread-tab-progress')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-progress-slider')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weread-tab-theme')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-theme-warm')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weread-tab-font')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-turn-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-turn-scroll')), findsOneWidget);

      controller.pushJumpAnchor(
        const WeReadJumpAnchor(
          aid: '100',
          cid: 'c1',
          chapterTitle: '第一章 隧道',
          textOffset: 42,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-jump-back')));
      await tester.pumpAndSettle();
      expect(jumpedBack?.cid, 'c1');
      expect(jumpedBack?.textOffset, 42);
      controller.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadPullBookmarkHost toggles bookmark on downward pull past threshold',
    (tester) async {
      var toggles = 0;
      await tester.pumpWidget(
        _buildHost(
          child: WeReadPullBookmarkHost(
            enabled: true,
            isBookmarked: false,
            palette: palette,
            onToggleBookmark: () async => toggles++,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(200, 120));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('weread-pull-bookmark-ribbon')),
        findsOneWidget,
      );
      expect(find.text('松手添加书签'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(toggles, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer switches between 目录 / 笔记 / 书签 and returns chapter',
    (tester) async {
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (key) async => memory[key] ?? '',
        write: (key, value) async => memory[key] = value,
      );
      await store.addBookmark(
        '100',
        const ReaderMarkLocation(
          (aid: '100', cid: 'c1'),
          '第一章 隧道',
          ReaderMarkAxis.text,
          0,
        ),
        quote: '穿过县界长长的隧道',
        pageNumber: 1,
      );
      await store.saveHighlight(
        '100',
        const ReaderMarkLocation(
          (aid: '100', cid: 'c1'),
          '第一章 隧道',
          ReaderMarkAxis.text,
          10,
        ),
        quote: '便是雪国。',
        color: ReaderMarkColor.yellow,
        style: ReaderMarkStyle.underline,
        note: '开篇经典',
        pageNumber: 1,
      );

      final volumes = _sampleVolumes('100');
      WeReadDrawerAction? result;
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    result = await showWeReadCatalogDrawer(
                      context,
                      novelInfo: _sampleNovel(),
                      source: SourceId.wenku8,
                      volumes: volumes,
                      currentAid: '100',
                      currentCid: 'c1',
                      bookProgress: WeReadBookProgress(
                        volumes: volumes,
                        currentAid: '100',
                        currentCid: 'c1',
                        chapterFraction: 0.2,
                      ),
                      palette: palette,
                      markStore: store,
                      bookId: '100',
                      isCurrentBookmarked: true,
                      onToggleCurrentBookmark: () async {},
                    );
                  },
                  child: const Text('open'),
                ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      // Switch to Notes sheet via pinned bottom strip tab 2
      await tester.tap(find.byKey(const ValueKey('weread-tab-notes')).last);
      await tester.pumpAndSettle();
      expect(find.text('开篇经典'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey('weread-drawer-tab-bookmarks')),
      );
      await tester.pumpAndSettle();
      expect(find.text('穿过县界长长的隧道'), findsOneWidget);

      // Switch back to Catalog sheet via pinned bottom strip tab 1
      await tester.tap(find.byKey(const ValueKey('reader-catalog')).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('第二章 雪夜'));
      await tester.pumpAndSettle();
      expect(result, isA<WeReadJumpToChapter>());
      expect((result as WeReadJumpToChapter).chapter.cid, 'c2');
      store.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadSelectionPopover renders 复制 / 划线 / 写想法 / 搜本书 and 3 styles',
    (tester) async {
      var copied = 0, highlighted = 0, noted = 0, searched = 0;
      await tester.pumpWidget(
        _buildHost(
          child: Center(
            child: WeReadSelectionPopover(
              activeColor: ReaderMarkColor.yellow,
              activeStyle: ReaderMarkStyle.underline,
              hasExisting: false,
              existingNote: '',
              encoded: false,
              busy: false,
              onHighlight: (_, _) => highlighted++,
              onRemove: () {},
              onCopy: () => copied++,
              onNote: () => noted++,
              onSearch: () => searched++,
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('weread-sel-copy')));
      await tester.tap(find.byKey(const ValueKey('weread-sel-highlight')));
      await tester.tap(find.byKey(const ValueKey('weread-sel-note')));
      await tester.tap(find.byKey(const ValueKey('weread-sel-search')));
      await tester.tap(find.byKey(const ValueKey('mark-style-wavy')));
      expect((copied, highlighted, noted, searched), (1, 2, 1, 1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadSearchSheet finds offline hits and returns jump match',
    (tester) async {
      final volumes = _sampleVolumes('epub:${'a' * 64}');
      WeReadSearchMatch? hit;
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () async {
                    hit = await showWeReadSearchSheet(
                      context,
                      volumes: volumes,
                      source: SourceId.localEpub,
                      palette: palette,
                      initialQuery: '雪夜',
                      loadChapterText:
                          (_, cid) async =>
                              cid == 'c2' ? '窗外飘着雪夜里的细雪，灯火安静。' : '第一章没有。',
                    );
                  },
                  child: const Text('search'),
                ),
          ),
        ),
      );
      await tester.tap(find.text('search'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-search-hit-0')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('weread-search-hit-0')));
      await tester.pumpAndSettle();
      expect(hit?.cid, 'c2');
      expect(hit?.offset, 4);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadMoreSheet, AutoReadBar, EyeCareOverlay, and Footer render cleanly across phone & iPad widths',
    (tester) async {
      for (final size in const [
        Size(320, 568),
        Size(390, 844),
        Size(430, 932),
        Size(1024, 768),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: size,
              textScaler: const TextScaler.linear(1.2),
            ),
            child: _buildHost(
              child: Stack(
                children: [
                  const WeReadEyeCareOverlay(
                    eyeCareMode: true,
                    eyeCareStrength: 0.14,
                    followSystemBrightness: false,
                    brightness: 0.5,
                    nativeBrightnessActive: false,
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WeReadAutoReadBar(
                          palette: palette,
                          paused: false,
                          speedLabel: '8 秒/页',
                          value: 8,
                          min: 3,
                          max: 30,
                          onSpeedChanged: (_) {},
                          onDecrease: () {},
                          onIncrease: () {},
                          onTogglePause: () {},
                          onExit: () {},
                        ),
                        WeReadReaderFooter(
                          pageLabel: '本章 2/5 · 40.0%',
                          color: palette.ink,
                          now: () => DateTime(2026, 12, 29, 3, 15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('weread-eyecare-overlay')), findsOneWidget);
        expect(find.byKey(const ValueKey('weread-dim-overlay')), findsOneWidget);
        expect(find.text('03:15'), findsOneWidget);
        expect(find.text('本章 2/5 · 40.0%'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'overflow at $size');
        await tester.binding.setSurfaceSize(null);
      }

      // Verify More sheet renders without overflow
      final volumes = _sampleVolumes('100');
      var startedAuto = 0;
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  onPressed: () {
                    showWeReadMoreSheet(
                      context,
                      novelInfo: _sampleNovel(),
                      source: SourceId.wenku8,
                      palette: palette,
                      bookProgress: WeReadBookProgress(
                        volumes: volumes,
                        currentAid: '100',
                        currentCid: 'c1',
                        chapterFraction: 0.1,
                      ),
                      readSettings: () => const WeReadReaderSettings(),
                      onUpdateSettings: (_) {},
                      readPreferences: () => const SettingsPreferences(),
                      onUpdatePreferences: (_) {},
                      readPageEffect: () => ReaderPageEffect.slide,
                      onSetPageEffect: (_) {},
                      onStartAutoRead: () => startedAuto++,
                      onExportNotes: () {},
                      onResetTypography: () async {},
                      onLayoutChanged: () async {},
                    );
                  },
                  child: const Text('more'),
                ),
          ),
        ),
      );
      await tester.tap(find.text('more'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-more-auto-read')));
      await tester.pumpAndSettle();
      expect(startedAuto, 1);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeRead top bar, bottom bar, and all 3 sub-panels do not overflow on iPhone SE (320x568) at 1.4x text scale',
    (tester) async {
      const seSize = Size(320, 568);
      await tester.binding.setSurfaceSize(seSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = WeReadChromeController();
      final volumes = _sampleVolumes('100');
      final progress = WeReadBookProgress(
        volumes: volumes,
        currentAid: '100',
        currentCid: 'c2',
        chapterFraction: 0.4,
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: seSize,
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: WeReadTopBar(
                    visible: true,
                    title: '一个非常非常长的书名测试溢出保护',
                    palette: palette,
                    isBookmarked: true,
                    onBack: () {},
                    onToggleBookmark: () {},
                    onSearch: () {},
                    onMore: () {},
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: WeReadBottomBar(
                    visible: true,
                    controller: controller,
                    palette: palette,
                    onCatalog: () {},
                    onNotes: () {},
                    progressPanelBuilder:
                        (_) => WeReadProgressPanel(
                          palette: palette,
                          bookProgress: progress,
                          chapterTitle: '第二章 非常长的章节标题测试',
                          chapterIndex: 1,
                          chapterCount: 5,
                          chapterUnit: '页',
                          onSeekChapterUnit: (_) {},
                          onSelectChapter: (_) {},
                        ),
                    themePanelBuilder:
                        (_) => WeReadThemePanel(
                          palette: palette,
                          settings: const WeReadReaderSettings(
                            eyeCareMode: true,
                          ),
                          onSelectTheme: (_) {},
                          onUpdateSettings: (_) {},
                        ),
                    fontPanelBuilder:
                        (_) => WeReadFontPanel(
                          palette: palette,
                          settings: const WeReadReaderSettings(),
                          onUpdateSettings: (_) {},
                          onLayoutChanged: () async {},
                          onSwitchReaderType: (_) {},
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final tabKey in const [
        'weread-tab-progress',
        'weread-tab-theme',
        'weread-tab-font',
      ]) {
        await tester.tap(find.byKey(ValueKey(tabKey)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'overflow in $tabKey');
      }
      await tester.tap(find.byKey(const ValueKey('weread-open-spacing-picker')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflow in spacing sub-view');
      await tester.tap(find.byKey(const ValueKey('weread-font-sub-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-font-picker')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflow in font picker');
      await tester.tap(find.byKey(const ValueKey('weread-font-sub-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-turn-picker')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'overflow in turn mode');

      // Also verify SelectionPopover at 320x568 with 1.4x scale
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: seSize,
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Center(
              child: WeReadSelectionPopover(
                activeColor: ReaderMarkColor.blue,
                activeStyle: ReaderMarkStyle.highlight,
                hasExisting: true,
                existingNote: '很棒的一句话，记下来慢慢回味。',
                encoded: false,
                busy: false,
                onHighlight: (_, _) {},
                onRemove: () {},
                onCopy: () {},
                onNote: () {},
                onSearch: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'overflow in WeReadSelectionPopover at 1.4x',
      );
      controller.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadTopBar and WeReadBottomBar animate smoothly on first open',
    (tester) async {
      final controller = WeReadChromeController();
      var visible = false;
      late StateSetter updateState;

      await tester.pumpWidget(
        _buildHost(
          child: StatefulBuilder(
            builder: (context, setState) {
              updateState = setState;
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: WeReadTopBar(
                      visible: visible,
                      title: '动画测试',
                      palette: palette,
                      isBookmarked: false,
                      onBack: () {},
                      onToggleBookmark: () {},
                      onSearch: () {},
                      onMore: () {},
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: WeReadBottomBar(
                      visible: visible,
                      controller: controller,
                      palette: palette,
                      onCatalog: () {},
                      onNotes: () {},
                      progressPanelBuilder: (_) => const SizedBox.shrink(),
                      themePanelBuilder: (_) => const SizedBox.shrink(),
                      fontPanelBuilder: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );

      updateState(() => visible = true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final topMid =
          tester
              .widget<FractionalTranslation>(
                find.descendant(
                  of: find.byType(WeReadTopBar),
                  matching: find.byType(FractionalTranslation),
                ),
              )
              .translation
              .dy;
      final bottomMid =
          tester
              .widget<FractionalTranslation>(
                find.descendant(
                  of: find.byType(WeReadBottomBar),
                  matching: find.byType(FractionalTranslation),
                ).first,
              )
              .translation
              .dy;
      expect(topMid, inExclusiveRange(-1.0, 0.0));
      expect(bottomMid, inExclusiveRange(0.0, 1.0));

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      controller.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer (3 tabs with badges), SearchSheet, and MoreSheet fit 320x568 @ 1.4x',
    (tester) async {
      const seSize = Size(320, 568);
      await tester.binding.setSurfaceSize(seSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      await store.addBookmark(
        '100',
        const ReaderMarkLocation(
          (aid: '100', cid: 'c1'),
          '第一章 隧道',
          ReaderMarkAxis.text,
          0,
        ),
        quote: '穿过县界长长的隧道',
        pageNumber: 1,
      );
      await store.saveHighlight(
        '100',
        const ReaderMarkLocation(
          (aid: '100', cid: 'c1'),
          '第一章 隧道',
          ReaderMarkAxis.text,
          8,
        ),
        quote: '便是雪国。',
        color: ReaderMarkColor.green,
        note: '开篇',
        pageNumber: 1,
      );
      final volumes = _sampleVolumes('100');

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: seSize,
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Builder(
              builder:
                  (context) => Column(
                    children: [
                      TextButton(
                        onPressed: () => showWeReadCatalogDrawer(
                          context,
                          novelInfo: _sampleNovel(),
                          source: SourceId.wenku8,
                          volumes: volumes,
                          currentAid: '100',
                          currentCid: 'c1',
                          bookProgress: WeReadBookProgress(
                            volumes: volumes,
                            currentAid: '100',
                            currentCid: 'c1',
                            chapterFraction: 0.3,
                          ),
                          palette: palette,
                          markStore: store,
                          bookId: '100',
                          isCurrentBookmarked: true,
                          onToggleCurrentBookmark: () async {},
                          readingTimeText: '已读 1 小时 12 分',
                        ),
                        child: const Text('drawer'),
                      ),
                      TextButton(
                        onPressed: () => showWeReadSearchSheet(
                          context,
                          volumes: volumes,
                          source: SourceId.localEpub,
                          palette: palette,
                          initialQuery: '隧道',
                          loadChapterText:
                              (_, _) async => '穿过县界长长的隧道，便是雪国。',
                        ),
                        child: const Text('search'),
                      ),
                      TextButton(
                        onPressed: () => showWeReadMoreSheet(
                          context,
                          novelInfo: _sampleNovel(),
                          source: SourceId.wenku8,
                          palette: palette,
                          bookProgress: WeReadBookProgress(
                            volumes: volumes,
                            currentAid: '100',
                            currentCid: 'c1',
                            chapterFraction: 0.3,
                          ),
                          readSettings: () => const WeReadReaderSettings(),
                          onUpdateSettings: (_) {},
                          readPreferences: () => const SettingsPreferences(),
                          onUpdatePreferences: (_) {},
                          readPageEffect: () => ReaderPageEffect.slide,
                          onSetPageEffect: (_) {},
                          onStartAutoRead: () {},
                          onExportNotes: () {},
                          onResetTypography: () async {},
                          onLayoutChanged: () async {},
                          readingTimeText: '已读 1 小时 12 分',
                        ),
                        child: const Text('more'),
                      ),
                    ],
                  ),
            ),
          ),
        ),
      );

      // Drawer + live count badges across all 3 tabs
      await tester.tap(find.text('drawer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-tab-notes')).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('已读 1 小时 12 分'), findsOneWidget);
      expect(find.text('笔记 1'), findsOneWidget);
      expect(find.text('书签 1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('weread-drawer-tab-notes')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('weread-drawer-tab-bookmarks')),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'drawer overflow');
      await tester.tapAt(const Offset(160, 20));
      await tester.pumpAndSettle();

      // Search sheet
      await tester.tap(find.text('search'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'search overflow');
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // More sheet
      await tester.tap(find.text('more'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已读 1 小时 12 分'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'more sheet overflow');
      store.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeRead chrome respects iPhone landscape notch & home-indicator safe areas (844x390)',
    (tester) async {
      const landscape = Size(844, 390);
      await tester.binding.setSurfaceSize(landscape);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controller = WeReadChromeController();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: landscape,
            padding: EdgeInsets.only(left: 47, right: 47, bottom: 21),
          ),
          child: _buildHost(
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: WeReadTopBar(
                    visible: true,
                    title: '横屏安全区测试书名',
                    palette: palette,
                    isBookmarked: true,
                    onBack: () {},
                    onToggleBookmark: () {},
                    onSearch: () {},
                    onMore: () {},
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: WeReadBottomBar(
                    visible: true,
                    controller: controller,
                    palette: palette,
                    onCatalog: () {},
                    onNotes: () {},
                    progressPanelBuilder: (_) => const SizedBox.shrink(),
                    themePanelBuilder: (_) => const SizedBox.shrink(),
                    fontPanelBuilder: (_) => const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('weread-back'))).dx, greaterThanOrEqualTo(47));
      expect(tester.getBottomRight(find.byKey(const ValueKey('weread-more'))).dx, lessThanOrEqualTo(844 - 47));
      expect(tester.takeException(), isNull);
      controller.dispose();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadBatteryGlyph, ProgressPanel boundaries, and FontPanel A-/A+ bounds behave cleanly',
    (tester) async {
      final singleVolume = [
        Volume(
          id: 'v1',
          title: '目录',
          chapters: [Chapter(aid: '100', cid: 'only', title: '单章', url: '')],
        ),
      ];
      final singleProgress = WeReadBookProgress(
        volumes: singleVolume,
        currentAid: '100',
        currentCid: 'only',
        chapterFraction: 0.5,
      );
      final fontSize = FontSizeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      await fontSize.updateFontSize(12);
      addTearDown(fontSize.close);

      await tester.pumpWidget(
        _buildHost(
          fontSizeCubit: fontSize,
          child: Column(
            children: [
              Row(
                children: [
                  WeReadBatteryGlyph(
                    level: 0.0,
                    charging: false,
                    color: palette.ink,
                  ),
                  WeReadBatteryGlyph(
                    level: 0.15,
                    charging: false,
                    color: palette.ink,
                  ),
                  WeReadBatteryGlyph(
                    level: 0.80,
                    charging: true,
                    color: palette.ink,
                  ),
                ],
              ),
              WeReadProgressPanel(
                palette: palette,
                bookProgress: singleProgress,
                chapterTitle: '单章',
                chapterIndex: 0,
                chapterCount: 1,
                chapterUnit: '页',
                onSeekChapterUnit: (_) {},
                onSelectChapter: (_) {},
              ),
              WeReadFontPanel(
                palette: palette,
                settings: const WeReadReaderSettings(),
                onUpdateSettings: (_) {},
                onLayoutChanged: () async {},
                onSwitchReaderType: (_) {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Prev & Next disabled on single-chapter book
      expect(
        tester
            .widget<WeReadPressable>(
              find.byKey(const ValueKey('weread-prev-chapter')),
            )
            .onTap,
        isNull,
      );
      expect(
        tester
            .widget<WeReadPressable>(
              find.byKey(const ValueKey('weread-next-chapter')),
            )
            .onTap,
        isNull,
      );

      // Font size clamps cleanly at 12 (A- stays at 12) and increments with A+
      await tester.tap(find.byKey(const ValueKey('weread-font-dec')));
      await tester.pump();
      expect(fontSize.state, 12);
      await tester.tap(find.byKey(const ValueKey('weread-font-inc')));
      await tester.pump();
      expect(fontSize.state, 13);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadPullBookmarkHost cancels mid-drag disable, SelectionPopover fits narrow widths, AutoReadBar fits SE 1.4x, and MoreSheet confirms typography reset inline',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );

      // 1. Pull bookmark cancels cleanly if disabled mid-drag
      var toggles = 0;
      final enabled = ValueNotifier<bool>(true);
      addTearDown(enabled.dispose);
      await tester.pumpWidget(
        _buildHost(
          child: ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder:
                (_, value, _) => WeReadPullBookmarkHost(
                  enabled: value,
                  isBookmarked: false,
                  palette: palette,
                  onToggleBookmark: () async => toggles++,
                  child: const SizedBox.expand(key: ValueKey('pull-canvas')),
                ),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(200, 120));
      await gesture.moveBy(const Offset(0, 100));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('weread-pull-bookmark-ribbon')),
        findsOneWidget,
      );
      enabled.value = false;
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(toggles, 0);
      expect(
        find.byKey(const ValueKey('weread-pull-bookmark-ribbon')),
        findsNothing,
      );

      // 2. SelectionPopover respects tight maxWidth (280pt) without overflowing
      await tester.pumpWidget(
        _buildHost(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: WeReadSelectionPopover(
                activeColor: ReaderMarkColor.green,
                activeStyle: ReaderMarkStyle.underline,
                hasExisting: false,
                existingNote: '',
                encoded: false,
                busy: false,
                onHighlight: (_, _) {},
                onRemove: () {},
                onCopy: () {},
                onNote: () {},
                onSearch: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 3. AutoReadBar fits cleanly at 320x568 with 1.4x text scale
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: WeReadAutoReadBar(
                palette: palette,
                paused: false,
                speedLabel: '每页 8 秒',
                value: 8,
                min: 3,
                max: 60,
                onSpeedChanged: (_) {},
                onDecrease: () {},
                onIncrease: () {},
                onTogglePause: () {},
                onExit: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 4. MoreSheet shows inline confirmation after reset typography
      var resetCount = 0;
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-more-test'),
                  onPressed:
                      () => showWeReadMoreSheet(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        palette: palette,
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.25,
                        ),
                        readSettings: () => const WeReadReaderSettings(),
                        onUpdateSettings: (_) {},
                        readPreferences: () => const SettingsPreferences(),
                        onUpdatePreferences: (_) {},
                        readPageEffect: () => ReaderPageEffect.slide,
                        onSetPageEffect: (_) {},
                        onStartAutoRead: () {},
                        onExportNotes: () {},
                        onResetTypography: () async => resetCount++,
                        onLayoutChanged: () async {},
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-more-test')));
      await tester.pumpAndSettle();
      final resetFinder = find.byKey(const ValueKey('weread-reset-typography'));
      await tester.ensureVisible(resetFinder);
      await tester.tap(resetFinder);
      await tester.pump();
      expect(resetCount, 1);
      expect(find.text('已恢复默认排版'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1700));
      expect(find.text('恢复默认排版'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'Corner bookmark ribbon, progress scrub badge, forcePaged scroll guard, and reactive bookmark tab work cleanly',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );

      // 1. Corner bookmark ribbon visibility
      final showCorner = ValueNotifier<bool>(true);
      addTearDown(showCorner.dispose);
      await tester.pumpWidget(
        _buildHost(
          child: ValueListenableBuilder<bool>(
            valueListenable: showCorner,
            builder:
                (_, visible, _) => WeReadPullBookmarkHost(
                  enabled: true,
                  isBookmarked: true,
                  showCornerRibbon: visible,
                  palette: palette,
                  onToggleBookmark: () async {},
                  child: const SizedBox.expand(),
                ),
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('weread-bookmark-corner-ribbon')),
        findsOneWidget,
      );
      // Hides while actively pulling down
      final drag = await tester.startGesture(const Offset(200, 120));
      await drag.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('weread-bookmark-corner-ribbon')),
        findsNothing,
      );
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('weread-bookmark-corner-ribbon')),
        findsOneWidget,
      );
      // Hides when showCornerRibbon is false (controls open / selecting)
      showCorner.value = false;
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('weread-bookmark-corner-ribbon')),
        findsNothing,
      );

      // 2. Progress scrub badge appears while dragging slider and clears on release
      await tester.pumpWidget(
        _buildHost(
          child: WeReadProgressPanel(
            palette: palette,
            bookProgress: WeReadBookProgress(
              volumes: _sampleVolumes('1'),
              currentAid: '1',
              currentCid: 'c1',
              chapterFraction: 0.1,
            ),
            chapterTitle: '第一章',
            chapterIndex: 0,
            chapterCount: 5,
            chapterUnit: '页',
            onSeekChapterUnit: (_) {},
            onSelectChapter: (_) {},
          ),
        ),
      );
      expect(
        find.byKey(const ValueKey('weread-progress-scrub-badge')),
        findsNothing,
      );
      final sliderRect = tester.getRect(
        find.byKey(const ValueKey('weread-progress-slider')),
      );
      final scrub = await tester.startGesture(
        Offset(sliderRect.center.dx - 40, sliderRect.center.dy),
      );
      await scrub.moveBy(const Offset(100, 0));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('weread-progress-scrub-badge')),
        findsOneWidget,
      );
      await scrub.up();
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('weread-progress-scrub-badge')),
        findsNothing,
      );

      // 3. WeReadFontPanel(allowScrollMode: false) disables scroll mode pill
      ReaderType? switched;
      await tester.pumpWidget(
        _buildHost(
          child: WeReadFontPanel(
            palette: palette,
            settings: const WeReadReaderSettings(),
            onUpdateSettings: (_) {},
            onLayoutChanged: () async {},
            onSwitchReaderType: (t) => switched = t,
            allowScrollMode: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-turn-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-turn-scroll')));
      await tester.pump();
      expect(switched, isNull);

      // 4. Bookmarks tab shows 当前页 badge and reactively updates toggle button after delete
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(store.dispose);
      final currentLoc = ReaderMarkLocation(
        (aid: '1', cid: 'c1'),
        '第一章',
        ReaderMarkAxis.text,
        0,
      );
      await store.addBookmark('1', currentLoc, quote: '当前页摘录');

      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-drawer-bm-test'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: _sampleVolumes('1'),
                        currentAid: '1',
                        currentCid: 'c1',
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.1,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '1',
                        isCurrentBookmarked: true,
                        onToggleCurrentBookmark: () async {},
                        isOnCurrentPage: (loc) => loc == currentLoc,
                        initialTab: 2,
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-drawer-bm-test')));
      await tester.pumpAndSettle();
      expect(find.text('当前页'), findsOneWidget);
      expect(find.text('移除当前页书签'), findsOneWidget);

      final bmId = store.marks('1').first.id;
      await store.remove('1', bmId);
      await tester.pumpAndSettle();
      expect(find.text('添加当前页书签'), findsOneWidget);
      expect(find.text('还没有书签'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadSearchSheet shows recent history, clears it, and marks current chapter hits; WeReadBookInfoSheet renders cleanly at SE 1.4x',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      final recorded = <String>[];
      var cleared = false;
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-search-history-test'),
                  onPressed:
                      () => showWeReadSearchSheet(
                        context,
                        volumes: _sampleVolumes('1'),
                        source: SourceId.localEpub,
                        palette: palette,
                        currentAid: '1',
                        currentCid: 'c1',
                        currentChapterText: '雪国列车穿过长长的隧道。',
                        recentQueries: const ['隧道', '驹子'],
                        onRecordQuery: recorded.add,
                        onClearRecentQueries: () => cleared = true,
                        loadChapterText: (_, _) async => null,
                      ),
                  child: const Text('search'),
                ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-search-history-test')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-search-recent-0')), findsOneWidget);
      expect(find.text('最近搜索'), findsOneWidget);

      // Tapping a recent query runs search and marks current-chapter hit
      await tester.tap(find.byKey(const ValueKey('weread-search-recent-0')));
      await tester.pumpAndSettle();
      expect(recorded, contains('隧道'));
      expect(find.text('当前章'), findsOneWidget);

      // Close and reopen to verify clear button
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('open-search-history-test')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-search-clear-recent')));
      await tester.pump();
      expect(cleared, isTrue);
      expect(find.text('最近搜索'), findsNothing);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // WeReadBookInfoSheet at 320x568 @ 1.4x text scale
      var addedToShelf = false;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Builder(
              builder:
                  (context) => TextButton(
                    key: const ValueKey('open-book-info-test'),
                    onPressed:
                        () => showWeReadBookInfoSheet(
                          context,
                          novelInfo: _sampleNovel(),
                          source: SourceId.wenku8,
                          bookProgress: WeReadBookProgress(
                            volumes: _sampleVolumes('1'),
                            currentAid: '1',
                            currentCid: 'c1',
                            chapterFraction: 0.25,
                          ),
                          palette: palette,
                          readingTimeText: '已读 42 分钟',
                          noteCount: 3,
                          bookmarkCount: 2,
                          showAddToShelf: true,
                          onAddToShelf: () async => addedToShelf = true,
                        ),
                    child: const Text('info'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-book-info-test')));
      await tester.pumpAndSettle();
      expect(find.text('已读 42 分钟'), findsOneWidget);
      expect(find.text('3 / 2'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const ValueKey('weread-book-info-add-shelf')));
      await tester.pumpAndSettle();
      expect(addedToShelf, isTrue);
      expect(find.text('已在书架'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('weread-book-info-continue')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer NotesTab supports keyword search, time/chapter sort toggle, and full filter reset',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(store.dispose);

      // Save note in chapter 1 first (older), then chapter 2 (newer) so
      // 按时间 puts 第二章 first and 按章节 flips 第一章 first!
      final locCh1 = ReaderMarkLocation(
        (aid: '1', cid: 'c1'),
        '第一章',
        ReaderMarkAxis.text,
        5,
      );
      final locCh2 = ReaderMarkLocation(
        (aid: '1', cid: 'c2'),
        '第二章',
        ReaderMarkAxis.text,
        10,
      );
      await tester.runAsync(() async {
        await store.saveHighlight(
          '1',
          locCh1,
          quote: '列车穿过雪原',
          color: ReaderMarkColor.blue,
          style: ReaderMarkStyle.underline,
          note: '令人印象深刻的开场',
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await store.saveHighlight(
          '1',
          locCh2,
          quote: '夜晚的银河闪烁',
          color: ReaderMarkColor.yellow,
          style: ReaderMarkStyle.highlight,
        );
      });

      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-notes-search-sort-test'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: _sampleVolumes('1'),
                        currentAid: '1',
                        currentCid: 'c1',
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.2,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '1',
                        isCurrentBookmarked: false,
                        onToggleCurrentBookmark: () async {},
                        initialTab: 1,
                      ),
                  child: const Text('notes'),
                ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-notes-search-sort-test')));
      await tester.pumpAndSettle();

      // Default sort is chapter (第一章 above 第二章)
      expect(find.text('按章节排序'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('第一章')).dy,
        lessThan(tester.getTopLeft(find.text('第二章')).dy),
      );

      // Toggle to 按时间排序 -> 第二章 flips above 第一章!
      await tester.tap(find.byKey(const ValueKey('weread-notes-sort')));
      await tester.pumpAndSettle();
      expect(find.text('按时间排序'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('第二章')).dy,
        lessThan(tester.getTopLeft(find.text('第一章')).dy),
      );

      // Open note search input via 搜索笔记 strip button
      await tester.tap(find.text('搜索笔记'));
      await tester.pumpAndSettle();

      // Search excerpt keyword filters to 第二章 only
      await tester.enterText(
        find.byKey(const ValueKey('weread-notes-search')),
        '银河',
      );
      await tester.pumpAndSettle();
      expect(find.text('第二章'), findsOneWidget);
      expect(find.text('第一章'), findsNothing);

      // Search note text filters to 第一章 only
      await tester.enterText(
        find.byKey(const ValueKey('weread-notes-search')),
        '开场',
      );
      await tester.pumpAndSettle();
      expect(find.text('第一章'), findsOneWidget);
      expect(find.text('第二章'), findsNothing);

      // Unmatched query shows empty state + 清除筛选 resets search & restores all
      await tester.enterText(
        find.byKey(const ValueKey('weread-notes-search')),
        '不存在的词',
      );
      await tester.pumpAndSettle();
      expect(find.text('无筛选结果'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('weread-notes-clear-filter')));
      await tester.pumpAndSettle();
      expect(find.text('第一章'), findsOneWidget);
      expect(find.text('第二章'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadReaderHeader and scroll-mode WeReadReaderFooter respect landscape notch safe areas and render fade gradient',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(844, 390),
            padding: EdgeInsets.only(left: 47, right: 47, top: 0, bottom: 21),
          ),
          child: _buildHost(
            child: Stack(
              children: [
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: WeReadReaderHeader(
                    title: '第一章 景观标题',
                    color: Color(0xFF262626),
                    backgroundColor: Color(0xFFFFFFFF),
                    horizontalPadding: 20,
                    rightHorizontalPadding: 24,
                    topOffset: 4,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: WeReadReaderFooter(
                    pageLabel: '本章 42% · 全书 12.0%',
                    color: const Color(0xFF262626),
                    backgroundColor: const Color(0xFFFFFFFF),
                    horizontalPadding: 20,
                    rightHorizontalPadding: 24,
                    now: () => DateTime(2026, 12, 29, 13, 30),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final headerRect = tester.getRect(find.text('第一章 景观标题'));
      final clockRect = tester.getRect(find.byKey(const ValueKey('reader-clock')));
      final pageRect = tester.getRect(
        find.byKey(const ValueKey('reader-page-number')),
      );
      expect(headerRect.left, greaterThanOrEqualTo(47 + 20));
      expect(headerRect.right, lessThanOrEqualTo(844 - 47 - 24));
      expect(clockRect.left, greaterThanOrEqualTo(47 + 20));
      expect(pageRect.right, lessThanOrEqualTo(844 - 47 - 24));
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadBookmarksTab sorts by time and chapter and WeReadTopBar title triggers book info callback',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      var titleTapped = 0;
      await tester.pumpWidget(
        _buildHost(
          child: WeReadTopBar(
            visible: true,
            title: '雪国',
            palette: palette,
            isBookmarked: false,
            onBack: () {},
            onTapTitle: () => titleTapped++,
            onToggleBookmark: () {},
            onSearch: () {},
            onMore: () {},
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('weread-top-title')));
      await tester.pump();
      expect(titleTapped, 1);

      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(store.dispose);

      await tester.runAsync(() async {
        await store.addBookmark(
          '1',
          ReaderMarkLocation(
            (aid: '1', cid: 'c1'),
            '第一章',
            ReaderMarkAxis.text,
            0,
          ),
          quote: '第一处书签',
        );
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await store.addBookmark(
          '1',
          ReaderMarkLocation(
            (aid: '1', cid: 'c2'),
            '第二章',
            ReaderMarkAxis.text,
            0,
          ),
          quote: '第二处书签',
        );
      });

      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-bm-sort-test'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: _sampleVolumes('1'),
                        currentAid: '1',
                        currentCid: 'c1',
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.2,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '1',
                        isCurrentBookmarked: true,
                        onToggleCurrentBookmark: () async {},
                        initialTab: 2,
                      ),
                  child: const Text('bm'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-bm-sort-test')));
      await tester.pumpAndSettle();

      // Default sort is chapter (第一章 above 第二章)
      expect(
        tester.getTopLeft(find.text('第一章')).dy,
        lessThan(tester.getTopLeft(find.text('第二章')).dy),
      );
      await tester.tap(find.byKey(const ValueKey('weread-bookmarks-sort')));
      await tester.pumpAndSettle();
      expect(find.text('按时间'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('第二章')).dy,
        lessThan(tester.getTopLeft(find.text('第一章')).dy),
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer handles mark store write failures gracefully on delete',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      final memory = <String, String>{};
      var failWrites = false;
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async {
          if (failWrites) throw StateError('disk full');
          memory[k] = v;
        },
      );
      addTearDown(store.dispose);

      await store.addBookmark(
        '1',
        ReaderMarkLocation(
          (aid: '1', cid: 'c1'),
          '第一章',
          ReaderMarkAxis.text,
          0,
        ),
        quote: '无法删除的书签',
      );
      failWrites = true;

      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-bm-error-test'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: _sampleVolumes('1'),
                        currentAid: '1',
                        currentCid: 'c1',
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.2,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '1',
                        isCurrentBookmarked: true,
                        onToggleCurrentBookmark: () async {},
                        initialTab: 2,
                      ),
                  child: const Text('bm'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-bm-error-test')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.delete).evaluate().isNotEmpty
          ? find.byIcon(Icons.delete).first
          : find.byType(IconButton).last);
      await tester.pumpAndSettle();

      expect(find.text('删除书签失败，请重试'), findsOneWidget);
      final row = find.byKey(ValueKey('weread-bookmark-${store.marks('1').single.id}'));
      await tester.drag(row, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(row, findsOneWidget);
      expect(tester.getCenter(row).dx, greaterThan(0));
      expect(store.marks('1'), hasLength(1));
      failWrites = false;
      await tester.drag(row, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(row, findsNothing);
      expect(store.marks('1'), isEmpty);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadBookInfoSheet handles add-to-shelf failures gracefully without flipping state',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-info-fail-test'),
                  onPressed:
                      () => showWeReadBookInfoSheet(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        bookProgress: WeReadBookProgress(
                          volumes: _sampleVolumes('1'),
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.2,
                        ),
                        palette: palette,
                        showAddToShelf: true,
                        onAddToShelf: () async {
                          throw StateError('db error');
                        },
                      ),
                  child: const Text('info'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-info-fail-test')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-book-info-add-shelf')));
      await tester.pumpAndSettle();
      expect(find.text('加入书架'), findsOneWidget);
      expect(find.text('已在书架'), findsNothing);
      expect(find.text('加入书架失败'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer TocTab shows volume chapter counts, collapses/expands, and auto-expands on locate',
    (tester) async {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFFFFFFF),
        textColor: const Color(0xFF262626),
        isDark: false,
      );
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(store.dispose);

      final multiVolumes = [
        Volume(
          id: 'v1',
          title: '第一卷',
          chapters: [
            Chapter(aid: '1', cid: 'c1', title: '第一章 序幕', url: ''),
            Chapter(aid: '1', cid: 'c2', title: '第二章 初雪', url: ''),
          ],
        ),
        Volume(
          id: 'v2',
          title: '第二卷',
          chapters: [
            Chapter(aid: '1', cid: 'c3', title: '第三章 旅途', url: ''),
          ],
        ),
      ];

      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-toc-collapse-test'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: multiVolumes,
                        currentAid: '1',
                        currentCid: 'c1',
                        bookProgress: WeReadBookProgress(
                          volumes: multiVolumes,
                          currentAid: '1',
                          currentCid: 'c1',
                          chapterFraction: 0.1,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '1',
                        isCurrentBookmarked: false,
                        onToggleCurrentBookmark: () async {},
                      ),
                  child: const Text('toc'),
                ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-toc-collapse-test')));
      await tester.pumpAndSettle();

      expect(find.text('2 章'), findsOneWidget);
      expect(find.text('1 章'), findsOneWidget);
      expect(find.text('第一章 序幕'), findsOneWidget);

      // Collapse volume 1 -> chapters hide
      await tester.tap(find.byKey(const ValueKey('weread-toc-vol-0:v1')));
      await tester.pumpAndSettle();
      expect(find.text('第一章 序幕'), findsNothing);
      expect(find.text('第三章 旅途'), findsOneWidget);

      // Locate auto-expands collapsed current volume 1
      await tester.tap(find.byKey(const ValueKey('weread-drawer-locate')));
      await tester.pumpAndSettle();
      expect(find.text('第一章 序幕'), findsOneWidget);

      // Collapse again, then tap again to expand manually
      await tester.tap(find.byKey(const ValueKey('weread-toc-vol-0:v1')));
      await tester.pumpAndSettle();
      expect(find.text('第一章 序幕'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('weread-toc-vol-0:v1')));
      await tester.pumpAndSettle();
      expect(find.text('第一章 序幕'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadReadingDetailSheet displays status pills, offline stats, and monthly bars cleanly at SE 1.4x',
    (tester) async {
      const seSize = Size(320, 568);
      await tester.binding.setSurfaceSize(seSize);
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String? selectedState;
      final stats = WeReadBookReadingStats(
        totalSeconds: 5820,
        readingDays: 4,
        longestDaySeconds: 2400,
        firstReadAt: DateTime(2026, 12, 1),
        lastReadAt: DateTime(2026, 12, 29),
        longestDayDate: DateTime(2026, 12, 18),
        monthlySeconds: const [
          (year: 2026, month: 12, seconds: 4200),
          (year: 2026, month: 11, seconds: 1620),
        ],
      );

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: seSize,
            textScaler: TextScaler.linear(1.4),
          ),
          child: _buildHost(
            child: Builder(
              builder:
                  (context) => TextButton(
                    key: const ValueKey('open-reading-detail'),
                    onPressed:
                        () => showWeReadReadingDetailSheet(
                          context,
                          novelInfo: _sampleNovel(),
                          source: SourceId.wenku8,
                          bookId: '100',
                          stats: stats,
                          palette: palette,
                          noteCount: 3,
                          currentReadState: 'reading',
                          onSelectReadState: (s) => selectedState = s,
                        ),
                    child: const Text('detail'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-reading-detail')));
      await tester.pumpAndSettle();
      expect(find.text('标记阅读状态'), findsOneWidget);
      expect(find.text('雪国'), findsOneWidget);
      expect(find.text('在读'), findsOneWidget);
      expect(find.text('读过'), findsOneWidget);
      expect(find.text('读完'), findsOneWidget);
      await tester.tap(find.text('读完'));
      await tester.pumpAndSettle();
      expect(selectedState, 'finished');
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadBottomTabStrip renders custom WeRead glyphs (no compass icon) and switches cleanly',
    (tester) async {
      await tester.pumpWidget(
        _buildHost(
          child: WeReadBottomTabStrip(
            palette: palette,
            activeIndex: 1,
            onCatalog: () {},
            onNotes: () {},
            onProgress: () {},
            onTheme: () {},
            onFont: () {},
          ),
        ),
      );
      expect(find.byKey(const ValueKey('weread-glyph-catalog')), findsOneWidget);
      expect(find.byKey(const ValueKey('weread-glyph-notes')), findsOneWidget);
      expect(find.byKey(const ValueKey('weread-glyph-progress')), findsOneWidget);
      expect(find.byKey(const ValueKey('weread-glyph-theme')), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.compass), findsNothing);
      expect(find.byIcon(CupertinoIcons.compass_fill), findsNothing);
      expect(find.text('A'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadPillSlider reserves edge insets and shows live drag label on oval thumb',
    (tester) async {
      double value = 22;
      await tester.pumpWidget(
        _buildHost(
          child: StatefulBuilder(
            builder:
                (context, setState) => Center(
                  child: SizedBox(
                    width: 240,
                    child: WeReadPillSlider(
                      key: const ValueKey('test-oval-slider'),
                      value: value,
                      min: 8,
                      max: 60,
                      height: 38,
                      thumbWidth: 46,
                      thumbHeight: 38,
                      trackColor: palette.pillTrackBg,
                      thumbColor: palette.thumbColor,
                      thumbLabel: '边距',
                      dragThumbLabelBuilder: (v) => '${v.round()}',
                      onChanged: (v) => setState(() => value = v),
                    ),
                  ),
                ),
          ),
        ),
      );
      expect(find.text('边距'), findsOneWidget);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('test-oval-slider'))),
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      expect(find.text('边距'), findsNothing);
      expect(find.text('${value.round()}'), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('边距'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadThemePanel and WeReadFontPanel use WeReadCompactPillSlider instead of raw Material Slider',
    (tester) async {
      await tester.pumpWidget(
        _buildHost(
          child: WeReadThemePanel(
            palette: palette,
            settings: const WeReadReaderSettings(eyeCareMode: true),
            onSelectTheme: (_) {},
            onUpdateSettings: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(WeReadCompactPillSlider), findsOneWidget);

      await tester.pumpWidget(
        _buildHost(
          child: WeReadFontPanel(
            palette: palette,
            settings: const WeReadReaderSettings(),
            onUpdateSettings: (_) {},
            onLayoutChanged: () async {},
            onSwitchReaderType: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-spacing-picker')));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNothing);
      expect(find.byType(WeReadCompactPillSlider), findsNWidgets(4));
      await tester.tap(find.byKey(const ValueKey('weread-font-sub-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-font-picker')));
      await tester.pumpAndSettle();
      expect(find.byType(WeReadSlidingSegmentedControl<int>), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeReadCatalogDrawer displays progress percentage on current row and supports drag-to-dismiss',
    (tester) async {
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(store.dispose);

      final volumes = _sampleVolumes('100');
      await tester.pumpWidget(
        _buildHost(
          child: Builder(
            builder:
                (context) => TextButton(
                  key: const ValueKey('open-drag-toc'),
                  onPressed:
                      () => showWeReadCatalogDrawer(
                        context,
                        novelInfo: _sampleNovel(),
                        source: SourceId.wenku8,
                        volumes: volumes,
                        currentAid: '100',
                        currentCid: 'c2',
                        bookProgress: WeReadBookProgress(
                          volumes: volumes,
                          currentAid: '100',
                          currentCid: 'c2',
                          chapterFraction: 0.5,
                        ),
                        palette: palette,
                        markStore: store,
                        bookId: '100',
                        isCurrentBookmarked: false,
                        onToggleCurrentBookmark: () async {},
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('open-drag-toc')));
      await tester.pumpAndSettle();
      expect(find.text('当前读到'), findsOneWidget);
      expect(find.text('50.0%'), findsOneWidget);

      await tester.drag(
        find.byKey(const ValueKey('weread-catalog-drag-handle')),
        const Offset(0, 180),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-catalog-drag-handle')), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

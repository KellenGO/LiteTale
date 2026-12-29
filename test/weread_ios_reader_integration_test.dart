import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/screen_keep_on.dart' show shouldKeepScreenOn;
import 'package:wild/cubits/volume_control_cubit.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/html_reader_page.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_cubit.dart';
import 'package:wild/pages/novel/reader_page.dart';
import 'package:wild/pages/novel/reader_route.dart';
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' as api;
import 'package:wild/src/rust/api/wenku8.dart' show PageStatsNovelCover;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/widgets/reader_cover_view.dart';
import 'package:wild/widgets/weread/weread_bottom_bar.dart';
import 'package:wild/widgets/weread/weread_top_bar.dart';

class _FakeBookSource implements BookSource {
  _FakeBookSource(this.id, this.chapters);
  @override
  final SourceId id;
  final Map<String, String> chapters;

  @override
  Future<SourceChapter> chapter(String bookId, String chapterId) async =>
      SourceChapter(chapters[chapterId] ?? '默认测试正文。');

  @override
  Future<SourceBookDetail> detail(String bookId) => throw UnimplementedError();
  @override
  Future<List<HomeBlock>> discover() => throw UnimplementedError();
  @override
  Future<PageStatsNovelCover> search(String keyword, String type, int page) =>
      throw UnimplementedError();
}

NovelInfo _novel() => NovelInfo(
  title: '微信读书复刻测试',
  author: '测试作者',
  status: '连载中',
  finUpdate: '2026-12-29',
  imgUrl: '',
  introduce: '用于验证 iOS 微信读书界面与离线功能。',
  tags: const ['测试'],
  heat: '',
  trending: '',
  isAnimated: false,
);

List<Volume> _volumes(String aid) => [
  Volume(
    id: 'v1',
    title: '第一卷',
    chapters: [
      Chapter(aid: aid, cid: 'c1', title: '第一章 启程', url: ''),
      Chapter(aid: aid, cid: 'c2', title: '第二章 星空', url: ''),
      Chapter(aid: aid, cid: 'c3', title: '第三章 黎明', url: ''),
    ],
  ),
];

String _longChapter(String prefix) =>
    List.generate(60, (i) => '$prefix 第${i + 1}段：窗外夜色微凉，书页在灯下泛着柔和的光泽。').join('\n');

Widget _providers({
  required Widget child,
  required WeReadReaderSettingsCubit weRead,
  required SettingsPreferencesCubit prefs,
  required ThemeCubit theme,
  required ReaderTypeCubit readerType,
}) => MultiBlocProvider(
  providers: [
    BlocProvider.value(value: weRead),
    BlocProvider.value(value: prefs),
    BlocProvider.value(value: theme),
    BlocProvider.value(value: readerType),
    BlocProvider(create: (_) => FontSettingsCubit()),
    BlocProvider(
      create:
          (_) => FontSizeCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(create: (_) => FontWeightCubit()),
    BlocProvider(
      create:
          (_) => LineHeightCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create:
          (_) => ParagraphSpacingCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create:
          (_) => TopBarHeightCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create:
          (_) => BottomBarHeightCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create:
          (_) => LeftPaddingCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create:
          (_) => RightPaddingCubit(
            read: ({required key}) async => '',
            write: ({required key, required value}) async {},
          ),
    ),
    BlocProvider(
      create: (_) => ReaderCurlCubit(read: () async => '', write: (_) async {}),
    ),
    BlocProvider(create: (_) => ReaderBackgroundCubit()),
    BlocProvider(create: (_) => VolumeControlCubit()),
  ],
  child: MaterialApp(home: child),
);

Future<void> _openAndCloseBookInfo(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('weread-top-title')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('weread-book-info-continue')));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final isLocal in [false, true]) {
    final label = isLocal ? 'local EPUB' : 'online source';
    testWidgets(
      'WeRead iOS integration ($label): chrome, themes, eye-care, left-tap-next, bookmark, jump-back, and auto-read',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final sourceId = isLocal ? SourceId.localEpub : SourceId.lnovel;
        final aid = isLocal ? 'epub:${'b' * 64}' : 'lnv:weread-int-online';
        final oldSource = api.bookSources[sourceId]!;
        api.bookSources[sourceId] = _FakeBookSource(sourceId, {
          'c1': _longChapter('第一章'),
          'c2': _longChapter('第二章'),
          'c3': _longChapter('第三章'),
        });
        addTearDown(() => api.bookSources[sourceId] = oldSource);

        final weRead = WeReadReaderSettingsCubit(
          read: () async => '',
          write: (_) async {},
        );
        final prefs = SettingsPreferencesCubit(write: (_) async {});
        final theme = ThemeCubit(
          read: ({required key}) async => '',
          write: ({required key, required value}) async {},
        );
        final readerType = ReaderTypeCubit(
          read: ({required key}) async => '',
          write: ({required key, required value}) async {},
        );
        final memory = <String, String>{};
        final store = ReaderMarkStore(
          read: (k) async => memory[k] ?? '',
          write: (k, v) async => memory[k] = v,
        );
        addTearDown(() {
          weRead.close();
          prefs.close();
          theme.close();
          readerType.close();
          store.dispose();
        });

        await tester.pumpWidget(
          _providers(
            weRead: weRead,
            prefs: prefs,
            theme: theme,
            readerType: readerType,
            child: ReaderPage(
              aid: aid,
              cid: 'c1',
              initialTitle: '第一章 启程',
              volumes: _volumes(aid),
              novelInfo: _novel(),
              markStore: store,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cubit =
            tester.element(find.byType(ReaderCoverView)).read<ReaderCubit>();
        ReaderLoaded loaded() => cubit.state as ReaderLoaded;
        expect(loaded().cid, 'c1');
        expect(loaded().currentPageIndex, 0);

        // Center tap opens WeRead top and bottom bars
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
        expect(find.byType(WeReadTopBar), findsOneWidget);
        expect(find.byType(WeReadBottomBar), findsOneWidget);

        await _openAndCloseBookInfo(tester);

        // Bookmark toggle adds bookmark
        await tester.tap(find.byKey(const ValueKey('weread-bookmark-toggle')));
        await tester.pumpAndSettle();
        expect(store.marks(aid).where((m) => m.isBookmark), hasLength(1));

        // Let the bookmark confirmation leave before tapping the theme panel.
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle();

        // Switch dark/light via Theme panel (Screenshot 7: OLED moon card & white card)
        await tester.tap(find.byKey(const ValueKey('weread-tab-theme')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('weread-theme-oled')));
        await tester.pumpAndSettle();
        expect(theme.state.themeMode, ReaderThemeMode.dark);
        await tester.tap(find.byKey(const ValueKey('weread-theme-white')));
        await tester.pumpAndSettle();
        expect(theme.state.themeMode, ReaderThemeMode.light);

        // Theme panel: switch warm paper + toggle eye-care overlay (no ParentData error!)
        await tester.tap(find.byKey(const ValueKey('weread-theme-warm')));
        await tester.pumpAndSettle();
        expect(theme.state.lightBackgroundColor, const Color(0xFFF4ECD8));
        await tester.tap(find.byKey(const ValueKey('weread-eyecare-toggle')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('weread-eyecare-overlay')), findsOneWidget);

        // Progress panel: Next chapter creates Jump-Back anchor; tapping it restores c1
        await tester.tap(find.byKey(const ValueKey('weread-tab-progress')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('weread-next-chapter')));
        await tester.pumpAndSettle();
        expect(loaded().cid, 'c2');
        await tester.tap(find.byKey(const ValueKey('weread-jump-back')));
        await tester.pumpAndSettle();
        expect(loaded().cid, 'c1');

        // Left-tap-next-page setting advances page on left tap
        await weRead.update((c) => c.copyWith(leftTapNextPage: true));
        await tester.pumpAndSettle();
        // Tap paper to dismiss controls first
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
        expect(loaded().showControls, isFalse);
        await tester.tapAt(const Offset(40, 422));
        await tester.pumpAndSettle();
        expect(loaded().currentPageIndex, 1);

        // Start auto-reading via More sheet, advance one page after duration, then exit
        await weRead.update((c) => c.copyWith(autoPageTurnSeconds: 3));
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('weread-more')));
        await tester.pumpAndSettle();
        expect(find.text(isLocal ? '本地书籍' : '刷新本章'), findsOneWidget);
        final footerRow = find.ancestor(
          of: find.text('显示页脚时间与电量'),
          matching: find.byType(Row),
        ).first;
        final toggle = find.descendant(
          of: footerRow,
          matching: find.byType(CupertinoSwitch),
        );
        final before = weRead.state;
        for (final enabled in [false, true]) {
          tester.widget<CupertinoSwitch>(toggle).onChanged!(enabled);
          await tester.pumpAndSettle();
          expect(prefs.state.showReaderFooter, enabled);
          expect(weRead.state, same(before));
        }
        await tester.tap(find.byKey(const ValueKey('weread-more-auto-read')));
        await tester.pumpAndSettle();
        for (var i = 0; i < 34; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.pumpAndSettle();
        expect(loaded().currentPageIndex, greaterThanOrEqualTo(2));

        if (!isLocal) {
          cubit.onPageChanged(loaded().pages.length - 1);
          await tester.pumpAndSettle();
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          expect(loaded().cid, 'c2');
          await tester.pump(const Duration(seconds: 3));
          await tester.pumpAndSettle();
          expect(loaded().currentPageIndex, 1);
        }

        // Tap center shows AutoReadBar, tap exit
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('weread-auto-read-bar')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('weread-auto-exit')));
        await tester.pumpAndSettle();

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'NovelReaderHost live switches Paged <-> Scroll preserving active chapter on iOS',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final bridge = IosDeviceReaderBridge.instance;
      final writes = <double>[];
      IosDeviceReaderBridge.instance = IosDeviceReaderBridge(
        readBrightness: () async => 0.8,
        writeBrightness: (level) async {
          writes.add(level);
          return true;
        },
      );
      addTearDown(() => IosDeviceReaderBridge.instance = bridge);
      const aid = 'lnv:weread-live-switch';
      final oldSource = api.bookSources[SourceId.lnovel]!;
      api.bookSources[SourceId.lnovel] = _FakeBookSource(SourceId.lnovel, {
        'c1': _longChapter('第一章'),
        'c2': _longChapter('第二章'),
      });
      addTearDown(() => api.bookSources[SourceId.lnovel] = oldSource);

      final weRead = WeReadReaderSettingsCubit(
        read: () async => '',
        write: (_) async {},
      );
      final prefs = SettingsPreferencesCubit(write: (_) async {});
      final theme = ThemeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      final readerType = ReaderTypeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      addTearDown(() {
        weRead.close();
        prefs.close();
        theme.close();
        readerType.close();
      });

      await tester.pumpWidget(
        _providers(
          weRead: weRead,
          prefs: prefs,
          theme: theme,
          readerType: readerType,
          child: NovelReaderHost(
            aid: aid,
            cid: 'c2',
            initialTitle: '第二章 星空',
            volumes: _volumes(aid),
            novelInfo: _novel(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReaderPage), findsOneWidget);
      expect(find.byType(HtmlReaderPage), findsNothing);

      expect(shouldKeepScreenOn, isTrue);
      await weRead.update((c) => c.copyWith(
        keepScreenOn: false,
        followSystemBrightness: false,
        brightness: 0.3,
      ));
      await tester.pumpAndSettle();
      expect(shouldKeepScreenOn, isFalse);
      expect(writes, [0.3]);
      await weRead.update((c) => c.withSearchQuery('test'));
      await tester.pumpAndSettle();
      expect(writes, [0.3]);

      // Open WeRead Font panel -> 翻页方式 sub-view -> switch to 上下滚动
      await tester.tapAt(const Offset(195, 422));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-tab-font')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-turn-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-turn-scroll')));
      await tester.pumpAndSettle();
      expect(readerType.state, ReaderType.html);
      expect(find.byType(HtmlReaderPage), findsOneWidget);

      expect(shouldKeepScreenOn, isFalse);
      await weRead.update((c) => c.copyWith(keepScreenOn: true));
      await tester.pumpAndSettle();
      expect(shouldKeepScreenOn, isTrue);

      // Ensure controls are open in scroll mode -> jump to c1 via Prev chapter
      // WITHOUT scrolling, then switch back to 左右滑动 (paginated) and confirm c1 persists!
      if (find.byKey(const ValueKey('weread-tab-progress')).evaluate().isEmpty) {
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
      }
      await _openAndCloseBookInfo(tester);
      await tester.tap(find.byKey(const ValueKey('weread-tab-progress')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-prev-chapter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-tab-font')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-open-turn-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-turn-slide')));
      await tester.pumpAndSettle();
      expect(readerType.state, ReaderType.normal);
      expect(find.byType(ReaderPage), findsOneWidget);
      final cubit =
          tester.element(find.byType(ReaderCoverView)).read<ReaderCubit>();
      expect((cubit.state as ReaderLoaded).cid, 'c1');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeRead iPad spread (1024x768) renders dark OLED theme, centered bottom panels, and drawer cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      const aid = 'lnv:weread-ipad-spread';
      final oldSource = api.bookSources[SourceId.lnovel]!;
      api.bookSources[SourceId.lnovel] = _FakeBookSource(SourceId.lnovel, {
        'c1': _longChapter('平板双页'),
      });
      addTearDown(() => api.bookSources[SourceId.lnovel] = oldSource);

      final weRead = WeReadReaderSettingsCubit(
        read: () async => '',
        write: (_) async {},
      );
      final prefs = SettingsPreferencesCubit(write: (_) async {});
      final theme = ThemeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      await theme.setThemeMode(ReaderThemeMode.dark);
      await theme.updatePaperColors(
        dark: true,
        background: const Color(0xFF000000),
        text: const Color(0xFFA5A5AA),
      );
      final readerType = ReaderTypeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      addTearDown(() {
        weRead.close();
        prefs.close();
        theme.close();
        readerType.close();
      });

      await tester.pumpWidget(
        _providers(
          weRead: weRead,
          prefs: prefs,
          theme: theme,
          readerType: readerType,
          child: ReaderPage(
            aid: aid,
            cid: 'c1',
            initialTitle: '第一章 启程',
            volumes: _volumes(aid),
            novelInfo: _novel(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final cubit =
          tester.element(find.byType(ReaderCoverView)).read<ReaderCubit>();
      expect((cubit.state as ReaderLoaded).layout.isSpread, isTrue);

      // Open WeRead controls, cycle all 3 panels + More sheet + Search sheet
      await tester.tapAt(const Offset(512, 384));
      await tester.pumpAndSettle();
      for (final key in const [
        'weread-tab-progress',
        'weread-tab-theme',
        'weread-tab-font',
      ]) {
        await tester.tap(find.byKey(ValueKey(key)));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'iPad overflow in $key');
      }

      await tester.tap(find.byKey(const ValueKey('weread-more')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(80, 120));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('reader-catalog')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(900, 384));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'WeRead scroll mode syncs TopBar bookmark across offline Search and Jump-Back and ignores same-chapter drawer anchor',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      const aid = 'lnv:weread-scroll-search-sync';
      final oldSource = api.bookSources[SourceId.lnovel]!;
      final c1Text = _longChapter('第一章');
      final c2Text = _longChapter('第二章');
      api.bookSources[SourceId.lnovel] = _FakeBookSource(SourceId.lnovel, {
        'c1': c1Text,
        'c2': c2Text,
      });
      api.debugSeedReaderChapterCache(
        aid: aid,
        cid: 'c2',
        chapter: SourceChapter(c2Text),
      );
      addTearDown(() => api.bookSources[SourceId.lnovel] = oldSource);

      final weRead = WeReadReaderSettingsCubit(
        read: () async => '',
        write: (_) async {},
      );
      final prefs = SettingsPreferencesCubit(write: (_) async {});
      final theme = ThemeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      final readerType = ReaderTypeCubit(
        read: ({required key}) async => '',
        write: ({required key, required value}) async {},
      );
      await readerType.updateType(ReaderType.html);
      final memory = <String, String>{};
      final store = ReaderMarkStore(
        read: (k) async => memory[k] ?? '',
        write: (k, v) async => memory[k] = v,
      );
      addTearDown(() {
        weRead.close();
        prefs.close();
        theme.close();
        readerType.close();
        store.dispose();
      });

      final positions = <ReaderPositionSnapshot>[];
      await tester.pumpWidget(
        _providers(
          weRead: weRead,
          prefs: prefs,
          theme: theme,
          readerType: readerType,
          child: HtmlReaderPage(
            initialAid: aid,
            initialCid: 'c1',
            volumes: _volumes(aid),
            novelInfo: _novel(),
            markStore: store,
            onPositionChanged: positions.add,
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (find.byKey(const ValueKey('weread-bookmark-toggle')).evaluate().isEmpty) {
        await tester.tapAt(const Offset(195, 422));
        await tester.pumpAndSettle();
      }

      // Tapping the current chapter in the drawer should NOT create a jump-back anchor.
      await tester.tap(find.byKey(const ValueKey('reader-catalog')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('第一章 启程').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-jump-back')), findsNothing);

      // Bookmark top of c1 -> icon becomes filled.
      await tester.tap(find.byKey(const ValueKey('weread-bookmark-toggle')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('weread-bookmark-toggle')),
          matching: find.byIcon(CupertinoIcons.bookmark_fill),
        ),
        findsOneWidget,
      );

      // Offline Search jumps to c2 -> bookmark icon clears and Jump-Back appears.
      await tester.tap(find.byKey(const ValueKey('weread-search')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('weread-search-input')),
        '第二章 第30段',
      );
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weread-search-hit-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('weread-jump-back')), findsOneWidget);
      expect(positions.last.cid, 'c2');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('weread-bookmark-toggle')),
          matching: find.byIcon(CupertinoIcons.bookmark),
        ),
        findsOneWidget,
      );

      // Jump-Back returns to c1 -> position callback and bookmark icon sync again!
      await tester.tap(find.byKey(const ValueKey('weread-jump-back')));
      await tester.pumpAndSettle();
      expect(positions.last.cid, 'c1');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('weread-bookmark-toggle')),
          matching: find.byIcon(CupertinoIcons.bookmark_fill),
        ),
        findsOneWidget,
      );

      // Hide controls -> scroll-mode corner bookmark ribbon appears in immersive reading
      await tester.tapAt(const Offset(195, 422));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('weread-bookmark-corner-ribbon')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

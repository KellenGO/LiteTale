import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:wild/widgets/reader_chapter_sheet.dart';
import 'package:wild/widgets/reader_controls.dart';
import 'package:wild/widgets/reader_content_reveal.dart';
import 'package:wild/widgets/reader_settings_panel.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/pages/home/bookshelf_cubit.dart';
import 'package:wild/pages/novel/novel_downloading_page.dart';
import 'package:wild/pages/novel/reader_route.dart' show ReaderPositionSnapshot;
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/sources/source_api.dart' as source_api;
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_auto_read_bar.dart';
import 'package:wild/widgets/weread/weread_bottom_bar.dart';
import 'package:wild/widgets/weread/weread_catalog_drawer.dart';
import 'package:wild/widgets/weread/weread_chrome_controller.dart';
import 'package:wild/widgets/weread/weread_eye_care_overlay.dart';
import 'package:wild/widgets/weread/weread_font_panel.dart';
import 'package:wild/widgets/weread/weread_more_sheet.dart';
import 'package:wild/widgets/weread/weread_progress_panel.dart';
import 'package:wild/widgets/weread/weread_pull_bookmark_host.dart';
import 'package:wild/widgets/weread/weread_reader_footer.dart';
import 'package:wild/widgets/weread/weread_reader_header.dart';
import 'package:wild/widgets/weread/weread_search_sheet.dart';
import 'package:wild/widgets/weread/weread_theme_panel.dart';
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';
import 'package:wild/widgets/weread/weread_top_bar.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:flutter/material.dart';
import 'package:wild/services/reader_images.dart';
import 'package:wild/widgets/reader_illustration.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/widgets/source_website.dart';
import 'dart:math' as math;
import 'package:wild/models/reader_page.dart' show ReaderFragment;
import 'package:wild/models/reader_document.dart' show ReaderLength;
import 'package:wild/widgets/reader_styled_paragraph.dart';
import 'package:wild/services/reader_typography.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/widgets/reading_progress_scope.dart';
import 'package:wild/services/frame_auto_scroller.dart';
import 'package:wild/sources/book_source.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../src/rust/wenku8/models.dart';
import 'html_reader_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/widgets/cached_image.dart';
import 'package:wild/pages/novel/fullscreen_cubit.dart';
import 'package:wild/cubits/screen_keep_on.dart';
import 'package:wild/cubits/screen_up_on_reading_property.dart' show currentScreenUpOnReading;
import 'package:wild/pages/novel/auto_scroll_cubit.dart';
import 'package:wild/pages/novel/auto_scroll_config_cubit.dart';
import 'package:wild/utils/controller_event.dart';
import 'package:wild/widgets/reader_volume_turn_scope.dart';
import 'package:wild/widgets/reader_speech_scope.dart';
import 'package:wild/services/reader_listening_chapter.dart';
import 'package:wild/services/epub/local_epub_library.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'dart:io';
import 'package:wild/settings/reading_session_scope.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'dart:async';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_marks_panel.dart';
import 'package:wild/theme/ios_page_arrival.dart';
import 'package:wild/services/reading_progress.dart';

class HtmlReaderPage extends StatelessWidget {
  final NovelInfo novelInfo;
  final String initialAid;
  final String initialCid;
  final List<Volume> volumes;
  final ReaderMarkStore? markStore;
  final int? initialTextOffset;
  final ValueChanged<ReaderPositionSnapshot>? onPositionChanged;
  final ValueChanged<ReaderType>? onSwitchReaderType;

  const HtmlReaderPage({
    super.key,
    required this.novelInfo,
    required this.initialAid,
    required this.initialCid,
    required this.volumes,
    this.markStore,
    this.initialTextOffset,
    this.onPositionChanged,
    this.onSwitchReaderType,
  });

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create:
              (context) => HtmlReaderCubit(
                novelInfo: novelInfo,
                initialAid: initialAid,
                initialCid: initialCid,
                initialVolumes: volumes,
                initialTextOffset: initialTextOffset,
                initialRouteArrival: IosPageArrival.pendingOf(context),
              )..loadChapter(),
        ),
        BlocProvider.value(
          value: context.read<FontWeightCubit?>() ?? FontWeightCubit(),
        ),
        BlocProvider(create: (context) => FullscreenCubit()),
        BlocProvider(create: (context) => AutoScrollCubit()),
        BlocProvider(
          create: (context) => AutoScrollConfigCubit()..loadConfig(),
        ),
      ],
      child: ReadingProgressScope(
        child: ReaderContentRevealScope(
          child: _HtmlReaderViewWrapper(
            bookId: initialAid,
            markStore: markStore,
            onPositionChanged: onPositionChanged,
            onSwitchReaderType: onSwitchReaderType,
          ),
        ),
      ),
    );
  }
}

class _HtmlReaderViewWrapper extends StatefulWidget {
  const _HtmlReaderViewWrapper({
    required this.bookId,
    this.markStore,
    this.onPositionChanged,
    this.onSwitchReaderType,
  });
  final String bookId;
  final ReaderMarkStore? markStore;
  final ValueChanged<ReaderPositionSnapshot>? onPositionChanged;
  final ValueChanged<ReaderType>? onSwitchReaderType;

  @override
  State<_HtmlReaderViewWrapper> createState() => _HtmlReaderViewWrapperState();
}

class _HtmlReaderViewWrapperState extends State<_HtmlReaderViewWrapper>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final ScrollController _scrollController;
  final _readingSessionKey = GlobalKey<ReadingSessionScopeState>();
  final _markViewport = GlobalKey();
  late final FrameAutoScroller _autoScroller;
  late final ReaderMarkSelection _marks;
  final _weReadChrome = WeReadChromeController();
  final _brightnessSession = WeReadBrightnessSession();
  final _scrollFraction = ValueNotifier<double>(0);
  bool _brightnessInitialized = false;
  bool _showAutoReadBar = false;
  bool _selecting = false;
  int _jumpRevision = 0;
  int _lastVisibleOffset = 0;
  bool _progressScheduled = false;
  bool _restoringOffset = false;
  bool _leaving = false;
  ({ReaderMarkChapter chapter, int index, int revision})? _landing;

  @override
  void initState() {
    super.initState();
    setKeepScreenUpOnReading(
      this,
      useWeReadIosReader(context)
          ? weReadSettingsOf(context, listen: false).keepScreenOn
          : currentScreenUpOnReading,
    );
    _scrollController = ScrollController(keepScrollOffset: false);
    final cubit = context.read<HtmlReaderCubit>();
    _marks = ReaderMarkSelection(
      viewport: _markViewport,
      book: widget.bookId,
      store: widget.markStore,
      chapterText: (chapter, axis) {
        final state = cubit.state;
        if (axis != ReaderMarkAxis.text ||
            state is! HtmlReaderLoaded ||
            chapter.aid != state.aid ||
            chapter.cid != state.cid) {
          return null;
        }
        return (
          text: state.markContent ?? state.rawContent,
          encoded: state.sourceFont != null,
        );
      },
      canSelect:
          (group) =>
              mounted &&
              cubit.state is HtmlReaderLoaded &&
              ModalRoute.of(context)?.isCurrent != false,
      onStart: () {
        context.read<AutoScrollCubit>().stop();
        _stopAutoScroll();
        final fullscreen = context.read<FullscreenCubit>();
        if (!fullscreen.state) fullscreen.toggle();
      },
    )..addListener(_selectionChanged);
    _scrollController.addListener(_onScroll);
    unawaited(_marks.store.load(_marks.book).catchError((Object _) {}));
    WidgetsBinding.instance.addObserver(this);
    _autoScroller = FrameAutoScroller(
      vsync: this,
      controller: _scrollController,
      pixelsPerSecond: () {
        final config = context.read<AutoScrollConfigCubit>().state;
        return config.scrollSpeed *
            1000 /
            (config.scrollInterval <= 0 ? 16 : config.scrollInterval);
      },
      onEnd: () {
        if (mounted) context.read<AutoScrollCubit>().stop();
      },
    );
  }

  @override
  void dispose() {
    setKeepScreenUpOnReading(this, false);
    setKeepScreenUpOnScroll(false);
    WidgetsBinding.instance.removeObserver(this);
    _autoScroller.dispose();
    _scrollController.dispose();
    _weReadChrome.dispose();
    _brightnessSession.dispose();
    _scrollFraction.dispose();
    _marks.dispose();

    super.dispose();
  }

  void _selectionChanged() {
    final selecting = _marks.value != null;
    if (selecting != _selecting && mounted) {
      setState(() => _selecting = selecting);
    }
  }

  double get _topInset =>
      context.read<TopBarHeightCubit>().state +
      MediaQueryData.fromView(View.of(context)).padding.top;

  void _onScroll() {
    _marks.clear();
    if (_scrollController.hasClients) {
      final pos = _scrollController.position;
      final span = pos.maxScrollExtent - pos.minScrollExtent;
      final next =
          span <= 0
              ? 1.0
              : ((pos.pixels - pos.minScrollExtent) / span).clamp(0.0, 1.0);
      if ((next - _scrollFraction.value).abs() > 0.002) {
        _scrollFraction.value = next;
      }
    }
    if (_progressScheduled || _restoringOffset || _leaving) return;
    _progressScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _progressScheduled = false;
      if (mounted && !_leaving) _saveVisiblePosition();
    });
  }

  void _saveVisiblePosition() {
    if (_restoringOffset || !_scrollController.hasClients) return;
    final cubit = context.read<HtmlReaderCubit>();
    final location = _marks.visiblePosition(0, _topInset);
    if (location != null) {
      _lastVisibleOffset = location.offset;
      cubit.recordVisibleOffset(
        location.chapter.aid,
        location.chapter.cid,
        location.offset,
      );
      final state = cubit.state;
      widget.onPositionChanged?.call((
        aid: location.chapter.aid,
        cid: location.chapter.cid,
        title: state is HtmlReaderLoaded ? state.title : cubit.novelInfo.title,
        page: null,
        textOffset: location.offset,
        sourceOffset: location.offset,
      ));
    }
  }

  Future<void> _showChapterList(BuildContext context) async {
    final cubit = context.read<HtmlReaderCubit>();
    final chapter = await showReaderChapterSheet(
      context,
      volumes: cubit.initialVolumes,
      currentAid: cubit.initialAid,
      currentCid: cubit.initialCid,
    );
    if (mounted && !cubit.isClosed && chapter != null) {
      _saveVisiblePosition();
      _marks.clear();
      _landing = null;
      await cubit.loadChapter(aid: chapter.aid, cid: chapter.cid);
    }
  }

  Future<void> _showSettings(BuildContext context) async {
    final cubit = context.read<HtmlReaderCubit>();
    _saveVisiblePosition();
    _marks.clear();
    final open = await showReaderSettingsPanel(
      context,
      speech: ReaderSpeechScope.actionOf(context),
      localEpub: sourceOf(cubit.initialAid) == SourceId.localEpub,
      autoScroll: context.read<AutoScrollConfigCubit>(),
      includeMarks: cubit.state is HtmlReaderLoaded,
      onLayoutChanged: () async {
        if (!mounted) return;
        final state = cubit.state;
        if (state is! HtmlReaderLoaded) return;
        final visible = _marks.visiblePosition(0, _topInset);
        if (visible == null) return;
        _saveVisiblePosition();
        await _restoreOffset(state, visible.offset, ++_jumpRevision);
      },
      onReloadChapter:
          sourceOf(cubit.initialAid) == SourceId.bili
              ? () async {
                if (mounted && !cubit.isClosed) {
                  _landing = null;
                  await cubit.reloadCurrentChapter();
                }
              }
              : null,
    );
    final state = cubit.state;
    if (!open ||
        !mounted ||
        !context.mounted ||
        state is! HtmlReaderLoaded ||
        ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final chapter = (aid: state.aid, cid: state.cid);
    final current =
        _marks.visiblePosition(0, _topInset) ??
        ReaderMarkLocation(
          chapter,
          state.title,
          ReaderMarkAxis.text,
          state.parsedContent.firstOrNull?.offset ?? 0,
        );
    final text = state.markContent ?? state.rawContent;
    final quote =
        current.offset < text.length
            ? readerMarkExcerpt(
              text.substring(current.offset).characters.take(72).toString(),
              encoded: state.sourceFont != null,
            )
            : '';
    final mark = await showReaderMarks(
      context,
      selection: _marks,
      current: current,
      bookmarkExcerpt: quote,
    );
    if (mark != null && mounted && !cubit.isClosed) {
      await _openMark(cubit, mark);
    }
  }

  Future<void> _openMark(HtmlReaderCubit cubit, ReaderMark mark) async {
    final target = mark.location, chapter = mark.location.chapter;
    final revision = ++_jumpRevision;
    _marks.clear();
    if (target.axis != ReaderMarkAxis.text) {
      showReaderMarkError(context, '请切回分页模式查看此书签');
      return;
    }
    var state = cubit.state;
    if (state is! HtmlReaderLoaded ||
        state.aid != chapter.aid ||
        state.cid != chapter.cid) {
      await cubit.loadChapter(aid: chapter.aid, cid: chapter.cid);
      state = cubit.state;
    }
    if (!mounted ||
        revision != _jumpRevision ||
        state is! HtmlReaderLoaded ||
        state.aid != chapter.aid ||
        state.cid != chapter.cid) {
      return;
    }
    final offset = mark.offsetIn(state.markContent ?? state.rawContent);
    if (offset == null || state.parsedContent.isEmpty) {
      showReaderMarkError(context, '未能定位该标记');
      return;
    }
    await _restoreOffset(state, offset, revision);
  }

  Future<void> _restoreOffset(
    HtmlReaderLoaded state,
    int offset,
    int revision,
  ) async {
    final cubit = context.read<HtmlReaderCubit>();
    final chapter = (aid: state.aid, cid: state.cid);
    var index = 0;
    while (index + 1 < state.parsedContent.length &&
        state.parsedContent[index + 1].offset <= offset) {
      index++;
    }
    _restoringOffset = true;
    try {
      setState(
        () => _landing = (chapter: chapter, index: index, revision: revision),
      );
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          _leaving ||
          revision != _jumpRevision ||
          !identical(cubit.state, state) ||
          !_scrollController.hasClients) {
        return;
      }
      final position = ReaderMarkLocation(
        chapter,
        state.title,
        ReaderMarkAxis.text,
        offset,
      );
      final rendered = _marks.renderedPosition(position);
      if (rendered != null) {
        final viewport = RenderAbstractViewport.maybeOf(rendered.box);
        if (viewport != null) {
          final scroll = _scrollController.position;
          final y =
              viewport
                  .getOffsetToReveal(rendered.box, 0, rect: rendered.rect)
                  .offset;
          _scrollController.jumpTo(
            (y - _topInset).clamp(
              scroll.minScrollExtent,
              scroll.maxScrollExtent,
            ),
          );
        }
      }
      _lastVisibleOffset = offset;
      cubit.recordVisibleOffset(state.aid, state.cid, offset);
      widget.onPositionChanged?.call((
        aid: state.aid,
        cid: state.cid,
        title: state.title,
        page: null,
        textOffset: offset,
        sourceOffset: offset,
      ));
    } finally {
      if (revision == _jumpRevision) _restoringOffset = false;
    }
  }

  void _toggleAutoScroll(BuildContext context) {
    final autoScrollCubit = context.read<AutoScrollCubit>();
    final fullscreenCubit = context.read<FullscreenCubit>();

    if (!autoScrollCubit.state) {
      // Start auto-scroll
      fullscreenCubit.toggle();
      autoScrollCubit.start();
      _startAutoScroll();
    } else {
      // Stop auto-scroll
      autoScrollCubit.stop();
      _stopAutoScroll();
    }
  }

  void _startAutoScroll() {
    setKeepScreenUpOnScroll(true);
    _autoScroller.start();
  }

  void _stopAutoScroll() {
    setKeepScreenUpOnScroll(false);
    _autoScroller.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _stopAutoScroll();
      _saveVisiblePosition();
      unawaited(ReadingProgressQueue.instance.flushBounded());
      if (useWeReadIosReader(context)) {
        unawaited(_brightnessSession.restore(resetOriginal: false));
      }
    } else {
      if (useWeReadIosReader(context)) {
        final settings = weReadSettingsOf(context, listen: false);
        unawaited(
          _brightnessSession.apply(
            followSystem: settings.followSystemBrightness,
            brightness: settings.brightness,
          ),
        );
      }
      if (context.read<AutoScrollCubit>().state) {
        _startAutoScroll();
      }
    }
  }

  WeReadBookProgress _scrollBookProgress(
    HtmlReaderCubit cubit,
    HtmlReaderLoaded loaded,
    double chapterFraction,
  ) => WeReadBookProgress(
    volumes: cubit.initialVolumes,
    currentAid: loaded.aid,
    currentCid: loaded.cid,
    chapterFraction: chapterFraction,
  );

  ReaderMarkLocation _currentScrollLocation(HtmlReaderLoaded loaded) =>
      _marks.visiblePosition(0, _topInset) ??
      ReaderMarkLocation(
        (aid: loaded.aid, cid: loaded.cid),
        loaded.title,
        ReaderMarkAxis.text,
        loaded.parsedContent.firstOrNull?.offset ?? 0,
      );

  bool _isScrollBookmarked(HtmlReaderLoaded loaded) {
    final chapter = (aid: loaded.aid, cid: loaded.cid);
    return _marks.store
        .marks(_marks.book)
        .any(
          (mark) =>
              mark.isBookmark &&
              mark.location.chapter == chapter &&
              (mark.location.offset - _lastVisibleOffset).abs() < 240,
        );
  }

  void _captureScrollJumpAnchor(HtmlReaderLoaded loaded) {
    final current = _currentScrollLocation(loaded);
    _weReadChrome.pushJumpAnchor(
      WeReadJumpAnchor(
        aid: loaded.aid,
        cid: loaded.cid,
        chapterTitle: loaded.title,
        textOffset: current.offset,
      ),
    );
  }

  Future<void> _toggleScrollBookmark(HtmlReaderLoaded loaded) async {
    final current = _currentScrollLocation(loaded);
    final existing = _marks.store
        .marks(_marks.book)
        .where(
          (mark) =>
              mark.isBookmark &&
              mark.location.chapter == current.chapter &&
              (mark.location.offset - current.offset).abs() < 240,
        )
        .firstOrNull;
    try {
      if (existing != null) {
        await _marks.store.remove(_marks.book, existing.id);
        if (mounted) {
          _showWeReadToast(context.ui('已移除书签'));
        }
        return;
      }
      final text = loaded.markContent ?? loaded.rawContent;
      final safeStart = current.offset.clamp(0, text.length);
      final quote =
          safeStart < text.length
              ? readerMarkExcerpt(
                text.substring(safeStart).characters.take(72).toString(),
                encoded: loaded.sourceFont != null,
              )
              : '';
      await _marks.store.addBookmark(_marks.book, current, quote: quote);
      if (mounted) {
        _showWeReadToast(context.ui('已添加书签'));
      }
    } catch (_) {
      if (mounted) showReaderMarkError(context, context.ui('书签保存失败，请重试'));
    }
  }

  void _updateWeReadSettings(
    WeReadReaderSettings Function(WeReadReaderSettings) change,
  ) {
    final cubit = weReadSettingsCubitOf(context);
    if (cubit == null) return;
    unawaited(cubit.update(change));
    final next = cubit.state;
    setKeepScreenUpOnReading(this, next.keepScreenOn);
    unawaited(
      _brightnessSession.apply(
        followSystem: next.followSystemBrightness,
        brightness: next.brightness,
      ),
    );
  }

  Future<void> _applyWeReadTheme(WeReadPaperTheme preset) async {
    final themeCubit = context.read<ThemeCubit>();
    await themeCubit.setThemeMode(
      preset.dark ? ReaderThemeMode.dark : ReaderThemeMode.light,
    );
    await themeCubit.updatePaperColors(
      dark: preset.dark,
      background: preset.paper,
      text: preset.ink,
    );
    _updateWeReadSettings(
      (current) =>
          preset.dark
              ? current.copyWith(lastDarkPaperId: preset.id)
              : current.copyWith(lastLightPaperId: preset.id),
    );
  }

  void _switchReaderType(ReaderType target) {
    _saveVisiblePosition();
    final handler = widget.onSwitchReaderType;
    if (handler != null) {
      handler(target);
      return;
    }
    context.read<ReaderTypeCubit>().updateType(target);
  }

  String? _readingTimeText(BuildContext context, String aid) {
    final stats = context.read<ReadingStatisticsCubit?>();
    if (stats == null) return null;
    final seconds = stats.state.events.fold<int>(
      0,
      (sum, event) =>
          event.bookId == aid &&
                  event.kind == ReadingStatisticsEventKind.duration
              ? sum + event.seconds
              : sum,
    );
    return formatWeReadBookReadingTime(seconds);
  }

  Future<void> _jumpToScrollOffset(
    HtmlReaderCubit cubit,
    String aid,
    String cid,
    int offset,
  ) async {
    final revision = ++_jumpRevision;
    _marks.clear();
    var state = cubit.state;
    if (state is! HtmlReaderLoaded || state.aid != aid || state.cid != cid) {
      _landing = null;
      await cubit.loadChapter(aid: aid, cid: cid);
      state = cubit.state;
    }
    if (!mounted ||
        cubit.isClosed ||
        revision != _jumpRevision ||
        state is! HtmlReaderLoaded ||
        state.aid != aid ||
        state.cid != cid) {
      return;
    }
    await _restoreOffset(state, offset, revision);
  }

  WeReadBookReadingStats _bookStats(BuildContext context, String aid) {
    final stats = context.read<ReadingStatisticsCubit?>();
    if (stats == null) return const WeReadBookReadingStats.empty();
    return computeWeReadBookStats(stats.state.events, aid);
  }

  Future<void> _openReadingDetail(
    HtmlReaderCubit cubit,
    HtmlReaderLoaded loaded,
    WeReadChromePalette palette,
  ) async {
    final stats = _bookStats(context, loaded.aid);
    final noteCount =
        _marks.store.marks(_marks.book).where((m) => !m.isBookmark).length;
    final settings = weReadSettingsOf(context, listen: false);
    await showWeReadReadingDetailSheet(
      context,
      novelInfo: cubit.novelInfo,
      source: sourceOf(cubit.initialAid),
      bookId: loaded.aid,
      stats: stats,
      palette: palette,
      noteCount: noteCount,
      currentReadState: settings.bookReadStates[loaded.aid],
      onSelectReadState:
          (state) => _updateWeReadSettings(
            (c) => c.withBookReadState(loaded.aid, state),
          ),
      onOpenNotes:
          () => unawaited(
            _openWeReadDrawer(cubit, loaded, palette, initialTab: 1),
          ),
    );
  }

  Future<void> _openWeReadDrawer(
    HtmlReaderCubit cubit,
    HtmlReaderLoaded loaded,
    WeReadChromePalette palette, {
    int initialTab = 0,
  }) async {
    final stats = _bookStats(context, loaded.aid);
    final action = await showWeReadCatalogDrawer(
      context,
      novelInfo: cubit.novelInfo,
      source: sourceOf(cubit.initialAid),
      volumes: cubit.initialVolumes,
      currentAid: loaded.aid,
      currentCid: loaded.cid,
      bookProgress: _scrollBookProgress(cubit, loaded, _scrollFraction.value),
      palette: palette,
      markStore: _marks.store,
      bookId: _marks.book,
      isCurrentBookmarked: _isScrollBookmarked(loaded),
      onToggleCurrentBookmark: () => _toggleScrollBookmark(loaded),
      isOnCurrentPage:
          (location) =>
              location.chapter == (aid: loaded.aid, cid: loaded.cid) &&
              (location.offset - _lastVisibleOffset).abs() < 240,
      initialTab: initialTab,
      readingTimeText:
          stats.totalSeconds >= 60 ? stats.shortDuration : null,
    );
    if (action == null || !mounted || cubit.isClosed) return;
    switch (action) {
      case WeReadJumpToChapter(:final chapter):
        if (chapter.aid == loaded.aid && chapter.cid == loaded.cid) return;
        _captureScrollJumpAnchor(loaded);
        _saveVisiblePosition();
        _marks.clear();
        _landing = null;
        await cubit.loadChapter(aid: chapter.aid, cid: chapter.cid);
      case WeReadJumpToMark(:final mark):
        _captureScrollJumpAnchor(loaded);
        await _openMark(cubit, mark);
      case WeReadOpenSearch():
        await _openWeReadSearch(cubit, loaded, palette);
      case WeReadOpenReadingDetail():
        await _openReadingDetail(cubit, loaded, palette);
      case WeReadSwitchPanel(:final panel):
        _weReadChrome.setPanel(panel);
    }
  }

  Future<void> _preserveScrollLayout(HtmlReaderCubit cubit) async {
    if (!mounted) return;
    final state = cubit.state;
    if (state is! HtmlReaderLoaded) return;
    final targetOffset =
        _marks.visiblePosition(0, _topInset)?.offset ?? _lastVisibleOffset;
    _saveVisiblePosition();
    await _restoreOffset(state, targetOffset, ++_jumpRevision);
  }

  Future<void> _openWeReadSearch(
    HtmlReaderCubit cubit,
    HtmlReaderLoaded loaded,
    WeReadChromePalette palette, {
    String initialQuery = '',
  }) async {
    final match = await showWeReadSearchSheet(
      context,
      volumes: cubit.initialVolumes,
      source: sourceOf(cubit.initialAid),
      palette: palette,
      currentAid: loaded.aid,
      currentCid: loaded.cid,
      currentChapterText:
          loaded.sourceFont != null
              ? null
              : (loaded.markContent ?? loaded.rawContent),
      initialQuery: initialQuery,
      recentQueries:
          weReadSettingsOf(context, listen: false).recentSearchQueries,
      onRecordQuery:
          (q) => _updateWeReadSettings((c) => c.withSearchQuery(q)),
      onClearRecentQueries:
          () => _updateWeReadSettings((c) => c.clearSearchQueries()),
    );
    if (match == null || !mounted || cubit.isClosed) return;
    _captureScrollJumpAnchor(loaded);
    await _jumpToScrollOffset(cubit, match.aid, match.cid, match.offset);
  }

  Future<void> _resetWeReadTypography() async {
    await Future.wait([
      context.read<FontSizeCubit>().updateFontSize(weReadDefaultFontSize),
      if (context.read<FontWeightCubit?>() case final weight?)
        weight.updateWeight(weReadDefaultFontWeight),
      context
          .read<LineHeightCubit>()
          .updateLineHeight(weReadDefaultLineHeight),
      context
          .read<ParagraphSpacingCubit>()
          .updateSpacing(weReadDefaultParagraphSpacing),
      context
          .read<LeftPaddingCubit>()
          .updatePadding(weReadDefaultHorizontalPadding),
      context
          .read<RightPaddingCubit>()
          .updatePadding(weReadDefaultHorizontalPadding),
      context.read<TopBarHeightCubit>().updateHeight(weReadDefaultTopPadding),
      context
          .read<BottomBarHeightCubit>()
          .updateHeight(weReadDefaultBottomPadding),
    ]);
  }

  void _showWeReadToast(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message, textAlign: TextAlign.center),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
        margin: EdgeInsets.fromLTRB(
          48,
          0,
          48,
          MediaQuery.paddingOf(context).bottom + WeReadBottomBar.tabBarHeight + 16,
        ),
        shape: const StadiumBorder(),
      ),
    );
  }

  Future<void> _exportAllNotes() async {
    await _marks.store.load(_marks.book).catchError((Object _) {});
    final items = _marks.store.marks(_marks.book);
    if (!mounted) return;
    if (items.isEmpty) {
      _showWeReadToast(context.ui('这本书还没有划线或书签'));
      return;
    }
    await Clipboard.setData(ClipboardData(text: formatMarksAsMarkdown(items)));
    if (mounted) {
      _showWeReadToast(context.uiFormat('已复制 {0} 条笔记与书签', [items.length]));
    }
  }

  void _onController(ReaderControllerEventArgs args) {
    if (!mounted || !_scrollController.hasClients || _selecting) return;
    _readingSessionKey.currentState?.recordActivity();
    context.read<AutoScrollCubit>().stop();
    _stopAutoScroll();

    if (args.key == "UP") {
      // 音量上键 - 向上滚动
      final currentOffset = _scrollController.offset;
      final minimum = _scrollController.position.minScrollExtent;
      if (currentOffset <= minimum) {
        // 已到达顶部，切换到上一章
        if (!settingsPreferencesOf(context, listen: false).boundaryChapters) {
          return;
        }
        _saveVisiblePosition();
        context.read<HtmlReaderCubit>().goToPreviousChapter();
      } else {
        // 向上滚动一屏
        final screenHeight = _scrollController.position.viewportDimension;
        final targetOffset = (currentOffset - screenHeight * 0.8).clamp(
          minimum,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(targetOffset);
      }
    } else if (args.key == "DOWN") {
      // 音量下键 - 向下滚动
      final currentOffset = _scrollController.offset;
      final maxScrollExtent = _scrollController.position.maxScrollExtent;

      if (currentOffset >= maxScrollExtent - 10) {
        // 已到达底部，切换到下一章
        if (!settingsPreferencesOf(context, listen: false).boundaryChapters) {
          return;
        }
        _saveVisiblePosition();
        context.read<HtmlReaderCubit>().goToNextChapter();
      } else {
        // 向下滚动一屏
        final screenHeight = _scrollController.position.viewportDimension;
        final targetOffset = (currentOffset + screenHeight * 0.8).clamp(
          0.0,
          maxScrollExtent,
        );
        _scrollController.jumpTo(targetOffset);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<HtmlReaderCubit>();
    return BlocBuilder<ThemeCubit, ReaderTheme>(
      builder: (context, theme) {
        final mediaQuery = MediaQuery.of(context);
        bool isDarkMode;
        if (theme.themeMode == ReaderThemeMode.dark) {
          isDarkMode = true;
        } else if (theme.themeMode == ReaderThemeMode.light) {
          isDarkMode = false;
        } else {
          isDarkMode = mediaQuery.platformBrightness == Brightness.dark;
        }

        final backgroundColor =
            isDarkMode ? theme.darkBackgroundColor : theme.lightBackgroundColor;
        final textColor =
            isDarkMode ? theme.darkTextColor : theme.lightTextColor;
        final isWeRead = useWeReadIosReader(context);
        final weReadSettings =
            isWeRead ? weReadSettingsOf(context) : const WeReadReaderSettings();
        if (isWeRead && !_brightnessInitialized) {
          _brightnessInitialized = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            unawaited(
              _brightnessSession.apply(
                followSystem: weReadSettings.followSystemBrightness,
                brightness: weReadSettings.brightness,
              ),
            );
          });
        }
        final weReadPalette =
            isWeRead
                ? WeReadChromePalette.resolve(
                  paperColor: backgroundColor,
                  textColor: textColor,
                  isDark: isDarkMode,
                )
                : null;
        final prefs = settingsPreferencesOf(context);
        final bookshelfCubit =
            isWeRead ? context.watch<BookshelfCubit?>() : null;
        final canAddToShelf =
            isWeRead &&
            sourceOf(cubit.initialAid) != SourceId.localEpub &&
            bookshelfCubit != null &&
            !bookshelfCubit.state.isBookInBookshelf(cubit.initialAid);

        return BlocConsumer<HtmlReaderCubit, HtmlReaderState>(
          listenWhen:
              (previous, current) =>
                  current is! HtmlReaderLoaded ||
                  previous is! HtmlReaderLoaded ||
                  previous.cid != current.cid ||
                  previous.aid != current.aid,
          listener: (context, state) {
            _marks.clear();
            if (state is! HtmlReaderLoaded) {
              _restoringOffset = false;
              if (_landing != null) setState(() => _landing = null);
            } else {
              _lastVisibleOffset = state.initialOffset;
              widget.onPositionChanged?.call((
                aid: state.aid,
                cid: state.cid,
                title: state.title,
                page: null,
                textOffset: state.initialOffset,
                sourceOffset: state.initialOffset,
              ));
              if (state.initialOffset > 0 && state.parsedContent.isNotEmpty) {
                unawaited(
                  _restoreOffset(state, state.initialOffset, ++_jumpRevision),
                );
              } else if (_scrollFraction.value != 0) {
                _scrollFraction.value = 0;
              }
            }
          },
          builder: (context, state) {
            final reader = ReaderVolumeTurnScope(
              active: state is HtmlReaderLoaded && !_selecting,
              onTurn: _onController,
              child: BlocBuilder<FullscreenCubit, bool>(
                builder: (context, isFullscreen) {
                  return BlocListener<FullscreenCubit, bool>(
                    listener: (context, isFullscreen) {
                      if (!isFullscreen) {
                        // Exit fullscreen, stop auto-scroll
                        context.read<AutoScrollCubit>().stop();
                        _stopAutoScroll();
                      }
                    },
                    child: BlocBuilder<
                      ReaderBackgroundCubit,
                      ReaderBackgroundState
                    >(
                      builder: (context, backgroundState) {
                        String? backgroundImagePath;
                        if (isDarkMode) {
                          backgroundImagePath =
                              context
                                  .read<ReaderBackgroundCubit>()
                                  .getDarkBackgroundPath();
                        } else {
                          backgroundImagePath =
                              context
                                  .read<ReaderBackgroundCubit>()
                                  .getLightBackgroundPath();
                        }

                        return ReadingSessionScope(
                          key: _readingSessionKey,
                          bookId: cubit.initialAid,
                          title: cubit.novelInfo.title,
                          isReading: state is HtmlReaderLoaded,
                          child: PopScope(
                            canPop:
                                !_selecting &&
                                (!settingsPreferencesOf(context).preventBack ||
                                    !isFullscreen),
                            onPopInvokedWithResult: (didPop, result) {
                              if (didPop) {
                                _saveVisiblePosition();
                                _leaving = true;
                                unawaited(
                                  ReadingProgressQueue.instance.flushBounded(),
                                );
                              }
                              if (!didPop && _marks.clear()) return;
                              if (!didPop && isFullscreen) {
                                context.read<FullscreenCubit>().toggle();
                              }
                            },
                            child: Scaffold(
                              backgroundColor: backgroundColor,
                              extendBodyBehindAppBar: true,
                              body: Stack(
                                key: _markViewport,
                                children: [
                                  // 背景图片
                                  if (backgroundImagePath != null)
                                    Positioned.fill(
                                      child: Image.file(
                                        File(backgroundImagePath),
                                        fit: BoxFit.cover,
                                        opacity: AlwaysStoppedAnimation(
                                          backgroundState.opacity,
                                        ),
                                      ),
                                    ),
                                  // 底层内容
                                  GestureDetector(
                                    onTapUp: (details) {
                                      if (_marks.handleTap(
                                        details.globalPosition,
                                        0,
                                      )) {
                                        return;
                                      }
                                      if (isWeRead &&
                                          context.read<AutoScrollCubit>().state) {
                                        setState(
                                          () =>
                                              _showAutoReadBar =
                                                  !_showAutoReadBar,
                                        );
                                        return;
                                      }
                                      if (isWeRead && !isFullscreen) {
                                        _weReadChrome.collapsePanel();
                                      }
                                      if (isWeRead &&
                                          isFullscreen &&
                                          prefs.tapToTurn &&
                                          _scrollController.hasClients) {
                                        final h = MediaQuery.sizeOf(context).height;
                                        final y = details.globalPosition.dy;
                                        final pos = _scrollController.position;
                                        final delta = pos.viewportDimension * 0.8;
                                        if (y < h * 0.22) {
                                          final target = (pos.pixels - delta).clamp(
                                            pos.minScrollExtent,
                                            pos.maxScrollExtent,
                                          );
                                          _scrollController.jumpTo(target);
                                          return;
                                        }
                                        if (y > h * 0.78) {
                                          final target = (pos.pixels + delta).clamp(
                                            pos.minScrollExtent,
                                            pos.maxScrollExtent,
                                          );
                                          _scrollController.jumpTo(target);
                                          return;
                                        }
                                      }
                                      context.read<FullscreenCubit>().toggle();
                                    },
                                    child:
                                        state is HtmlReaderLoading
                                            ? SourceLoadingIndicator(
                                              source: sourceOf(
                                                context
                                                    .read<HtmlReaderCubit>()
                                                    .initialAid,
                                              ),
                                              requestKey: state,
                                            )
                                            : state is HtmlReaderError
                                            ? Center(
                                              child: SingleChildScrollView(
                                                padding: const EdgeInsets.all(
                                                  16,
                                                ),
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(
                                                      state.error,
                                                      style: TextStyle(
                                                        color: textColor,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 16),
                                                    SourceErrorActions(
                                                      source: sourceOf(
                                                        cubit.initialAid,
                                                      ),
                                                      readError: state.cause,
                                                      onReload:
                                                          () => cubit.retryChapter(
                                                            refresh:
                                                                sourceOf(
                                                                      cubit
                                                                          .initialAid,
                                                                    ) ==
                                                                    SourceId
                                                                        .bili ||
                                                                sourceOf(
                                                                  cubit
                                                                      .initialAid,
                                                                ).isRule,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                            : state is HtmlReaderLoaded
                                            ? ReaderContentFade(
                                              readyAfterLayout: true,
                                              child: _ReaderContent(
                                                key: ValueKey((
                                                  state.aid,
                                                  state.cid,
                                                  _landing?.revision,
                                                )),
                                                parsedContent:
                                                    state.parsedContent,
                                                marks: _marks,
                                                markLocation:
                                                    ReaderMarkLocation(
                                                      (
                                                        aid: state.aid,
                                                        cid: state.cid,
                                                      ),
                                                      state.title,
                                                      ReaderMarkAxis.text,
                                                      0,
                                                    ),
                                                startIndex:
                                                    _landing?.chapter ==
                                                            (
                                                              aid: state.aid,
                                                              cid: state.cid,
                                                            )
                                                        ? _landing!.index
                                                        : 0,
                                                // The open book owns its image
                                                // policy, including on scroll.
                                                source: sourceOf(
                                                  context
                                                      .read<HtmlReaderCubit>()
                                                      .initialAid,
                                                ),
                                                onPreviousChapter: () {
                                                  _saveVisiblePosition();
                                                  cubit.goToPreviousChapter();
                                                },
                                                onNextChapter: () {
                                                  _saveVisiblePosition();
                                                  cubit.goToNextChapter();
                                                },
                                                scrollController:
                                                    _scrollController,
                                              ),
                                            )
                                            : const SizedBox.shrink(),
                                  ),
                                  if (isWeRead &&
                                      (state is HtmlReaderLoading ||
                                          state is HtmlReaderError))
                                    Positioned(
                                      top: 0,
                                      left: 6,
                                      child: SafeArea(
                                        bottom: false,
                                        child: IconButton(
                                          key: const ValueKey(
                                            'weread-scroll-back',
                                          ),
                                          tooltip: context.ui('返回'),
                                          onPressed:
                                              () => Navigator.maybePop(context),
                                          icon: Icon(
                                            CupertinoIcons.back,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (isWeRead &&
                                      state is HtmlReaderLoaded &&
                                      weReadSettings.showHeader)
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: WeReadReaderHeader(
                                        title: state.title,
                                        color: textColor,
                                        backgroundColor:
                                            backgroundImagePath == null
                                                ? backgroundColor
                                                : null,
                                        horizontalPadding:
                                            context
                                                .watch<LeftPaddingCubit>()
                                                .state,
                                        rightHorizontalPadding:
                                            context
                                                .watch<RightPaddingCubit>()
                                                .state,
                                        topOffset: 4,
                                        fontFamily:
                                            resolveWeReadReaderFontFamily(
                                              preset:
                                                  weReadSettings
                                                      .readerFontPreset,
                                              fallbackFamily:
                                                  context
                                                      .watch<
                                                        FontSettingsCubit
                                                      >()
                                                      .state
                                                      .readerFamily,
                                            ),
                                      ),
                                    ),
                                  if (isWeRead &&
                                      state is HtmlReaderLoaded &&
                                      prefs.showReaderFooter)
                                    Positioned(
                                      key: const ValueKey('reader-footer'),
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: ValueListenableBuilder<double>(
                                        valueListenable: _scrollFraction,
                                        builder: (_, fraction, _) {
                                          final bp = _scrollBookProgress(
                                            cubit,
                                            state,
                                            fraction,
                                          );
                                          final chapterPct =
                                              '本章 ${(fraction * 100).round()}%';
                                          return WeReadReaderFooter(
                                            pageLabel: bp.formatFooterLabel(
                                              chapterPageText: chapterPct,
                                              mode:
                                                  weReadSettings
                                                      .progressDisplay,
                                            ),
                                            color: textColor,
                                            backgroundColor:
                                                backgroundImagePath == null
                                                    ? backgroundColor
                                                    : null,
                                            horizontalPadding:
                                                context
                                                    .watch<LeftPaddingCubit>()
                                                    .state,
                                            rightHorizontalPadding:
                                                context
                                                    .watch<RightPaddingCubit>()
                                                    .state,
                                            showBatteryAndTime:
                                                weReadSettings
                                                    .showBatteryAndTime,
                                            fontFamily:
                                                resolveWeReadReaderFontFamily(
                                                  preset:
                                                      weReadSettings
                                                          .readerFontPreset,
                                                  fallbackFamily:
                                                      context
                                                          .watch<
                                                            FontSettingsCubit
                                                          >()
                                                          .state
                                                          .readerFamily,
                                                ),
                                          );
                                        },
                                      ),
                                    ),
                                  if (isWeRead)
                                    Positioned.fill(
                                      child: ListenableBuilder(
                                        listenable: _brightnessSession,
                                        builder:
                                            (_, _) => WeReadEyeCareOverlay(
                                              eyeCareMode:
                                                  weReadSettings.eyeCareMode,
                                              eyeCareStrength:
                                                  weReadSettings.eyeCareStrength,
                                              followSystemBrightness:
                                                  weReadSettings
                                                      .followSystemBrightness,
                                              brightness:
                                                  weReadSettings.brightness,
                                              nativeBrightnessActive:
                                                  _brightnessSession
                                                      .nativeActive,
                                            ),
                                      ),
                                    ),
                                  if (isWeRead &&
                                      _showAutoReadBar &&
                                      weReadPalette != null)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: BlocBuilder<
                                        AutoScrollConfigCubit,
                                        AutoScrollConfig
                                      >(
                                        builder:
                                            (context, config) =>
                                                WeReadAutoReadBar(
                                                  palette: weReadPalette,
                                                  paused:
                                                      !context
                                                          .watch<
                                                            AutoScrollCubit
                                                          >()
                                                          .state,
                                                  speedLabel:
                                                      '速度 ${config.scrollSpeed.toStringAsFixed(1)}',
                                                  value: config.scrollSpeed
                                                      .clamp(0.5, 10.0),
                                                  min: 0.5,
                                                  max: 10.0,
                                                  onSpeedChanged:
                                                      (v) => context
                                                          .read<
                                                            AutoScrollConfigCubit
                                                          >()
                                                          .updateScrollSpeed(v),
                                                  onDecrease:
                                                      () => context
                                                          .read<
                                                            AutoScrollConfigCubit
                                                          >()
                                                          .updateScrollSpeed(
                                                            (config.scrollSpeed -
                                                                    0.5)
                                                                .clamp(
                                                                  0.5,
                                                                  10.0,
                                                                ),
                                                          ),
                                                  onIncrease:
                                                      () => context
                                                          .read<
                                                            AutoScrollConfigCubit
                                                          >()
                                                          .updateScrollSpeed(
                                                            (config.scrollSpeed +
                                                                    0.5)
                                                                .clamp(
                                                                  0.5,
                                                                  10.0,
                                                                ),
                                                          ),
                                                  onTogglePause: () {
                                                    final autoCubit =
                                                        context
                                                            .read<
                                                              AutoScrollCubit
                                                            >();
                                                    if (autoCubit.state) {
                                                      autoCubit.stop();
                                                      _stopAutoScroll();
                                                    } else {
                                                      autoCubit.start();
                                                      _startAutoScroll();
                                                    }
                                                  },
                                                  onExit: () {
                                                    context
                                                        .read<AutoScrollCubit>()
                                                        .stop();
                                                    _stopAutoScroll();
                                                    setState(
                                                      () =>
                                                          _showAutoReadBar =
                                                              false,
                                                    );
                                                  },
                                                ),
                                      ),
                                    ),
                                  if (isWeRead &&
                                      state is HtmlReaderLoaded &&
                                      weReadPalette != null) ...[
                                    Positioned(
                                      top: MediaQuery.paddingOf(context).top,
                                      right: 24,
                                      child: ListenableBuilder(
                                        listenable: _marks.store,
                                        builder:
                                            (_, _) =>
                                                WeReadBookmarkCornerRibbon(
                                                  visible:
                                                      isFullscreen &&
                                                      !_selecting &&
                                                      _isScrollBookmarked(
                                                        state,
                                                      ),
                                                  color: weReadPalette.accent
                                                      .withValues(alpha: 0.85),
                                                ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: ListenableBuilder(
                                        listenable: _marks.store,
                                        builder:
                                            (_, _) => WeReadTopBar(
                                              visible: !isFullscreen,
                                              title: cubit.novelInfo.title,
                                              palette: weReadPalette,
                                              isBookmarked: _isScrollBookmarked(
                                                state,
                                              ),
                                              onBack:
                                                  () => Navigator.pop(context),
                                              onTapTitle: () {
                                                final bp = _scrollBookProgress(
                                                  cubit,
                                                  state,
                                                  _scrollFraction.value,
                                                );
                                                final marks = _marks.store
                                                    .marks(_marks.book);
                                                unawaited(
                                                  showWeReadBookInfoSheet(
                                                    context,
                                                    novelInfo: cubit.novelInfo,
                                                    source: sourceOf(
                                                      cubit.initialAid,
                                                    ),
                                                    bookProgress: bp,
                                                    palette: weReadPalette,
                                                    readingTimeText:
                                                        _readingTimeText(
                                                          context,
                                                          state.aid,
                                                        ),
                                                    noteCount:
                                                        marks
                                                            .where(
                                                              (m) =>
                                                                  !m.isBookmark,
                                                            )
                                                            .length,
                                                    bookmarkCount:
                                                        marks
                                                            .where(
                                                              (m) =>
                                                                  m.isBookmark,
                                                            )
                                                            .length,
                                                    showAddToShelf:
                                                        canAddToShelf,
                                                    onAddToShelf:
                                                        canAddToShelf
                                                            ? () async {
                                                              await bookshelfCubit
                                                                  .addToBookshelf(
                                                                    cubit
                                                                        .initialAid,
                                                                  );
                                                            }
                                                            : null,
                                                  ),
                                                );
                                              },
                                              onToggleBookmark:
                                                  () => _toggleScrollBookmark(
                                                    state,
                                                  ),
                                              onSearch:
                                                  () => _openWeReadSearch(
                                                    cubit,
                                                    state,
                                                    weReadPalette,
                                                  ),
                                              onMore: () {
                                                final speech =
                                                    ReaderSpeechScope.actionOf(
                                                      context,
                                                    );
                                                final bp = _scrollBookProgress(
                                                  cubit,
                                                  state,
                                                  _scrollFraction.value,
                                                );
                                                final marks = _marks.store
                                                    .marks(_marks.book);
                                                final noteCount =
                                                    marks
                                                        .where(
                                                          (m) => !m.isBookmark,
                                                        )
                                                        .length;
                                                final bookmarkCount =
                                                    marks
                                                        .where(
                                                          (m) => m.isBookmark,
                                                        )
                                                        .length;
                                                unawaited(
                                                  showWeReadMoreSheet(
                                                    context,
                                                    novelInfo: cubit.novelInfo,
                                                    source: sourceOf(
                                                      cubit.initialAid,
                                                    ),
                                                    palette: weReadPalette,
                                                    bookProgress: bp,
                                                    noteCount: noteCount,
                                                    bookmarkCount:
                                                        bookmarkCount,
                                                    showAddToShelf:
                                                        canAddToShelf,
                                                    onAddToShelf:
                                                        canAddToShelf
                                                            ? () async {
                                                              await bookshelfCubit
                                                                  .addToBookshelf(
                                                                    cubit
                                                                        .initialAid,
                                                                  );
                                                            }
                                                            : null,
                                                    readSettings:
                                                        () => weReadSettingsOf(
                                                          context,
                                                          listen: false,
                                                        ),
                                                    onUpdateSettings:
                                                        _updateWeReadSettings,
                                                    readPreferences:
                                                        () =>
                                                            settingsPreferencesOf(
                                                              context,
                                                              listen: false,
                                                            ),
                                                    onUpdatePreferences: (
                                                      change,
                                                    ) {
                                                      final prefsCubit =
                                                          context
                                                              .read<
                                                                SettingsPreferencesCubit?
                                                              >();
                                                      if (prefsCubit != null) {
                                                        unawaited(
                                                          prefsCubit.update(
                                                            change,
                                                          ),
                                                        );
                                                      }
                                                    },
                                                    readPageEffect:
                                                        () =>
                                                            context
                                                                .read<
                                                                  ReaderCurlCubit
                                                                >()
                                                                .state,
                                                    onSetPageEffect:
                                                        (e) => unawaited(
                                                          context
                                                              .read<
                                                                ReaderCurlCubit
                                                              >()
                                                              .setEffect(e),
                                                        ),
                                                    onStartAutoRead: () {
                                                      _toggleAutoScroll(
                                                        context,
                                                      );
                                                      setState(
                                                        () =>
                                                            _showAutoReadBar =
                                                                false,
                                                      );
                                                    },
                                                    onStartSpeech: speech.open,
                                                    onDownloadOrReload:
                                                        sourceOf(
                                                                  cubit
                                                                      .initialAid,
                                                                ) ==
                                                                SourceId
                                                                    .localEpub
                                                            ? null
                                                            : sourceOf(
                                                                  cubit
                                                                      .initialAid,
                                                                ) ==
                                                                SourceId.wenku8
                                                            ? () => unawaited(
                                                              () async {
                                                                final nav =
                                                                    Navigator.of(
                                                                      context,
                                                                    );
                                                                source_api.ExistsDownload?
                                                                exists;
                                                                try {
                                                                  exists =
                                                                      await source_api
                                                                          .existsDownload(
                                                                            novelId:
                                                                                cubit
                                                                                    .initialAid,
                                                                          );
                                                                } catch (_) {
                                                                  exists = null;
                                                                }
                                                                if (!mounted) {
                                                                  return;
                                                                }
                                                                await nav.push<
                                                                  void
                                                                >(
                                                                  MaterialPageRoute(
                                                                    builder:
                                                                        (_) => NovelDownloadingPage(
                                                                          novelId:
                                                                              cubit
                                                                                  .initialAid,
                                                                          existsDownload:
                                                                              exists,
                                                                          novelInfo:
                                                                              cubit
                                                                                  .novelInfo,
                                                                          volumes:
                                                                              cubit
                                                                                  .initialVolumes,
                                                                        ),
                                                                  ),
                                                                );
                                                              }(),
                                                            )
                                                            : () => unawaited(
                                                              cubit
                                                                  .reloadCurrentChapter(),
                                                            ),
                                                    downloadOrReloadLabel:
                                                        sourceOf(
                                                                  cubit
                                                                      .initialAid,
                                                                ) ==
                                                                SourceId
                                                                    .localEpub
                                                            ? '本地书籍'
                                                            : sourceOf(
                                                                  cubit
                                                                      .initialAid,
                                                                ) ==
                                                                SourceId.wenku8
                                                            ? '离线下载'
                                                            : '刷新本章',
                                                    onExportNotes:
                                                        _exportAllNotes,
                                                    onResetTypography:
                                                        _resetWeReadTypography,
                                                    onLayoutChanged:
                                                        () =>
                                                            _preserveScrollLayout(
                                                              cubit,
                                                            ),
                                                    readingTimeText:
                                                        _readingTimeText(
                                                          context,
                                                          state.aid,
                                                        ),
                                                  ),
                                                );
                                              },
                                            ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: ValueListenableBuilder<double>(
                                        valueListenable: _scrollFraction,
                                        builder: (_, fraction, _) {
                                          final bp = _scrollBookProgress(
                                            cubit,
                                            state,
                                            fraction,
                                          );
                                          return WeReadBottomBar(
                                            visible: !isFullscreen,
                                            controller: _weReadChrome,
                                            palette: weReadPalette,
                                            onCatalog:
                                                () => _openWeReadDrawer(
                                                  cubit,
                                                  state,
                                                  weReadPalette,
                                                  initialTab: 0,
                                                ),
                                            onNotes:
                                                () => _openWeReadDrawer(
                                                  cubit,
                                                  state,
                                                  weReadPalette,
                                                  initialTab: 1,
                                                ),
                                            onJumpBack:
                                                (anchor) => unawaited(
                                                  _jumpToScrollOffset(
                                                    cubit,
                                                    anchor.aid,
                                                    anchor.cid,
                                                    anchor.textOffset ?? 0,
                                                  ),
                                                ),
                                            progressPanelBuilder: (_) {
                                              final stats = _bookStats(
                                                context,
                                                state.aid,
                                              );
                                              final noteCount =
                                                  _marks.store
                                                      .marks(_marks.book)
                                                      .where(
                                                        (m) => !m.isBookmark,
                                                      )
                                                      .length;
                                              return WeReadProgressPanel(
                                                palette: weReadPalette,
                                                bookProgress: bp,
                                                chapterTitle: state.title,
                                                chapterIndex: 0,
                                                chapterCount: 1,
                                                chapterUnit: '%',
                                                chapterFractionOverride:
                                                    fraction,
                                                readingTimeText:
                                                    stats.shortDuration,
                                                remainingTimeText:
                                                    estimateRemainingTimeText(
                                                      bookFraction:
                                                          bp.bookFraction,
                                                      totalSeconds:
                                                          stats.totalSeconds,
                                                    ),
                                                noteCount: noteCount,
                                                onOpenReadingDetail:
                                                    () => unawaited(
                                                      _openReadingDetail(
                                                        cubit,
                                                        state,
                                                        weReadPalette,
                                                      ),
                                                    ),
                                                onStartAutoRead: () {
                                                  _toggleAutoScroll(context);
                                                  setState(
                                                    () =>
                                                        _showAutoReadBar =
                                                            false,
                                                  );
                                                },
                                                onOpenNotes:
                                                    () => unawaited(
                                                      _openWeReadDrawer(
                                                        cubit,
                                                        state,
                                                        weReadPalette,
                                                        initialTab: 1,
                                                      ),
                                                    ),
                                                onBeforeJump:
                                                    () =>
                                                        _captureScrollJumpAnchor(
                                                          state,
                                                        ),
                                                onSeekChapterUnit: (_) {},
                                                onSeekChapterFraction: (f) {
                                                  if (!_scrollController
                                                      .hasClients) {
                                                    return;
                                                  }
                                                  final pos =
                                                      _scrollController
                                                          .position;
                                                  final target =
                                                      pos.minScrollExtent +
                                                      (pos.maxScrollExtent -
                                                              pos
                                                                  .minScrollExtent) *
                                                          f;
                                                  _scrollController.jumpTo(
                                                    target.clamp(
                                                      pos.minScrollExtent,
                                                      pos.maxScrollExtent,
                                                    ),
                                                  );
                                                },
                                                onSelectChapter:
                                                    (chapter) => unawaited(
                                                      () async {
                                                        _saveVisiblePosition();
                                                        _marks.clear();
                                                        _landing = null;
                                                        await cubit.loadChapter(
                                                          aid: chapter.aid,
                                                          cid: chapter.cid,
                                                        );
                                                      }(),
                                                    ),
                                              );
                                            },
                                            themePanelBuilder:
                                                (_) => WeReadThemePanel(
                                                  palette: weReadPalette,
                                                  settings: weReadSettings,
                                                  onSelectTheme:
                                                      _applyWeReadTheme,
                                                  onUpdateSettings:
                                                      _updateWeReadSettings,
                                                ),
                                            fontPanelBuilder:
                                                (_) => WeReadFontPanel(
                                                  palette: weReadPalette,
                                                  settings: weReadSettings,
                                                  onUpdateSettings:
                                                      _updateWeReadSettings,
                                                  onLayoutChanged:
                                                      () =>
                                                          _preserveScrollLayout(
                                                            cubit,
                                                          ),
                                                  onSwitchReaderType:
                                                      _switchReaderType,
                                                  onStartAutoRead: () {
                                                    _toggleAutoScroll(context);
                                                    setState(
                                                      () =>
                                                          _showAutoReadBar =
                                                              false,
                                                    );
                                                  },
                                                  onResetTypography:
                                                      _resetWeReadTypography,
                                                ),
                                          );
                                        },
                                      ),
                                    ),
                                  ] else
                                    Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      child: ReaderMenuMotion(
                                        visible: !isFullscreen,
                                        child: Builder(
                                          builder:
                                              (context) => ReaderToolbar(
                                                title:
                                                    state is HtmlReaderLoaded
                                                        ? state.title
                                                        : cubit.novelInfo.title,
                                                onBack:
                                                    () =>
                                                        Navigator.pop(context),
                                                onCatalog:
                                                    () => _showChapterList(
                                                      context,
                                                    ),
                                                onSettings:
                                                    () =>
                                                        _showSettings(context),
                                                onAutoScroll:
                                                    () => _toggleAutoScroll(
                                                      context,
                                                    ),
                                              ),
                                        ),
                                      ),
                                    ),
                                  if (state is HtmlReaderLoaded)
                                    Positioned.fill(
                                      child: ReaderMarkLayer(
                                        selection: _marks,
                                        onSearchSelectedText:
                                            isWeRead && weReadPalette != null
                                                ? (query) => _openWeReadSearch(
                                                  cubit,
                                                  state,
                                                  weReadPalette,
                                                  initialQuery: query,
                                                )
                                                : null,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            );
            return ReaderSpeechScope(
              chapter:
                  state is HtmlReaderLoaded
                      ? ReaderListeningChapter(
                        aid: state.aid,
                        cid: state.cid,
                        title: state.title,
                        text: state.markContent ?? state.rawContent,
                        encoded: state.sourceFont != null,
                      )
                      : null,
              request:
                  (chapter) => ReaderListeningRequest(
                    chapter: chapter,
                    volumes: cubit.initialVolumes,
                    info: cubit.novelInfo,
                    offset: _marks.visiblePosition(0, _topInset)?.offset ?? 0,
                  ),
              child: reader,
            );
          },
        );
      },
    );
  }
}

class _ReaderContent extends StatelessWidget {
  final List<ParsedContent> parsedContent;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final ScrollController scrollController;
  final SourceId source;
  final ReaderMarkSelection marks;
  final ReaderMarkLocation markLocation;
  final int startIndex;

  const _ReaderContent({
    super.key,
    required this.parsedContent,
    required this.onPreviousChapter,
    required this.onNextChapter,
    required this.scrollController,
    required this.source,
    required this.marks,
    required this.markLocation,
    this.startIndex = 0,
  });

  Widget _marked(
    ParsedContent content,
    String text,
    Widget child, {
    bool selectable = true,
  }) => ReaderMarkedRegion(
    selection: marks,
    group: 0,
    text: text,
    location: markLocation.at(content.offset),
    selectable: selectable,
    child: child,
  );

  Widget _buildContentWidget(
    BuildContext context,
    ParsedContent content, {
    required double fontSize,
    required double lineHeight,
    required double paragraphSpacing,
    required Color textColor,
    required String fontFamily,
    required int fontWeight,
  }) {
    if (content is ParsedStyledText) {
      return LayoutBuilder(
        builder: (context, constraints) {
          double resolve(ReaderLength length) => length
              .resolve(fontSize, referenceWidth: constraints.maxWidth)
              .clamp(0.0, 256.0);
          final previous = content.previousStyle;
          final gap = math.max(
            resolve(content.block.style.marginTop),
            previous == null
                ? 0.0
                : previous.hasMargins
                ? resolve(previous.marginBottom)
                : paragraphSpacing,
          );
          return _marked(
            content,
            content.block.text,
            ReaderStyledParagraph(
              fragment: ReaderFragment(
                block: content.block,
                start: 0,
                end: content.block.text.length,
                first: true,
                last: true,
                gapBefore: gap,
                gapAfter:
                    content.endOfTextRun
                        ? content.block.style.hasMargins
                            ? resolve(content.block.style.marginBottom)
                            : paragraphSpacing
                        : 0,
              ),
              style: readerBodyStyle(
                fontSize: fontSize,
                lineHeight: lineHeight,
                fontFamily: fontFamily,
                fontWeight: fontWeight,
                boldText: MediaQuery.boldTextOf(context),
                color: textColor,
              ),
              textScaler: MediaQuery.textScalerOf(context),
            ),
          );
        },
      );
    } else if (content is ParsedText) {
      return Padding(
        padding: EdgeInsets.only(bottom: paragraphSpacing),
        child: _marked(
          content,
          content.text,
          Text(
            content.text,
            style: readerBodyStyle(
              fontFamily: fontFamily,
              fontSize: fontSize,
              lineHeight: lineHeight,
              fontWeight: fontWeight,
              boldText: MediaQuery.boldTextOf(context),
              color: textColor,
            ),
          ),
        ),
      );
    } else if (content is ParsedImage) {
      return _marked(
        content,
        '',
        LayoutBuilder(
          builder: (context, constraints) {
            return Padding(
              padding: EdgeInsets.symmetric(vertical: paragraphSpacing),
              child: SizedBox(
                width: constraints.maxWidth,
                child: AspectRatio(
                  aspectRatio: 4 / 3, // 默认图片比例
                  child: ReaderIllustration(
                    image: ReaderImageRef(
                      source: source,
                      url: content.imageUrl,
                    ),
                    provider: CachedImageProvider(
                      content.imageUrl,
                      source: source,
                    ),
                    child: Image(
                      image: CachedImageProvider(
                        content.imageUrl,
                        source: source,
                      ),
                      fit: BoxFit.contain,
                      loadingBuilder:
                          (context, child, progress) =>
                              progress == null
                                  ? child
                                  : const CenteredLoadingIndicator(),
                      errorBuilder:
                          (_, _, _) =>
                              Center(child: Text(context.ui('图片加载失败'))),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        selectable: false,
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final fontSettingsState = context.select(
      (FontSettingsCubit cubit) => cubit.state,
    );
    final readerFamily = fontSettingsState.readerFamily;
    final weReadPreset =
        useWeReadIosReader(context)
            ? weReadSettingsOf(context).readerFontPreset
            : null;
    final reader = context.read<HtmlReaderCubit>().state;
    final requestedFamily = resolveWeReadReaderFontFamily(
      preset: weReadPreset,
      fallbackFamily: readerFamily,
      chapterFont: reader is HtmlReaderLoaded ? reader.sourceFont : null,
    );
    final fontFamily =
        reader is HtmlReaderLoaded
            ? readerFamilyForText(
              requestedFamily,
              reader.rawContent,
              language: LocalEpubLibrary.instance.book(reader.aid)?.language,
            )
            : readerFamily;
    return BlocBuilder<ThemeCubit, ReaderTheme>(
      builder: (context, theme) {
        final mediaQuery = MediaQuery.of(context);
        bool isDarkMode;
        if (theme.themeMode == ReaderThemeMode.dark) {
          isDarkMode = true;
        } else if (theme.themeMode == ReaderThemeMode.light) {
          isDarkMode = false;
        } else {
          isDarkMode = mediaQuery.platformBrightness == Brightness.dark;
        }

        final textColor =
            isDarkMode ? theme.darkTextColor : theme.lightTextColor;

        return BlocBuilder<FontWeightCubit, int>(
          builder: (context, fontWeight) {
            return BlocBuilder<FontSizeCubit, double>(
              builder: (context, fontSize) {
                return BlocBuilder<LineHeightCubit, double>(
                  builder: (context, lineHeight) {
                    return BlocBuilder<ParagraphSpacingCubit, double>(
                      builder: (context, paragraphSpacing) {
                        return BlocBuilder<TopBarHeightCubit, double>(
                          builder: (context, topBarHeight) {
                            return BlocBuilder<BottomBarHeightCubit, double>(
                              builder: (context, bottomBarHeight) {
                                return BlocBuilder<FullscreenCubit, bool>(
                                  builder: (context, isFullscreen) {
                                    final topPad =
                                        MediaQueryData.fromView(
                                          View.of(context),
                                        ).padding.top;
                                    final bottomPad =
                                        MediaQueryData.fromView(
                                          View.of(context),
                                        ).padding.bottom;

                                    final footer =
                                        useWeReadIosReader(context) &&
                                                reader is HtmlReaderLoaded
                                            ? [
                                              Builder(
                                                builder: (context) {
                                                  final palette =
                                                      WeReadChromePalette.resolve(
                                                        paperColor:
                                                            isDarkMode
                                                                ? theme
                                                                    .darkBackgroundColor
                                                                : theme
                                                                    .lightBackgroundColor,
                                                        textColor: textColor,
                                                        isDark: isDarkMode,
                                                      );
                                                  final bp = WeReadBookProgress(
                                                    volumes:
                                                        context
                                                            .read<
                                                              HtmlReaderCubit
                                                            >()
                                                            .initialVolumes,
                                                    currentAid: reader.aid,
                                                    currentCid: reader.cid,
                                                    chapterFraction: 1.0,
                                                  );
                                                  return Padding(
                                                    key: const ValueKey(
                                                      'weread-scroll-chapter-footer',
                                                    ),
                                                    padding: EdgeInsets.only(
                                                      top: 32,
                                                      bottom: bottomPad + 48,
                                                    ),
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Row(
                                                          children: [
                                                            Expanded(
                                                              child: Divider(
                                                                color:
                                                                    palette
                                                                        .divider,
                                                                thickness: 0.6,
                                                              ),
                                                            ),
                                                            Padding(
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        12,
                                                                  ),
                                                              child: Text(
                                                                context.ui(
                                                                  bp.hasNext
                                                                      ? '本章完'
                                                                      : '全书已读完',
                                                                ),
                                                                style: TextStyle(
                                                                  fontSize: 12,
                                                                  color:
                                                                      palette
                                                                          .secondaryInk,
                                                                ),
                                                              ),
                                                            ),
                                                            Expanded(
                                                              child: Divider(
                                                                color:
                                                                    palette
                                                                        .divider,
                                                                thickness: 0.6,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 16,
                                                        ),
                                                        Row(
                                                          children: [
                                                            OutlinedButton(
                                                              onPressed:
                                                                  bp.hasPrevious
                                                                      ? onPreviousChapter
                                                                      : null,
                                                              style: OutlinedButton.styleFrom(
                                                                foregroundColor:
                                                                    palette.ink,
                                                                disabledForegroundColor:
                                                                    palette
                                                                        .secondaryInk
                                                                        .withValues(
                                                                          alpha:
                                                                              0.45,
                                                                        ),
                                                                side: BorderSide(
                                                                  color:
                                                                      palette
                                                                          .divider,
                                                                ),
                                                                shape:
                                                                    const StadiumBorder(),
                                                                padding:
                                                                    const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          16,
                                                                      vertical:
                                                                          10,
                                                                    ),
                                                              ),
                                                              child: Text(
                                                                context.ui(
                                                                  '上一章',
                                                                ),
                                                                style:
                                                                    const TextStyle(
                                                                      fontSize:
                                                                          13,
                                                                    ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 12,
                                                            ),
                                                            Expanded(
                                                              child: FilledButton(
                                                                onPressed:
                                                                    bp.hasNext
                                                                        ? onNextChapter
                                                                        : null,
                                                                style: FilledButton.styleFrom(
                                                                  backgroundColor:
                                                                      palette
                                                                          .accent,
                                                                  foregroundColor:
                                                                      Colors
                                                                          .white,
                                                                  disabledBackgroundColor:
                                                                      palette
                                                                          .chipBg,
                                                                  disabledForegroundColor:
                                                                      palette
                                                                          .secondaryInk,
                                                                  shape:
                                                                      const StadiumBorder(),
                                                                  padding:
                                                                      const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            16,
                                                                        vertical:
                                                                            10,
                                                                      ),
                                                                ),
                                                                child: Text(
                                                                  bp.hasNext
                                                                      ? '下一章 · ${bp.nextChapter!.title}'
                                                                      : context.ui(
                                                                        '已是最后一章',
                                                                      ),
                                                                  maxLines: 1,
                                                                  overflow:
                                                                      TextOverflow
                                                                          .ellipsis,
                                                                  style:
                                                                      const TextStyle(
                                                                        fontSize:
                                                                            13,
                                                                        fontWeight:
                                                                            FontWeight
                                                                                .w500,
                                                                      ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              ),
                                            ]
                                            : [
                                              ...[
                                                const SizedBox(height: 32),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    AppButton.text(
                                                      onPressed:
                                                          onPreviousChapter,
                                                      child: Text(
                                                        context.ui('上一章'),
                                                        style: TextStyle(
                                                          color: textColor,
                                                        ),
                                                      ),
                                                    ),
                                                    AppButton.text(
                                                      onPressed: onNextChapter,
                                                      child: Text(
                                                        context.ui('下一章'),
                                                        style: TextStyle(
                                                          color: textColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 32),
                                              ],
                                            ];

                                    return BlocBuilder<
                                      LeftPaddingCubit,
                                      double
                                    >(
                                      builder: (context, leftPadding) {
                                        return BlocBuilder<
                                          RightPaddingCubit,
                                          double
                                        >(
                                          builder: (context, rightPadding) {
                                            return NotificationListener<
                                              ScrollStartNotification
                                            >(
                                              onNotification: (notification) {
                                                if (notification.dragDetails !=
                                                    null) {
                                                  context
                                                      .read<AutoScrollCubit>()
                                                      .stop();
                                                }
                                                return false;
                                              },
                                              child: _ReaderIndexedScroll(
                                                controller: scrollController,
                                                start: startIndex,
                                                count:
                                                    parsedContent.length +
                                                    footer.length,
                                                padding: EdgeInsets.only(
                                                  left: leftPadding,
                                                  right: rightPadding,
                                                  top: topBarHeight + topPad,
                                                  bottom:
                                                      bottomBarHeight +
                                                      bottomPad,
                                                ),
                                                builder:
                                                    (context, index) =>
                                                        index <
                                                                parsedContent
                                                                    .length
                                                            ? _buildContentWidget(
                                                              context,
                                                              parsedContent[index],
                                                              fontSize:
                                                                  fontSize,
                                                              lineHeight:
                                                                  lineHeight,
                                                              paragraphSpacing:
                                                                  paragraphSpacing,
                                                              textColor:
                                                                  textColor,
                                                              fontFamily:
                                                                  fontFamily,
                                                              fontWeight:
                                                                  fontWeight,
                                                            )
                                                            : footer[index -
                                                                parsedContent
                                                                    .length],
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

/// Jump directly to a variable-height item without measuring every preceding
/// paragraph. Earlier content stays available above the new scroll origin.
class _ReaderIndexedScroll extends StatelessWidget {
  const _ReaderIndexedScroll({
    required this.controller,
    required this.start,
    required this.count,
    required this.padding,
    required this.builder,
  });
  final ScrollController controller;
  final int start, count;
  final EdgeInsets padding;
  final IndexedWidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    if (start == 0) {
      return ListView.builder(
        controller: controller,
        padding: padding,
        itemCount: count,
        itemBuilder: builder,
      );
    }
    const center = ValueKey('reader-scroll-target');
    return CustomScrollView(
      controller: controller,
      center: center,
      slivers: [
        SliverPadding(
          padding: padding.copyWith(bottom: 0),
          sliver: SliverList.builder(
            itemCount: start,
            itemBuilder:
                (context, index) => builder(context, start - index - 1),
          ),
        ),
        SliverPadding(
          key: center,
          padding: padding.copyWith(top: 0),
          sliver: SliverList.builder(
            itemCount: count - start,
            itemBuilder: (context, index) => builder(context, start + index),
          ),
        ),
      ],
    );
  }
}

import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:wild/widgets/reader_chapter_sheet.dart';
import 'package:wild/widgets/reader_controls.dart';
import 'package:wild/widgets/reader_content_reveal.dart';
import 'package:wild/widgets/reader_settings_panel.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/pages/home/bookshelf_cubit.dart';
import 'package:wild/pages/novel/novel_downloading_page.dart';
import 'package:wild/pages/novel/reader_route.dart' show ReaderPositionSnapshot;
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
import 'package:wild/widgets/weread/weread_search_sheet.dart';
import 'package:wild/widgets/weread/weread_theme_panel.dart';
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';
import 'package:wild/widgets/weread/weread_top_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:wild/services/hardware_turn_buffer.dart';
import 'package:wild/services/reader_speech.dart';
import 'package:wild/models/reader_mark.dart' show ReaderMarkAxis;
import 'package:wild/models/reader_page.dart'
    show ReaderCssPage, ReaderCssImageRegion;
import 'package:wild/widgets/reader_speech_scope.dart';
import 'package:wild/services/reader_listening_chapter.dart';
import 'package:wild/cubits/volume_control_cubit.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/widgets/source_website.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/sources/book_source.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_cubit.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/services/reader_typography.dart';
import 'package:wild/widgets/reader_system_ui_scope.dart';
import 'package:wild/widgets/reader_paper_view.dart';
import 'package:wild/widgets/reader_footer.dart';
import 'package:wild/cubits/screen_keep_on.dart';
import 'package:wild/cubits/screen_up_on_reading_property.dart' show currentScreenUpOnReading;
import 'package:wild/utils/controller_event.dart';
import 'package:wild/widgets/reader_volume_turn_scope.dart';
import 'dart:io';

import '../../src/rust/wenku8/models.dart';
import 'font_size_cubit.dart';
import 'font_weight_cubit.dart';
import 'line_height_cubit.dart';
import 'top_bar_height_cubit.dart';
import 'bottom_bar_height_cubit.dart';
import 'left_padding_cubit.dart';
import 'right_padding_cubit.dart';
import 'reader_type_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/widgets/reader_cover_view.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/widgets/page_curl_view.dart';
import 'package:wild/widgets/apple_glass_chrome.dart' show usesAppleGlass;
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/settings/reading_session_scope.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'dart:async';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_marks_panel.dart';
import 'package:wild/theme/ios_page_arrival.dart';

class _CssProgressVisibility extends StatefulWidget {
  const _CssProgressVisibility({
    super.key,
    required this.pages,
    required this.child,
  });

  final List<ReaderCssPage> pages;
  final Widget child;

  @override
  State<_CssProgressVisibility> createState() => _CssProgressVisibilityState();
}

class _CssProgressVisibilityState extends State<_CssProgressVisibility> {
  // Share the renderer's cached image metadata for these visible leaves.
  late final _images = Future.wait([
    for (final page in widget.pages) Future.sync(page.readImages!),
  ]);

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<List<List<ReaderCssImageRegion>>>(
        future: _images,
        builder:
            (context, snapshot) =>
                snapshot.data?.every((regions) => regions.isEmpty) == true
                    ? widget.child
                    : const SizedBox.shrink(),
      );
}

class ReaderPage extends StatefulWidget {
  final String aid;
  final String cid;
  final String initialTitle;
  final List<Volume> volumes;
  final NovelInfo novelInfo;
  final int? initialPage;
  final int? initialTextOffset;
  final int? initialSourceOffset;
  final ReaderMarkStore? markStore;
  final ValueChanged<ReaderPositionSnapshot>? onPositionChanged;
  final ValueChanged<ReaderType>? onSwitchReaderType;
  final bool allowScrollMode;

  const ReaderPage({
    super.key,
    required this.aid,
    required this.cid,
    required this.initialTitle,
    required this.volumes,
    required this.novelInfo,
    this.initialPage,
    this.initialTextOffset,
    this.initialSourceOffset,
    this.markStore,
    this.onPositionChanged,
    this.onSwitchReaderType,
    this.allowScrollMode = true,
  });

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _AutoReadState {
  bool active = false;
  bool paused = false;
  bool showBar = false;
}

class _ReaderPageState extends State<ReaderPage> {
  // Lives above _ReaderView's ObjectKey so font-size / keyboard repagination
  // preserves the open WeRead sub-panel and Jump-Back anchor seamlessly.
  final _autoRead = _AutoReadState();
  final _weReadChrome = WeReadChromeController();

  @override
  void dispose() {
    _weReadChrome.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aid = widget.aid;
    final cid = widget.cid;
    final volumes = widget.volumes;
    final novelInfo = widget.novelInfo;
    final initialPage = widget.initialPage;
    final initialTextOffset = widget.initialTextOffset;
    final initialSourceOffset = widget.initialSourceOffset;
    final markStore = widget.markStore;
    final onPositionChanged = widget.onPositionChanged;
    final onSwitchReaderType = widget.onSwitchReaderType;
    final fontSizeCubit = context.read<FontSizeCubit>();
    final fontWeightCubit = context.read<FontWeightCubit?>();
    final paragraphSpacingCubit = context.read<ParagraphSpacingCubit>();
    final lineHeightCubit = context.read<LineHeightCubit>();
    final topBarHeightCubit = context.read<TopBarHeightCubit>();
    final bottomBarHeightCubit = context.read<BottomBarHeightCubit>();
    final leftPaddingCubit = context.read<LeftPaddingCubit>();
    final rightPaddingCubit = context.read<RightPaddingCubit>();
    final readerTypeCubit = context.read<ReaderTypeCubit>();

    return ReaderSystemUiScope(
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: fontSizeCubit),
          if (fontWeightCubit != null)
            BlocProvider.value(value: fontWeightCubit),
          BlocProvider.value(value: paragraphSpacingCubit),
          BlocProvider.value(value: lineHeightCubit),
          BlocProvider.value(value: topBarHeightCubit),
          BlocProvider.value(value: bottomBarHeightCubit),
          BlocProvider.value(value: leftPaddingCubit),
          BlocProvider.value(value: rightPaddingCubit),
          BlocProvider.value(value: readerTypeCubit),
          BlocProvider(
            create:
                (context) => ReaderCubit(
                  novelInfo: novelInfo,
                  initialAid: aid,
                  initialCid: cid,
                  initialVolumes: volumes,
                  fontSizeCubit: fontSizeCubit,
                  fontWeightCubit: fontWeightCubit,
                  paragraphSpacingCubit: paragraphSpacingCubit,
                  lineHeightCubit: lineHeightCubit,
                  topBarHeightCubit: topBarHeightCubit,
                  bottomBarHeightCubit: bottomBarHeightCubit,
                  leftPaddingCubit: leftPaddingCubit,
                  rightPaddingCubit: rightPaddingCubit,
                  fontSettingsCubit: context.read<FontSettingsCubit>(),
                  readerTheme: () => context.read<ThemeCubit>().state,
                  layoutReady: ReaderSystemUiScope.layoutReadyOf(context),
                  initialRouteArrival: IosPageArrival.pendingOf(context),
                  showPhoneHeader:
                      () =>
                          useWeReadIosReader(context) &&
                          weReadSettingsOf(context, listen: false).showHeader,
                  fontPreset:
                      () =>
                          useWeReadIosReader(context)
                              ? weReadSettingsOf(
                                context,
                                listen: false,
                              ).readerFontPreset
                              : null,
                )..loadChapter(
                  initialPage: initialPage,
                  initialTextOffset: initialTextOffset,
                  initialSourceOffset: initialSourceOffset,
                ),
          ),
        ],
        child: BlocListener<FontSettingsCubit, FontSettingsState>(
          listenWhen:
              (previous, current) =>
                  previous.readerFamily != current.readerFamily,
          listener:
              (context, _) => context.read<ReaderCubit>().reloadCurrentPage(),
          child: ReaderContentRevealScope(
            child: BlocBuilder<ReaderCubit, ReaderState>(
              builder: (context, state) {
                if (state is ReaderLoading) {
                  return Scaffold(
                    body: Stack(
                      children: [
                        state.preparingLocalPage
                            ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppLoadingIndicator(),
                                  SizedBox(height: 16),
                                  Text(context.ui('正在准备当前页')),
                                ],
                              ),
                            )
                            : SourceLoadingIndicator(
                              source: sourceOf(aid),
                              requestKey: state,
                            ),
                        if (useWeReadIosReader(context))
                          Positioned(
                            top: 0,
                            left: 6,
                            child: SafeArea(
                              bottom: false,
                              child: IconButton(
                                key: const ValueKey('weread-loading-back'),
                                tooltip: context.ui('返回'),
                                onPressed: () => Navigator.maybePop(context),
                                icon: const Icon(CupertinoIcons.back),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                }
                if (state is ReaderError) {
                  return Scaffold(
                    body: SafeArea(
                      child: Column(
                        children: [
                          if (useWeReadIosReader(context))
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: IconButton(
                                  key: const ValueKey('weread-error-back'),
                                  tooltip: context.ui('返回'),
                                  onPressed: () => Navigator.maybePop(context),
                                  icon: const Icon(CupertinoIcons.back),
                                ),
                              ),
                            ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(state.error),
                                  const SizedBox(height: 16),
                                  SourceErrorActions(
                                    source: sourceOf(aid),
                                    readError: state.cause,
                                    onReload:
                                        () => context
                                            .read<ReaderCubit>()
                                            .loadChapter(
                                              refresh:
                                                  sourceOf(aid) ==
                                                      SourceId.bili ||
                                                  sourceOf(aid).isRule,
                                            ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (state is ReaderLoaded) {
                  // A new page list means new pagination. Recreate its controller at
                  // the latest clamped position, cancelling any old turn safely.
                  final cubit = context.read<ReaderCubit>();
                  onPositionChanged?.call((
                    aid: state.aid,
                    cid: state.cid,
                    title: state.title,
                    page: cubit.chapterProgress.index,
                    textOffset: null,
                    sourceOffset: cubit.currentSourceOffset,
                  ));
                  final chapter = (aid: state.aid, cid: state.cid);
                  final text = cubit.markText(chapter, ReaderMarkAxis.text);
                  return ReaderSpeechScope(
                    chapter: ReaderListeningChapter(
                      aid: chapter.aid,
                      cid: chapter.cid,
                      title: state.title,
                      text: text?.text ?? '',
                      encoded: text?.encoded ?? false,
                    ),
                    request:
                        (chapter) => ReaderListeningRequest(
                          chapter: chapter,
                          volumes: state.volumes,
                          info: novelInfo,
                          offset: cubit.listeningOffset(state, chapter.text),
                        ),
                    child: ReadingSessionScope(
                      bookId: state.aid,
                      title: novelInfo.title,
                      active: !state.showControls,
                      child: _ReaderView(
                        key: ObjectKey(state.presentationKey ?? state.pages),
                        state: state,
                        title: state.title,
                        bookId: aid,
                        markStore: markStore,
                        panelContext: context,
                        weReadChrome: _weReadChrome,
                        autoRead: _autoRead,
                        onSwitchReaderType: onSwitchReaderType,
                        allowScrollMode: widget.allowScrollMode,
                      ),
                    ),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _ReaderView extends StatefulWidget {
  final ReaderLoaded state;
  final String title;
  final String bookId;
  final ReaderMarkStore? markStore;
  final BuildContext panelContext;
  final WeReadChromeController weReadChrome;
  final _AutoReadState autoRead;
  final ValueChanged<ReaderType>? onSwitchReaderType;
  final bool allowScrollMode;

  const _ReaderView({
    super.key,
    required this.state,
    required this.title,
    required this.bookId,
    required this.panelContext,
    required this.weReadChrome,
    required this.autoRead,
    this.markStore,
    this.onSwitchReaderType,
    this.allowScrollMode = true,
  });

  @override
  State<_ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<_ReaderView> with WidgetsBindingObserver {
  late final _hardwareTurns = HardwareTurnBuffer(
    active:
        () =>
            mounted &&
            !ReaderSpeechController.isAnyPlaying &&
            ModalRoute.of(context)?.isCurrent != false &&
            (WidgetsBinding.instance.lifecycleState == null ||
                WidgetsBinding.instance.lifecycleState ==
                    AppLifecycleState.resumed) &&
            context.read<VolumeControlCubit>().state,
    busy: () => _isTurning,
    dispatch: _onController,
  );
  late ReaderCoverController _pageController;
  final _curlKey = GlobalKey<PageCurlViewState>();
  final _markViewport = GlobalKey();
  final _readingPointers = <int>{};
  bool _nativeTurnActive = false;
  late final ReaderMarkSelection _marks;
  WeReadChromeController get _weReadChrome => widget.weReadChrome;
  final _brightnessSession = WeReadBrightnessSession();
  Timer? _autoReadTimer;
  final _elapsedMs = ValueNotifier<double>(0);
  bool _brightnessInitialized = false;
  bool _selecting = false;
  int _markPaintRevision = 0;
  bool _wasCurlEnabled = false;
  Size? _lastLayoutSize;
  EdgeInsets? _lastLayoutPadding;
  TextScaler? _lastTextScaler;
  bool? _lastBoldText;
  String? _lastHanVariant;
  Color? _lastPaperColor, _lastTextColor;
  var preTime = 0;

  int get _viewIndex =>
      widget.state.layout.viewIndex(widget.state.currentPageIndex);
  int get _viewCount =>
      widget.state.layout.viewCount(widget.state.pages.length);

  void _onViewChanged(int index) => context.read<ReaderCubit>().onPageChanged(
    widget.state.layout.firstPage(index),
  );

  /// The open book owns its image policy. Read the book id from the cubit so a
  /// later source switch in settings cannot re-route this reader's images.
  SourceId get _bookSource => sourceOf(context.read<ReaderCubit>().initialAid);

  ReaderPageEffect _pageEffect(ReaderPageEffect effect) =>
      _bookSource == SourceId.localEpub &&
              !usesAppleGlass &&
              defaultTargetPlatform != TargetPlatform.android
          ? ReaderPageEffect.slide
          : effect.forPlatform(isIos: usesAppleGlass);

  bool get _curlEnabled =>
      _pageEffect(context.read<ReaderCurlCubit>().state) ==
          ReaderPageEffect.nativeCurl &&
      !MediaQuery.of(context).disableAnimations;

  bool get _isTurning =>
      _curlEnabled
          ? (_curlKey.currentState?.isTurning ?? false)
          : _pageController.isTurning;

  @override
  void initState() {
    super.initState();
    _pageController = ReaderCoverController();
    final cubit = context.read<ReaderCubit>();
    _marks = ReaderMarkSelection(
      viewport: _markViewport,
      book: widget.bookId,
      store: widget.markStore,
      chapterText: cubit.markText,
      canSelect:
          (group) =>
              mounted &&
              group == _viewIndex &&
              !_isTurning &&
              ModalRoute.of(context)?.isCurrent != false,
      onStart: () {
        if (cubit.state.showControls) cubit.toggleControls();
      },
    )..addListener(_selectionChanged);
    _marks.store.addListener(_savedMarksChanged);
    _markPaintRevision = _chapterMarksRevision();
    unawaited(_marks.store.load(_marks.book).catchError((Object _) {}));
    WidgetsBinding.instance.addObserver(this);
    if (widget.autoRead.active) _ensureAutoReadTimer();
    setKeepScreenUpOnReading(
      this,
      useWeReadIosReader(context)
          ? weReadSettingsOf(context, listen: false).keepScreenOn
          : currentScreenUpOnReading,
    );
  }

  void _selectionChanged() {
    final selecting = _marks.value != null;
    if (selecting != _selecting && mounted) {
      setState(() => _selecting = selecting);
    }
  }

  int _chapterMarksRevision() => Object.hashAll(
    _marks.store
        .marks(_marks.book)
        .where(
          (mark) =>
              !mark.isBookmark &&
              mark.location.chapter ==
                  (aid: widget.state.aid, cid: widget.state.cid),
        )
        .map(
          (mark) => (
            mark.id,
            mark.location.offset,
            mark.quote,
            mark.color,
            mark.style,
            mark.note.isNotEmpty,
          ),
        ),
  );

  void _savedMarksChanged() {
    if (!mounted) return;
    final revision = _chapterMarksRevision();
    if (revision != _markPaintRevision) {
      setState(() => _markPaintRevision = revision);
    }
  }

  @override
  void didUpdateWidget(covariant _ReaderView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.layout.viewIndex(oldWidget.state.currentPageIndex) !=
            _viewIndex ||
        oldWidget.state.cid != widget.state.cid) {
      _marks.clear();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!useWeReadIosReader(context)) return;
    if (state != AppLifecycleState.resumed) {
      unawaited(_brightnessSession.restore(resetOriginal: false));
      _elapsedMs.value = 0;
    } else {
      final settings = weReadSettingsOf(context, listen: false);
      unawaited(
        _brightnessSession.apply(
          followSystem: settings.followSystemBrightness,
          brightness: settings.brightness,
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoReadTimer?.cancel();
    _elapsedMs.dispose();
    _brightnessSession.dispose();
    _hardwareTurns.dispose();
    _pageController.dispose();
    _marks.store.removeListener(_savedMarksChanged);
    _marks.dispose();
    setKeepScreenUpOnReading(this, false);
    setKeepScreenUpOnScroll(false);

    super.dispose();
  }

  void _startAutoRead() {
    final cubit = context.read<ReaderCubit>();
    if (cubit.state.showControls) {
      _weReadChrome.collapsePanel();
      cubit.toggleControls();
    }
    setState(() {
      widget.autoRead.active = true;
      widget.autoRead.paused = false;
      widget.autoRead.showBar = false;
      _elapsedMs.value = 0;
    });
    _ensureAutoReadTimer();
  }

  void _stopAutoRead() {
    _autoReadTimer?.cancel();
    _autoReadTimer = null;
    if (mounted) {
      setState(() {
        widget.autoRead.active = false;
        widget.autoRead.paused = false;
        widget.autoRead.showBar = false;
        _elapsedMs.value = 0;
      });
    }
  }

  void _ensureAutoReadTimer() {
    _autoReadTimer?.cancel();
    _autoReadTimer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted || !widget.autoRead.active || widget.autoRead.paused) return;
      final cubit = context.read<ReaderCubit>();
      if (_selecting ||
          _isTurning ||
          cubit.state.showControls ||
          widget.autoRead.showBar ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
      final durationMs =
          weReadSettingsOf(context, listen: false).autoPageTurnSeconds * 1000;
      final next = _elapsedMs.value + 100;
      if (next >= durationMs) {
        _elapsedMs.value = 0;
        if (_viewIndex < _viewCount - 1) {
          _turnPage(1);
        } else {
          _handleBoundaryTurn(1);
        }
      } else {
        _elapsedMs.value = next;
      }
    });
  }

  void _handleMenuTap() {
    if (_marks.clear()) return;
    if (widget.autoRead.active) {
      setState(() {
        widget.autoRead.showBar = !widget.autoRead.showBar;
        _elapsedMs.value = 0;
      });
      return;
    }
    final cubit = context.read<ReaderCubit>();
    if (cubit.state.showControls) {
      _weReadChrome.collapsePanel();
    }
    cubit.toggleControls();
  }

  Widget _progressOnTextPages(ReaderState state, Widget child) {
    if (state is! ReaderLoaded) return const SizedBox.shrink();
    final first = state.layout.firstPage(
      state.layout.viewIndex(state.currentPageIndex),
    );
    final leaves = state.pages.skip(first).take(state.layout.isSpread ? 2 : 1);
    if (leaves.any((page) => page.isImage || page.artworkText != null)) {
      return const SizedBox.shrink();
    }
    final css = [
      for (final leaf in leaves)
        if (leaf.cssPage case final page? when page.readImages != null) page,
    ];
    if (css.isEmpty) return child;
    if (!state.showControls) return const SizedBox.shrink();
    return _CssProgressVisibility(
      key: ValueKey((css.first, css.skip(1).firstOrNull)),
      pages: css,
      child: child,
    );
  }

  void _handleTap(TapUpDetails details) {
    if (_marks.handleTap(details.globalPosition, _viewIndex)) return;
    if (useWeReadIosReader(context) && widget.state.showControls) {
      _weReadChrome.collapsePanel();
      context.read<ReaderCubit>().toggleControls();
      return;
    }
    if (!settingsPreferencesOf(context, listen: false).tapToTurn) {
      _handleMenuTap();
      return;
    }
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final tapX = details.globalPosition.dx;
    final tapY = details.globalPosition.dy;

    // 将屏幕分为左、中、右三个区域
    final leftArea = screenWidth * 0.3;
    final rightArea = screenWidth * 0.7;
    // 将屏幕分为上、中、下三个区域
    final topArea = screenHeight * 0.3;
    final bottomArea = screenHeight * 0.7;

    // On iOS the side zones run the full height. The upper edge must not
    // override a tap on the right, even in single-page portrait mode.
    final useVerticalZones =
        Theme.of(context).platform != TargetPlatform.iOS &&
        !widget.state.layout.isSpread;
    final leftNext =
        useWeReadIosReader(context) &&
        weReadSettingsOf(context, listen: false).leftTapNextPage;
    void step(int dir) {
      if (dir < 0) {
        if (_viewIndex > 0) {
          _turnPage(-1, startY: details.localPosition.dy);
        } else {
          _handleBoundaryTurn(-1);
        }
      } else {
        if (_viewIndex < _viewCount - 1) {
          _turnPage(1, startY: details.localPosition.dy);
        } else {
          _handleBoundaryTurn(1);
        }
      }
    }

    if (tapX < leftArea || (useVerticalZones && tapY < topArea)) {
      step(leftNext ? 1 : -1);
    } else if (tapX > rightArea || (useVerticalZones && tapY > bottomArea)) {
      step(1);
    } else {
      _handleMenuTap();
    }
  }

  void _handleBoundaryTurn(int direction) {
    if (_bookSource == SourceId.localEpub) {
      context.read<ReaderCubit>().turnBookBoundary(direction);
      return;
    }
    if (!settingsPreferencesOf(context, listen: false).boundaryChapters) return;
    if (direction < 0) {
      if (_viewIndex != 0) return;
      final currentVolumeIndex = _findCurrentVolumeIndex();
      final currentChapterIndex = _findCurrentChapterIndex();
      if (currentChapterIndex > 0 || currentVolumeIndex > 0) {
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - preTime > 2000) {
          preTime = now;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.ui('再次点击加载上一章')),
              duration: Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              margin: EdgeInsets.only(bottom: 16),
            ),
          );
        } else {
          preTime = 0;
          context.read<ReaderCubit>().goToPreviousChapter();
        }
      }
      return;
    }
    if (_viewIndex != _viewCount - 1) {
      return;
    }
    final currentVolumeIndex = _findCurrentVolumeIndex();
    final currentChapterIndex = _findCurrentChapterIndex();
    if (currentVolumeIndex < 0) return;
    final volume = widget.state.volumes[currentVolumeIndex];
    if (currentChapterIndex < volume.chapters.length - 1 ||
        currentVolumeIndex < widget.state.volumes.length - 1) {
      context.read<ReaderCubit>().goToNextChapter();
    }
  }

  Future<void> _showChapterList() async {
    // The search keyboard can repaginate the book and replace this paper.
    final panelContext = widget.panelContext;
    final cubit = panelContext.read<ReaderCubit>();
    final chapter = await showReaderChapterSheet(
      panelContext,
      volumes: widget.state.volumes,
      currentAid: widget.state.aid,
      currentCid: widget.state.cid,
    );
    if (chapter == null ||
        !panelContext.mounted ||
        cubit.isClosed ||
        ModalRoute.of(panelContext)?.isCurrent == false) {
      return;
    }
    await cubit.loadChapter(aid: chapter.aid, cid: chapter.cid);
  }

  WeReadBookProgress _bookProgress(ReaderLoaded loaded, ReaderCubit cubit) {
    final chapterProgress = cubit.chapterProgress;
    final fraction =
        chapterProgress.count <= 1
            ? 1.0
            : chapterProgress.index / (chapterProgress.count - 1);
    return WeReadBookProgress(
      volumes: loaded.volumes,
      currentAid: loaded.aid,
      currentCid: loaded.cid,
      chapterFraction: fraction,
    );
  }

  bool _isCurrentBookmarked(ReaderLoaded loaded, ReaderCubit cubit) =>
      _marks.store
          .marks(_marks.book)
          .any(
            (mark) =>
                mark.isBookmark && cubit.markOnPage(loaded, mark.location),
          );

  void _captureJumpAnchor(ReaderLoaded loaded, ReaderCubit cubit) {
    _weReadChrome.pushJumpAnchor(
      WeReadJumpAnchor(
        aid: loaded.aid,
        cid: loaded.cid,
        chapterTitle: loaded.title,
        pageIndex: cubit.chapterProgress.index,
        textOffset: cubit.currentSourceOffset,
      ),
    );
  }

  Future<void> _toggleBookmark(ReaderLoaded loaded, ReaderCubit cubit) async {
    final existing = _marks.store
        .marks(_marks.book)
        .where(
          (mark) => mark.isBookmark && cubit.markOnPage(loaded, mark.location),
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
      final current = cubit.markLocation(loaded);
      final page = loaded.pages[loaded.currentPageIndex];
      final text = cubit.markText(current.chapter, current.axis);
      final quote =
          page.isImage || page.artworkText != null
              ? '插图'
              : readerMarkExcerpt(
                (page.cssPage?.semanticText ?? page.content).characters
                    .take(72)
                    .toString(),
                encoded: text?.encoded == true,
              );
      await _marks.store.addBookmark(
        _marks.book,
        current,
        quote: quote,
        pageNumber: cubit.chapterProgress.index + 1,
      );
      if (mounted) {
        _showWeReadToast(context.ui('已添加书签'));
      }
    } catch (_) {
      if (mounted) showReaderMarkError(context, context.ui('书签保存失败，请重试'));
    }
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

  WeReadBookReadingStats _bookStats(BuildContext context, String aid) {
    final stats = context.read<ReadingStatisticsCubit?>();
    if (stats == null) return const WeReadBookReadingStats.empty();
    return computeWeReadBookStats(stats.state.events, aid);
  }

  Future<void> _openReadingDetail(
    ReaderLoaded loaded,
    ReaderCubit cubit,
    WeReadChromePalette palette,
  ) async {
    final panelContext = widget.panelContext;
    final stats = _bookStats(panelContext, loaded.aid);
    final marks = _marks.store.marks(_marks.book);
    final noteCount = marks.where((m) => !m.isBookmark).length;
    final settings = weReadSettingsOf(panelContext, listen: false);
    await showWeReadReadingDetailSheet(
      panelContext,
      novelInfo: cubit.novelInfo,
      source: _bookSource,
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
            _openWeReadDrawer(loaded, cubit, palette, initialTab: 1),
          ),
    );
  }

  Future<void> _openWeReadDrawer(
    ReaderLoaded loaded,
    ReaderCubit cubit,
    WeReadChromePalette palette, {
    int initialTab = 0,
  }) async {
    final panelContext = widget.panelContext;
    final stats = _bookStats(panelContext, loaded.aid);
    final action = await showWeReadCatalogDrawer(
      panelContext,
      novelInfo: cubit.novelInfo,
      source: _bookSource,
      volumes: loaded.volumes,
      currentAid: loaded.aid,
      currentCid: loaded.cid,
      bookProgress: _bookProgress(loaded, cubit),
      palette: palette,
      markStore: _marks.store,
      bookId: _marks.book,
      isCurrentBookmarked: _isCurrentBookmarked(loaded, cubit),
      onToggleCurrentBookmark: () => _toggleBookmark(loaded, cubit),
      pageNumberForMark: cubit.savedMarkPageNumber,
      isOnCurrentPage: (location) => cubit.markOnPage(loaded, location),
      initialTab: initialTab,
      readingTimeText:
          stats.totalSeconds >= 60 ? stats.shortDuration : null,
    );
    if (action == null || !panelContext.mounted || cubit.isClosed) return;
    switch (action) {
      case WeReadJumpToChapter(:final chapter):
        if (chapter.aid == loaded.aid && chapter.cid == loaded.cid) return;
        _captureJumpAnchor(loaded, cubit);
        await cubit.loadChapter(aid: chapter.aid, cid: chapter.cid);
      case WeReadJumpToMark(:final mark):
        _captureJumpAnchor(loaded, cubit);
        final opened = await cubit.openMark(mark);
        if (!opened && panelContext.mounted) {
          showReaderMarkError(panelContext, '未能定位该标记');
        }
      case WeReadOpenSearch():
        await _openWeReadSearch(loaded, cubit, palette);
      case WeReadOpenReadingDetail():
        await _openReadingDetail(loaded, cubit, palette);
      case WeReadSwitchPanel(:final panel):
        _weReadChrome.setPanel(panel);
    }
  }

  Future<void> _openWeReadSearch(
    ReaderLoaded loaded,
    ReaderCubit cubit,
    WeReadChromePalette palette, {
    String initialQuery = '',
  }) async {
    final panelContext = widget.panelContext;
    final currentText =
        cubit.markText((aid: loaded.aid, cid: loaded.cid), ReaderMarkAxis.text);
    final match = await showWeReadSearchSheet(
      panelContext,
      volumes: loaded.volumes,
      source: _bookSource,
      palette: palette,
      currentAid: loaded.aid,
      currentCid: loaded.cid,
      currentChapterText: currentText?.encoded == true ? null : currentText?.text,
      initialQuery: initialQuery,
      recentQueries:
          weReadSettingsOf(panelContext, listen: false).recentSearchQueries,
      onRecordQuery:
          (q) => _updateWeReadSettings((c) => c.withSearchQuery(q)),
      onClearRecentQueries:
          () => _updateWeReadSettings((c) => c.clearSearchQueries()),
    );
    if (match == null || !panelContext.mounted || cubit.isClosed) return;
    _captureJumpAnchor(loaded, cubit);
    await cubit.openOffset(match.aid, match.cid, match.offset);
  }

  void _updateWeReadSettings(
    WeReadReaderSettings Function(WeReadReaderSettings) change,
  ) {
    final cubit = weReadSettingsCubitOf(widget.panelContext);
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
    final themeCubit = widget.panelContext.read<ThemeCubit>();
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
    final handler = widget.onSwitchReaderType;
    if (handler != null) {
      handler(target);
      return;
    }
    widget.panelContext.read<ReaderTypeCubit>().updateType(target);
  }

  Future<void> _resetWeReadTypography() async {
    final ctx = widget.panelContext;
    final cubit = ctx.read<ReaderCubit>();
    await Future.wait([
      ctx.read<FontSizeCubit>().updateFontSize(weReadDefaultFontSize),
      if (ctx.read<FontWeightCubit?>() case final weight?)
        weight.updateWeight(weReadDefaultFontWeight),
      ctx.read<LineHeightCubit>().updateLineHeight(weReadDefaultLineHeight),
      ctx
          .read<ParagraphSpacingCubit>()
          .updateSpacing(weReadDefaultParagraphSpacing),
      ctx
          .read<LeftPaddingCubit>()
          .updatePadding(weReadDefaultHorizontalPadding),
      ctx
          .read<RightPaddingCubit>()
          .updatePadding(weReadDefaultHorizontalPadding),
      ctx.read<TopBarHeightCubit>().updateHeight(weReadDefaultTopPadding),
      ctx
          .read<BottomBarHeightCubit>()
          .updateHeight(weReadDefaultBottomPadding),
    ]);
    if (!cubit.isClosed) await cubit.reloadCurrentPage();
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

  Future<void> _showSettings() async {
    // The paper widget can be recreated while a typography setting is saved.
    // The route and sheet must outlive that presentation key.
    final panelContext = widget.panelContext;
    final cubit = panelContext.read<ReaderCubit>();
    _marks.clear();
    final openMarks = await showReaderSettingsPanel(
      panelContext,
      speech: ReaderSpeechScope.actionOf(context),
      localEpub: _bookSource == SourceId.localEpub,
      includeMarks: true,
      footerPreferences: panelContext.read<SettingsPreferencesCubit?>(),
      onLayoutChanged: () async {
        if (!cubit.isClosed) await cubit.reloadCurrentPage();
      },
      onReloadChapter:
          _bookSource == SourceId.bili
              ? () async {
                if (!cubit.isClosed) await cubit.reloadCurrentChapter();
              }
              : null,
    );
    final loaded = cubit.state;
    if (!openMarks ||
        !panelContext.mounted ||
        cubit.isClosed ||
        loaded is! ReaderLoaded ||
        ModalRoute.of(panelContext)?.isCurrent == false) {
      return;
    }
    final current = cubit.markLocation(loaded);
    final page = loaded.pages[loaded.currentPageIndex];
    final text = cubit.markText(current.chapter, current.axis);
    final quote =
        page.isImage || page.artworkText != null
            ? '插图'
            : readerMarkExcerpt(
              (page.cssPage?.semanticText ?? page.content).characters
                  .take(72)
                  .toString(),
              encoded: text?.encoded == true,
            );
    final mark = await showReaderMarks(
      panelContext,
      selection: _marks,
      current: current,
      bookmarkExcerpt: quote,
      bookmarkPageNumber: cubit.chapterProgress.index + 1,
      pageNumberForMark: cubit.savedMarkPageNumber,
      onCurrentPage: (location) => cubit.markOnPage(loaded, location),
    );
    if (mark == null || !panelContext.mounted || cubit.isClosed) return;
    final opened = await cubit.openMark(mark);
    if (!opened && panelContext.mounted) {
      showReaderMarkError(panelContext, '未能定位该标记');
    }
  }

  void _turnPage(int direction, {double? startY}) {
    if (_curlEnabled) {
      _curlKey.currentState?.turn(direction, startY: startY);
    } else {
      _pageController.turn(direction, startY: startY);
    }
  }

  void _onController(ReaderControllerEventArgs args) {
    if (!mounted || _isTurning || _selecting) return;
    ReadingSessionScope.recordActivity(context);
    if (args.key == "UP") {
      if (_bookSource == SourceId.localEpub && _viewIndex == 0) {
        context.read<ReaderCubit>().turnBookBoundary(-1);
        return;
      }
      // 音量上键 - 上一页
      if (_viewIndex > 0) {
        _turnPage(-1);
      } else {
        // 如果是第一页，尝试加载上一章
        if (!settingsPreferencesOf(context, listen: false).boundaryChapters) {
          return;
        }
        final currentVolumeIndex = _findCurrentVolumeIndex();
        final currentChapterIndex = _findCurrentChapterIndex();
        if (currentChapterIndex > 0 || currentVolumeIndex > 0) {
          context.read<ReaderCubit>().goToPreviousChapter();
        }
      }
    } else if (args.key == "DOWN") {
      if (_bookSource == SourceId.localEpub && _viewIndex == _viewCount - 1) {
        context.read<ReaderCubit>().turnBookBoundary(1);
        return;
      }
      // 音量下键 - 下一页
      if (_viewIndex < _viewCount - 1) {
        _turnPage(1);
      } else {
        // 如果是最后一页，尝试加载下一章
        if (!settingsPreferencesOf(context, listen: false).boundaryChapters) {
          return;
        }
        final currentVolumeIndex = _findCurrentVolumeIndex();
        final currentChapterIndex = _findCurrentChapterIndex();
        if (currentVolumeIndex < 0) return;
        final volume = widget.state.volumes[currentVolumeIndex];
        if (currentChapterIndex < volume.chapters.length - 1 ||
            currentVolumeIndex < widget.state.volumes.length - 1) {
          context.read<ReaderCubit>().goToNextChapter();
        }
      }
    }
  }

  Widget _buildReaderPage(BuildContext context, int index, Color textColor) {
    return ReaderPaperView(
      pages: widget.state.pages,
      viewIndex: index,
      layout: widget.state.layout,
      chapterTitle: widget.title,
      titleFontFamily:
          useWeReadIosReader(context)
              ? resolveWeReadReaderFontFamily(
                preset: weReadSettingsOf(context, listen: false).readerFontPreset,
                fallbackFamily:
                    context.read<FontSettingsCubit>().state.readerFamily,
              )
              : context.read<FontSettingsCubit>().state.readerFamily,
      source: _bookSource,
      textStyle: readerBodyStyle(
        fontFamily: widget.state.fontFamily,
        fontSize: context.read<FontSizeCubit>().state,
        lineHeight: context.read<LineHeightCubit>().state,
        fontWeight: widget.state.layout.fontWeight,
        boldText: widget.state.layout.boldText,
        color: textColor,
      ),
      paragraphSpacing: context.read<ParagraphSpacingCubit>().state,
      marks: _marks,
      markChapter: (aid: widget.state.aid, cid: widget.state.cid),
    );
  }

  void _syncCurlMode(bool enabled) {
    if (_wasCurlEnabled && !enabled) {
      final old = _pageController;
      _pageController = ReaderCoverController();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        old.dispose();
        if (mounted && !_wasCurlEnabled) _onNativeTurnActive(false);
      });
    }
    _wasCurlEnabled = enabled;
  }

  void _onNativeTurnActive(bool active) {
    if (!mounted) return;
    _nativeTurnActive = active;
    context.read<ReaderCubit>().setLocalBookTouchActive(
      active || _readingPointers.isNotEmpty,
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final cubit = context.read<ReaderCubit>();
    final preferences = settingsPreferencesOf(context);
    final hanChanged =
        _lastHanVariant != null && _lastHanVariant != preferences.hanVariant;
    _lastHanVariant = preferences.hanVariant;
    if (hanChanged) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ReaderCubit>().reloadCurrentPage();
      });
    }
    final metricsChanged =
        widget.state.layout.viewportSize != mediaQuery.size ||
        widget.state.layout.systemPadding != mediaQuery.padding ||
        widget.state.layout.textScaler != mediaQuery.textScaler ||
        widget.state.layout.boldText != mediaQuery.boldText;
    if (metricsChanged &&
        (_lastLayoutSize != mediaQuery.size ||
            _lastLayoutPadding != mediaQuery.padding ||
            _lastTextScaler != mediaQuery.textScaler ||
            _lastBoldText != mediaQuery.boldText)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ReaderCubit>().reloadCurrentPage();
      });
    }
    _lastLayoutSize = mediaQuery.size;
    _lastLayoutPadding = mediaQuery.padding;
    _lastTextScaler = mediaQuery.textScaler;
    _lastBoldText = mediaQuery.boldText;

    final ThemeCubit themeCubit = context.read<ThemeCubit>();
    bool isDarkMode;
    if (themeCubit.state.themeMode == ReaderThemeMode.dark) {
      isDarkMode = true;
    } else if (themeCubit.state.themeMode == ReaderThemeMode.light) {
      isDarkMode = false;
    } else {
      isDarkMode = mediaQuery.platformBrightness == Brightness.dark;
    }
    final backgroundColor =
        isDarkMode
            ? themeCubit.state.darkBackgroundColor
            : themeCubit.state.lightBackgroundColor;
    final textColor =
        isDarkMode
            ? themeCubit.state.darkTextColor
            : themeCubit.state.lightTextColor;
    if (widget.state.pages.first.cssPage != null &&
        _lastPaperColor != null &&
        (_lastPaperColor != backgroundColor || _lastTextColor != textColor)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ReaderCubit>().reloadCurrentPage();
      });
    }
    _lastPaperColor = backgroundColor;
    _lastTextColor = textColor;

    // Never squeeze pages laid out for the previous orientation into half a
    // leaf. Repagination creates a fresh view and cancels any active curl.
    if (metricsChanged) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: const CenteredLoadingIndicator(),
      );
    }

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
    final bookshelfCubit =
        isWeRead ? context.watch<BookshelfCubit?>() : null;
    final canAddToShelf =
        isWeRead &&
        _bookSource != SourceId.localEpub &&
        bookshelfCubit != null &&
        !bookshelfCubit.state.isBookInBookshelf(widget.state.aid);

    var viewer = BlocBuilder<ReaderCubit, ReaderState>(
      builder: (BuildContext context, state) {
        return BlocBuilder<ReaderBackgroundCubit, ReaderBackgroundState>(
          builder: (context, backgroundState) {
            String? backgroundImagePath;
            if (isDarkMode) {
              backgroundImagePath =
                  context.read<ReaderBackgroundCubit>().getDarkBackgroundPath();
            } else {
              backgroundImagePath =
                  context
                      .read<ReaderBackgroundCubit>()
                      .getLightBackgroundPath();
            }

            final paperDecoration = BoxDecoration(
              color: backgroundColor.withValues(alpha: 1),
              image:
                  backgroundImagePath == null
                      ? null
                      : DecorationImage(
                        image: FileImage(File(backgroundImagePath)),
                        fit: BoxFit.cover,
                        opacity: backgroundState.opacity,
                      ),
            );

            Widget readerSurface = ReaderContentFade(
              child: ValueListenableBuilder<bool>(
                valueListenable: cubit.localPagePreload,
                builder:
                    (context, idle, _) =>
                        BlocBuilder<ReaderCurlCubit, ReaderPageEffect>(
                          builder: (context, selectedEffect) {
                            final localCss =
                                widget.state.pages.firstOrNull?.cssPage != null;
                            final preload =
                                idle && !state.showControls && !_selecting;
                            final effect = _pageEffect(selectedEffect);
                            final curlEnabled =
                                effect == ReaderPageEffect.nativeCurl &&
                                !mediaQuery.disableAnimations;
                            _syncCurlMode(curlEnabled);
                            if (curlEnabled) {
                              final curl = PageCurlView(
                                onReady:
                                    () => ReaderContentRevealScope.ready(
                                      context,
                                    ),
                                leafCount: widget.state.pages.length,
                                key: _curlKey,
                                pageCount: _viewCount,
                                index: _viewIndex,
                                isSpread: widget.state.layout.isSpread,
                                tapToTurn: preferences.tapToTurn,
                                waitForPageContent: localCss,
                                preloadAdjacentPages: preload,
                                onNativeInteraction:
                                    localCss ? _onNativeTurnActive : null,
                                paperDecoration: paperDecoration,
                                paperColor: backgroundColor,
                                onCenterTap: _handleMenuTap,
                                onTextHold:
                                    (point) => unawaited(
                                      _marks.beginAtWithGeometry(
                                        point,
                                        _viewIndex,
                                      ),
                                    ),
                                contentRevision: _markPaintRevision,
                                onBoundaryTurn: _handleBoundaryTurn,
                                pageBuilder:
                                    (context, index) => _buildReaderPage(
                                      context,
                                      index,
                                      textColor,
                                    ),
                                onPageChanged: _onViewChanged,
                              );
                              return Platform.isAndroid
                                  ? curl
                                  : GestureDetector(
                                    onTapUp: _handleTap,
                                    child: curl,
                                  );
                            }
                            return GestureDetector(
                              onTapUp: _handleTap,
                              child: ReaderCoverView(
                                onReady:
                                    () => ReaderContentRevealScope.ready(
                                      context,
                                    ),
                                controller: _pageController,
                                index: _viewIndex,
                                pageCount: _viewCount,
                                leafCount: widget.state.pages.length,
                                isSpread: widget.state.layout.isSpread,
                                waitForPageContent: localCss,
                                preloadAdjacentPages: preload,
                                active: !state.showControls && !_selecting,
                                revision: Object.hash(
                                  widget.state.presentationKey ??
                                      widget.state.pages,
                                  paperDecoration,
                                  widget.title,
                                ),
                                paperDecoration: paperDecoration,
                                effect: effect,
                                paperColor: backgroundColor,
                                onPageChanged: _onViewChanged,
                                onBoundaryTurn: _handleBoundaryTurn,
                                pageBuilder:
                                    (context, index) => _buildReaderPage(
                                      context,
                                      index,
                                      textColor,
                                    ),
                              ),
                            );
                          },
                        ),
              ),
            );

            final loadedState = state is ReaderLoaded ? state : null;
            final isBookmarked =
                isWeRead &&
                loadedState != null &&
                _isCurrentBookmarked(loadedState, cubit);
            if (isWeRead && loadedState != null && weReadPalette != null) {
              readerSurface = WeReadPullBookmarkHost(
                enabled:
                    weReadSettings.pullDownBookmark &&
                    !state.showControls &&
                    !_selecting &&
                    !widget.autoRead.active,
                isBookmarked: isBookmarked,
                showCornerRibbon: !state.showControls && !_selecting,
                palette: weReadPalette,
                onToggleBookmark: () => _toggleBookmark(loadedState, cubit),
                child: readerSurface,
              );
            }

            final bookProgress =
                loadedState != null ? _bookProgress(loadedState, cubit) : null;
            final footerLabel =
                isWeRead && bookProgress != null
                    ? bookProgress.formatFooterLabel(
                      chapterPageText: cubit.footerPageLabel,
                      mode: weReadSettings.progressDisplay,
                    )
                    : cubit.footerPageLabel;

            return Scaffold(
              resizeToAvoidBottomInset: false,
              backgroundColor: backgroundColor,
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
                  // 阅读内容
                  Positioned.fill(child: readerSurface),
                  if (preferences.showReaderFooter)
                    Positioned(
                      key: const ValueKey('reader-footer'),
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child:
                          isWeRead
                              ? WeReadReaderFooter(
                                layout: widget.state.layout,
                                pageLabel: footerLabel,
                                color: textColor,
                                showBatteryAndTime:
                                    weReadSettings.showBatteryAndTime,
                                fontFamily: resolveWeReadReaderFontFamily(
                                  preset: weReadSettings.readerFontPreset,
                                  fallbackFamily:
                                      context
                                          .read<FontSettingsCubit>()
                                          .state
                                          .readerFamily,
                                ),
                              )
                              : ReaderFooter(
                                layout: widget.state.layout,
                                pageLabel: cubit.footerPageLabel,
                                color: textColor,
                                fontFamily:
                                    context
                                        .read<FontSettingsCubit>()
                                        .state
                                        .readerFamily,
                              ),
                    ),
                  if (isWeRead)
                    Positioned.fill(
                      child: ListenableBuilder(
                        listenable: _brightnessSession,
                        builder:
                            (_, _) => WeReadEyeCareOverlay(
                              eyeCareMode: weReadSettings.eyeCareMode,
                              eyeCareStrength: weReadSettings.eyeCareStrength,
                              followSystemBrightness:
                                  weReadSettings.followSystemBrightness,
                              brightness: weReadSettings.brightness,
                              nativeBrightnessActive:
                                  _brightnessSession.nativeActive,
                            ),
                      ),
                    ),
                  if (isWeRead && widget.autoRead.active && !widget.autoRead.showBar)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ValueListenableBuilder<double>(
                        valueListenable: _elapsedMs,
                        builder: (_, elapsed, _) => WeReadAutoReadProgressLine(
                          progress: elapsed / (weReadSettings.autoPageTurnSeconds * 1000),
                          color: weReadPalette!.accent,
                        ),
                      ),
                    ),
                  if (isWeRead && widget.autoRead.active && widget.autoRead.showBar)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: WeReadAutoReadBar(
                        palette: weReadPalette!,
                        paused: widget.autoRead.paused,
                        speedLabel:
                            '每页 ${weReadSettings.autoPageTurnSeconds.round()} 秒',
                        value: weReadSettings.autoPageTurnSeconds,
                        min: 3,
                        max: 30,
                        onSpeedChanged: (v) {
                          _updateWeReadSettings(
                            (c) => c.copyWith(autoPageTurnSeconds: v),
                          );
                          _elapsedMs.value = 0;
                        },
                        onDecrease: () {
                          _updateWeReadSettings(
                            (c) => c.copyWith(
                              autoPageTurnSeconds: c.autoPageTurnSeconds - 1,
                            ),
                          );
                          _elapsedMs.value = 0;
                        },
                        onIncrease: () {
                          _updateWeReadSettings(
                            (c) => c.copyWith(
                              autoPageTurnSeconds: c.autoPageTurnSeconds + 1,
                            ),
                          );
                          _elapsedMs.value = 0;
                        },
                        onTogglePause:
                            () => setState(
                              () => widget.autoRead.paused = !widget.autoRead.paused,
                            ),
                        onExit: _stopAutoRead,
                      ),
                    ),
                  if (isWeRead &&
                      loadedState != null &&
                      weReadPalette != null &&
                      bookProgress != null) ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ListenableBuilder(
                        listenable: _marks.store,
                        builder:
                            (_, _) => WeReadTopBar(
                              visible: state.showControls,
                              title: cubit.novelInfo.title,
                              palette: weReadPalette,
                              isBookmarked: _isCurrentBookmarked(
                                loadedState,
                                cubit,
                              ),
                              onBack: () => Navigator.pop(context),
                              onTapTitle: () {
                                final marks = _marks.store.marks(_marks.book);
                                unawaited(
                                  showWeReadBookInfoSheet(
                                    widget.panelContext,
                                    novelInfo: cubit.novelInfo,
                                    source: _bookSource,
                                    bookProgress: bookProgress,
                                    palette: weReadPalette,
                                    readingTimeText: _readingTimeText(
                                      widget.panelContext,
                                      loadedState.aid,
                                    ),
                                    noteCount:
                                        marks.where((m) => !m.isBookmark).length,
                                    bookmarkCount:
                                        marks.where((m) => m.isBookmark).length,
                                    showAddToShelf: canAddToShelf,
                                    onAddToShelf:
                                        canAddToShelf
                                            ? () async {
                                              await bookshelfCubit
                                                  .addToBookshelf(
                                                    loadedState.aid,
                                                  );
                                            }
                                            : null,
                                  ),
                                );
                              },
                              onToggleBookmark:
                                  () => _toggleBookmark(loadedState, cubit),
                              onSearch:
                                  () => _openWeReadSearch(
                                    loadedState,
                                    cubit,
                                    weReadPalette,
                                  ),
                              onMore: () {
                                final speech = ReaderSpeechScope.actionOf(
                                  context,
                                );
                                final marks = _marks.store.marks(_marks.book);
                                final noteCount =
                                    marks.where((m) => !m.isBookmark).length;
                                final bookmarkCount =
                                    marks.where((m) => m.isBookmark).length;
                                unawaited(
                                  showWeReadMoreSheet(
                                    widget.panelContext,
                                    novelInfo: cubit.novelInfo,
                                    source: _bookSource,
                                    palette: weReadPalette,
                                    bookProgress: bookProgress,
                                    noteCount: noteCount,
                                    bookmarkCount: bookmarkCount,
                                    showAddToShelf: canAddToShelf,
                                    onAddToShelf:
                                        canAddToShelf
                                            ? () async {
                                              await bookshelfCubit
                                                  .addToBookshelf(
                                                    loadedState.aid,
                                                  );
                                            }
                                            : null,
                                    readSettings:
                                        () => weReadSettingsOf(
                                          widget.panelContext,
                                          listen: false,
                                        ),
                                    onUpdateSettings: _updateWeReadSettings,
                                    readPreferences:
                                        () => settingsPreferencesOf(
                                          widget.panelContext,
                                          listen: false,
                                        ),
                                    onUpdatePreferences: (change) {
                                      final prefsCubit =
                                          widget.panelContext
                                              .read<SettingsPreferencesCubit?>();
                                      if (prefsCubit != null) {
                                        unawaited(prefsCubit.update(change));
                                      }
                                    },
                                    readPageEffect:
                                        () =>
                                            widget.panelContext
                                                .read<ReaderCurlCubit>()
                                                .state,
                                    onSetPageEffect:
                                        (e) => unawaited(
                                          widget.panelContext
                                              .read<ReaderCurlCubit>()
                                              .setEffect(e),
                                        ),
                                    onStartAutoRead: _startAutoRead,
                                    onStartSpeech: speech.open,
                                    onDownloadOrReload:
                                        _bookSource == SourceId.localEpub
                                            ? null
                                            : _bookSource == SourceId.wenku8
                                            ? () => unawaited(() async {
                                              final nav = Navigator.of(
                                                widget.panelContext,
                                              );
                                              source_api.ExistsDownload? exists;
                                              try {
                                                exists =
                                                    await source_api
                                                        .existsDownload(
                                                          novelId:
                                                              loadedState.aid,
                                                        );
                                              } catch (_) {
                                                exists = null;
                                              }
                                              if (!mounted) return;
                                              await nav.push<void>(
                                                MaterialPageRoute(
                                                  builder:
                                                      (_) =>
                                                          NovelDownloadingPage(
                                                            novelId:
                                                                loadedState.aid,
                                                            existsDownload:
                                                                exists,
                                                            novelInfo:
                                                                cubit.novelInfo,
                                                            volumes:
                                                                loadedState
                                                                    .volumes,
                                                          ),
                                                ),
                                              );
                                            }())
                                            : () => unawaited(
                                              cubit.reloadCurrentChapter(),
                                            ),
                                    downloadOrReloadLabel:
                                        _bookSource == SourceId.localEpub
                                            ? '本地书籍'
                                            : _bookSource == SourceId.wenku8
                                            ? '离线下载'
                                            : '刷新本章',
                                    onExportNotes: _exportAllNotes,
                                    onResetTypography: _resetWeReadTypography,
                                    onLayoutChanged:
                                        () => cubit.reloadCurrentPage(),
                                    readingTimeText: _readingTimeText(
                                      widget.panelContext,
                                      loadedState.aid,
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
                      child: WeReadBottomBar(
                        visible: state.showControls,
                        controller: _weReadChrome,
                        palette: weReadPalette,
                        onCatalog:
                            () => _openWeReadDrawer(
                              loadedState,
                              cubit,
                              weReadPalette,
                              initialTab: 0,
                            ),
                        onNotes:
                            () => _openWeReadDrawer(
                              loadedState,
                              cubit,
                              weReadPalette,
                              initialTab: 1,
                            ),
                        onJumpBack:
                            (anchor) => unawaited(
                              cubit.openOffset(
                                anchor.aid,
                                anchor.cid,
                                anchor.textOffset ?? 0,
                              ),
                            ),
                        progressPanelBuilder: (_) {
                          final progress = cubit.chapterProgress;
                          final stats = _bookStats(
                            widget.panelContext,
                            loadedState.aid,
                          );
                          final noteCount =
                              _marks.store
                                  .marks(_marks.book)
                                  .where((m) => !m.isBookmark)
                                  .length;
                          return WeReadProgressPanel(
                            palette: weReadPalette,
                            bookProgress: bookProgress,
                            chapterTitle: loadedState.title,
                            chapterIndex: progress.index,
                            chapterCount: progress.count,
                            chapterUnit: '页',
                            readingTimeText: stats.shortDuration,
                            remainingTimeText: estimateRemainingTimeText(
                              bookFraction: bookProgress.bookFraction,
                              totalSeconds: stats.totalSeconds,
                            ),
                            noteCount: noteCount,
                            onOpenReadingDetail:
                                () => unawaited(
                                  _openReadingDetail(
                                    loadedState,
                                    cubit,
                                    weReadPalette,
                                  ),
                                ),
                            onStartAutoRead: _startAutoRead,
                            onOpenNotes:
                                () => unawaited(
                                  _openWeReadDrawer(
                                    loadedState,
                                    cubit,
                                    weReadPalette,
                                    initialTab: 1,
                                  ),
                                ),
                            onBeforeJump:
                                () => _captureJumpAnchor(loadedState, cubit),
                            onSeekChapterUnit:
                                (page) =>
                                    unawaited(cubit.seekChapterPage(page)),
                            onSelectChapter:
                                (chapter) => unawaited(
                                  cubit.loadChapter(
                                    aid: chapter.aid,
                                    cid: chapter.cid,
                                    initialPage: 0,
                                  ),
                                ),
                          );
                        },
                        themePanelBuilder:
                            (_) => WeReadThemePanel(
                              palette: weReadPalette,
                              settings: weReadSettings,
                              onSelectTheme: _applyWeReadTheme,
                              onUpdateSettings: _updateWeReadSettings,
                            ),
                        fontPanelBuilder:
                            (_) => WeReadFontPanel(
                              palette: weReadPalette,
                              settings: weReadSettings,
                              onUpdateSettings: _updateWeReadSettings,
                              onLayoutChanged: () => cubit.reloadCurrentPage(),
                              onSwitchReaderType: _switchReaderType,
                              allowScrollMode: widget.allowScrollMode,
                              onStartAutoRead: _startAutoRead,
                              onResetTypography: _resetWeReadTypography,
                            ),
                      ),
                    ),
                  ] else ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: ReaderMenuMotion(
                        visible: state.showControls,
                        child: ReaderToolbar(
                          title: widget.title,
                          onBack: () => Navigator.pop(context),
                          onCatalog: _showChapterList,
                          onSettings: _showSettings,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _progressOnTextPages(
                        state,
                        ReaderMenuMotion(
                          visible: state.showControls,
                          fromBottom: true,
                          child: Builder(
                            builder: (context) {
                              final cubit = context.read<ReaderCubit>();
                              final progress = cubit.chapterProgress;
                              return ReaderPageScrubber(
                                pagesPerView:
                                    widget.state.layout.isSpread ? 2 : 1,
                                index: progress.index,
                                count: progress.count,
                                revision: progress.revision,
                                active: state.showControls,
                                onSeek: (page) async {
                                  try {
                                    await cubit.seekChapterPage(page);
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            context.ui('未能跳转到该页，请重试'),
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (_selecting)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _marks.clear,
                      ),
                    ),
                  Positioned.fill(
                    child: ReaderMarkLayer(
                      selection: _marks,
                      pageNumberAt: context.read<ReaderCubit>().markPageNumber,
                      onSearchSelectedText:
                          isWeRead &&
                                  loadedState != null &&
                                  weReadPalette != null
                              ? (query) => _openWeReadSearch(
                                loadedState,
                                cubit,
                                weReadPalette,
                                initialQuery: query,
                              )
                              : null,
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    return ReaderVolumeTurnScope(
      active: !_selecting,
      onTurn: _hardwareTurns.add,
      child: PopScope(
        canPop:
            !_selecting &&
            (!preferences.preventBack || widget.state.showControls),
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _marks.clear()) return;
          if (!didPop && !widget.state.showControls) {
            context.read<ReaderCubit>().toggleControls();
          }
        },
        child:
            _bookSource == SourceId.localEpub
                ? Listener(
                  onPointerDown: (event) {
                    _readingPointers.add(event.pointer);
                    cubit.setLocalBookTouchActive(true);
                  },
                  onPointerUp: (event) {
                    _readingPointers.remove(event.pointer);
                    cubit.setLocalBookTouchActive(
                      _nativeTurnActive || _readingPointers.isNotEmpty,
                    );
                  },
                  onPointerCancel: (event) {
                    _readingPointers.remove(event.pointer);
                    cubit.setLocalBookTouchActive(
                      _nativeTurnActive || _readingPointers.isNotEmpty,
                    );
                  },
                  child: viewer,
                )
                : viewer,
      ),
    );
  }

  int _findCurrentVolumeIndex() {
    for (var i = 0; i < widget.state.volumes.length; i++) {
      final volume = widget.state.volumes[i];
      if (volume.chapters.any(
        (chapter) =>
            chapter.aid == widget.state.aid && chapter.cid == widget.state.cid,
      )) {
        return i;
      }
    }
    return -1;
  }

  int _findCurrentChapterIndex() {
    final volumeIndex = _findCurrentVolumeIndex();
    if (volumeIndex == -1) return -1;
    final volume = widget.state.volumes[volumeIndex];
    for (var i = 0; i < volume.chapters.length; i++) {
      final chapter = volume.chapters[i];
      if (chapter.aid == widget.state.aid && chapter.cid == widget.state.cid) {
        return i;
      }
    }
    return -1;
  }
}

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' show isReaderChapterCached;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/cached_image.dart';
import 'package:wild/widgets/reader_marks_panel.dart'
    show formatMarksAsMarkdown, readerMarkExcerpt;
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';
import 'package:wild/widgets/weread/weread_bottom_bar.dart';
import 'package:wild/widgets/weread/weread_chrome_controller.dart';
import 'package:wild/widgets/weread/weread_selection_menu.dart'
    show showWeReadNoteComposer;

sealed class WeReadDrawerAction {
  const WeReadDrawerAction();
}

class WeReadJumpToChapter extends WeReadDrawerAction {
  const WeReadJumpToChapter(this.chapter);
  final Chapter chapter;
}

class WeReadJumpToMark extends WeReadDrawerAction {
  const WeReadJumpToMark(this.mark);
  final ReaderMark mark;
}

class WeReadOpenSearch extends WeReadDrawerAction {
  const WeReadOpenSearch();
}

class WeReadOpenReadingDetail extends WeReadDrawerAction {
  const WeReadOpenReadingDetail();
}

class WeReadSwitchPanel extends WeReadDrawerAction {
  const WeReadSwitchPanel(this.panel);
  final WeReadBottomPanel panel;
}

/// Opens WeRead's **bottom-up** modal Catalog (`initialTab == 0`) or Notes &
/// Bookmarks (`initialTab == 1` / `2`) sheet matching Screenshots 5 & 9, with
/// the shared icon-only 5-tab bar pinned at the bottom.
Future<WeReadDrawerAction?> showWeReadCatalogDrawer(
  BuildContext context, {
  required NovelInfo novelInfo,
  required SourceId source,
  required List<Volume> volumes,
  required String currentAid,
  required String currentCid,
  required WeReadBookProgress bookProgress,
  required WeReadChromePalette palette,
  required ReaderMarkStore markStore,
  required String bookId,
  required bool isCurrentBookmarked,
  required Future<void> Function() onToggleCurrentBookmark,
  int? Function(ReaderMark)? pageNumberForMark,
  bool Function(ReaderMarkLocation)? isOnCurrentPage,
  int initialTab = 0,
  String? readingTimeText,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push<WeReadDrawerAction>(
    PageRouteBuilder<WeReadDrawerAction>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: context.ui('关闭目录'),
      barrierColor: palette.barrierColor,
      transitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
      reverseTransitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      pageBuilder: (routeContext, _, _) {
        final height = MediaQuery.sizeOf(routeContext).height * 0.88;
        return Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 640, maxHeight: height),
            child: _WeReadCatalogSheet(
              novelInfo: novelInfo,
              source: source,
              volumes: volumes,
              currentAid: currentAid,
              currentCid: currentCid,
              bookProgress: bookProgress,
              palette: palette,
              markStore: markStore,
              bookId: bookId,
              isCurrentBookmarked: isCurrentBookmarked,
              onToggleCurrentBookmark: onToggleCurrentBookmark,
              pageNumberForMark: pageNumberForMark,
              isOnCurrentPage: isOnCurrentPage,
              initialTab: initialTab,
              readingTimeText: readingTimeText,
            ),
          ),
        );
      },
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    ),
  );
}

class _WeReadCatalogSheet extends StatefulWidget {
  const _WeReadCatalogSheet({
    required this.novelInfo,
    required this.source,
    required this.volumes,
    required this.currentAid,
    required this.currentCid,
    required this.bookProgress,
    required this.palette,
    required this.markStore,
    required this.bookId,
    required this.isCurrentBookmarked,
    required this.onToggleCurrentBookmark,
    required this.initialTab,
    this.pageNumberForMark,
    this.isOnCurrentPage,
    this.readingTimeText,
  });

  final NovelInfo novelInfo;
  final SourceId source;
  final List<Volume> volumes;
  final String currentAid;
  final String currentCid;
  final WeReadBookProgress bookProgress;
  final WeReadChromePalette palette;
  final ReaderMarkStore markStore;
  final String bookId;
  final bool isCurrentBookmarked;
  final Future<void> Function() onToggleCurrentBookmark;
  final int? Function(ReaderMark)? pageNumberForMark;
  final bool Function(ReaderMarkLocation)? isOnCurrentPage;
  final int initialTab;
  final String? readingTimeText;

  @override
  State<_WeReadCatalogSheet> createState() => _WeReadCatalogSheetState();
}

class _WeReadCatalogSheetState extends State<_WeReadCatalogSheet> {
  // 0: 目录 (Screenshot 9), 1: 笔记 (Screenshot 5), 2: 书签
  late int _tab = widget.initialTab.clamp(0, 2);
  late bool _bookmarked = widget.isCurrentBookmarked;
  bool _showNoteSearch = false;

  @override
  void initState() {
    super.initState();
    widget.markStore.load(widget.bookId).catchError((Object _) {});
  }

  Future<void> _toggleBookmark() async {
    await widget.onToggleCurrentBookmark();
    if (mounted) {
      setState(() => _bookmarked = !_bookmarked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final sheetBg = _tab == 0 ? palette.chromeBg : palette.surface;

    return Material(
      color: sheetBg,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top drag handle
          Center(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 32),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ),
          ),

          Expanded(
            child:
                _tab == 0
                    ? _TocTab(
                      volumes: widget.volumes,
                      currentAid: widget.currentAid,
                      currentCid: widget.currentCid,
                      source: widget.source,
                      palette: palette,
                      isCurrentBookmarked: _bookmarked,
                      onToggleBookmark: _toggleBookmark,
                      onOpenSearch:
                          () => Navigator.of(
                            context,
                          ).pop(const WeReadOpenSearch()),
                      onSelect:
                          (chapter) => Navigator.of(
                            context,
                          ).pop(WeReadJumpToChapter(chapter)),
                    )
                    : _NotesAndBookmarksView(
                      novelInfo: widget.novelInfo,
                      source: widget.source,
                      volumes: widget.volumes,
                      bookProgress: widget.bookProgress,
                      palette: palette,
                      store: widget.markStore,
                      bookId: widget.bookId,
                      readingTimeText: widget.readingTimeText,
                      isCurrentBookmarked: _bookmarked,
                      onToggleBookmark: _toggleBookmark,
                      subTab: _tab == 2 ? 1 : 0,
                      onSwitchSubTab: (sub) => setState(() => _tab = sub == 1 ? 2 : 1),
                      showNoteSearch: _showNoteSearch,
                      onToggleNoteSearch:
                          () => setState(
                            () => _showNoteSearch = !_showNoteSearch,
                          ),
                      pageNumberForMark: widget.pageNumberForMark,
                      isOnCurrentPage: widget.isOnCurrentPage,
                      onOpenReadingDetail:
                          () => Navigator.of(
                            context,
                          ).pop(const WeReadOpenReadingDetail()),
                      onSelectMark:
                          (mark) => Navigator.of(
                            context,
                          ).pop(WeReadJumpToMark(mark)),
                    ),
          ),

          // Pinned bottom 5-tab bar matching Screenshots 5 & 9
          Material(
            color: palette.chromeBg,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: palette.divider, width: 0.5),
                ),
              ),
              child: WeReadBottomTabStrip(
                palette: palette,
                activeIndex: _tab == 0 ? 0 : 1,
                onCatalog: () => setState(() => _tab = 0),
                onNotes: () {
                  if (_tab == 0) setState(() => _tab = 1);
                },
                onProgress:
                    () => Navigator.of(
                      context,
                    ).pop(const WeReadSwitchPanel(WeReadBottomPanel.progress)),
                onTheme:
                    () => Navigator.of(
                      context,
                    ).pop(const WeReadSwitchPanel(WeReadBottomPanel.theme)),
                onFont:
                    () => Navigator.of(
                      context,
                    ).pop(const WeReadSwitchPanel(WeReadBottomPanel.font)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.palette});
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.surface,
      child: Center(
        child: Icon(
          CupertinoIcons.book,
          size: 20,
          color: palette.secondaryInk,
        ),
      ),
    );
  }
}

Future<void> _runMarkMutation(
  BuildContext context,
  Future<void> Function() action,
  String failureMessage,
) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final errorText = context.ui(failureMessage);
  try {
    await action();
  } catch (_) {
    messenger?.showSnackBar(
      SnackBar(
        content: Text(errorText),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }
}

Widget _highlightedChapterTitle(
  String title,
  String query,
  Color baseColor,
  Color accentColor,
  bool selected,
) {
  final style = TextStyle(
    fontSize: 15,
    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
    color: baseColor,
  );
  if (query.isEmpty) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
  final index = title.toLowerCase().indexOf(query.toLowerCase());
  if (index < 0) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
  final end = (index + query.length).clamp(index, title.length);
  return RichText(
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    text: TextSpan(
      style: style,
      children: [
        if (index > 0) TextSpan(text: title.substring(0, index)),
        TextSpan(
          text: title.substring(index, end),
          style: TextStyle(color: accentColor, fontWeight: FontWeight.w600),
        ),
        if (end < title.length) TextSpan(text: title.substring(end)),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// 目录 View (Screenshot 9)
// ---------------------------------------------------------------------------

typedef _TocVolumeRow =
    ({String key, String title, int count, bool collapsed});

typedef _TocChapterRow = ({Chapter chapter, int number, bool selected});

typedef _TocCurrentRow = ({bool bookmarked});

class _TocTab extends StatefulWidget {
  const _TocTab({
    required this.volumes,
    required this.currentAid,
    required this.currentCid,
    required this.source,
    required this.palette,
    required this.isCurrentBookmarked,
    required this.onToggleBookmark,
    required this.onOpenSearch,
    required this.onSelect,
  });

  final List<Volume> volumes;
  final String currentAid;
  final String currentCid;
  final SourceId source;
  final WeReadChromePalette palette;
  final bool isCurrentBookmarked;
  final Future<void> Function() onToggleBookmark;
  final VoidCallback onOpenSearch;
  final ValueChanged<Chapter> onSelect;

  @override
  State<_TocTab> createState() => _TocTabState();
}

class _TocTabState extends State<_TocTab> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _query = '';
  bool _reversed = false;
  bool _showFilterInput = false;
  final Set<String> _collapsedVolumes = <String>{};
  late List<Object> _rows;
  bool _scrolledInitial = false;

  @override
  void initState() {
    super.initState();
    _rebuildRows();
  }

  @override
  void didUpdateWidget(covariant _TocTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCurrentBookmarked != widget.isCurrentBookmarked ||
        oldWidget.currentAid != widget.currentAid ||
        oldWidget.currentCid != widget.currentCid) {
      _rebuildRows();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _volumeKey(int originalIndex, Volume volume) =>
      '$originalIndex:${volume.id}';

  String? _currentVolumeKey() {
    for (var i = 0; i < widget.volumes.length; i++) {
      final volume = widget.volumes[i];
      if (volume.chapters.any(
        (c) => c.aid == widget.currentAid && c.cid == widget.currentCid,
      )) {
        return _volumeKey(i, volume);
      }
    }
    return null;
  }

  void _rebuildRows() {
    final needle = _query.trim().toLowerCase();
    final numbers = <String, int>{};
    var seq = 1;
    for (final v in widget.volumes) {
      for (final c in v.chapters) {
        numbers['${c.aid}::${c.cid}'] = seq++;
      }
    }
    final indexed = [
      for (var i = 0; i < widget.volumes.length; i++)
        (index: i, volume: widget.volumes[i]),
    ];
    final orderedVolumes = _reversed ? indexed.reversed : indexed;
    final singleDefaultVolume =
        widget.volumes.length == 1 &&
        widget.volumes.first.title.trim() == '目录';
    _rows = [
      for (final entry in orderedVolumes) ...[
        () {
          final volume = entry.volume;
          final volKey = _volumeKey(entry.index, volume);
          final volumeMatch =
              needle.isNotEmpty && volume.title.toLowerCase().contains(needle);
          final chapters =
              (_reversed ? volume.chapters.reversed : volume.chapters)
                  .where(
                    (c) =>
                        needle.isEmpty ||
                        volumeMatch ||
                        c.title.toLowerCase().contains(needle),
                  )
                  .toList();
          if (chapters.isEmpty) return const <Object>[];
          final showHeader =
              volume.title.trim().isNotEmpty && !singleDefaultVolume;
          final collapsed =
              needle.isEmpty &&
              showHeader &&
              _collapsedVolumes.contains(volKey);
          final out = <Object>[];
          if (showHeader) {
            out.add((
              key: volKey,
              title: volume.title,
              count: chapters.length,
              collapsed: collapsed,
            ));
          }
          if (!collapsed) {
            for (final ch in chapters) {
              final selected =
                  ch.aid == widget.currentAid && ch.cid == widget.currentCid;
              out.add((
                chapter: ch,
                number: numbers['${ch.aid}::${ch.cid}'] ?? 0,
                selected: selected,
              ));
              if (selected && needle.isEmpty) {
                out.add((bookmarked: widget.isCurrentBookmarked));
              }
            }
          }
          return out;
        }(),
      ].expand((items) => items),
    ];
  }

  void _locateCurrent({required bool animate}) {
    if (!_scrollController.hasClients) return;
    final index = _rows.indexWhere((r) => r is _TocChapterRow && r.selected);
    if (index < 0) return;
    final target = (index * 54.0 - 96).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      _scrollController.jumpTo(target);
    } else {
      _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    if (!_scrolledInitial) {
      _scrolledInitial = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locateCurrent(animate: false);
      });
    }
    return Column(
      children: [
        // Screenshot 9 top stadium bar: [ 🔍 搜本书 | (目录) ] + locate / reverse
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(19),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('weread-toc-open-search'),
                          borderRadius: BorderRadius.circular(16),
                          onTap: widget.onOpenSearch,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              children: [
                                Icon(
                                  CupertinoIcons.search,
                                  size: 16,
                                  color: palette.secondaryInk,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    context.ui('搜本书'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: palette.secondaryInk,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('weread-toc-filter-toggle'),
                          borderRadius: BorderRadius.circular(16),
                          onTap:
                              () => setState(() {
                                _showFilterInput = !_showFilterInput;
                                if (!_showFilterInput && _query.isNotEmpty) {
                                  _searchController.clear();
                                  _query = '';
                                  _rebuildRows();
                                }
                              }),
                          child: Container(
                            decoration: BoxDecoration(
                              color: palette.chromeBg,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.06),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              context.ui('目录'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('weread-drawer-locate'),
                tooltip: context.ui('定位当前章节'),
                icon: Icon(
                  CupertinoIcons.scope,
                  size: 18,
                  color: palette.secondaryInk,
                ),
                onPressed: () {
                  final currentKey = _currentVolumeKey();
                  final needsExpand =
                      currentKey != null &&
                      _collapsedVolumes.contains(currentKey);
                  if (_query.isNotEmpty || needsExpand) {
                    if (_query.isNotEmpty) _searchController.clear();
                    setState(() {
                      _query = '';
                      if (currentKey != null) {
                        _collapsedVolumes.remove(currentKey);
                      }
                      _rebuildRows();
                    });
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) _locateCurrent(animate: true);
                    });
                  } else {
                    _locateCurrent(animate: true);
                  }
                },
              ),
              IconButton(
                key: const ValueKey('weread-drawer-reverse'),
                tooltip: context.ui(_reversed ? '正序' : '倒序'),
                icon: Icon(
                  CupertinoIcons.arrow_up_arrow_down,
                  size: 17,
                  color: _reversed ? palette.accent : palette.secondaryInk,
                ),
                onPressed: () {
                  setState(() {
                    _reversed = !_reversed;
                    _rebuildRows();
                  });
                },
              ),
            ],
          ),
        ),

        if (_showFilterInput)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Container(
              height: 34,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(17),
              ),
              child: TextField(
                key: const ValueKey('weread-drawer-search'),
                controller: _searchController,
                autofocus: true,
                onChanged: (value) {
                  setState(() {
                    _query = value;
                    _rebuildRows();
                  });
                },
                style: TextStyle(fontSize: 13, color: palette.ink),
                decoration: InputDecoration(
                  hintText: context.ui('筛选章节标题'),
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: palette.secondaryInk,
                  ),
                  prefixIcon: Icon(
                    CupertinoIcons.search,
                    size: 15,
                    color: palette.secondaryInk,
                  ),
                  suffixIcon:
                      _query.isNotEmpty
                          ? GestureDetector(
                            onTap: () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                                _rebuildRows();
                              });
                            },
                            child: Icon(
                              CupertinoIcons.xmark_circle_fill,
                              size: 15,
                              color: palette.secondaryInk,
                            ),
                          )
                          : null,
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
              ),
            ),
          ),

        Expanded(
          child:
              _rows.isEmpty
                  ? Center(
                    child: Text(
                      context.ui('未找到匹配章节'),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: palette.secondaryInk,
                      ),
                    ),
                  )
                  : ListView.builder(
                    controller: _scrollController,
                    itemCount: _rows.length,
                    itemBuilder: (context, index) {
                      final row = _rows[index];
                      if (row is _TocVolumeRow) {
                        final canToggle = _query.trim().isEmpty;
                        return InkWell(
                          key: ValueKey('weread-toc-vol-${row.key}'),
                          onTap:
                              canToggle
                                  ? () => setState(() {
                                    if (!_collapsedVolumes.add(row.key)) {
                                      _collapsedVolumes.remove(row.key);
                                    }
                                    _rebuildRows();
                                  })
                                  : null,
                          child: Container(
                            height: 44,
                            color: palette.surface.withValues(alpha: 0.65),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            alignment: Alignment.centerLeft,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    row.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.secondaryInk,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${row.count} 章',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.secondaryInk.withValues(
                                      alpha: 0.85,
                                    ),
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                if (canToggle) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    row.collapsed
                                        ? CupertinoIcons.chevron_right
                                        : CupertinoIcons.chevron_down,
                                    size: 13,
                                    color: palette.secondaryInk.withValues(
                                      alpha: 0.78,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }

                      if (row is _TocCurrentRow) {
                        return Container(
                          padding: const EdgeInsets.fromLTRB(36, 10, 18, 12),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: palette.divider.withValues(alpha: 0.55),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                CupertinoIcons.book,
                                size: 15,
                                color: palette.accent,
                              ),
                              const SizedBox(width: 6),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    context.ui('当前读到'),
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accent,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  GestureDetector(
                                    key: const ValueKey(
                                      'weread-toc-current-bookmark',
                                    ),
                                    onTap: widget.onToggleBookmark,
                                    child: Text(
                                      context.ui(
                                        row.bookmarked ? '已加书签 · 点击移除' : '添加书签',
                                      ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: palette.secondaryInk,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }

                      final entry = row as _TocChapterRow;
                      final chapter = entry.chapter;
                      final cached =
                          widget.source != SourceId.localEpub &&
                          isReaderChapterCached(chapter.aid, chapter.cid);

                      return InkWell(
                        onTap: () => widget.onSelect(chapter),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 54),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: palette.divider.withValues(alpha: 0.55),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _highlightedChapterTitle(
                                  chapter.title,
                                  _query.trim(),
                                  palette.ink,
                                  palette.accent,
                                  entry.selected,
                                ),
                              ),
                              if (cached) ...[
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: context.ui('已缓存，可离线阅读'),
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: palette.accent.withValues(
                                        alpha: entry.selected ? 0.9 : 0.45,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 8),
                              Text(
                                '${entry.number}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.secondaryInk.withValues(
                                    alpha: 0.78,
                                  ),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 笔记与书签 View (Screenshot 5 + Offline Bookmarks Tab)
// ---------------------------------------------------------------------------

enum _NotesSortMode { recent, chapter }

class _NotesAndBookmarksView extends StatefulWidget {
  const _NotesAndBookmarksView({
    required this.novelInfo,
    required this.source,
    required this.volumes,
    required this.bookProgress,
    required this.palette,
    required this.store,
    required this.bookId,
    required this.isCurrentBookmarked,
    required this.onToggleBookmark,
    required this.subTab,
    required this.onSwitchSubTab,
    required this.showNoteSearch,
    required this.onToggleNoteSearch,
    required this.onOpenReadingDetail,
    required this.onSelectMark,
    this.readingTimeText,
    this.pageNumberForMark,
    this.isOnCurrentPage,
  });

  final NovelInfo novelInfo;
  final SourceId source;
  final List<Volume> volumes;
  final WeReadBookProgress bookProgress;
  final WeReadChromePalette palette;
  final ReaderMarkStore store;
  final String bookId;
  final bool isCurrentBookmarked;
  final Future<void> Function() onToggleBookmark;
  final int subTab; // 0: 笔记, 1: 书签
  final ValueChanged<int> onSwitchSubTab;
  final bool showNoteSearch;
  final VoidCallback onToggleNoteSearch;
  final VoidCallback onOpenReadingDetail;
  final ValueChanged<ReaderMark> onSelectMark;
  final String? readingTimeText;
  final int? Function(ReaderMark)? pageNumberForMark;
  final bool Function(ReaderMarkLocation)? isOnCurrentPage;

  @override
  State<_NotesAndBookmarksView> createState() => _NotesAndBookmarksViewState();
}

class _NotesAndBookmarksViewState extends State<_NotesAndBookmarksView> {
  final _searchController = TextEditingController();
  String _query = '';
  ReaderMarkColor? _colorFilter;
  bool _notesOnly = false;
  bool _showFilters = false;
  _NotesSortMode _sortMode = _NotesSortMode.chapter;
  late Map<ReaderMarkChapter, int> _chapterOrder = _buildChapterOrder(
    widget.volumes,
  );

  static Map<ReaderMarkChapter, int> _buildChapterOrder(List<Volume> volumes) {
    final map = <ReaderMarkChapter, int>{};
    var index = 0;
    for (final volume in volumes) {
      for (final chapter in volume.chapters) {
        map.putIfAbsent((aid: chapter.aid, cid: chapter.cid), () => index++);
      }
    }
    return map;
  }

  @override
  void didUpdateWidget(covariant _NotesAndBookmarksView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.volumes, widget.volumes)) {
      _chapterOrder = _buildChapterOrder(widget.volumes);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) =>
      '${date.month}/${date.day} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  Widget _highlightedText({
    required String text,
    required String query,
    required TextStyle style,
    required Color accentColor,
    int? maxLines,
    TextOverflow? overflow,
  }) {
    if (query.isEmpty) {
      return Text(text, maxLines: maxLines, overflow: overflow, style: style);
    }
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    var cursor = 0;
    while (cursor < text.length) {
      final hit = lowerText.indexOf(lowerQuery, cursor);
      if (hit < 0) {
        spans.add(TextSpan(text: text.substring(cursor)));
        break;
      }
      if (hit > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, hit)));
      }
      final end = (hit + lowerQuery.length).clamp(hit, text.length);
      spans.add(
        TextSpan(
          text: text.substring(hit, end),
          style: TextStyle(color: accentColor, fontWeight: FontWeight.w600),
        ),
      );
      cursor = end;
    }
    return RichText(
      maxLines: maxLines,
      overflow: overflow ?? TextOverflow.clip,
      text: TextSpan(style: style, children: spans),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final trimmedQuery = _query.trim();
    final needle = trimmedQuery.toLowerCase();

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final marks = widget.store.marks(widget.bookId);
        final allNotes = marks.where((m) => !m.isBookmark).toList();
        final allBookmarks = marks.where((m) => m.isBookmark).toList();

        final visibleNotes =
            allNotes.where((mark) {
              if (_colorFilter != null && mark.color != _colorFilter) {
                return false;
              }
              if (_notesOnly && mark.note.trim().isEmpty) return false;
              if (needle.isNotEmpty) {
                final excerpt =
                    mark.encodedQuote
                        ? ''
                        : readerMarkExcerpt(
                          mark.quote,
                          encoded: false,
                        ).toLowerCase();
                final note = mark.note.toLowerCase();
                final title = mark.location.title.toLowerCase();
                if (!excerpt.contains(needle) &&
                    !note.contains(needle) &&
                    !title.contains(needle)) {
                  return false;
                }
              }
              return true;
            }).toList();

        if (_sortMode == _NotesSortMode.chapter) {
          visibleNotes.sort((a, b) {
            final oa = _chapterOrder[a.location.chapter] ?? 1 << 20;
            final ob = _chapterOrder[b.location.chapter] ?? 1 << 20;
            final byCh = oa.compareTo(ob);
            if (byCh != 0) return byCh;
            final byOff = a.location.offset.compareTo(b.location.offset);
            if (byOff != 0) return byOff;
            return a.createdAt.compareTo(b.createdAt);
          });
        } else {
          visibleNotes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }

        final sortedBookmarks = List<ReaderMark>.from(allBookmarks);
        if (_sortMode == _NotesSortMode.chapter) {
          sortedBookmarks.sort((a, b) {
            final oa = _chapterOrder[a.location.chapter] ?? 1 << 20;
            final ob = _chapterOrder[b.location.chapter] ?? 1 << 20;
            final byCh = oa.compareTo(ob);
            if (byCh != 0) return byCh;
            return a.location.offset.compareTo(b.location.offset);
          });
        } else {
          sortedBookmarks.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }

        final currentBookmarked =
            widget.isOnCurrentPage != null
                ? allBookmarks.any((m) => widget.isOnCurrentPage!(m.location))
                : widget.isCurrentBookmarked;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Elevated book summary card matching Screenshot 5
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                decoration: BoxDecoration(
                  color: palette.chromeBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              GestureDetector(
                                key: const ValueKey('weread-drawer-book-card'),
                                onTap: () {
                                  showWeReadBookInfoSheet(
                                    context,
                                    novelInfo: widget.novelInfo,
                                    source: widget.source,
                                    bookProgress: widget.bookProgress,
                                    palette: palette,
                                    readingTimeText: widget.readingTimeText,
                                    noteCount: allNotes.length,
                                    bookmarkCount: allBookmarks.length,
                                  );
                                },
                                child: Text(
                                  widget.novelInfo.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.ink,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '共 ${allNotes.length} 条笔记 · ${allBookmarks.length} 个书签',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.secondaryInk,
                                ),
                              ),
                              const SizedBox(height: 4),
                              GestureDetector(
                                key: const ValueKey('weread-notes-open-detail'),
                                onTap: widget.onOpenReadingDetail,
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text:
                                            widget.readingTimeText != null &&
                                                    widget
                                                        .readingTimeText!
                                                        .isNotEmpty
                                                ? '${widget.readingTimeText!} · '
                                                : '',
                                        style: TextStyle(
                                          color: palette.secondaryInk,
                                        ),
                                      ),
                                      TextSpan(
                                        text: context.ui('阅读明细'),
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: SizedBox(
                            width: 48,
                            height: 66,
                            child:
                                widget.novelInfo.imgUrl.isNotEmpty
                                    ? Image(
                                      image: CachedImageProvider(
                                        widget.novelInfo.imgUrl,
                                        source: widget.source,
                                      ),
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (_, _, _) => _CoverFallback(
                                            palette: palette,
                                          ),
                                    )
                                    : _CoverFallback(palette: palette),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 0.5,
                      thickness: 0.5,
                      color: palette.divider,
                    ),
                    const SizedBox(height: 8),
                    // Offline 4-action strip replacingScreenshot 5's online items
                    Row(
                      children: [
                        _CardStripAction(
                          key: const ValueKey('weread-drawer-tab-notes'),
                          icon: CupertinoIcons.doc_text,
                          label:
                              allNotes.isEmpty
                                  ? context.ui('笔记')
                                  : '${context.ui('笔记')} ${allNotes.length}',
                          selected: widget.subTab == 0,
                          palette: palette,
                          onTap: () => widget.onSwitchSubTab(0),
                        ),
                        _CardStripAction(
                          key: const ValueKey('weread-drawer-tab-bookmarks'),
                          icon: CupertinoIcons.bookmark,
                          label:
                              allBookmarks.isEmpty
                                  ? context.ui('书签')
                                  : '${context.ui('书签')} ${allBookmarks.length}',
                          selected: widget.subTab == 1,
                          palette: palette,
                          onTap: () => widget.onSwitchSubTab(1),
                        ),
                        _CardStripAction(
                          icon: CupertinoIcons.search,
                          label: context.ui('搜索笔记'),
                          selected: widget.showNoteSearch,
                          palette: palette,
                          onTap: widget.onToggleNoteSearch,
                        ),
                        _CardStripAction(
                          key: const ValueKey('weread-notes-export'),
                          icon: CupertinoIcons.square_arrow_up,
                          label: context.ui('导出笔记'),
                          selected: false,
                          palette: palette,
                          onTap: () async {
                            final exportList =
                                widget.subTab == 0
                                    ? visibleNotes
                                    : sortedBookmarks;
                            if (exportList.isEmpty) return;
                            await Clipboard.setData(
                              ClipboardData(
                                text: formatMarksAsMarkdown(exportList),
                              ),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(milliseconds: 1400),
                                  content: Text(
                                    context.uiFormat('已复制 {0} 条记录', [
                                      exportList.length,
                                    ]),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (widget.showNoteSearch)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Container(
                  height: 36,
                  decoration: BoxDecoration(
                    color: palette.chromeBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: TextField(
                    key: const ValueKey('weread-notes-search'),
                    controller: _searchController,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(fontSize: 13, color: palette.ink),
                    decoration: InputDecoration(
                      hintText: context.ui('搜索划线、想法或章节'),
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: palette.secondaryInk,
                      ),
                      prefixIcon: Icon(
                        CupertinoIcons.search,
                        size: 15,
                        color: palette.secondaryInk,
                      ),
                      suffixIcon:
                          _query.isNotEmpty
                              ? GestureDetector(
                                onTap: () {
                                  _searchController.clear();
                                  setState(() => _query = '');
                                },
                                child: Icon(
                                  CupertinoIcons.xmark_circle_fill,
                                  size: 15,
                                  color: palette.secondaryInk,
                                ),
                              )
                              : null,
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
              ),

            if (widget.subTab == 0) ...[
              // Header row: sort label + 筛选 button matching Screenshot 5
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 2, 16, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      key: const ValueKey('weread-notes-sort'),
                      onTap:
                          () => setState(
                            () =>
                                _sortMode =
                                    _sortMode == _NotesSortMode.chapter
                                        ? _NotesSortMode.recent
                                        : _NotesSortMode.chapter,
                          ),
                      child: Text(
                        context.ui(
                          _sortMode == _NotesSortMode.chapter
                              ? '按章节排序'
                              : '按时间排序',
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: palette.secondaryInk,
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      key: const ValueKey('weread-notes-filter-toggle'),
                      onTap:
                          () => setState(() => _showFilters = !_showFilters),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.line_horizontal_3_decrease_circle,
                            size: 15,
                            color:
                                (_colorFilter != null || _notesOnly)
                                    ? palette.accent
                                    : palette.secondaryInk,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            context.ui('筛选'),
                            style: TextStyle(
                              fontSize: 13,
                              color:
                                  (_colorFilter != null || _notesOnly)
                                      ? palette.accent
                                      : palette.secondaryInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_showFilters)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => setState(() => _notesOnly = !_notesOnly),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color:
                                _notesOnly
                                    ? palette.activeChipBg
                                    : palette.chromeBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            context.ui('仅看想法'),
                            style: TextStyle(
                              fontSize: 11.5,
                              color:
                                  _notesOnly
                                      ? palette.accent
                                      : palette.secondaryInk,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      for (final color in ReaderMarkColor.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap:
                                () => setState(
                                  () =>
                                      _colorFilter =
                                          _colorFilter == color ? null : color,
                                ),
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: Color(color.argb),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                      _colorFilter == color
                                          ? palette.ink
                                          : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child:
                    visibleNotes.isEmpty
                        ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.ui(
                                  allNotes.isEmpty ? '还没有划线或想法' : '无筛选结果',
                                ),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.secondaryInk,
                                ),
                              ),
                              if (allNotes.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                TextButton(
                                  key: const ValueKey(
                                    'weread-notes-clear-filter',
                                  ),
                                  onPressed:
                                      () => setState(() {
                                        _searchController.clear();
                                        _query = '';
                                        _colorFilter = null;
                                        _notesOnly = false;
                                      }),
                                  child: Text(context.ui('清除筛选')),
                                ),
                              ],
                            ],
                          ),
                        )
                        : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: visibleNotes.length,
                          itemBuilder: (context, index) {
                            final mark = visibleNotes[index];
                            final showChapterHeader =
                                index == 0 ||
                                visibleNotes[index - 1].location.chapter !=
                                    mark.location.chapter;
                            final excerpt = readerMarkExcerpt(
                              mark.quote,
                              encoded: mark.encodedQuote,
                            );
                            final barColor = Color(
                              mark.color?.argb ?? ReaderMarkColor.yellow.argb,
                            );
                            final page =
                                widget.pageNumberForMark?.call(mark) ??
                                mark.pageNumber;
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (showChapterHeader)
                                  Padding(
                                    padding: EdgeInsets.fromLTRB(
                                      2,
                                      index == 0 ? 4 : 14,
                                      2,
                                      8,
                                    ),
                                    child: Text(
                                      mark.location.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: palette.ink,
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => widget.onSelectMark(mark),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: palette.chromeBg,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Container(
                                                width: 22,
                                                height: 22,
                                                margin: const EdgeInsets.only(
                                                  right: 10,
                                                  top: 1,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: barColor.withValues(
                                                    alpha: 0.16,
                                                  ),
                                                  shape: BoxShape.circle,
                                                ),
                                                alignment: Alignment.center,
                                                child: Text(
                                                  'A',
                                                  textScaler:
                                                      TextScaler.noScaling,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: barColor,
                                                    decoration:
                                                        TextDecoration
                                                            .underline,
                                                    decorationColor: barColor,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: _highlightedText(
                                                  text: excerpt,
                                                  query: trimmedQuery,
                                                  maxLines: 4,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  accentColor: palette.accent,
                                                  style: TextStyle(
                                                    fontSize: 14,
                                                    height: 1.5,
                                                    color: palette.ink,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (mark.note.trim().isNotEmpty) ...[
                                            const SizedBox(height: 9),
                                            Container(
                                              width: double.infinity,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: palette.surface,
                                                borderRadius:
                                                    BorderRadius.circular(9),
                                              ),
                                              child: _highlightedText(
                                                text: mark.note.trim(),
                                                query: trimmedQuery,
                                                accentColor: palette.accent,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  height: 1.45,
                                                  color: palette.ink,
                                                ),
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  page == null
                                                      ? _formatDate(
                                                        mark.createdAt,
                                                      )
                                                      : '第$page页 · ${_formatDate(mark.createdAt)}',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: palette.secondaryInk,
                                                  ),
                                                ),
                                              ),
                                              if (!mark.encodedQuote &&
                                                  excerpt.isNotEmpty)
                                                GestureDetector(
                                                  onTap: () async {
                                                    final payload =
                                                        mark.note
                                                                .trim()
                                                                .isNotEmpty
                                                            ? '$excerpt\n\n${mark.note.trim()}'
                                                            : excerpt;
                                                    final messenger =
                                                        ScaffoldMessenger.maybeOf(
                                                          context,
                                                        );
                                                    final notice = context.ui(
                                                      '已复制到剪贴板',
                                                    );
                                                    await Clipboard.setData(
                                                      ClipboardData(
                                                        text: payload,
                                                      ),
                                                    );
                                                    messenger?.showSnackBar(
                                                      SnackBar(
                                                        content: Text(notice),
                                                        behavior:
                                                            SnackBarBehavior
                                                                .floating,
                                                        duration:
                                                            const Duration(
                                                              milliseconds:
                                                                  1400,
                                                            ),
                                                      ),
                                                    );
                                                  },
                                                  child: Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    child: Icon(
                                                      CupertinoIcons.doc_on_doc,
                                                      size: 13.5,
                                                      color:
                                                          palette.secondaryInk,
                                                    ),
                                                  ),
                                                ),
                                              GestureDetector(
                                                onTap: () async {
                                                  final updated =
                                                      await showWeReadNoteComposer(
                                                        context,
                                                        initialNote: mark.note,
                                                        quote: excerpt,
                                                        palette: palette,
                                                      );
                                                  if (updated != null &&
                                                      context.mounted) {
                                                    await _runMarkMutation(
                                                      context,
                                                      () => widget.store
                                                          .editNote(
                                                            widget.bookId,
                                                            mark.id,
                                                            updated,
                                                          ),
                                                      '想法保存失败，请重试',
                                                    );
                                                  }
                                                },
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  child: Icon(
                                                    CupertinoIcons.pencil,
                                                    size: 14,
                                                    color: palette.secondaryInk,
                                                  ),
                                                ),
                                              ),
                                              GestureDetector(
                                                onTap: () async {
                                                  if (mark.note.isNotEmpty) {
                                                    final ok = await showAdaptiveDialog<
                                                      bool
                                                    >(
                                                      context: context,
                                                      builder:
                                                          (
                                                            dialog,
                                                          ) => AlertDialog.adaptive(
                                                            title: Text(
                                                              dialog.ui(
                                                                '移除划线？',
                                                              ),
                                                            ),
                                                            content: Text(
                                                              dialog.ui(
                                                                '这段划线附带的想法也会删除。',
                                                              ),
                                                            ),
                                                            actions: [
                                                              TextButton(
                                                                onPressed:
                                                                    () => Navigator.pop(
                                                                      dialog,
                                                                      false,
                                                                    ),
                                                                child: Text(
                                                                  dialog.ui(
                                                                    '取消',
                                                                  ),
                                                                ),
                                                              ),
                                                              TextButton(
                                                                onPressed:
                                                                    () => Navigator.pop(
                                                                      dialog,
                                                                      true,
                                                                    ),
                                                                child: Text(
                                                                  dialog.ui(
                                                                    '删除',
                                                                  ),
                                                                  style: const TextStyle(
                                                                    color: Color(
                                                                      0xFFFF3B30,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                    );
                                                    if (ok != true) return;
                                                  }
                                                  if (context.mounted) {
                                                    await _runMarkMutation(
                                                      context,
                                                      () => widget.store.remove(
                                                        widget.bookId,
                                                        mark.id,
                                                      ),
                                                      '删除划线失败，请重试',
                                                    );
                                                  }
                                                },
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2,
                                                      ),
                                                  child: Icon(
                                                    CupertinoIcons.trash,
                                                    size: 14,
                                                    color: palette.secondaryInk,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
              ),
            ] else ...[
              // Bookmarks sub-tab
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const ValueKey('weread-drawer-add-bookmark'),
                        onPressed: widget.onToggleBookmark,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: palette.chromeBg,
                          foregroundColor: palette.accent,
                          side: BorderSide(
                            color:
                                currentBookmarked
                                    ? palette.divider
                                    : palette.accent.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                        ),
                        icon: Icon(
                          currentBookmarked
                              ? CupertinoIcons.bookmark_fill
                              : CupertinoIcons.bookmark,
                          size: 15,
                        ),
                        label: Text(
                          context.ui(
                            currentBookmarked ? '移除当前页书签' : '添加当前页书签',
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    if (sortedBookmarks.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        key: const ValueKey('weread-bookmarks-sort'),
                        onTap:
                            () => setState(
                              () =>
                                  _sortMode =
                                      _sortMode == _NotesSortMode.recent
                                          ? _NotesSortMode.chapter
                                          : _NotesSortMode.recent,
                            ),
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: palette.chromeBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            context.ui(
                              _sortMode == _NotesSortMode.chapter
                                  ? '按章节'
                                  : '按时间',
                            ),
                            style: TextStyle(
                              fontSize: 12,
                              color:
                                  _sortMode == _NotesSortMode.chapter
                                      ? palette.accent
                                      : palette.secondaryInk,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child:
                    sortedBookmarks.isEmpty
                        ? Center(
                          child: Text(
                            context.ui('还没有书签'),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: palette.secondaryInk,
                            ),
                          ),
                        )
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                          itemCount: sortedBookmarks.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final mark = sortedBookmarks[index];
                            final page =
                                widget.pageNumberForMark?.call(mark) ??
                                mark.pageNumber;
                            final excerpt = readerMarkExcerpt(
                              mark.quote,
                              encoded: mark.encodedQuote,
                            );
                            final isCurrent =
                                widget.isOnCurrentPage?.call(mark.location) ==
                                true;
                            return Dismissible(
                              key: ValueKey('weread-bookmark-${mark.id}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF3B30),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  CupertinoIcons.trash,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ),
                              onDismissed:
                                  (_) => unawaited(
                                    _runMarkMutation(
                                      context,
                                      () => widget.store.remove(
                                        widget.bookId,
                                        mark.id,
                                      ),
                                      '删除书签失败，请重试',
                                    ),
                                  ),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => widget.onSelectMark(mark),
                                child: Container(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    11,
                                    8,
                                    11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.chromeBg,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        CupertinoIcons.bookmark_fill,
                                        size: 16,
                                        color: palette.accent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    page == null
                                                        ? mark.location.title
                                                        : '${mark.location.title} · 第$page页',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w500,
                                                      color: palette.ink,
                                                    ),
                                                  ),
                                                ),
                                                if (isCurrent) ...[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 6,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          palette.activeChipBg,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            6,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      context.ui('当前页'),
                                                      style: TextStyle(
                                                        fontSize: 10,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: palette.accent,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            if (excerpt.isNotEmpty) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                excerpt,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: palette.secondaryInk,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 3),
                                            Text(
                                              _formatDate(mark.createdAt),
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                color: palette.secondaryInk,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        icon: Icon(
                                          CupertinoIcons.trash,
                                          size: 15,
                                          color: palette.secondaryInk,
                                        ),
                                        onPressed:
                                            () => unawaited(
                                              _runMarkMutation(
                                                context,
                                                () => widget.store.remove(
                                                  widget.bookId,
                                                  mark.id,
                                                ),
                                                '删除书签失败，请重试',
                                              ),
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CardStripAction extends StatelessWidget {
  const _CardStripAction({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.accent : palette.ink;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 19, color: fg),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.2),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? palette.accent : palette.secondaryInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

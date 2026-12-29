import 'dart:async';
import 'dart:math' as math;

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

/// Opens WeRead's signature left-edge reading drawer with 目录 / 笔记 / 书签 tabs.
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
          reduceMotion ? Duration.zero : const Duration(milliseconds: 260),
      reverseTransitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 210),
      pageBuilder: (routeContext, _, _) {
        final width = math.min(
          420.0,
          MediaQuery.sizeOf(routeContext).width * 0.86,
        );
        return Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: _WeReadCatalogDrawer(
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
            begin: const Offset(-1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    ),
  );
}

class _WeReadCatalogDrawer extends StatefulWidget {
  const _WeReadCatalogDrawer({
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
  State<_WeReadCatalogDrawer> createState() => _WeReadCatalogDrawerState();
}

class _WeReadCatalogDrawerState extends State<_WeReadCatalogDrawer> {
  late int _tab = widget.initialTab.clamp(0, 2);
  late bool _bookmarked = widget.isCurrentBookmarked;
  double _dragOffset = 0;

  @override
  void initState() {
    super.initState();
    widget.markStore.load(widget.bookId).catchError((Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        if (details.delta.dx < 0 || _dragOffset < 0) {
          setState(() {
            _dragOffset = (_dragOffset + details.delta.dx).clamp(-420.0, 0.0);
          });
        }
      },
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (_dragOffset < -90 || velocity < -600) {
          Navigator.of(context).pop();
        } else if (_dragOffset != 0) {
          setState(() => _dragOffset = 0);
        }
      },
      onHorizontalDragCancel: () {
        if (_dragOffset != 0) setState(() => _dragOffset = 0);
      },
      child: Transform.translate(
        offset: Offset(_dragOffset, 0),
        child: Material(
          color: palette.chromeBg,
          elevation: 8,
          shadowColor: Colors.black.withValues(alpha: 0.25),
          child: SafeArea(
            right: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Book header card
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 14, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          key: const ValueKey('weread-drawer-book-card'),
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            final marks = widget.markStore.marks(widget.bookId);
                            showWeReadBookInfoSheet(
                              context,
                              novelInfo: widget.novelInfo,
                              source: widget.source,
                              bookProgress: widget.bookProgress,
                              palette: palette,
                              readingTimeText: widget.readingTimeText,
                              noteCount:
                                  marks.where((m) => !m.isBookmark).length,
                              bookmarkCount:
                                  marks.where((m) => m.isBookmark).length,
                            );
                          },
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: SizedBox(
                                  width: 44,
                                  height: 60,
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
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.novelInfo.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                        color: palette.ink,
                                        height: 1.25,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    if (widget.novelInfo.author.isNotEmpty)
                                      Text(
                                        widget.novelInfo.author,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: palette.secondaryInk,
                                        ),
                                      ),
                                    const SizedBox(height: 2),
                                    Text(
                                      [
                                        '共 ${widget.bookProgress.totalChapters} 章',
                                        widget.bookProgress.bookPercentText,
                                        if (widget.readingTimeText != null &&
                                            widget.readingTimeText!.isNotEmpty)
                                          widget.readingTimeText!,
                                      ].join(' · '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: palette.secondaryInk,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                CupertinoIcons.chevron_right,
                                size: 15,
                                color: palette.secondaryInk.withValues(
                                  alpha: 0.72,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.ui('关闭'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Icon(
                          CupertinoIcons.xmark,
                          size: 18,
                          color: palette.secondaryInk,
                        ),
                      ),
                    ],
                  ),
                ),

                // 3-tab bar: 目录 | 笔记 | 书签 with live offline mark counts
                DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: palette.divider, width: 0.6),
                    ),
                  ),
                  child: ListenableBuilder(
                    listenable: widget.markStore,
                    builder: (_, _) {
                      final marks = widget.markStore.marks(widget.bookId);
                      final noteCount =
                          marks.where((m) => !m.isBookmark).length;
                      final bookmarkCount =
                          marks.where((m) => m.isBookmark).length;
                      return Row(
                        children: [
                          _DrawerTab(
                            key: const ValueKey('weread-drawer-tab-toc'),
                            label: context.ui('目录'),
                            selected: _tab == 0,
                            palette: palette,
                            onTap: () => setState(() => _tab = 0),
                          ),
                          _DrawerTab(
                            key: const ValueKey('weread-drawer-tab-notes'),
                            label:
                                noteCount > 0
                                    ? '${context.ui('笔记')} $noteCount'
                                    : context.ui('笔记'),
                            selected: _tab == 1,
                            palette: palette,
                            onTap: () => setState(() => _tab = 1),
                          ),
                          _DrawerTab(
                            key: const ValueKey('weread-drawer-tab-bookmarks'),
                            label:
                                bookmarkCount > 0
                                    ? '${context.ui('书签')} $bookmarkCount'
                                    : context.ui('书签'),
                            selected: _tab == 2,
                            palette: palette,
                            onTap: () => setState(() => _tab = 2),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                Expanded(
                  child: switch (_tab) {
                    0 => _TocTab(
                      volumes: widget.volumes,
                      currentAid: widget.currentAid,
                      currentCid: widget.currentCid,
                      source: widget.source,
                      palette: palette,
                      onSelect:
                          (chapter) => Navigator.of(
                            context,
                          ).pop(WeReadJumpToChapter(chapter)),
                    ),
                    1 => _NotesTab(
                      store: widget.markStore,
                      bookId: widget.bookId,
                      volumes: widget.volumes,
                      palette: palette,
                      pageNumberForMark: widget.pageNumberForMark,
                      onSelect:
                          (mark) => Navigator.of(
                            context,
                          ).pop(WeReadJumpToMark(mark)),
                    ),
                    _ => _BookmarksTab(
                      store: widget.markStore,
                      bookId: widget.bookId,
                      volumes: widget.volumes,
                      palette: palette,
                      isCurrentBookmarked: _bookmarked,
                      onToggleCurrent: () async {
                        await widget.onToggleCurrentBookmark();
                        if (mounted) {
                          setState(() => _bookmarked = !_bookmarked);
                        }
                      },
                      pageNumberForMark: widget.pageNumberForMark,
                      isOnCurrentPage: widget.isOnCurrentPage,
                      onSelect:
                          (mark) => Navigator.of(
                            context,
                          ).pop(WeReadJumpToMark(mark)),
                    ),
                  },
                ),
              ],
            ),
          ),
        ),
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

class _DrawerTab extends StatelessWidget {
  const _DrawerTab({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.25),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? palette.accent : palette.secondaryInk,
                ),
              ),
              const SizedBox(height: 9),
              Container(
                width: 24,
                height: 2.5,
                decoration: BoxDecoration(
                  color: selected ? palette.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TocTab extends StatefulWidget {
  const _TocTab({
    required this.volumes,
    required this.currentAid,
    required this.currentCid,
    required this.source,
    required this.palette,
    required this.onSelect,
  });

  final List<Volume> volumes;
  final String currentAid;
  final String currentCid;
  final SourceId source;
  final WeReadChromePalette palette;
  final ValueChanged<Chapter> onSelect;

  @override
  State<_TocTab> createState() => _TocTabState();
}

typedef _TocVolumeRow =
    ({String key, String title, int count, bool collapsed});

class _TocTabState extends State<_TocTab> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  String _query = '';
  bool _reversed = false;
  final Set<String> _collapsedVolumes = <String>{};
  late List<Object> _rows;
  bool _scrolledInitial = false;

  static const double _rowHeight = 50;

  @override
  void initState() {
    super.initState();
    _rebuildRows();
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
          return <Object>[
            if (showHeader)
              (
                key: volKey,
                title: volume.title,
                count: chapters.length,
                collapsed: collapsed,
              ),
            if (!collapsed) ...chapters,
          ];
        }(),
      ].expand((items) => items),
    ];
  }

  void _locateCurrent({required bool animate}) {
    if (!_scrollController.hasClients) return;
    final index = _rows.indexWhere(
      (r) =>
          r is Chapter &&
          r.aid == widget.currentAid &&
          r.cid == widget.currentCid,
    );
    if (index < 0) return;
    final target = (index * _rowHeight - 96).clamp(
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
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 34,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: TextField(
                    key: const ValueKey('weread-drawer-search'),
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _query = value;
                        _rebuildRows();
                      });
                    },
                    style: TextStyle(fontSize: 13, color: palette.ink),
                    decoration: InputDecoration(
                      hintText: context.ui('搜索章节'),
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
                    itemExtent: _rowHeight,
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
                            color: palette.surface.withValues(alpha: 0.55),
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
                      final chapter = row as Chapter;
                      final selected =
                          chapter.aid == widget.currentAid &&
                          chapter.cid == widget.currentCid;
                      return InkWell(
                        onTap: () => widget.onSelect(chapter),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: palette.divider.withValues(alpha: 0.55),
                                width: 0.5,
                              ),
                            ),
                          ),
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              if (selected) ...[
                                Container(
                                  width: 3,
                                  height: 15,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: palette.accent,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ],
                              Expanded(
                                child: _highlightedChapterTitle(
                                  chapter.title,
                                  _query.trim(),
                                  selected ? palette.accent : palette.ink,
                                  palette.accent,
                                  selected,
                                ),
                              ),
                              if (widget.source != SourceId.localEpub &&
                                  isReaderChapterCached(
                                    chapter.aid,
                                    chapter.cid,
                                  )) ...[
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: context.ui('已缓存，可离线阅读'),
                                  child: Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: palette.accent.withValues(
                                        alpha: selected ? 0.9 : 0.52,
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ],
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
    fontSize: 14,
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

enum _NotesSortMode { recent, chapter }

class _NotesTab extends StatefulWidget {
  const _NotesTab({
    required this.store,
    required this.bookId,
    required this.volumes,
    required this.palette,
    required this.onSelect,
    this.pageNumberForMark,
  });

  final ReaderMarkStore store;
  final String bookId;
  final List<Volume> volumes;
  final WeReadChromePalette palette;
  final ValueChanged<ReaderMark> onSelect;
  final int? Function(ReaderMark)? pageNumberForMark;

  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final _searchController = TextEditingController();
  String _query = '';
  ReaderMarkColor? _colorFilter;
  bool _notesOnly = false;
  _NotesSortMode _sortMode = _NotesSortMode.recent;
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
  void didUpdateWidget(covariant _NotesTab oldWidget) {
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
        final all =
            widget.store
                .marks(widget.bookId)
                .where((mark) => !mark.isBookmark)
                .toList();
        final visible =
            all.where((mark) {
              if (_colorFilter != null && mark.color != _colorFilter) {
                return false;
              }
              if (_notesOnly && mark.note.trim().isEmpty) return false;
              if (needle.isNotEmpty) {
                final excerpt =
                    mark.encodedQuote
                        ? ''
                        : readerMarkExcerpt(mark.quote, encoded: false)
                            .toLowerCase();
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
          visible.sort((a, b) {
            final orderA = _chapterOrder[a.location.chapter] ?? 1 << 20;
            final orderB = _chapterOrder[b.location.chapter] ?? 1 << 20;
            final byChapter = orderA.compareTo(orderB);
            if (byChapter != 0) return byChapter;
            final byOffset = a.location.offset.compareTo(b.location.offset);
            if (byOffset != 0) return byOffset;
            return a.createdAt.compareTo(b.createdAt);
          });
        } else {
          visible.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }

        return Column(
          children: [
            if (all.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 32,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: TextField(
                          key: const ValueKey('weread-notes-search'),
                          controller: _searchController,
                          onChanged: (value) => setState(() => _query = value),
                          style: TextStyle(fontSize: 12.5, color: palette.ink),
                          decoration: InputDecoration(
                            hintText: context.ui('搜索划线或想法'),
                            hintStyle: TextStyle(
                              fontSize: 12.5,
                              color: palette.secondaryInk,
                            ),
                            prefixIcon: Icon(
                              CupertinoIcons.search,
                              size: 14,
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
                                        size: 14,
                                        color: palette.secondaryInk,
                                      ),
                                    )
                                    : null,
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 7,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const ValueKey('weread-notes-sort'),
                      onTap:
                          () => setState(
                            () =>
                                _sortMode =
                                    _sortMode == _NotesSortMode.recent
                                        ? _NotesSortMode.chapter
                                        : _NotesSortMode.recent,
                          ),
                      child: Container(
                        height: 32,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color:
                              _sortMode == _NotesSortMode.chapter
                                  ? palette.activeChipBg
                                  : palette.chipBg,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.arrow_up_arrow_down,
                              size: 12,
                              color:
                                  _sortMode == _NotesSortMode.chapter
                                      ? palette.accent
                                      : palette.secondaryInk,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.ui(
                                _sortMode == _NotesSortMode.chapter
                                    ? '按章节'
                                    : '按时间',
                              ),
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.2),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color:
                                    _sortMode == _NotesSortMode.chapter
                                        ? palette.accent
                                        : palette.secondaryInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 12, 6),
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
                                  : palette.chipBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          context.ui('仅看想法'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color:
                                _notesOnly
                                    ? palette.accent
                                    : palette.secondaryInk,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final color in ReaderMarkColor.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 7),
                                child: GestureDetector(
                                  onTap:
                                      () => setState(
                                        () =>
                                            _colorFilter =
                                                _colorFilter == color
                                                    ? null
                                                    : color,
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
                    ),
                    TextButton.icon(
                      key: const ValueKey('weread-notes-export'),
                      onPressed:
                          visible.isEmpty
                              ? null
                              : () async {
                                await Clipboard.setData(
                                  ClipboardData(
                                    text: formatMarksAsMarkdown(visible),
                                  ),
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.maybeOf(
                                    context,
                                  )?.showSnackBar(
                                    SnackBar(
                                      behavior: SnackBarBehavior.floating,
                                      duration: const Duration(
                                        milliseconds: 1400,
                                      ),
                                      content: Text(
                                        context.uiFormat('已复制 {0} 条笔记', [
                                          visible.length,
                                        ]),
                                      ),
                                    ),
                                  );
                                }
                              },
                      style: TextButton.styleFrom(
                        foregroundColor: palette.accent,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 30),
                      ),
                      icon: const Icon(CupertinoIcons.doc_on_doc, size: 14),
                      label: Text(
                        context.ui('导出'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Expanded(
              child:
                  visible.isEmpty
                      ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.ui(all.isEmpty ? '还没有划线或想法' : '无筛选结果'),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: palette.secondaryInk,
                              ),
                            ),
                            if (all.isNotEmpty) ...[
                              const SizedBox(height: 10),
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
                                style: TextButton.styleFrom(
                                  foregroundColor: palette.accent,
                                ),
                                child: Text(context.ui('清除筛选')),
                              ),
                            ],
                          ],
                        ),
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final mark = visible[index];
                          final barColor = Color(
                            mark.color?.argb ??
                                ReaderMarkColor.yellow.argb,
                          );
                          final excerpt = readerMarkExcerpt(
                            mark.quote,
                            encoded: mark.encodedQuote,
                          );
                          final page =
                              widget.pageNumberForMark?.call(mark) ??
                              mark.pageNumber;
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => widget.onSelect(mark),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: palette.surface,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          width: 3,
                                          margin: const EdgeInsets.only(
                                            right: 9,
                                            top: 2,
                                            bottom: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: barColor,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          child: _highlightedText(
                                            text: excerpt,
                                            query: trimmedQuery,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            accentColor: palette.accent,
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              height: 1.45,
                                              color: palette.ink,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (mark.note.trim().isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.chromeBg,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: _highlightedText(
                                        text: mark.note.trim(),
                                        query: trimmedQuery,
                                        accentColor: palette.accent,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          height: 1.4,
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
                                              ? mark.location.title
                                              : '${mark.location.title} · 第$page页',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                                                mark.note.trim().isNotEmpty
                                                    ? '$excerpt\n\n${mark.note.trim()}'
                                                    : excerpt;
                                            final messenger =
                                                ScaffoldMessenger.maybeOf(
                                                  context,
                                                );
                                            final notice = context.ui('已复制到剪贴板');
                                            await Clipboard.setData(
                                              ClipboardData(text: payload),
                                            );
                                            messenger?.showSnackBar(
                                              SnackBar(
                                                content: Text(notice),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                                duration: const Duration(
                                                  milliseconds: 1400,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            child: Icon(
                                              CupertinoIcons.doc_on_doc,
                                              size: 13.5,
                                              color: palette.secondaryInk,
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
                                          if (updated != null && context.mounted) {
                                            await _runMarkMutation(
                                              context,
                                              () => widget.store.editNote(
                                                widget.bookId,
                                                mark.id,
                                                updated,
                                              ),
                                              '想法保存失败，请重试',
                                            );
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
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
                                            final ok = await showAdaptiveDialog<bool>(
                                              context: context,
                                              builder:
                                                  (dialog) => AlertDialog.adaptive(
                                                    title: Text(
                                                      dialog.ui('移除划线？'),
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
                                                          dialog.ui('取消'),
                                                        ),
                                                      ),
                                                      TextButton(
                                                        onPressed:
                                                            () => Navigator.pop(
                                                              dialog,
                                                              true,
                                                            ),
                                                        child: Text(
                                                          dialog.ui('删除'),
                                                          style: const TextStyle(
                                                            color:
                                                                Color(0xFFFF3B30),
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
                                          padding: const EdgeInsets.symmetric(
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
                          );
                        },
                      ),
            ),
          ],
        );
      },
    );
  }
}

class _BookmarksTab extends StatefulWidget {
  const _BookmarksTab({
    required this.store,
    required this.bookId,
    required this.volumes,
    required this.palette,
    required this.isCurrentBookmarked,
    required this.onToggleCurrent,
    required this.onSelect,
    this.pageNumberForMark,
    this.isOnCurrentPage,
  });

  final ReaderMarkStore store;
  final String bookId;
  final List<Volume> volumes;
  final WeReadChromePalette palette;
  final bool isCurrentBookmarked;
  final Future<void> Function() onToggleCurrent;
  final ValueChanged<ReaderMark> onSelect;
  final int? Function(ReaderMark)? pageNumberForMark;
  final bool Function(ReaderMarkLocation)? isOnCurrentPage;

  @override
  State<_BookmarksTab> createState() => _BookmarksTabState();
}

class _BookmarksTabState extends State<_BookmarksTab> {
  _NotesSortMode _sortMode = _NotesSortMode.recent;
  late Map<ReaderMarkChapter, int> _chapterOrder =
      _NotesTabState._buildChapterOrder(widget.volumes);

  @override
  void didUpdateWidget(covariant _BookmarksTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.volumes, widget.volumes)) {
      _chapterOrder = _NotesTabState._buildChapterOrder(widget.volumes);
    }
  }

  String _formatDate(DateTime date) =>
      '${date.month}/${date.day} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final items =
            widget.store
                .marks(widget.bookId)
                .where((mark) => mark.isBookmark)
                .toList();
        if (_sortMode == _NotesSortMode.chapter) {
          items.sort((a, b) {
            final orderA = _chapterOrder[a.location.chapter] ?? 1 << 20;
            final orderB = _chapterOrder[b.location.chapter] ?? 1 << 20;
            final byChapter = orderA.compareTo(orderB);
            if (byChapter != 0) return byChapter;
            final byOffset = a.location.offset.compareTo(b.location.offset);
            if (byOffset != 0) return byOffset;
            return a.createdAt.compareTo(b.createdAt);
          });
        } else {
          items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }
        final currentBookmarked =
            widget.isOnCurrentPage != null
                ? items.any((m) => widget.isOnCurrentPage!(m.location))
                : widget.isCurrentBookmarked;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 14, 6),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const ValueKey('weread-drawer-add-bookmark'),
                      onPressed: widget.onToggleCurrent,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.accent,
                        side: BorderSide(
                          color:
                              currentBookmarked
                                  ? palette.divider
                                  : palette.accent.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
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
                        context.ui(currentBookmarked ? '移除当前页书签' : '添加当前页书签'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                  if (items.isNotEmpty) ...[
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
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color:
                              _sortMode == _NotesSortMode.chapter
                                  ? palette.activeChipBg
                                  : palette.chipBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              CupertinoIcons.arrow_up_arrow_down,
                              size: 12,
                              color:
                                  _sortMode == _NotesSortMode.chapter
                                      ? palette.accent
                                      : palette.secondaryInk,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              context.ui(
                                _sortMode == _NotesSortMode.chapter
                                    ? '按章节'
                                    : '按时间',
                              ),
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.2),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color:
                                    _sortMode == _NotesSortMode.chapter
                                        ? palette.accent
                                        : palette.secondaryInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child:
                  items.isEmpty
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
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final mark = items[index];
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
                                borderRadius: BorderRadius.circular(10),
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
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => widget.onSelect(mark),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  10,
                                  8,
                                  10,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(10),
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
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w500,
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
                                                    color: palette.activeChipBg,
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
        );
      },
    );
  }
}

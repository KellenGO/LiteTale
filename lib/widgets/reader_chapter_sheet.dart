import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/apple_reader_panel.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/reader_draggable_sheet.dart';

/// Directory selection returns a value. Dismissing the directory presentation
/// never pops the reader, and chapter loading starts after dismissal completes.
Future<Chapter?> showReaderChapterSheet(
  BuildContext context, {
  required List<Volume> volumes,
  required String currentAid,
  required String currentCid,
}) async {
  if (usesAppleGlass && await AppleReaderPanel.available) {
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
      return null;
    }
    final colors = Theme.of(context).colorScheme;
    final chapters = <String, Chapter>{};
    final sections = <Map<String, Object?>>[];
    for (var v = 0; v < volumes.length; v++) {
      final rows = <Map<String, Object?>>[];
      for (var c = 0; c < volumes[v].chapters.length; c++) {
        final chapter = volumes[v].chapters[c], id = '$v:$c';
        chapters[id] = chapter;
        rows.add({
          'id': id,
          'kind': 'chapter',
          'title': chapter.title,
          'value': chapter.aid == currentAid && chapter.cid == currentCid,
        });
      }
      sections.add({'title': volumes[v].title, 'rows': rows});
    }
    final selection = await AppleReaderPanel.show(
      context,
      configuration:
          () => {
            'title': context.ui('目录'),
            'directory': AppleReaderPanel.directoryControls(context),
            'dark': colors.brightness == Brightness.dark,
            'accent': colors.primary.toARGB32(),
            'sections': sections,
          },
    );
    return chapters[selection?['id']];
  }
  if (!context.mounted) return null;
  return showReaderMaterialSheet<Chapter>(
    context,
    ReaderDraggableSheet(
      snapToPages: Theme.of(context).platform == TargetPlatform.android,
      handleKey: const ValueKey('reader-chapter-drag-handle'),
      builder:
          (context, controller, handle) => ReaderChapterPanel(
            volumes: volumes,
            currentAid: currentAid,
            currentCid: currentCid,
            scrollController: controller,
            dragHandle: handle,
            onSelect: (chapter) => Navigator.pop(context, chapter),
          ),
    ),
  );
}

class ReaderChapterPanel extends StatefulWidget {
  const ReaderChapterPanel({
    super.key,
    required this.volumes,
    required this.currentAid,
    required this.currentCid,
    required this.scrollController,
    required this.onSelect,
    this.dragHandle,
  });
  final List<Volume> volumes;
  final String currentAid, currentCid;
  final ScrollController scrollController;
  final ValueChanged<Chapter> onSelect;
  final Widget? dragHandle;
  @override
  State<ReaderChapterPanel> createState() => _ReaderChapterPanelState();
}

class _ReaderChapterPanelState extends State<ReaderChapterPanel> {
  final _searchController = TextEditingController();
  late List<Object> _rows;
  String _query = '';
  bool _reversed = false;
  bool _positioned = false;

  int get _totalChapters =>
      widget.volumes.fold(0, (sum, v) => sum + v.chapters.length);

  double _rowExtent(BuildContext context) =>
      72.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);

  @override
  void initState() {
    super.initState();
    _rebuildRows();
  }

  @override
  void didUpdateWidget(ReaderChapterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.volumes != widget.volumes) {
      _rebuildRows();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _rebuildRows() {
    final needle = _query.trim().toLowerCase();
    final orderedVolumes =
        _reversed ? widget.volumes.reversed : widget.volumes;
    final singleDefaultVolume =
        widget.volumes.length == 1 && widget.volumes.first.title.trim() == '目录';
    _rows = [
      for (final volume in orderedVolumes) ...[
        () {
          final volumeMatches =
              needle.isNotEmpty && volume.title.toLowerCase().contains(needle);
          final chapters =
              (_reversed ? volume.chapters.reversed : volume.chapters)
                  .where(
                    (c) =>
                        needle.isEmpty ||
                        volumeMatches ||
                        c.title.toLowerCase().contains(needle),
                  )
                  .toList();
          if (chapters.isEmpty) return const <Object>[];
          final showHeader =
              volume.title.trim().isNotEmpty && !singleDefaultVolume;
          return <Object>[if (showHeader) volume.title, ...chapters];
        }(),
      ].expand((items) => items),
    ];
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _rebuildRows();
    });
  }

  void _scrollToCurrent({bool animate = false}) {
    final hasCurrent = _rows.any(
      (r) =>
          r is Chapter &&
          r.aid == widget.currentAid &&
          r.cid == widget.currentCid,
    );
    if (!hasCurrent && _query.isNotEmpty) {
      _searchController.clear();
      setState(() {
        _query = '';
        _rebuildRows();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpOrAnimateToCurrent(animate: animate);
      });
      return;
    }
    _jumpOrAnimateToCurrent(animate: animate);
  }

  void _jumpOrAnimateToCurrent({required bool animate}) {
    if (!mounted || !widget.scrollController.hasClients) return;
    final index = _rows.indexWhere(
      (r) =>
          r is Chapter &&
          r.aid == widget.currentAid &&
          r.cid == widget.currentCid,
    );
    if (index < 0) return;
    final extent = _rowExtent(context);
    final maxExtent = widget.scrollController.position.maxScrollExtent;
    final target = (index * extent - 48).clamp(0.0, maxExtent);
    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      widget.scrollController.jumpTo(target);
    } else {
      widget.scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final extent = _rowExtent(context);
    if (!_positioned) {
      _positioned = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.scrollController.hasClients) return;
        final index = _rows.indexWhere(
          (r) =>
              r is Chapter &&
              r.aid == widget.currentAid &&
              r.cid == widget.currentCid,
        );
        if (index > 0) {
          widget.scrollController.jumpTo(
            (index * extent - 48).clamp(
              0.0,
              widget.scrollController.position.maxScrollExtent,
            ),
          );
        }
      });
    }
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: ColoredBox(
        color: colors.surfaceContainerLow,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              if (Theme.of(context).platform == TargetPlatform.android)
                widget.dragHandle ?? const SizedBox.shrink()
              else ...[
                widget.dragHandle ??
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        key: const ValueKey('reader-chapter-drag-handle'),
                        width: 36,
                        height: 5,
                        decoration: BoxDecoration(
                          color: colors.onSurfaceVariant.withValues(alpha: .4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 8, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.ui('目录'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        tooltip: context.ui('关闭目录'),
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
              ],
              if (_totalChapters > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 40),
                          child: TextField(
                            key: const ValueKey('reader-chapter-search'),
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onChanged:
                                (value) => setState(() {
                                  _query = value;
                                  _rebuildRows();
                                }),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: colors.surfaceContainerHighest
                                  .withValues(alpha: .55),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 8,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                              prefixIconConstraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                size: 18,
                              ),
                              hintText: context.ui('搜索章节'),
                              suffixIconConstraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              suffixIcon:
                                  _query.isNotEmpty
                                      ? IconButton(
                                        padding: EdgeInsets.zero,
                                        visualDensity: VisualDensity.compact,
                                        tooltip: context.ui('清除搜索'),
                                        onPressed: _clearSearch,
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                        ),
                                      )
                                      : null,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('reader-chapter-locate'),
                        visualDensity: VisualDensity.compact,
                        tooltip: context.ui('定位当前章节'),
                        icon: const Icon(Icons.my_location_rounded, size: 20),
                        onPressed: () => _scrollToCurrent(animate: true),
                      ),
                      IconButton(
                        key: const ValueKey('reader-chapter-reverse'),
                        visualDensity: VisualDensity.compact,
                        tooltip: context.ui(_reversed ? '正序' : '倒序'),
                        icon: Icon(
                          Icons.swap_vert_rounded,
                          size: 20,
                          color: _reversed ? colors.primary : null,
                        ),
                        onPressed:
                            () => setState(() {
                              _reversed = !_reversed;
                              _rebuildRows();
                            }),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(
                    context,
                  ).copyWith(overscroll: false),
                  child:
                      _rows.isEmpty
                          ? ListView(
                            controller: widget.scrollController,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 24,
                            ),
                            children: [
                              AppEmptyState(
                                icon: Icons.search_off_rounded,
                                message: context.ui('未找到匹配章节'),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: AppButton.tonal(
                                  key: const ValueKey(
                                    'reader-chapter-search-reset',
                                  ),
                                  onPressed: _clearSearch,
                                  child: Text(context.ui('清除搜索')),
                                ),
                              ),
                            ],
                          )
                          : ListView.builder(
                            controller: widget.scrollController,
                            itemExtent: extent,
                            itemCount: _rows.length,
                            itemBuilder: (context, index) {
                              final row = _rows[index];
                              if (row is String) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      row,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.titleSmall,
                                    ),
                                  ),
                                );
                              }
                              final chapter = row as Chapter;
                              final selected =
                                  chapter.aid == widget.currentAid &&
                                  chapter.cid == widget.currentCid;
                              // Ink must move and clip with this row. Painting on the
                              // outer sheet's Material leaks selection colour on scroll.
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                child: Material(
                                  color:
                                      selected
                                          ? colors.secondaryContainer
                                          : Theme.of(context).platform ==
                                              TargetPlatform.android
                                          ? materialRaisedSurface(colors)
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(
                                    Theme.of(context).platform ==
                                            TargetPlatform.android
                                        ? 16
                                        : 12,
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: ListTile(
                                    key: ValueKey('reader-chapter-$index'),
                                    title: Text(
                                      chapter.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    selected: selected,
                                    selectedColor: colors.onSecondaryContainer,
                                    tileColor: Colors.transparent,
                                    selectedTileColor: Colors.transparent,
                                    trailing:
                                        selected
                                            ? const Icon(Icons.check)
                                            : null,
                                    onTap: () => widget.onSelect(chapter),
                                  ),
                                ),
                              );
                            },
                          ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_mark_store.dart';
import 'package:wild/theme/ios_glass_theme.dart' show IosGroupedCardBorder;
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_mark_paint.dart';
import 'package:wild/widgets/reader_quote_card.dart';
import 'package:wild/settings/settings_widgets.dart' show openSettingsPage;

const _markEaseOut = Cubic(.23, 1, .32, 1);
const _markMotion = Duration(milliseconds: 180);

String readerMarkExcerpt(String quote, {bool encoded = false}) =>
    encoded
        ? '原文选区'
        : quote
            .replaceAll(RegExp(r'<!--image-->[^<]+<!--image-->'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();

/// Formats saved highlights and bookmarks as clean, portable Markdown.
String formatMarksAsMarkdown(List<ReaderMark> marks) {
  final blocks = <String>[];
  for (final mark in marks) {
    final chapter =
        mark.location.title.trim().isEmpty ? '未命名章节' : mark.location.title.trim();
    final page =
        mark.pageNumber ??
        (mark.location.axis == ReaderMarkAxis.page
            ? mark.location.offset + 1
            : null);
    final meta = page == null ? chapter : '$chapter · 第 $page 页';
    final excerpt = readerMarkExcerpt(mark.quote, encoded: mark.encodedQuote);
    if (mark.isBookmark) {
      final buffer = StringBuffer('- $meta');
      if (excerpt.isNotEmpty) {
        buffer.write('\n  > $excerpt');
      }
      blocks.add(buffer.toString());
    } else {
      final buffer = StringBuffer('> $excerpt');
      if (mark.note.trim().isNotEmpty) {
        buffer.write('\n${mark.note.trim()}');
      }
      buffer.write('\n— $meta');
      blocks.add(buffer.toString());
    }
  }
  return blocks.join('\n\n');
}

Future<String?> _editNote(BuildContext context, String initial, String quote) =>
    showAdaptiveDialog<String>(
      context: context,
      builder: (context) => _NoteEditor(initial: initial, quote: quote),
    );

class _NoteEditor extends StatefulWidget {
  const _NoteEditor({required this.initial, required this.quote});
  final String initial, quote;
  @override
  State<_NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<_NoteEditor> {
  late final _controller = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog.adaptive(
    title: Text(
      widget.initial.isEmpty ? context.ui('添加笔记') : context.ui('编辑笔记'),
    ),
    content: Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.quote.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  widget.quote,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            TextField(
              controller: _controller,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              maxLength: ReaderMark.maxNoteLength,
              decoration: InputDecoration(hintText: context.ui('写下你的想法')),
            ),
          ],
        ),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: Text(context.ui('取消')),
      ),
      ValueListenableBuilder(
        valueListenable: _controller,
        builder:
            (context, value, _) => AppButton.text(
              onPressed:
                  value.text.trim().isEmpty && widget.initial.isEmpty
                      ? null
                      : () => Navigator.pop(context, value.text.trim()),
              child: Text(context.ui('保存')),
            ),
      ),
    ],
  );
}

void showReaderMarkError(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> _confirmMarkRemoval(BuildContext context, ReaderMark mark) async {
  if (mark.note.isEmpty) return true;
  final confirmed = await showAdaptiveDialog<bool>(
    context: context,
    builder:
        (dialog) => AlertDialog.adaptive(
          title: Text(context.ui('移除高亮？')),
          content: Text(context.ui('这段高亮附带的笔记也会删除。')),
          actions: [
            AppButton.text(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(context.ui('取消')),
            ),
            AppButton.text(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(
                context.ui('移除高亮'),
                style: TextStyle(color: Theme.of(dialog).colorScheme.error),
              ),
            ),
          ],
        ),
  );
  return confirmed == true;
}

/// Draws selection and draggable grips above the paper. Saved marks themselves
/// are drawn in the text layer so they are also included in a curled page.
class ReaderMarkLayer extends StatefulWidget {
  const ReaderMarkLayer({
    super.key,
    required this.selection,
    this.pageNumberAt,
  });
  final ReaderMarkSelection selection;
  final int? Function(ReaderMarkLocation)? pageNumberAt;
  @override
  State<ReaderMarkLayer> createState() => _ReaderMarkLayerState();
}

class _ReaderMarkLayerState extends State<ReaderMarkLayer> {
  bool _busy = false;
  ReaderMarkSelection get _selection => widget.selection;

  Future<void> _highlight(
    ReaderTextSelection target,
    ReaderMarkColor color,
    ReaderMarkStyle style,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _save(target, color, style: style);
      _selection.lastColor = color;
      _selection.lastStyle = style;
    } catch (_) {
      if (mounted) {
        showReaderMarkError(context, '高亮保存失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(
    ReaderTextSelection target,
    ReaderMarkColor color, {
    required ReaderMarkStyle style,
    String? note,
  }) => _selection.store.saveHighlight(
    _selection.book,
    target.location,
    quote: target.quote,
    color: color,
    style: style,
    note: note,
    encodedQuote: target.encoded,
    matchId: _selection.matching(target)?.id,
    pageNumber: widget.pageNumberAt?.call(target.location),
  );

  Future<void> _note(ReaderTextSelection target) async {
    if (_busy) return;
    final existing = _selection.matching(target);
    _selection.clear();
    setState(() => _busy = true);
    try {
      final note = await _editNote(
        context,
        existing?.note ?? '',
        readerMarkExcerpt(target.quote, encoded: target.encoded),
      );
      if (note != null && mounted) {
        await _save(
          target,
          existing?.color ?? _selection.lastColor,
          style: existing?.style ?? _selection.lastStyle,
          note: note,
        );
      }
    } catch (_) {
      if (mounted) showReaderMarkError(context, '笔记保存失败，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyText(ReaderTextSelection target) async {
    if (_busy || target.encoded) return;
    setState(() => _busy = true);
    try {
      final text = target.quote
          .replaceAll(RegExp(r'<!--image-->[^<]+<!--image-->'), '')
          .trim();
      if (text.isEmpty) return;
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      if (identical(_selection.value, target)) _selection.clear();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(context.ui('已复制到剪贴板'))),
      );
    } catch (_) {
      if (mounted) showReaderMarkError(context, context.ui('复制失败，请重试'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(ReaderTextSelection target, ReaderMark mark) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (!await _confirmMarkRemoval(context, mark) || !mounted) return;
      await _selection.store.remove(_selection.book, mark.id);
      if (mounted && identical(_selection.value, target)) _selection.clear();
    } catch (_) {
      if (mounted) showReaderMarkError(context, '无法移除高亮，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _selection,
    builder: (context, target, _) {
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return AnimatedSwitcher(
        duration: reduceMotion ? Duration.zero : _markMotion,
        switchInCurve: _markEaseOut,
        switchOutCurve: Curves.easeOut,
        layoutBuilder:
            (current, previous) => Stack(
              fit: StackFit.expand,
              children: [
                for (final child in previous)
                  IgnorePointer(child: ExcludeSemantics(child: child)),
                if (current != null) current,
              ],
            ),
        child:
            target == null
                ? const SizedBox.shrink()
                : _buildSelection(context, target, reduceMotion),
      );
    },
  );

  Widget _buildSelection(
    BuildContext context,
    ReaderTextSelection target,
    bool reduceMotion,
  ) {
    final viewport = _selection.viewport.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.hasSize) {
      return const SizedBox.shrink();
    }
    final origin = viewport.localToGlobal(Offset.zero);
    final boxes = target.boxes.map((r) => r.shift(-origin)).toList();
    final saved = _selection.matching(target);
    final colors = Theme.of(context).colorScheme;
    final accent =
        usesAppleGlass
            ? CupertinoColors.activeBlue.resolveFrom(context)
            : colors.primary;
    final bounds = boxes.reduce((a, b) => a.expandToInclude(b));
    final media = MediaQuery.of(context);
    return Stack(
      key: const ValueKey('reader-text-selection'),
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (saved == null)
          IgnorePointer(
            child: CustomPaint(painter: _SelectionPaint(boxes, accent)),
          ),
        _grip(boxes.first.topLeft, accent, leading: true),
        _grip(boxes.last.bottomRight, accent, leading: false),
        CustomSingleChildLayout(
          delegate: _MenuPosition(bounds, media.padding),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : .95, end: 1),
            duration: reduceMotion ? Duration.zero : _markMotion,
            curve: _markEaseOut,
            builder:
                (_, scale, child) => Transform.scale(
                  alignment:
                      bounds.top > 106
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                  scale: scale,
                  child: child,
                ),
            child: _menu(context, target, saved),
          ),
        ),
      ],
    );
  }

  Widget _grip(Offset point, Color color, {required bool leading}) {
    const size = 38.0;
    final center = point + Offset(0, leading ? -5 : 5);
    return Positioned(
      left: center.dx - size / 2,
      top: center.dy - size / 2,
      width: size,
      height: size,
      child: GestureDetector(
        key: ValueKey(
          leading ? 'selection-start-handle' : 'selection-end-handle',
        ),
        behavior: HitTestBehavior.opaque,
        onPanUpdate:
            (details) => _selection.moveHandle(
              details.globalPosition + Offset(0, leading ? 9 : -9),
              leading: leading,
            ),
        child: Center(
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }

  Widget _menu(
    BuildContext context,
    ReaderTextSelection target,
    ReaderMark? existing,
  ) {
    final color = existing?.color ?? _selection.lastColor;
    final style = existing?.style ?? _selection.lastStyle;
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurface;
    final divider = VerticalDivider(
      width: 1,
      indent: 13,
      endIndent: 13,
      color: ink.withValues(alpha: .16),
    );
    Widget action(String label, VoidCallback onPressed, {Color? color}) =>
        Expanded(
          child: AppButton.text(
            onPressed: _busy ? null : onPressed,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color ?? ink),
            ),
          ),
        );
    Widget surface(Widget child) => usesAppleGlass
        ? AppleGlassSurface(
          capsule: true,
          tint: theme.colorScheme.surface.withValues(alpha: .58),
          child: Material(type: MaterialType.transparency, child: child),
        )
        : Material(
          color: theme.colorScheme.surfaceContainerHighest,
          shape: StadiumBorder(
            side: BorderSide(color: ink.withValues(alpha: .09)),
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        );
    return SizedBox(
      width: 370,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 44,
            child: Row(
              children: [
                for (final option in ReaderMarkStyle.values) ...[
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: surface(
                          IconButton(
                            key: ValueKey('mark-style-${option.name}'),
                            tooltip: context.ui(option.label),
                            isSelected: style == option,
                            padding: EdgeInsets.zero,
                            onPressed: _busy ? null : () => _highlight(target, color, option),
                            icon: CustomPaint(
                              painter: _MarkSample(
                                option,
                                style == option ? Color(color.argb) : ink,
                              ),
                              child: SizedBox.square(
                                dimension: 23,
                                child: Center(
                                  child: Text(
                                    'A',
                                    textScaler: TextScaler.noScaling,
                                    style: TextStyle(
                                      fontSize: 20,
                                      height: 1,
                                      color: ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
                const SizedBox(width: 4),
                Expanded(
                  flex: 5,
                  child: surface(
                    Row(
                      children: [
                        for (final option in ReaderMarkColor.values)
                          Expanded(
                            child: IconButton(
                              tooltip: context.ui(option.label),
                              padding: EdgeInsets.zero,
                              isSelected: option == color,
                              onPressed: _busy ? null : () => _highlight(target, option, style),
                              icon: CircleAvatar(
                                radius: 11,
                                backgroundColor: Color(option.argb),
                                child: option == color
                                    ? const Icon(Icons.check_rounded, size: 17, color: Colors.black87)
                                    : null,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          surface(
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  if (!target.encoded) ...[
                    action(context.ui('复制摘录'), () => _copyText(target)),
                    divider,
                  ],
                  if (existing == null)
                    action(
                      context.ui('高亮'),
                      () => _highlight(target, color, style),
                    )
                  else
                    action(
                      context.ui('移除'),
                      () => _remove(target, existing),
                      color: theme.colorScheme.error,
                    ),
                  divider,
                  action(
                    context.ui(existing?.note.isNotEmpty == true ? '编辑笔记' : '添加笔记'),
                    () => _note(target),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MarkSample extends CustomPainter {
  const _MarkSample(this.style, this.color);
  final ReaderMarkStyle style;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintReaderMark(canvas, Offset.zero & size, style, color);

  @override
  bool shouldRepaint(_MarkSample oldDelegate) =>
      style != oldDelegate.style || color != oldDelegate.color;
}

class _MenuPosition extends SingleChildLayoutDelegate {
  const _MenuPosition(this.anchor, this.safe);
  final Rect anchor;
  final EdgeInsets safe;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.max(0, constraints.maxWidth - safe.horizontal - 16),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = safe.left + 8, top = safe.top + 8;
    final maxX = math.max(left, size.width - safe.right - childSize.width - 8);
    final maxY = math.max(
      top,
      size.height - safe.bottom - childSize.height - 8,
    );
    final above = anchor.top - childSize.height - 16;
    final below = anchor.bottom + 16;
    return Offset(
      (anchor.center.dx - childSize.width / 2).clamp(left, maxX),
      (above >= top ? above : below).clamp(top, maxY),
    );
  }

  @override
  bool shouldRelayout(_MenuPosition oldDelegate) =>
      anchor != oldDelegate.anchor || safe != oldDelegate.safe;
}

class _SelectionPaint extends CustomPainter {
  const _SelectionPaint(this.boxes, this.color);
  final List<Rect> boxes;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = color.withValues(alpha: .28);
    for (final box in boxes) {
      canvas.drawRect(box, fill);
    }
    final caret =
        Paint()
          ..color = color
          ..strokeWidth = 2;
    canvas.drawLine(boxes.first.topLeft, boxes.first.bottomLeft, caret);
    canvas.drawLine(boxes.last.topRight, boxes.last.bottomRight, caret);
  }

  @override
  bool shouldRepaint(_SelectionPaint oldDelegate) =>
      oldDelegate.boxes != boxes || oldDelegate.color != color;
}

Future<ReaderMark?> showReaderMarks(
  BuildContext context, {
  required ReaderMarkSelection selection,
  required ReaderMarkLocation current,
  String bookTitle = '',
  String bookmarkExcerpt = '',
  int? bookmarkPageNumber,
  int? Function(ReaderMark)? pageNumberForMark,
  bool Function(ReaderMarkLocation)? onCurrentPage,
}) {
  final sheet = _ReaderMarksPanel(
    store: selection.store,
    book: selection.book,
    bookTitle: bookTitle,
    current: current,
    bookmarkExcerpt: bookmarkExcerpt,
    bookmarkPageNumber: bookmarkPageNumber,
    pageNumberForMark: pageNumberForMark,
    onCurrentPage: onCurrentPage,
  );
  if (usesAppleGlass) {
    return showCupertinoModalPopup<ReaderMark>(
      context: context,
      useRootNavigator: false,
      builder: (_) => sheet,
    );
  }
  return showModalBottomSheet<ReaderMark>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (_) => sheet,
  );
}

class _ReaderMarksPanel extends StatefulWidget {
  const _ReaderMarksPanel({
    required this.store,
    required this.book,
    required this.bookTitle,
    required this.current,
    required this.bookmarkExcerpt,
    this.bookmarkPageNumber,
    this.pageNumberForMark,
    this.onCurrentPage,
  });
  final ReaderMarkStore store;
  final String book, bookTitle, bookmarkExcerpt;
  final ReaderMarkLocation current;
  final int? bookmarkPageNumber;
  final int? Function(ReaderMark)? pageNumberForMark;
  final bool Function(ReaderMarkLocation)? onCurrentPage;
  @override
  State<_ReaderMarksPanel> createState() => _ReaderMarksPanelState();
}

class _ReaderMarksPanelState extends State<_ReaderMarksPanel> {
  late Future<void> _loaded = widget.store.load(widget.book);
  bool _bookmarks = true, _busy = false, _notesOnly = false;
  ReaderMarkColor? _colorFilter;
  Set<String>? _selected;
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    _colorFilter = null;
    _notesOnly = false;
    _searchController.clear();
    _query = '';
  }

  void _switchTab(bool bookmarks) {
    if (_bookmarks == bookmarks) return;
    setState(() {
      _bookmarks = bookmarks;
      _resetFilters();
    });
  }

  List<ReaderMark> _tabItems() =>
      widget.store
          .marks(widget.book)
          .where((mark) => mark.isBookmark == _bookmarks)
          .toList();

  List<ReaderMark> _filteredItems(List<ReaderMark> allItems) {
    final needle = _query.trim().toLowerCase();
    return allItems.where((mark) {
      if (!_bookmarks) {
        if (_colorFilter != null && mark.color != _colorFilter) return false;
        if (_notesOnly && mark.note.trim().isEmpty) return false;
      }
      if (needle.isNotEmpty) {
        final chapter = mark.location.title.toLowerCase();
        final excerpt =
            readerMarkExcerpt(
              mark.quote,
              encoded: mark.encodedQuote,
            ).toLowerCase();
        final note = mark.note.toLowerCase();
        if (!chapter.contains(needle) &&
            !excerpt.contains(needle) &&
            !note.contains(needle)) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  void _showNotice(String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _copyAll(List<ReaderMark> items) async {
    if (_busy || items.isEmpty) return;
    setState(() => _busy = true);
    try {
      final markdown = formatMarksAsMarkdown(items);
      await Clipboard.setData(ClipboardData(text: markdown));
      if (!mounted) return;
      _selected = null;
      _showNotice(context.uiFormat('已复制 {0} 条标记', [items.length]));
    } catch (_) {
      if (mounted) _showNotice(context.ui('复制失败，请重试'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleSelection(ReaderMark mark) {
    FocusScope.of(context).unfocus();
    setState(() {
      final selected = _selected ??= <String>{};
      if (!selected.add(mark.id)) selected.remove(mark.id);
    });
  }

  Widget _selectionBar(Set<String> selected) => PopScope<ReaderMark>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && mounted && !_busy) setState(() => _selected = null);
    },
    child: ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final visible = _filteredItems(_tabItems());
        final chosen = visible.where((m) => selected.contains(m.id)).toList();
        final all = chosen.length == visible.length;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.uiFormat('已选 {0} 项', [chosen.length]),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  AppIconButton(
                    key: const ValueKey('marks-selection-close'),
                    tooltip: context.ui('退出多选'),
                    icon: const Icon(Icons.close),
                    onPressed:
                        _busy ? null : () => setState(() => _selected = null),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  AppButton.text(
                    key: const ValueKey('marks-selection-all'),
                    onPressed:
                        _busy || visible.isEmpty
                            ? null
                            : () => setState(() {
                              if (all) {
                                selected.clear();
                              } else {
                                selected.addAll(visible.map((m) => m.id));
                              }
                            }),
                    child: Text(all ? context.ui('取消全选') : context.ui('全选')),
                  ),
                  AppButton.filled(
                    key: const ValueKey('marks-selection-copy'),
                    onPressed:
                        _busy || chosen.isEmpty ? null : () => _copyAll(chosen),
                    child: Text(context.ui('复制所选')),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _change(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) showReaderMarkError(context, '无法保存标记，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _actions(ReaderMark mark) async {
    final excerpt = readerMarkExcerpt(mark.quote, encoded: mark.encodedQuote);
    final canCopy = !mark.encodedQuote && excerpt.isNotEmpty;
    final placeholder = mark.isBookmark &&
        (excerpt == '插图' || excerpt == '原文选区');
    final action = await showAdaptiveDialog<String>(
      context: context,
      builder:
          (context) => AlertDialog.adaptive(
            title: Text(mark.isBookmark ? context.ui('书签') : context.ui('高亮')),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(context),
                child: Text(context.ui('取消')),
              ),
              if (canCopy)
                AppButton.text(
                  onPressed: () => Navigator.pop(context, 'copy'),
                  child: Text(context.ui('复制摘录')),
                ),
              if (canCopy && !placeholder)
                AppButton.text(
                  onPressed: () => Navigator.pop(context, 'card'),
                  child: Text(context.ui('制作摘录卡片')),
                ),
              AppButton.text(
                onPressed: () => Navigator.pop(context, 'select'),
                child: Text(context.ui('多选标记')),
              ),
              if (!mark.isBookmark)
                AppButton.text(
                  onPressed: () => Navigator.pop(context, 'note'),
                  child: Text(
                    mark.note.isEmpty ? context.ui('添加笔记') : context.ui('编辑笔记'),
                  ),
                ),
              AppButton.text(
                onPressed: () => Navigator.pop(context, 'remove'),
                child: Text(context.ui('删除')),
              ),
            ],
          ),
    );
    if (!mounted) return;
    if (action == 'copy') {
      final text =
          mark.note.trim().isNotEmpty
              ? '$excerpt\n\n${mark.note.trim()}'
              : excerpt;
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) _showNotice(context.ui('已复制到剪贴板'));
    } else if (action == 'select') {
      _toggleSelection(mark);
    } else if (action == 'card') {
      openSettingsPage(
        context,
        ReaderQuoteCardPage(
          bookTitle: widget.bookTitle,
          excerpt: excerpt,
          mark: mark,
        ),
      );
    } else if (action == 'remove') {
      if (!await _confirmMarkRemoval(context, mark) || !mounted) return;
      await _change(() => widget.store.remove(widget.book, mark.id));
    } else if (action == 'note') {
      final note = await _editNote(context, mark.note, excerpt);
      if (note != null && mounted) {
        await _change(() => widget.store.editNote(widget.book, mark.id, note));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SafeArea(
      bottom: false,
      child: FractionallySizedBox(
        heightFactor: .89,
        widthFactor: 1,
        child: Material(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                if (_selected case final selected?)
                  _selectionBar(selected)
                else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.ui('高亮与书签'),
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        ListenableBuilder(
                          listenable: widget.store,
                          builder: (context, _) {
                            final visible = _filteredItems(_tabItems());
                            if (visible.isEmpty) return const SizedBox.shrink();
                            return AppIconButton(
                              key: const ValueKey('marks-export-copy'),
                              tooltip: context.ui('复制全部标记'),
                              icon: Icon(
                                usesAppleGlass
                                    ? CupertinoIcons.doc_on_doc
                                    : Icons.copy_all_rounded,
                                size: 20,
                              ),
                              onPressed: _busy ? null : () => _copyAll(visible),
                            );
                          },
                        ),
                        AppIconButton(
                          tooltip: context.ui('关闭'),
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    // Keep the segmented control and list on the same Flutter
                    // canvas in this clipped, scrolling modal on iOS.
                    child:
                        usesAppleGlass
                            ? SizedBox(
                              width: double.infinity,
                              child: CupertinoSlidingSegmentedControl<bool>(
                                groupValue: _bookmarks,
                                onValueChanged: (value) {
                                  if (value != null) _switchTab(value);
                                },
                                children: {
                                  true: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Text(context.ui('书签')),
                                  ),
                                  false: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    child: Text(context.ui('高亮')),
                                  ),
                                },
                              ),
                            )
                            : AppSegmentedButton<bool>(
                              segments: [
                                ButtonSegment(
                                  value: true,
                                  label: Text(context.ui('书签')),
                                ),
                                ButtonSegment(
                                  value: false,
                                  label: Text(context.ui('高亮')),
                                ),
                              ],
                              selected: {_bookmarks},
                              onSelectionChanged:
                                  (value) => _switchTab(value.single),
                            ),
                  ),
                ],
                Expanded(
                  child: FutureBuilder<void>(
                    future: _loaded,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Center(
                          child: AppButton.text(
                            onPressed:
                                () => setState(
                                  () =>
                                      _loaded = widget.store.load(widget.book),
                                ),
                            child: Text(context.ui('无法读取标记，点此重试')),
                          ),
                        );
                      }
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: AppLoadingIndicator());
                      }
                      return ListenableBuilder(
                        listenable: widget.store,
                        builder: (context, _) => _list(context),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final allItems = _tabItems();
    final usedColors =
        _bookmarks
            ? const <ReaderMarkColor>[]
            : ReaderMarkColor.values
                .where((color) => allItems.any((mark) => mark.color == color))
                .toList();
    final hasNotes =
        !_bookmarks && allItems.any((mark) => mark.note.trim().isNotEmpty);
    final showSearch = allItems.length >= 4 || _query.isNotEmpty;
    final showFilters = !_bookmarks && (usedColors.length >= 2 || hasNotes);
    final items = _filteredItems(allItems);
    final hasActiveFilter =
        _colorFilter != null || _notesOnly || _query.trim().isNotEmpty;

    ReaderMark? here;
    if (_bookmarks) {
      for (final mark in allItems) {
        if (widget.onCurrentPage?.call(mark.location) ??
            mark.location.samePosition(widget.current)) {
          here = mark;
          break;
        }
      }
    }

    final headerWidgets = <Widget>[
      if (_selected == null) ...[
        if (_bookmarks) _bookmarkButton(here),
        if (showSearch) _searchField(context),
        if (showFilters) _filterBar(context, usedColors, hasNotes),
      ],
    ];
    final headerCount = headerWidgets.length;

    return ListView.builder(
      key: ValueKey(_bookmarks),
      primary: false,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: headerCount + math.max(1, items.length),
      itemBuilder: (context, index) {
        if (index < headerCount) return headerWidgets[index];
        if (items.isEmpty) {
          return _emptyState(context, filtered: hasActiveFilter && allItems.isNotEmpty);
        }
        return _markRow(items[index - headerCount]);
      },
    );
  }

  Widget _searchField(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: AppCompactSearchField(
      key: const ValueKey('marks-search-field'),
      controller: _searchController,
      hintText: context.ui('搜索摘录、笔记或章节'),
      clearTooltip: context.ui('清空'),
      onChanged: (value) => setState(() => _query = value),
      onClear: () {
        _searchController.clear();
        setState(() => _query = '');
      },
    ),
  );

  Widget _filterBar(
    BuildContext context,
    List<ReaderMarkColor> usedColors,
    bool hasNotes,
  ) {
    return Padding(
      key: const ValueKey('marks-filter-bar'),
      padding: const EdgeInsets.only(bottom: 10),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            if (usedColors.length >= 2) ...[
              AppFilterPill(
                key: const ValueKey('marks-filter-all'),
                label: context.ui('全部'),
                selected: _colorFilter == null,
                onTap: () => setState(() => _colorFilter = null),
              ),
              for (final color in usedColors) ...[
                const SizedBox(width: 8),
                AppFilterPill(
                  key: ValueKey('marks-filter-color-${color.name}'),
                  label: context.ui(color.label),
                  dotColor: Color(color.argb),
                  selected: _colorFilter == color,
                  onTap:
                      () => setState(
                        () =>
                            _colorFilter = _colorFilter == color ? null : color,
                      ),
                ),
              ],
            ],
            if (hasNotes) ...[
              if (usedColors.length >= 2) const SizedBox(width: 8),
              AppFilterPill(
                key: const ValueKey('marks-filter-notes'),
                label: context.ui('仅看笔记'),
                selected: _notesOnly,
                onTap: () => setState(() => _notesOnly = !_notesOnly),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _emptyState(BuildContext context, {required bool filtered}) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            filtered
                ? Icons.filter_alt_off_outlined
                : _bookmarks
                ? Icons.bookmark_border_rounded
                : Icons.border_color_outlined,
            size: 34,
            color: colors.onSurfaceVariant.withValues(alpha: .72),
          ),
          const SizedBox(height: 12),
          Text(
            filtered
                ? context.ui('没有符合条件的标记')
                : _bookmarks
                ? context.ui('还没有书签')
                : context.ui('长按正文，可添加高亮或笔记'),
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
          ),
          if (filtered) ...[
            const SizedBox(height: 10),
            AppButton.text(
              key: const ValueKey('marks-filter-reset'),
              onPressed: () => setState(_resetFilters),
              child: Text(context.ui('显示全部')),
            ),
          ],
        ],
      ),
    );
  }

  Widget _bookmarkButton(ReaderMark? existing) {
    final label =
        existing == null
            ? context.ui('添加当前位置书签')
            : context.ui('移除当前位置书签');
    final onPressed =
        _busy
            ? null
            : () => _change(
              () =>
                  existing == null
                      ? widget.store.addBookmark(
                        widget.book,
                        widget.current,
                        quote: widget.bookmarkExcerpt,
                        pageNumber: widget.bookmarkPageNumber,
                      )
                      : widget.store.remove(widget.book, existing.id),
            );
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child:
          usesAppleGlass
              ? IosAccentPillButton(
                label: label,
                busy: _busy,
                fullWidth: true,
                onPressed: onPressed,
              )
              : AppButton.tonal(onPressed: onPressed, child: Text(label)),
    );
  }

  Widget _markRow(ReaderMark mark) {
    final checked = _selected?.contains(mark.id);
    void tap() {
      if (checked == null) {
        Navigator.pop(context, mark);
      } else {
        _toggleSelection(mark);
      }
    }

    final longPress =
        _busy || checked != null ? null : () => _toggleSelection(mark);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final location = mark.location;
    final chapter = location.title.isEmpty ? context.ui('未命名章节') : location.title;
    final pageNumber = widget.pageNumberForMark?.call(mark);
    final savedPage =
        mark.pageNumber ??
        (location.axis == ReaderMarkAxis.page ? location.offset + 1 : null);
    final pageLabel =
        pageNumber != null
            ? context.uiFormat('第 {0} 页', [pageNumber])
            : savedPage != null
            ? context.uiFormat('保存时第 {0} 页', [savedPage])
            : null;
    final excerpt = readerMarkExcerpt(mark.quote, encoded: mark.encodedQuote);
    final noteBg =
        usesAppleGlass
            ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
            : colors.surfaceContainerHigh;
    final rowContent = Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (mark.isBookmark)
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    usesAppleGlass
                        ? CupertinoIcons.bookmark
                        : Icons.bookmark_border_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                ),
              )
            else
              Container(
                width: 4,
                decoration: BoxDecoration(
                  color: Color(mark.color!.argb),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (mark.isBookmark) ...[
                    Text(
                      chapter,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (pageLabel != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        pageLabel,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (excerpt.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        excerpt,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ] else ...[
                    Text(
                      excerpt,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
                    ),
                    if (mark.note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: noteBg,
                          borderRadius: BorderRadius.circular(
                            materialCompactRadius,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Icon(
                                usesAppleGlass
                                    ? CupertinoIcons.doc_text
                                    : Icons.sticky_note_2_outlined,
                                size: 14,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                mark.note,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colors.onSurface,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        Text(
                          chapter,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (pageLabel != null)
                          Text(
                            pageLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox.square(
                dimension: 44,
                child:
                    checked == null
                        ? AppIconButton(
                          tooltip: context.ui('管理标记'),
                          onPressed: _busy ? null : () => _actions(mark),
                          icon: const Icon(Icons.more_horiz),
                        )
                        : Semantics(
                          checked: checked,
                          child: Icon(
                            checked
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: checked
                                ? colors.primary
                                : colors.onSurfaceVariant.withValues(alpha: .8),
                          ),
                        ),
              ),
            ),
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child:
          usesAppleGlass
              ? IosGroupedCardSurface(
                key: ValueKey(mark.id),
                color: colors.surface,
                shape: const IosGroupedCardBorder(radius: 20),
                child: IosPressFeedback(
                  onTap: _busy ? null : tap,
                  onLongPress: longPress,
                  enabled: !_busy,
                  underlay: true,
                  shape: const IosGroupedCardBorder(radius: 20),
                  child: rowContent,
                ),
              )
              : Material(
                key: ValueKey(mark.id),
                color:
                    usesMaterialYou
                        ? materialRaisedSurface(colors)
                        : colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(materialInnerRadius),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _busy ? null : tap,
                  onLongPress: longPress,
                  child: rowContent,
                ),
              ),
    );
  }
}

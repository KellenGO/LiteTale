import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_mark_paint.dart';

/// Opens a WeRead-style bottom-sheet note ("想法") composer with the quoted
/// passage displayed above a clean multi-line editor.
Future<String?> showWeReadNoteComposer(
  BuildContext context, {
  required String initialNote,
  required String quote,
  WeReadChromePalette? palette,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final resolved =
      palette ??
      WeReadChromePalette.resolve(
        paperColor:
            isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
        textColor:
            isDark ? const Color(0xFFE5E5EA) : const Color(0xFF262626),
        isDark: isDark,
      );
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => _WeReadNoteComposer(
          initialNote: initialNote,
          quote: quote,
          palette: resolved,
        ),
  );
}

class _WeReadNoteComposer extends StatefulWidget {
  const _WeReadNoteComposer({
    required this.initialNote,
    required this.quote,
    required this.palette,
  });

  final String initialNote;
  final String quote;
  final WeReadChromePalette palette;

  @override
  State<_WeReadNoteComposer> createState() => _WeReadNoteComposerState();
}

class _WeReadNoteComposerState extends State<_WeReadNoteComposer> {
  late final _controller = TextEditingController(text: widget.initialNote);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Material(
          color: palette.chromeBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              12,
              18,
              14 + insetBottom + MediaQuery.paddingOf(context).bottom,
            ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.secondaryInk,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(44, 34),
                  ),
                  child: Text(context.ui('取消')),
                ),
                Expanded(
                  child: Text(
                    context.ui(widget.initialNote.isEmpty ? '写想法' : '编辑想法'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (_, value, _) {
                    final canSave =
                        value.text.trim().isNotEmpty ||
                        widget.initialNote.isNotEmpty;
                    return TextButton(
                      onPressed:
                          canSave
                              ? () => Navigator.pop(
                                context,
                                value.text.trim(),
                              )
                              : null,
                      style: TextButton.styleFrom(
                        foregroundColor: palette.accent,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(44, 34),
                      ),
                      child: Text(
                        context.ui('保存'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    );
                  },
                ),
              ],
            ),
            if (widget.quote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 3,
                        margin: const EdgeInsets.only(
                          right: 8,
                          top: 2,
                          bottom: 2,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accent,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          widget.quote,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: palette.secondaryInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('weread-note-input'),
              controller: _controller,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              maxLength: ReaderMark.maxNoteLength,
              style: TextStyle(fontSize: 14.5, height: 1.5, color: palette.ink),
              decoration: InputDecoration(
                hintText: context.ui('写下这一刻的想法…（仅保存在本地）'),
                hintStyle: TextStyle(color: palette.secondaryInk),
                filled: true,
                fillColor: palette.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
  }
}

/// Iconic WeRead dark floating popover (`#222428`) displayed above/below
/// selected text with offline actions: 复制 / 划线 / 写想法 / 搜本书,
/// 3 underline/highlight styles, and 5 color swatches.
class WeReadSelectionPopover extends StatelessWidget {
  const WeReadSelectionPopover({
    super.key,
    required this.activeColor,
    required this.activeStyle,
    required this.hasExisting,
    required this.existingNote,
    required this.encoded,
    required this.busy,
    required this.onHighlight,
    required this.onRemove,
    required this.onCopy,
    required this.onNote,
    this.onSearch,
    this.arrowBelow = true,
  });

  final ReaderMarkColor activeColor;
  final ReaderMarkStyle activeStyle;
  final bool hasExisting;
  final String existingNote;
  final bool encoded;
  final bool busy;
  final void Function(ReaderMarkColor color, ReaderMarkStyle style) onHighlight;
  final VoidCallback onRemove;
  final VoidCallback onCopy;
  final VoidCallback onNote;
  final VoidCallback? onSearch;
  final bool arrowBelow;

  @override
  Widget build(BuildContext context) {
    final bg = WeReadChromePalette.selectionPopoverBg;
    final fg = WeReadChromePalette.selectionPopoverFg;
    final divider = WeReadChromePalette.selectionDivider;

    final arrow = CustomPaint(
      size: const Size(14, 7),
      painter: _PopoverArrowPainter(color: bg, pointingDown: arrowBelow),
    );

    final card = Material(
      color: bg,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Attached note preview when reopening a mark with a personal note
          if (hasExisting && existingNote.trim().isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
              color: Colors.white.withValues(alpha: 0.06),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      existingNote.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: fg.withValues(alpha: 0.90),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: busy ? null : onNote,
                    child: Text(
                      context.ui('编辑'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: weReadDarkAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(height: 0.5, thickness: 0.5, color: divider),
          ],

          // Row 1: Primary actions
          SizedBox(
            height: 44,
            child: Row(
              children: [
                if (!encoded) ...[
                  _PopoverAction(
                    key: const ValueKey('weread-sel-copy'),
                    icon: CupertinoIcons.doc_on_doc,
                    label: context.ui('复制'),
                    color: fg,
                    enabled: !busy,
                    onTap: onCopy,
                  ),
                  VerticalDivider(width: 0.5, indent: 11, endIndent: 11, color: divider),
                ],
                _PopoverAction(
                  key: const ValueKey('weread-sel-highlight'),
                  icon:
                      hasExisting
                          ? CupertinoIcons.trash
                          : CupertinoIcons.pencil_outline,
                  label: context.ui(hasExisting ? '删除划线' : '划线'),
                  color: hasExisting ? const Color(0xFFFF6B6B) : fg,
                  enabled: !busy,
                  onTap:
                      hasExisting
                          ? onRemove
                          : () => onHighlight(activeColor, activeStyle),
                ),
                VerticalDivider(width: 0.5, indent: 11, endIndent: 11, color: divider),
                _PopoverAction(
                  key: const ValueKey('weread-sel-note'),
                  icon: CupertinoIcons.bubble_left,
                  label: context.ui(existingNote.isNotEmpty ? '编辑想法' : '写想法'),
                  color: fg,
                  enabled: !busy,
                  onTap: onNote,
                ),
                if (!encoded && onSearch != null) ...[
                  VerticalDivider(width: 0.5, indent: 11, endIndent: 11, color: divider),
                  _PopoverAction(
                    key: const ValueKey('weread-sel-search'),
                    icon: CupertinoIcons.search,
                    label: context.ui('搜本书'),
                    color: fg,
                    enabled: !busy,
                    onTap: onSearch!,
                  ),
                ],
              ],
            ),
          ),

          Divider(height: 0.5, thickness: 0.5, color: divider),

          // Row 2: 3 mark styles + 5 color swatches
          SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  for (final option in ReaderMarkStyle.values)
                    Expanded(
                      child: GestureDetector(
                        key: ValueKey('mark-style-${option.name}'),
                        behavior: HitTestBehavior.opaque,
                        onTap:
                            busy
                                ? null
                                : () => onHighlight(activeColor, option),
                        child: Center(
                          child: CustomPaint(
                            painter: _WeReadStyleSamplePainter(
                              option,
                              activeStyle == option
                                  ? Color(activeColor.argb)
                                  : fg.withValues(alpha: 0.7),
                            ),
                            child: SizedBox.square(
                              dimension: 22,
                              child: Center(
                                child: Text(
                                  'A',
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    fontSize: 15,
                                    height: 1,
                                    fontWeight:
                                        activeStyle == option
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Container(
                    width: 0.5,
                    height: 20,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    color: divider,
                  ),
                  for (final option in ReaderMarkColor.values)
                    Expanded(
                      child: Tooltip(
                        message: context.ui(option.label),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap:
                              busy
                                  ? null
                                  : () => onHighlight(option, activeStyle),
                          child: Center(
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: Color(option.argb),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                      option == activeColor
                                          ? Colors.white
                                          : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 344),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!arrowBelow) arrow,
          card,
          if (arrowBelow) arrow,
        ],
      ),
    );
  }
}

class _PopoverAction extends StatelessWidget {
  const _PopoverAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: color,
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

class _WeReadStyleSamplePainter extends CustomPainter {
  const _WeReadStyleSamplePainter(this.style, this.color);
  final ReaderMarkStyle style;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintReaderMark(canvas, Offset.zero & size, style, color);

  @override
  bool shouldRepaint(_WeReadStyleSamplePainter oldDelegate) =>
      style != oldDelegate.style || color != oldDelegate.color;
}

class _PopoverArrowPainter extends CustomPainter {
  const _PopoverArrowPainter({required this.color, required this.pointingDown});
  final Color color;
  final bool pointingDown;

  @override
  void paint(Canvas canvas, Size size) {
    final path =
        pointingDown
            ? (Path()
              ..moveTo(0, 0)
              ..lineTo(size.width, 0)
              ..lineTo(size.width / 2, size.height)
              ..close())
            : (Path()
              ..moveTo(size.width / 2, 0)
              ..lineTo(size.width, size.height)
              ..lineTo(0, size.height)
              ..close());
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PopoverArrowPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointingDown != pointingDown;
}

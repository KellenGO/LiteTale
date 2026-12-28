import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_images.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/theme/reader_paper_presets.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';
import 'package:wild/widgets/platform_controls.dart';

final _papers = [
  ...lightPaperPresets.where(
    (paper) => const {'warm_paper', 'sage', 'mist'}.contains(paper.id),
  ),
  ...darkPaperPresets.where(
    (paper) => const {'night_ink', 'charcoal'}.contains(paper.id),
  ),
];

class ReaderQuoteCardPage extends StatefulWidget {
  ReaderQuoteCardPage({
    super.key,
    required this.bookTitle,
    required this.excerpt,
    required this.mark,
  }) : assert(!mark.encodedQuote);

  final String bookTitle, excerpt;
  final ReaderMark mark;

  @override
  State<ReaderQuoteCardPage> createState() => _ReaderQuoteCardPageState();
}

class _ReaderQuoteCardPageState extends State<ReaderQuoteCardPage> {
  ReaderPaperPreset? _paper;
  bool _includeNote = false;
  bool _saving = false;
  int _page = 0;
  late _QuoteLayout _layout;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_paper != null) return;
    final dark = Theme.of(context).brightness == Brightness.dark;
    _paper = _papers.firstWhere((paper) => paper.dark == dark);
    _layout = _createLayout();
  }

  _QuoteLayout _createLayout() => _QuoteLayout(
    widget.excerpt,
    _includeNote ? widget.mark.note.trim() : '',
    _paper!.text,
  );

  void _selectPaper(ReaderPaperPreset paper) {
    if (paper == _paper) return;
    setState(() {
      _paper = paper;
      _layout.dispose();
      _layout = _createLayout();
    });
  }

  @override
  void dispose() {
    _layout.dispose();
    super.dispose();
  }

  void _toggleNote(bool include) {
    setState(() {
      _includeNote = include;
      _layout.dispose();
      _layout = _createLayout();
      _page = 0;
    });
  }

  Future<void> _save(_QuotePainter painter, bool export) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final image = await painter.png();
      if (!mounted) return;
      final result = await ReaderImageExporter.save(
        image,
        export: export,
        name: 'LiteTale_quote',
      );
      if (!mounted || result == ReaderImageSaveResult.cancelled) return;
      _notice(
        result == ReaderImageSaveResult.saved
            ? context.ui('已保存到相册')
            : context.ui('已导出图片'),
      );
    } catch (_) {
      if (mounted) {
        _notice(export ? context.ui('导出失败，请重试') : context.ui('保存失败，请重试'));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notice(String text) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final paper = _paper!;
    final mark = widget.mark;
    final count = _layout.pages.length;
    final painter = _QuotePainter(
      layout: _layout,
      page: _page,
      paper: paper,
      book: widget.bookTitle.trim(),
      chapter: mark.location.title.trim(),
      date: mark.createdAt,
      accent: Color(mark.color?.argb ?? ReaderMarkColor.yellow.argb),
    );
    return IosTopBarScaffold(
      appBar: settingsAppBar(context, context.ui('摘录卡片')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 490),
          child: LeftAlignedScrollView(
            topInset: 12,
            child: Column(
              children: [
                Semantics(
                  label: [
                    widget.excerpt,
                    if (_includeNote) mark.note,
                    widget.bookTitle,
                    mark.location.title,
                  ].join('\n'),
                  image: true,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: AspectRatio(
                      aspectRatio: _QuotePainter.size.aspectRatio,
                      child: CustomPaint(
                        key: const ValueKey('quote-preview'),
                        painter: painter,
                      ),
                    ),
                  ),
                ),
                if (count > 1)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIconButton(
                        key: const ValueKey('quote-prev'),
                        tooltip: context.ui('上一张'),
                        icon: Icon(
                          usesAppleGlass
                              ? CupertinoIcons.chevron_left
                              : Icons.chevron_left_rounded,
                        ),
                        onPressed:
                            _saving || _page == 0
                                ? null
                                : () => setState(() => _page--),
                      ),
                      Text(
                        '${_page + 1} / $count',
                        style: theme.textTheme.labelLarge,
                      ),
                      AppIconButton(
                        key: const ValueKey('quote-next'),
                        tooltip: context.ui('下一张'),
                        icon: Icon(
                          usesAppleGlass
                              ? CupertinoIcons.chevron_right
                              : Icons.chevron_right_rounded,
                        ),
                        onPressed:
                            _saving || _page + 1 >= count
                                ? null
                                : () => setState(() => _page++),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 4,
                  children: [
                    for (final candidate in _papers)
                      Semantics(
                        selected: candidate == paper,
                        button: true,
                        label: context.ui(candidate.label),
                        child: Tooltip(
                          excludeFromSemantics: true,
                          message: context.ui(candidate.label),
                          child: InkResponse(
                            key: ValueKey('quote-paper-${candidate.id}'),
                            onTap:
                                _saving ? null : () => _selectPaper(candidate),
                            child: SizedBox.square(
                              dimension: 48,
                              child: Center(
                                child: Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: candidate.background,
                                    border: Border.all(
                                      color:
                                          candidate == paper
                                              ? theme.colorScheme.primary
                                              : theme
                                                  .colorScheme
                                                  .outlineVariant,
                                      width: candidate == paper ? 2 : 1,
                                    ),
                                  ),
                                  child:
                                      candidate == paper
                                          ? Icon(
                                            Icons.check_rounded,
                                            color: candidate.text,
                                            size: 20,
                                          )
                                          : null,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                if (mark.note.trim().isNotEmpty)
                  AppSwitchListTile(
                    key: const ValueKey('quote-note'),
                    value: _includeNote,
                    onChanged: _saving ? null : _toggleNote,
                    title: Text(context.ui('附上笔记')),
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    AppButton.outlined(
                      key: const ValueKey('quote-export'),
                      style:
                          usesAppleGlass
                              ? OutlinedButton.styleFrom(
                                backgroundColor:
                                    theme.colorScheme.surfaceContainerHigh,
                                foregroundColor: theme.colorScheme.primary,
                              )
                              : null,
                      onPressed: _saving ? null : () => _save(painter, true),
                      child: Text(context.ui('保存到文件')),
                    ),
                    AppButton.filled(
                      key: const ValueKey('quote-save'),
                      onPressed: _saving ? null : () => _save(painter, false),
                      child: Text(context.ui('保存到相册')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Lay out the paragraph once. Page boundaries follow actual shaped lines,
// including fallback fonts, emoji, and mixed scripts.
class _QuoteLayout {
  _QuoteLayout(String quote, String note, Color ink) {
    body = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'LXGWNeoZhiSongPlus',
          fontSize: quote.length > 140 ? 18 : 21,
          height: 1.65,
          color: ink,
        ),
        text: quote,
        children: [
          if (note.isNotEmpty)
            TextSpan(
              text: '\n— ${note.replaceAll(RegExp(r'\n{3,}'), '\n\n')}',
              style: TextStyle(
                fontSize: 16,
                height: 1.6,
                color: ink.withValues(alpha: .78),
              ),
            ),
        ],
      ),
    )..layout(maxWidth: 296);
    final lines = body.computeLineMetrics();
    double start = 0;
    for (final line in lines) {
      // Use absolute positions so rounded line heights cannot accumulate
      // into a clipped final line on a long excerpt.
      final top = line.baseline - line.ascent;
      if (top > start && line.baseline + line.descent - start > 282) {
        pages.add((start: start, end: top));
        start = top;
      }
    }
    pages.add((start: start, end: body.height));
  }
  late final TextPainter body;
  final pages = <({double start, double end})>[];
  void dispose() => body.dispose();
}

class _QuotePainter extends CustomPainter {
  const _QuotePainter({
    required this.layout,
    required this.page,
    required this.paper,
    required this.book,
    required this.chapter,
    required this.date,
    required this.accent,
  });
  static const size = Size(360, 480);
  final _QuoteLayout layout;
  final int page;
  final ReaderPaperPreset paper;
  final String book, chapter;
  final DateTime date;
  final Color accent;

  @override
  void paint(Canvas canvas, Size viewport) {
    canvas.save();
    canvas.scale(viewport.width / size.width, viewport.height / size.height);
    final ink = paper.text;
    final muted = ink.withValues(alpha: .68);
    canvas.drawRect(Offset.zero & size, Paint()..color = paper.background);
    void label(
      String value,
      double y,
      double fontSize,
      Color color, {
      bool bold = false,
      bool right = false,
      double width = 296,
    }) {
      final painter = TextPainter(
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
        text: TextSpan(
          text: value.replaceAll(RegExp(r'\s+'), ' '),
          style: TextStyle(
            fontFamily: 'LXGWNeoZhiSongPlus',
            color: color,
            fontSize: fontSize,
            fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
            letterSpacing: .45,
          ),
        ),
      )..layout(maxWidth: width);
      painter.paint(canvas, Offset(right ? 328 - painter.width : 32, y));
      painter.dispose();
    }

    String pad(int n) => n.toString().padLeft(2, '0');
    label(
      '${date.year}   /   ${pad(date.month)}   /   ${pad(date.day)}',
      29,
      11,
      muted,
    );
    final ribbon =
        Path()
          ..moveTo(302, 0)
          ..lineTo(328, 0)
          ..lineTo(328, 55)
          ..lineTo(315, 46)
          ..lineTo(302, 55)
          ..close();
    canvas.drawPath(ribbon, Paint()..color = accent);
    final range = layout.pages[page];
    final height = range.end - range.start;
    final y = 90 + (282 - height) * .46;
    final quote =
        Path()
          ..moveTo(12, 0)
          ..quadraticBezierTo(0, 5, 0, 15)
          ..cubicTo(0, 24, 13, 24, 13, 16)
          ..quadraticBezierTo(13, 11, 6, 10)
          ..quadraticBezierTo(7, 6, 14, 2)
          ..close();
    final tint = Paint()..color = Color.lerp(ink, accent, .65)!;
    canvas.drawPath(quote.shift(Offset(32, y - 34)), tint);
    canvas.drawPath(quote.shift(Offset(49, y - 34)), tint);
    final bounds = Rect.fromLTWH(32, y, 296, height);
    canvas.save();
    canvas.clipRect(bounds);
    layout.body.paint(canvas, Offset(32, y - range.start));
    canvas.restore();
    canvas.drawLine(
      const Offset(32, 390),
      const Offset(328, 390),
      Paint()
        ..color = ink.withValues(alpha: .22)
        ..strokeWidth = .7,
    );
    label(book.isEmpty ? chapter : book, 406, 15, ink, bold: true);
    if (book.isNotEmpty) label(chapter, 435, 12, muted, width: 205);
    final index =
        layout.pages.length > 1
            ? '${page + 1}/${layout.pages.length}'
            : 'LiteTale';
    label(index, 435, 12, muted, right: true);
    canvas.restore();
  }

  Future<ReaderImageData> png() async {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), size * 3);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(1080, 1440);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('PNG encoding failed');
        return ReaderImageData(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  bool shouldRepaint(_QuotePainter old) =>
      layout != old.layout ||
      page != old.page ||
      paper != old.paper ||
      book != old.book ||
      chapter != old.chapter ||
      date != old.date ||
      accent != old.accent;
}

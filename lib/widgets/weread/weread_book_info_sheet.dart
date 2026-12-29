import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/cached_image.dart';

/// Opens an offline WeRead-style book overview sheet displaying cover, author,
/// source, reading progress, cumulative local reading time, note/bookmark
/// counts, tags, and synopsis.
Future<void> showWeReadBookInfoSheet(
  BuildContext context, {
  required NovelInfo novelInfo,
  required SourceId source,
  required WeReadBookProgress bookProgress,
  required WeReadChromePalette palette,
  String? readingTimeText,
  int noteCount = 0,
  int bookmarkCount = 0,
  bool showAddToShelf = false,
  Future<void> Function()? onAddToShelf,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => _WeReadBookInfoSheet(
          novelInfo: novelInfo,
          source: source,
          bookProgress: bookProgress,
          palette: palette,
          readingTimeText: readingTimeText,
          noteCount: noteCount,
          bookmarkCount: bookmarkCount,
          showAddToShelf: showAddToShelf,
          onAddToShelf: onAddToShelf,
        ),
  );
}

class _WeReadBookInfoSheet extends StatefulWidget {
  const _WeReadBookInfoSheet({
    required this.novelInfo,
    required this.source,
    required this.bookProgress,
    required this.palette,
    this.readingTimeText,
    this.noteCount = 0,
    this.bookmarkCount = 0,
    this.showAddToShelf = false,
    this.onAddToShelf,
  });

  final NovelInfo novelInfo;
  final SourceId source;
  final WeReadBookProgress bookProgress;
  final WeReadChromePalette palette;
  final String? readingTimeText;
  final int noteCount;
  final int bookmarkCount;
  final bool showAddToShelf;
  final Future<void> Function()? onAddToShelf;

  @override
  State<_WeReadBookInfoSheet> createState() => _WeReadBookInfoSheetState();
}

class _WeReadBookInfoSheetState extends State<_WeReadBookInfoSheet> {
  bool _addedToShelf = false;
  bool _addingShelf = false;

  Future<void> _handleAddToShelf() async {
    final callback = widget.onAddToShelf;
    if (callback == null || _addedToShelf || _addingShelf) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failText = context.ui('加入书架失败');
    setState(() => _addingShelf = true);
    try {
      await callback();
      if (mounted) setState(() => _addedToShelf = true);
    } catch (_) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(failText),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
    } finally {
      if (mounted) setState(() => _addingShelf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final info = widget.novelInfo;
    final synopsis = info.introduce.trim();
    final timeLabel =
        widget.readingTimeText != null && widget.readingTimeText!.isNotEmpty
            ? widget.readingTimeText!
            : context.ui('暂无记录');

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
        ),
        child: Material(
          color: palette.chromeBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(top: 10, bottom: 12),
                    decoration: BoxDecoration(
                      color: palette.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: SizedBox(
                                width: 64,
                                height: 88,
                                child:
                                    info.imgUrl.isNotEmpty
                                        ? Image(
                                          image: CachedImageProvider(
                                            info.imgUrl,
                                            source: widget.source,
                                          ),
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (_, _, _) => _InfoCoverFallback(
                                                palette: palette,
                                              ),
                                        )
                                        : _InfoCoverFallback(palette: palette),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    info.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      height: 1.28,
                                      color: palette.ink,
                                    ),
                                  ),
                                  if (info.author.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      info.author,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        color: palette.secondaryInk,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _MetaPill(
                                        label: widget.source.label,
                                        palette: palette,
                                        accent: true,
                                      ),
                                      if (info.status.trim().isNotEmpty)
                                        _MetaPill(
                                          label: info.status.trim(),
                                          palette: palette,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _StatColumn(
                                  title: context.ui('阅读进度'),
                                  value: widget.bookProgress.bookPercentText,
                                  subtitle:
                                      '共 ${widget.bookProgress.totalChapters} 章',
                                  palette: palette,
                                ),
                              ),
                              _StatDivider(color: palette.divider),
                              Expanded(
                                child: _StatColumn(
                                  title: context.ui('累计阅读'),
                                  value: timeLabel,
                                  subtitle: context.ui('本地统计'),
                                  palette: palette,
                                ),
                              ),
                              _StatDivider(color: palette.divider),
                              Expanded(
                                child: _StatColumn(
                                  title: context.ui('我的笔记'),
                                  value:
                                      '${widget.noteCount} / ${widget.bookmarkCount}',
                                  subtitle: context.ui('划线 · 书签'),
                                  palette: palette,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (info.tags.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final tag in info.tags.take(10))
                                if (tag.trim().isNotEmpty)
                                  _MetaPill(
                                    label: tag.trim(),
                                    palette: palette,
                                  ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          context.ui('简介'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          synopsis.isNotEmpty ? synopsis : context.ui('暂无简介'),
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.62,
                            color:
                                synopsis.isNotEmpty
                                    ? palette.ink.withValues(alpha: 0.86)
                                    : palette.secondaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
                  child: Row(
                    children: [
                      if (widget.showAddToShelf &&
                          widget.onAddToShelf != null) ...[
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey('weread-book-info-add-shelf'),
                            onPressed:
                                (_addedToShelf || _addingShelf)
                                    ? null
                                    : _handleAddToShelf,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.accent,
                              disabledForegroundColor: palette.secondaryInk,
                              side: BorderSide(
                                color:
                                    _addedToShelf
                                        ? palette.divider
                                        : palette.accent.withValues(
                                          alpha: 0.55,
                                        ),
                              ),
                              minimumSize: const Size(0, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(22),
                              ),
                            ),
                            child: Text(
                              context.ui(_addedToShelf ? '已在书架' : '加入书架'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.25),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: FilledButton(
                          key: const ValueKey('weread-book-info-continue'),
                          onPressed: () => Navigator.of(context).pop(),
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          child: Text(
                            context.ui('继续阅读'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textScaler: MediaQuery.textScalerOf(
                              context,
                            ).clamp(maxScaleFactor: 1.25),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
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

class _InfoCoverFallback extends StatelessWidget {
  const _InfoCoverFallback({required this.palette});
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.surface,
      child: Center(
        child: Icon(
          CupertinoIcons.book,
          size: 24,
          color: palette.secondaryInk,
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.palette,
    this.accent = false,
  });

  final String label;
  final WeReadChromePalette palette;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: accent ? palette.activeChipBg : palette.chipBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: accent ? FontWeight.w500 : FontWeight.w400,
          color: accent ? palette.accent : palette.secondaryInk,
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.palette,
  });

  final String title;
  final String value;
  final String subtitle;
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.2),
            style: TextStyle(fontSize: 11, color: palette.secondaryInk),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.2),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: palette.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: 1.15),
            style: TextStyle(fontSize: 10.5, color: palette.secondaryInk),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 0.6, height: 34, color: color);
  }
}

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_search.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' show readCachedReaderChapterText;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// Opens WeRead's offline in-book search sheet. Scans local EPUB chapters in
/// full, or the current + already-cached chapters for online sources (never
/// makes a network request).
Future<WeReadSearchMatch?> showWeReadSearchSheet(
  BuildContext context, {
  required List<Volume> volumes,
  required SourceId source,
  required WeReadChromePalette palette,
  String? currentAid,
  String? currentCid,
  String? currentChapterText,
  String initialQuery = '',
  OfflineChapterTextLoader? loadChapterText,
}) {
  return showModalBottomSheet<WeReadSearchMatch>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => _WeReadSearchSheet(
          volumes: volumes,
          source: source,
          palette: palette,
          currentAid: currentAid,
          currentCid: currentCid,
          currentChapterText: currentChapterText,
          initialQuery: initialQuery,
          loadChapterText: loadChapterText ?? readCachedReaderChapterText,
        ),
  );
}

class _WeReadSearchSheet extends StatefulWidget {
  const _WeReadSearchSheet({
    required this.volumes,
    required this.source,
    required this.palette,
    required this.loadChapterText,
    this.currentAid,
    this.currentCid,
    this.currentChapterText,
    this.initialQuery = '',
  });

  final List<Volume> volumes;
  final SourceId source;
  final WeReadChromePalette palette;
  final OfflineChapterTextLoader loadChapterText;
  final String? currentAid;
  final String? currentCid;
  final String? currentChapterText;
  final String initialQuery;

  @override
  State<_WeReadSearchSheet> createState() => _WeReadSearchSheetState();
}

class _WeReadSearchSheetState extends State<_WeReadSearchSheet> {
  late final _controller = TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  StreamSubscription<WeReadSearchProgress>? _subscription;
  int _generation = 0;
  WeReadSearchProgress? _progress;
  String _activeQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startSearch(widget.initialQuery);
      });
    }
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    _subscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _generation++;
      _subscription?.cancel();
      setState(() {
        _activeQuery = '';
        _progress = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) _startSearch(value);
    });
  }

  void _startSearch(String query) {
    _debounce?.cancel();
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final gen = ++_generation;
    _subscription?.cancel();
    setState(() {
      _activeQuery = trimmed;
      _progress = WeReadSearchProgress(
        matches: const [],
        scannedCount: 0,
        availableCount: 0,
        totalCount: widget.volumes.fold(0, (s, v) => s + v.chapters.length),
        done: false,
      );
    });
    _subscription = searchBookOffline(
      volumes: widget.volumes,
      query: trimmed,
      loadChapterText: widget.loadChapterText,
      currentAid: widget.currentAid,
      currentCid: widget.currentCid,
      currentChapterText: widget.currentChapterText,
      isCancelled: () => !mounted || gen != _generation,
    ).listen((progress) {
      if (!mounted || gen != _generation) return;
      setState(() => _progress = progress);
    });
  }

  String _scopeText() {
    final progress = _progress;
    final local = widget.source == SourceId.localEpub;
    if (progress == null) {
      return local
          ? '搜索本地全书内容'
          : '离线搜索当前章节与已缓存章节';
    }
    if (!progress.done) {
      return '正在搜索 ${progress.scannedCount}/${progress.totalCount} 章…';
    }
    if (local) {
      return '已搜索本地全书 ${progress.availableCount} 章 · 找到 ${progress.matches.length} 处';
    }
    return '已搜索当前与已缓存 ${progress.availableCount}/${progress.totalCount} 章 · 找到 ${progress.matches.length} 处';
  }

  TextSpan _highlightedSnippet(WeReadSearchMatch match, WeReadChromePalette palette) {
    final snippet = match.snippet;
    final start = match.snippetMatchStart.clamp(0, snippet.length);
    final end = (start + match.snippetMatchLength).clamp(start, snippet.length);
    return TextSpan(
      style: TextStyle(fontSize: 13, height: 1.45, color: palette.ink),
      children: [
        if (start > 0) TextSpan(text: snippet.substring(0, start)),
        TextSpan(
          text: snippet.substring(start, end),
          style: TextStyle(
            color: palette.accent,
            fontWeight: FontWeight.w600,
            backgroundColor: palette.accent.withValues(alpha: 0.14),
          ),
        ),
        if (end < snippet.length) TextSpan(text: snippet.substring(end)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final progress = _progress;
    final insetBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: FractionallySizedBox(
          heightFactor: 0.84,
          child: Material(
        color: palette.chromeBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(bottom: insetBottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Grab handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  decoration: BoxDecoration(
                    color: palette.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Search bar row
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(19),
                        ),
                        child: TextField(
                          key: const ValueKey('weread-search-input'),
                          controller: _controller,
                          autofocus: widget.initialQuery.isEmpty,
                          textInputAction: TextInputAction.search,
                          onChanged: _onQueryChanged,
                          onSubmitted: _startSearch,
                          style: TextStyle(fontSize: 14, color: palette.ink),
                          decoration: InputDecoration(
                            hintText: context.ui('搜索本书正文'),
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: palette.secondaryInk,
                            ),
                            prefixIcon: Icon(
                              CupertinoIcons.search,
                              size: 17,
                              color: palette.secondaryInk,
                            ),
                            suffixIcon:
                                _controller.text.isNotEmpty
                                    ? GestureDetector(
                                      onTap: () {
                                        _controller.clear();
                                        _onQueryChanged('');
                                      },
                                      child: Icon(
                                        CupertinoIcons.xmark_circle_fill,
                                        size: 17,
                                        color: palette.secondaryInk,
                                      ),
                                    )
                                    : null,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 9,
                            ),
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.ink,
                        minimumSize: const Size(48, 38),
                      ),
                      child: Text(context.ui('取消')),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _scopeText(),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.secondaryInk,
                        ),
                      ),
                    ),
                    if (progress != null && !progress.done)
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.accent,
                        ),
                      ),
                  ],
                ),
              ),
              Divider(height: 0.5, thickness: 0.5, color: palette.divider),
              Expanded(
                child:
                    _activeQuery.isEmpty
                        ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                CupertinoIcons.search,
                                size: 36,
                                color: palette.secondaryInk.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                context.ui('输入关键词搜索本书'),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: palette.secondaryInk,
                                ),
                              ),
                            ],
                          ),
                        )
                        : progress != null &&
                            progress.done &&
                            progress.matches.isEmpty
                        ? Center(
                          child: Text(
                            context.ui('未在可用章节中找到匹配内容'),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: palette.secondaryInk,
                            ),
                          ),
                        )
                        : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          itemCount: progress?.matches.length ?? 0,
                          separatorBuilder: (_, _) => Divider(
                            height: 0.5,
                            thickness: 0.5,
                            color: palette.divider,
                          ),
                          itemBuilder: (context, index) {
                            final match = progress!.matches[index];
                            return InkWell(
                              key: ValueKey('weread-search-hit-$index'),
                              onTap: () => Navigator.of(context).pop(match),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      match.chapterTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: palette.secondaryInk,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    RichText(
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      text: _highlightedSnippet(match, palette),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }
}

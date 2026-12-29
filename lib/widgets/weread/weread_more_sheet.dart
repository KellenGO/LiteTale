import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/cached_image.dart';
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';

/// Opens WeRead's "更多" offline settings & quick-action bottom sheet.
Future<void> showWeReadMoreSheet(
  BuildContext context, {
  required NovelInfo novelInfo,
  required SourceId source,
  required WeReadChromePalette palette,
  required WeReadBookProgress bookProgress,
  required WeReadReaderSettings Function() readSettings,
  required ValueChanged<
    WeReadReaderSettings Function(WeReadReaderSettings current)
  >
  onUpdateSettings,
  required SettingsPreferences Function() readPreferences,
  required ValueChanged<
    SettingsPreferences Function(SettingsPreferences current)
  >
  onUpdatePreferences,
  required ReaderPageEffect Function() readPageEffect,
  required ValueChanged<ReaderPageEffect> onSetPageEffect,
  required VoidCallback onStartAutoRead,
  VoidCallback? onStartSpeech,
  VoidCallback? onDownloadOrReload,
  String? downloadOrReloadLabel,
  required VoidCallback onExportNotes,
  required Future<void> Function() onResetTypography,
  required Future<void> Function() onLayoutChanged,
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
        (_) => _WeReadMoreSheet(
          novelInfo: novelInfo,
          source: source,
          palette: palette,
          bookProgress: bookProgress,
          readSettings: readSettings,
          onUpdateSettings: onUpdateSettings,
          readPreferences: readPreferences,
          onUpdatePreferences: onUpdatePreferences,
          readPageEffect: readPageEffect,
          onSetPageEffect: onSetPageEffect,
          onStartAutoRead: onStartAutoRead,
          onStartSpeech: onStartSpeech,
          onDownloadOrReload: onDownloadOrReload,
          downloadOrReloadLabel: downloadOrReloadLabel,
          onExportNotes: onExportNotes,
          onResetTypography: onResetTypography,
          onLayoutChanged: onLayoutChanged,
          readingTimeText: readingTimeText,
          noteCount: noteCount,
          bookmarkCount: bookmarkCount,
          showAddToShelf: showAddToShelf,
          onAddToShelf: onAddToShelf,
        ),
  );
}

class _WeReadMoreSheet extends StatefulWidget {
  const _WeReadMoreSheet({
    required this.novelInfo,
    required this.source,
    required this.palette,
    required this.bookProgress,
    required this.readSettings,
    required this.onUpdateSettings,
    required this.readPreferences,
    required this.onUpdatePreferences,
    required this.readPageEffect,
    required this.onSetPageEffect,
    required this.onStartAutoRead,
    required this.onExportNotes,
    required this.onResetTypography,
    required this.onLayoutChanged,
    this.onStartSpeech,
    this.onDownloadOrReload,
    this.downloadOrReloadLabel,
    this.readingTimeText,
    this.noteCount = 0,
    this.bookmarkCount = 0,
    this.showAddToShelf = false,
    this.onAddToShelf,
  });

  final NovelInfo novelInfo;
  final SourceId source;
  final WeReadChromePalette palette;
  final WeReadBookProgress bookProgress;
  final WeReadReaderSettings Function() readSettings;
  final ValueChanged<
    WeReadReaderSettings Function(WeReadReaderSettings current)
  >
  onUpdateSettings;
  final SettingsPreferences Function() readPreferences;
  final ValueChanged<
    SettingsPreferences Function(SettingsPreferences current)
  >
  onUpdatePreferences;
  final ReaderPageEffect Function() readPageEffect;
  final ValueChanged<ReaderPageEffect> onSetPageEffect;
  final VoidCallback onStartAutoRead;
  final VoidCallback? onStartSpeech;
  final VoidCallback? onDownloadOrReload;
  final String? downloadOrReloadLabel;
  final VoidCallback onExportNotes;
  final Future<void> Function() onResetTypography;
  final Future<void> Function() onLayoutChanged;
  final String? readingTimeText;
  final int noteCount;
  final int bookmarkCount;
  final bool showAddToShelf;
  final Future<void> Function()? onAddToShelf;

  @override
  State<_WeReadMoreSheet> createState() => _WeReadMoreSheetState();
}

class _WeReadMoreSheetState extends State<_WeReadMoreSheet> {
  late WeReadReaderSettings _settings = widget.readSettings();
  late SettingsPreferences _prefs = widget.readPreferences();
  late ReaderPageEffect _effect = widget.readPageEffect();
  bool _resetDone = false;
  Timer? _resetTimer;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _updateWeRead(
    WeReadReaderSettings Function(WeReadReaderSettings current) change, {
    bool relayout = false,
  }) {
    setState(() => _settings = change(_settings));
    widget.onUpdateSettings(change);
    if (relayout) widget.onLayoutChanged();
  }

  void _updatePrefs(
    SettingsPreferences Function(SettingsPreferences current) change,
  ) {
    setState(() => _prefs = change(_prefs));
    widget.onUpdatePreferences(change);
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final thirdLabel =
        widget.downloadOrReloadLabel ??
        (widget.source == SourceId.localEpub
            ? '本地书籍'
            : widget.source == SourceId.wenku8
            ? '离线下载'
            : '刷新本章');
    final thirdIcon =
        widget.source == SourceId.localEpub
            ? CupertinoIcons.doc_text
            : widget.source == SourceId.wenku8
            ? CupertinoIcons.arrow_down_circle
            : CupertinoIcons.refresh;

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Material(
        color: palette.chromeBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: palette.divider,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Book header card
                Material(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const ValueKey('weread-more-book-card'),
                    onTap:
                        () => showWeReadBookInfoSheet(
                          context,
                          novelInfo: widget.novelInfo,
                          source: widget.source,
                          bookProgress: widget.bookProgress,
                          palette: palette,
                          readingTimeText: widget.readingTimeText,
                          noteCount: widget.noteCount,
                          bookmarkCount: widget.bookmarkCount,
                          showAddToShelf: widget.showAddToShelf,
                          onAddToShelf: widget.onAddToShelf,
                        ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          width: 42,
                          height: 56,
                          child:
                              widget.novelInfo.imgUrl.isNotEmpty
                                  ? Image(
                                    image: CachedImageProvider(
                                      widget.novelInfo.imgUrl,
                                      source: widget.source,
                                    ),
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (_, _, _) => ColoredBox(
                                          color: palette.chipBg,
                                          child: Icon(
                                            CupertinoIcons.book,
                                            color: palette.secondaryInk,
                                            size: 20,
                                          ),
                                        ),
                                  )
                                  : ColoredBox(
                                    color: palette.chipBg,
                                    child: Icon(
                                      CupertinoIcons.book,
                                      color: palette.secondaryInk,
                                      size: 20,
                                    ),
                                  ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.novelInfo.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              [
                                if (widget.novelInfo.author.isNotEmpty)
                                  widget.novelInfo.author,
                                widget.source.label,
                              ].join(' · '),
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
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 16,
                        color: palette.secondaryInk.withValues(alpha: 0.72),
                      ),
                    ],
                  ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // 4-column action grid
                Row(
                  children: [
                    _QuickGridAction(
                      key: const ValueKey('weread-more-auto-read'),
                      icon: CupertinoIcons.book,
                      label: context.ui('开启自动翻页'),
                      palette: palette,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onStartAutoRead();
                      },
                    ),
                    _QuickGridAction(
                      key: const ValueKey('weread-more-speech'),
                      icon: CupertinoIcons.headphones,
                      label: context.ui('听书朗读'),
                      palette: palette,
                      enabled: widget.onStartSpeech != null,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onStartSpeech?.call();
                      },
                    ),
                    _QuickGridAction(
                      key: const ValueKey('weread-more-download'),
                      icon: thirdIcon,
                      label: context.ui(thirdLabel),
                      palette: palette,
                      enabled: widget.onDownloadOrReload != null,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onDownloadOrReload?.call();
                      },
                    ),
                    _QuickGridAction(
                      key: const ValueKey('weread-more-export'),
                      icon: CupertinoIcons.doc_on_doc,
                      label: context.ui('导出笔记'),
                      palette: palette,
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onExportNotes();
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    context.ui('更多阅读设置'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: palette.secondaryInk,
                    ),
                  ),
                ),

                Container(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      _ToggleRow(
                        key: const ValueKey('weread-toggle-left-next'),
                        title: context.ui('点击左侧翻下一页'),
                        value: _settings.leftTapNextPage,
                        palette: palette,
                        onChanged:
                            (v) => _updateWeRead(
                              (c) => c.copyWith(leftTapNextPage: v),
                            ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('点击屏幕翻页'),
                        value: _prefs.tapToTurn,
                        palette: palette,
                        onChanged:
                            (v) => _updatePrefs((p) => p.copyWith(tapToTurn: v)),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('翻页自动切章'),
                        value: _prefs.boundaryChapters,
                        palette: palette,
                        onChanged:
                            (v) => _updatePrefs(
                              (p) => p.copyWith(boundaryChapters: v),
                            ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('显示页眉章节名'),
                        value: _settings.showHeader,
                        palette: palette,
                        onChanged:
                            (v) => _updateWeRead(
                              (c) => c.copyWith(showHeader: v),
                              relayout: true,
                            ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('显示页脚时间与电量'),
                        value: _settings.showBatteryAndTime && _prefs.showReaderFooter,
                        palette: palette,
                        onChanged: (v) {
                          // Older settings can show progress without the clock.
                          if (v && !_settings.showBatteryAndTime) {
                            _updateWeRead(
                              (c) => c.copyWith(showBatteryAndTime: true),
                            );
                          }
                          _updatePrefs((p) => p.copyWith(showReaderFooter: v));
                        },
                      ),
                      _divider(palette),
                      InkWell(
                        key: const ValueKey('weread-progress-format'),
                        onTap:
                            () => _updateWeRead(
                              (c) => c.copyWith(
                                progressDisplay: c.progressDisplay.next,
                              ),
                            ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.ui('页脚进度格式'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: palette.ink,
                                  ),
                                ),
                              ),
                              Text(
                                context.ui(_settings.progressDisplay.label),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: palette.secondaryInk,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                CupertinoIcons.chevron_right,
                                size: 14,
                                color: palette.secondaryInk,
                              ),
                            ],
                          ),
                        ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('下拉页面添加书签'),
                        value: _settings.pullDownBookmark,
                        palette: palette,
                        onChanged:
                            (v) => _updateWeRead(
                              (c) => c.copyWith(pullDownBookmark: v),
                            ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('阅读时屏幕常亮'),
                        value: _settings.keepScreenOn,
                        palette: palette,
                        onChanged:
                            (v) => _updateWeRead(
                              (c) => c.copyWith(keepScreenOn: v),
                            ),
                      ),
                      _divider(palette),
                      _ToggleRow(
                        title: context.ui('翻页无动画'),
                        value: _effect == ReaderPageEffect.none,
                        palette: palette,
                        onChanged: (v) {
                          final next =
                              v
                                  ? ReaderPageEffect.none
                                  : ReaderPageEffect.slide;
                          setState(() => _effect = next);
                          widget.onSetPageEffect(next);
                        },
                      ),
                      _divider(palette),
                      InkWell(
                        key: const ValueKey('weread-reset-typography'),
                        onTap: () async {
                          await widget.onResetTypography();
                          if (!mounted) return;
                          _resetTimer?.cancel();
                          setState(() => _resetDone = true);
                          _resetTimer = Timer(
                            const Duration(milliseconds: 1600),
                            () {
                              if (mounted) setState(() => _resetDone = false);
                            },
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Text(
                                context.ui(
                                  _resetDone ? '已恢复默认排版' : '恢复默认排版',
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: palette.accent,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              if (_resetDone) ...[
                                const SizedBox(width: 6),
                                Icon(
                                  CupertinoIcons.checkmark_circle_fill,
                                  size: 16,
                                  color: palette.accent,
                                ),
                              ],
                            ],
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
    ),
  );
  }

  Widget _divider(WeReadChromePalette palette) => Padding(
    padding: const EdgeInsets.only(left: 14),
    child: Divider(height: 0.5, thickness: 0.5, color: palette.divider),
  );
}

class _QuickGridAction extends StatelessWidget {
  const _QuickGridAction({
    super.key,
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final WeReadChromePalette palette;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final fg =
        enabled ? palette.ink : palette.ink.withValues(alpha: 0.30);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: palette.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: palette.divider, width: 0.6),
                ),
                child: Icon(icon, size: 20, color: fg),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    super.key,
    required this.title,
    required this.value,
    required this.palette,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final WeReadChromePalette palette;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 5, 10, 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontSize: 14, color: palette.ink),
            ),
          ),
          Transform.scale(
            scale: 0.85,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: palette.accent,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

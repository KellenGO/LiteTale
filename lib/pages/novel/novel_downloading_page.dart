import 'package:wild/l10n/app_strings.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/settings/settings_widgets.dart' show settingsAppBar;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' as w8;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/book_cover_image.dart';

class NovelDownloadingPage extends StatefulWidget {
  final String novelId;
  final w8.ExistsDownload? existsDownload;
  final NovelInfo novelInfo;
  final List<Volume> volumes;
  final Future<void> Function(String aid, List<String> cidList)? onDownload;

  const NovelDownloadingPage({
    super.key,
    required this.novelId,
    required this.existsDownload,
    required this.novelInfo,
    required this.volumes,
    this.onDownload,
  });

  @override
  State<NovelDownloadingPage> createState() => _NovelDownloadingPageState();
}

class _NovelDownloadingPageState extends State<NovelDownloadingPage> {
  final Set<String> _selectedChapters = {};
  Set<String> _downloadedIds = const {};

  @override
  void initState() {
    super.initState();
    _rebuildDownloadedSet();
    if (widget.existsDownload != null) {
      for (final chapter in widget.existsDownload!.novelDownloadChapter) {
        if (chapter.downloadStatus == 0) {
          _selectedChapters.add(chapter.id);
        }
      }
    }
  }

  @override
  void didUpdateWidget(covariant NovelDownloadingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.existsDownload != widget.existsDownload) {
      _rebuildDownloadedSet();
    }
  }

  void _rebuildDownloadedSet() {
    final existing = widget.existsDownload;
    if (existing == null) {
      _downloadedIds = const {};
      return;
    }
    _downloadedIds = {
      for (final chapter in existing.novelDownloadChapter)
        if (chapter.downloadStatus != 0) chapter.id,
    };
  }

  bool _isChapterDownloaded(String cid) => _downloadedIds.contains(cid);

  List<String> _selectableChaptersIn(Volume volume) => [
    for (final chapter in volume.chapters)
      if (!_isChapterDownloaded(chapter.cid)) chapter.cid,
  ];

  List<String> get _allSelectableChapters => [
    for (final volume in widget.volumes) ..._selectableChaptersIn(volume),
  ];

  bool get _allSelected {
    final all = _allSelectableChapters;
    return all.isNotEmpty && all.every(_selectedChapters.contains);
  }

  void _toggleChapterSelection(String chapterId) {
    setState(() {
      if (_selectedChapters.contains(chapterId)) {
        _selectedChapters.remove(chapterId);
      } else {
        _selectedChapters.add(chapterId);
      }
    });
  }

  void _toggleVolumeSelection(Volume volume) {
    final selectable = _selectableChaptersIn(volume);
    if (selectable.isEmpty) return;
    setState(() {
      final allVolumeSelected = selectable.every(_selectedChapters.contains);
      if (allVolumeSelected) {
        _selectedChapters.removeAll(selectable);
      } else {
        _selectedChapters.addAll(selectable);
      }
    });
  }

  void _toggleSelectAll() {
    final all = _allSelectableChapters;
    setState(() {
      if (_allSelected) {
        _selectedChapters.clear();
      } else {
        _selectedChapters
          ..clear()
          ..addAll(all);
      }
    });
  }

  Future<void> _startDownload() async {
    if (_selectedChapters.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.ui('请选择要下载的章节'))));
      return;
    }

    try {
      final action = widget.onDownload;
      if (action != null) {
        await action(widget.novelId, _selectedChapters.toList());
      } else {
        await w8.downloadNovel(
          aid: widget.novelId,
          cidList: _selectedChapters.toList(),
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.ui('开始下载'))));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.uiField('下载失败', e))));
    }
  }

  Widget _selectAllButton(BuildContext context) {
    final allSelected = _allSelected;
    final button = AppIconButton(
      tooltip: allSelected ? context.ui('取消全选') : context.ui('全选未下载'),
      icon: Icon(
        allSelected
            ? (usesAppleGlass
                ? CupertinoIcons.checkmark_square_fill
                : Icons.check_box_rounded)
            : (usesAppleGlass
                ? CupertinoIcons.square
                : Icons.check_box_outline_blank_rounded),
      ),
      onPressed: _allSelectableChapters.isEmpty ? null : _toggleSelectAll,
    );
    if (!usesAppleGlass) return button;
    return SizedBox(
      width: 60,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 16),
        child: Center(child: SizedBox.square(dimension: 44, child: button)),
      ),
    );
  }

  Widget? _bottomBar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final countLabel = context.uiFormat('已选择 {0} 章', [_selectedChapters.length]);
    if (usesAppleGlass) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: IosGroupedCardSurface(
          color: colors.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IosAccentPillButton(
                  buttonKey: const ValueKey('download-start-button'),
                  label: context.ui('开始下载'),
                  icon: CupertinoIcons.arrow_down_to_line,
                  onPressed: _selectedChapters.isEmpty ? null : _startDownload,
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (usesMaterialYou) {
      return SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Material(
          color: materialRaisedSurface(colors),
          shape: StadiumBorder(
            side: BorderSide(color: materialTonalOutline(colors)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    countLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                AppButton.filledIcon(
                  key: const ValueKey('download-start-button'),
                  onPressed: _selectedChapters.isEmpty ? null : _startDownload,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(context.ui('开始下载')),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final body = Column(
      children: [
        IosSolidCard(
          margin: const EdgeInsets.all(16),
          clipBehavior: usesMaterialYou ? Clip.antiAlias : Clip.none,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BookCoverImage(
                  url: widget.novelInfo.imgUrl,
                  source: sourceOf(widget.novelId),
                  width: 80,
                  height: 120,
                  fit: BoxFit.cover,
                  borderRadius: BorderRadius.circular(
                    usesMaterialYou ? materialInnerRadius : 8,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.novelInfo.title,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.uiField('作者', widget.novelInfo.author),
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.uiField('状态', widget.novelInfo.status),
                        style: textTheme.bodyMedium,
                      ),
                      if (widget.existsDownload != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          context.uiFormat('已下载：{0}/{1}章', [
                            widget
                                .existsDownload!
                                .novelDownload
                                .downloadChapterCount,
                            widget
                                .existsDownload!
                                .novelDownload
                                .chooseChapterCount,
                          ]),
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: widget.volumes.length,
            itemBuilder: (context, volumeIndex) {
              final volume = widget.volumes[volumeIndex];
              final selectable = _selectableChaptersIn(volume);
              final selectedInVolume =
                  selectable.where(_selectedChapters.contains).length;
              final allInVolumeSelected =
                  selectable.isNotEmpty &&
                  selectedInVolume == selectable.length;
              return IosSolidCard(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                clipBehavior: usesMaterialYou ? Clip.antiAlias : Clip.none,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              volume.title,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (selectable.isNotEmpty) ...[
                            Text(
                              '$selectedInVolume/${selectable.length}',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.onSurfaceVariant,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            AppButton.text(
                              key: ValueKey(
                                'download-volume-toggle-${volume.id}',
                              ),
                              onPressed: () => _toggleVolumeSelection(volume),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                minimumSize: const Size(0, 32),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                allInVolumeSelected
                                    ? context.ui('取消本卷')
                                    : context.ui('全选本卷'),
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ] else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: ShapeDecoration(
                                color: colors.surfaceContainerHighest,
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                context.ui('已全部下载'),
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    ...volume.chapters.map((chapter) {
                      final isDownloaded = _isChapterDownloaded(chapter.cid);
                      final isSelected = _selectedChapters.contains(
                        chapter.cid,
                      );

                      return ListTile(
                        title: Text(chapter.title),
                        trailing:
                            isDownloaded
                                ? Icon(
                                  usesAppleGlass
                                      ? CupertinoIcons.check_mark_circled_solid
                                      : Icons.check_circle_rounded,
                                  color: colors.primary,
                                )
                                : AppCheckbox(
                                  value: isSelected,
                                  onChanged:
                                      (_) =>
                                          _toggleChapterSelection(chapter.cid),
                                ),
                        onTap:
                            isDownloaded
                                ? null
                                : () => _toggleChapterSelection(chapter.cid),
                      );
                    }),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );

    if (usesAppleGlass) {
      return IosTopBarScaffold(
        appBar: settingsAppBar(
          context,
          context.ui('选择下载章节'),
          actions: [_selectAllButton(context)],
        ),
        bottomNavigationBar: _bottomBar(context),
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(context.ui('选择下载章节')),
        actions: [
          _selectAllButton(context),
          AppIconButton(
            tooltip: context.ui('开始下载'),
            icon: const Icon(Icons.download_rounded),
            onPressed: _startDownload,
          ),
        ],
      ),
      bottomNavigationBar: _bottomBar(context),
      body: body,
    );
  }
}

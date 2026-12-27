import 'package:wild/l10n/app_strings.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/settings/settings_widgets.dart' show settingsAppBar;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart';
import 'package:wild/widgets/book_cover_image.dart';
import 'package:wild/pages/novel/novel_download_info_cubit.dart';
import 'package:wild/pages/novel/reader_route.dart';
import 'package:wild/services/reading_progress.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';

class NovelDownloadInfoPage extends StatelessWidget {
  final String novelId;
  final NovelDownloadInfoCubit? cubit;

  const NovelDownloadInfoPage({super.key, required this.novelId, this.cubit});

  Widget _deleteAction(BuildContext context) {
    return BlocBuilder<NovelDownloadInfoCubit, NovelDownloadInfoState>(
      builder: (context, state) {
        if (state is! NovelDownloadInfoLoaded) {
          return usesAppleGlass
              ? const SizedBox(width: 60)
              : const SizedBox.shrink();
        }
        final button = AppIconButton(
          tooltip: context.ui('删除下载'),
          icon: Icon(
            usesAppleGlass ? CupertinoIcons.trash : Icons.delete_outline_rounded,
          ),
          onPressed: () async {
            final confirmed = await showAdaptiveDialog<bool>(
              context: context,
              builder:
                  (dialogContext) => AlertDialog.adaptive(
                    title: Text(dialogContext.ui('确认删除')),
                    content: Text(dialogContext.ui('确定要删除这本小说的下载内容吗？')),
                    actions: [
                      AppButton.text(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: Text(dialogContext.ui('取消')),
                      ),
                      AppButton.text(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: Text(
                          dialogContext.ui('删除'),
                          style: TextStyle(
                            color: Theme.of(dialogContext).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
            );
            if (confirmed == true && context.mounted) {
              await context.read<NovelDownloadInfoCubit>().deleteDownload();
              if (context.mounted) {
                Navigator.pop(context);
              }
            }
          },
        );
        if (!usesAppleGlass) return button;
        return SizedBox(
          width: 60,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 16),
            child: Center(child: SizedBox.square(dimension: 44, child: button)),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = IosTopBarScaffold(
      appBar:
          usesAppleGlass
              ? settingsAppBar(
                context,
                context.ui('下载详情'),
                actions: [_deleteAction(context)],
              )
              : AppBar(
                title: Text(context.ui('下载详情')),
                actions: [_deleteAction(context)],
              ),
      body: BlocBuilder<NovelDownloadInfoCubit, NovelDownloadInfoState>(
        builder: (context, state) {
          if (state is NovelDownloadInfoLoading) {
            return const CenteredLoadingIndicator();
          }
          if (state is NovelDownloadInfoError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(state.message, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    usesMaterialYou
                        ? AppButton.tonal(
                          onPressed: () {
                            context.read<NovelDownloadInfoCubit>().load();
                          },
                          child: Text(context.ui('重试')),
                        )
                        : AppButton.elevated(
                          onPressed: () {
                            context.read<NovelDownloadInfoCubit>().load();
                          },
                          child: Text(context.ui('重试')),
                        ),
                  ],
                ),
              ),
            );
          }
          if (state is NovelDownloadInfoLoaded) {
            return _NovelDownloadInfoContent(
              download: state.download.novelDownload,
              volumes: state.volumes,
              readingHistory: state.readingHistory,
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
    if (cubit != null) {
      return BlocProvider.value(value: cubit!, child: scaffold);
    }
    return BlocProvider(
      create: (context) => NovelDownloadInfoCubit(novelId)..load(),
      child: scaffold,
    );
  }
}

class _NovelDownloadInfoContent extends StatelessWidget {
  final NovelDownload download;
  final List<Volume> volumes;
  final ReadingHistory? readingHistory;

  const _NovelDownloadInfoContent({
    required this.download,
    required this.volumes,
    this.readingHistory,
  });

  Future<void> _navigateToReader(
    BuildContext context,
    String novelId,
    String chapterId,
    String title,
  ) async {
    final currentState = context.read<NovelDownloadInfoCubit>().state;
    if (currentState is! NovelDownloadInfoLoaded) return;

    int? initialPage;
    if (currentState.readingHistory != null &&
        currentState.readingHistory!.chapterId == chapterId) {
      initialPage = currentState.readingHistory!.progressPage;
    }

    final cubit = context.read<NovelDownloadInfoCubit>();
    var listened = false;
    await pushNovelReader(
      context,
      RouteSettings(
        name: novelReaderRouteName,
        arguments: {
          'novelId': novelId,
          'chapterId': chapterId,
          'title': title,
          'volumes': volumes,
          'forcePaged': true,
          'novelInfo': NovelInfo(
            title: download.novelName,
            author: download.author,
            status: download.status,
            imgUrl: download.coverUrl,
            introduce: download.introduce,
            finUpdate: download.finUpdate,
            isAnimated: download.isAnimated,
            tags: download.tags.split(','),
            trending: download.trending,
            heat: '',
          ),
          'initialPage': initialPage,
          if (initialPage == scrollReaderProgressPage)
            'initialTextOffset': currentState.readingHistory!.progress,
        },
      ),
      onListeningPosition: (progress) {
        listened = true;
        cubit.acceptListeningPosition(progress);
      },
    );
    if (context.mounted && !listened) await cubit.loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasProgress = download.chooseChapterCount > 0;
    final progressRatio =
        hasProgress
            ? (download.downloadChapterCount / download.chooseChapterCount)
                .clamp(0.0, 1.0)
            : 0.0;
    final statsItems = <Widget>[
      if (download.finUpdate.trim().isNotEmpty)
        _StatItem(
          icon:
              usesAppleGlass
                  ? CupertinoIcons.clock
                  : Icons.update_rounded,
          label: context.ui('更新'),
          value: download.finUpdate.trim(),
        ),
      if (download.trending.trim().isNotEmpty)
        _StatItem(
          icon:
              usesAppleGlass
                  ? CupertinoIcons.flame
                  : Icons.local_fire_department_rounded,
          label: context.ui('热度'),
          value: download.trending.trim(),
        ),
      _StatItem(
        icon:
            usesAppleGlass
                ? CupertinoIcons.arrow_down_circle
                : Icons.download_done_rounded,
        label: context.ui('下载进度'),
        value: '${download.downloadChapterCount}/${download.chooseChapterCount}',
      ),
    ];
    final statsBody = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 10,
            alignment: WrapAlignment.spaceEvenly,
            children: statsItems,
          ),
          if (hasProgress) ...[
            const SizedBox(height: 12),
            ClipRRect(
              key: const ValueKey('download-info-progress'),
              borderRadius: BorderRadius.circular(2),
              child: SizedBox(
                height: 4,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: colors.outlineVariant.withValues(alpha: .30),
                    ),
                    FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: progressRatio,
                      child: ColoredBox(
                        color:
                            download.downloadStatus == 2
                                ? colors.error
                                : colors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
    final activeChapterId = readingHistory?.chapterId;

    return LeftAlignedCustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _NovelHeader(download: download)),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 8.0,
            ),
            child:
                usesAppleGlass
                    ? IosGroupedCardSurface(
                      color: colors.surface,
                      clipBehavior: Clip.antiAlias,
                      child: statsBody,
                    )
                    : usesMaterialYou
                    ? Material(
                      color: materialRaisedSurface(colors),
                      borderRadius: BorderRadius.circular(
                        materialControlRadius,
                      ),
                      child: statsBody,
                    )
                    : Card(margin: EdgeInsets.zero, child: statsBody),
          ),
        ),
        SliverToBoxAdapter(child: _NovelTags(tags: download.tags.split(','))),
        if (readingHistory != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(
                top: 16,
                bottom: 10,
                left: 16,
                right: 16,
              ),
              child:
                  usesAppleGlass
                      ? IosAccentPillButton(
                        buttonKey: const ValueKey('download-info-resume'),
                        label: context.uiFormat('继续阅读 - {0}', [
                          readingHistory!.chapterTitle,
                        ]),
                        icon: CupertinoIcons.play_fill,
                        fullWidth: true,
                        minHeight: 50,
                        onPressed:
                            () => _navigateToReader(
                              context,
                              readingHistory!.novelId,
                              readingHistory!.chapterId,
                              readingHistory!.novelName,
                            ),
                      )
                      : usesMaterialYou
                      ? AppButton.filledIcon(
                        key: const ValueKey('download-info-resume'),
                        onPressed:
                            () => _navigateToReader(
                              context,
                              readingHistory!.novelId,
                              readingHistory!.chapterId,
                              readingHistory!.novelName,
                            ),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(
                          context.uiFormat('继续阅读 - {0}', [
                            readingHistory!.chapterTitle,
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(double.infinity, 52),
                        ),
                      )
                      : AppButton.elevatedIcon(
                        key: const ValueKey('download-info-resume'),
                        onPressed:
                            () => _navigateToReader(
                              context,
                              readingHistory!.novelId,
                              readingHistory!.chapterId,
                              readingHistory!.novelName,
                            ),
                        icon: const Icon(Icons.book),
                        label: Text(
                          context.uiFormat('继续阅读 - {0}', [
                            readingHistory!.chapterTitle,
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
            ),
          ),
        SliverToBoxAdapter(
          child: _NovelDescription(description: download.introduce),
        ),
        SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final volume = volumes[index];
            final containsActive =
                activeChapterId != null &&
                volume.chapters.any((ch) => ch.cid == activeChapterId);
            return _VolumeItem(
              volume: volume,
              activeChapterId: activeChapterId,
              initiallyExpanded: volumes.length <= 2 || containsActive,
              onChapterTap:
                  (chapter) => _navigateToReader(
                    context,
                    chapter.aid,
                    chapter.cid,
                    chapter.title,
                  ),
            );
          }, childCount: volumes.length),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _NovelHeader extends StatelessWidget {
  final NovelDownload download;

  const _NovelHeader({required this.download});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(
      usesMaterialYou ? materialInnerRadius : 10,
    );
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: radius,
            child: BookCoverImage(
              url: download.coverUrl,
              source: sourceOf(download.novelId),
              width: 112,
              height: 152,
              fit: BoxFit.cover,
              borderRadius: radius,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  download.novelName,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  context.uiField('作者', download.author),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (download.status.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.uiField('状态', download.status),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                if (download.isAnimated)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      context.ui('动画化'),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                _buildDownloadStatus(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadStatus(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final palette = _getStatusPalette(colors, download.downloadStatus);
    final statusText = _getStatusText(context, download.downloadStatus);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(
        color: palette.bg,
        shape: const StadiumBorder(),
      ),
      child: Text(
        statusText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: palette.fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  ({Color bg, Color fg}) _getStatusPalette(ColorScheme colors, int status) {
    return switch (status) {
      0 => (bg: colors.secondaryContainer, fg: colors.onSecondaryContainer),
      1 => (bg: colors.primaryContainer, fg: colors.onPrimaryContainer),
      2 => (bg: colors.errorContainer, fg: colors.onErrorContainer),
      3 => (bg: colors.tertiaryContainer, fg: colors.onTertiaryContainer),
      _ => (bg: colors.surfaceContainerHighest, fg: colors.onSurfaceVariant),
    };
  }

  String _getStatusText(BuildContext context, int status) {
    switch (status) {
      case 0:
        return context.ui('等待下载');
      case 1:
        return context.ui('下载完成');
      case 2:
        return context.ui('下载失败');
      case 3:
        return context.ui('正在删除');
      default:
        return context.ui('未知状态');
    }
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: colors.primary),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            '$label: $value',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colors.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _NovelDescription extends StatelessWidget {
  final String description;

  const _NovelDescription({required this.description});

  @override
  Widget build(BuildContext context) {
    if (description.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.ui('简介'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Html(
            data: description,
            style: {
              'body': Style(
                margin: Margins.zero,
                padding: HtmlPaddings.zero,
                fontFamily:
                    Theme.of(context).textTheme.bodyMedium?.fontFamily ??
                    appFontFamily,
                fontSize: FontSize(14),
                color: Theme.of(context).colorScheme.onSurface,
              ),
              'p': Style(margin: Margins.only(bottom: 8)),
              'br': Style(margin: Margins.only(bottom: 8)),
            },
          ),
        ],
      ),
    );
  }
}

class _NovelTags extends StatelessWidget {
  final List<String> tags;

  const _NovelTags({required this.tags});

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final tag in tags)
        if (tag.trim().isNotEmpty) tag.trim(),
    ];
    if (visible.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children:
            visible.map((tag) {
              return AppChip(
                capsule: usesMaterialYou,
                label: Text(tag),
                backgroundColor:
                    usesMaterialYou
                        ? Theme.of(context).colorScheme.secondaryContainer
                        : Theme.of(context).colorScheme.primaryContainer,
                labelStyle: TextStyle(
                  color:
                      usesMaterialYou
                          ? Theme.of(context).colorScheme.onSecondaryContainer
                          : Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              );
            }).toList(),
      ),
    );
  }
}

class _VolumeItem extends StatefulWidget {
  final Volume volume;
  final String? activeChapterId;
  final bool initiallyExpanded;
  final Function(Chapter) onChapterTap;

  const _VolumeItem({
    required this.volume,
    required this.activeChapterId,
    required this.initiallyExpanded,
    required this.onChapterTap,
  });

  @override
  State<_VolumeItem> createState() => _VolumeItemState();
}

class _VolumeItemState extends State<_VolumeItem> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final chapterCountLabel = context.uiFormat('{0} 章', [
      widget.volume.chapters.length,
    ]);
    final header = InkWell(
      key: ValueKey('download-volume-${widget.volume.id}'),
      onTap: () => setState(() => _expanded = !_expanded),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.volume.title,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: ShapeDecoration(
                color: colors.surfaceContainerHighest,
                shape: const StadiumBorder(),
              ),
              child: Text(
                chapterCountLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _expanded ? 0.5 : 0.0,
              duration:
                  reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: Icon(
                usesAppleGlass
                    ? CupertinoIcons.chevron_down
                    : Icons.expand_more_rounded,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    final chapters = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1),
        for (final chapter in widget.volume.chapters)
          Builder(
            builder: (context) {
              final active = widget.activeChapterId == chapter.cid;
              return Material(
                color:
                    active
                        ? (usesAppleGlass
                            ? colors.primary.withValues(alpha: .10)
                            : colors.secondaryContainer.withValues(alpha: .55))
                        : Colors.transparent,
                child: InkWell(
                  onTap: () => widget.onChapterTap(chapter),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        if (active) ...[
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(
                          child: Text(
                            chapter.title,
                            style: textTheme.bodyMedium?.copyWith(
                              color: active ? colors.primary : colors.onSurface,
                              fontWeight:
                                  active ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                        Icon(
                          usesAppleGlass
                              ? CupertinoIcons.chevron_right
                              : Icons.chevron_right_rounded,
                          size: 18,
                          color: colors.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );

    final cardBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [header, if (_expanded) chapters],
    );

    return IosSolidCard(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: cardBody,
    );
  }
}

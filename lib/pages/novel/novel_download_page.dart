import 'package:wild/l10n/app_strings.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/pages/novel/novel_download_cubit.dart';
import 'package:wild/widgets/book_cover_image.dart';
import 'package:wild/pages/novel/novel_download_info_page.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' as w8;
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/theme/horizontal_page_transitions.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';

enum _DownloadFilter { all, active, completed, failed }

class NovelDownloadPage extends StatelessWidget {
  const NovelDownloadPage({super.key, this.cubit, this.onResetFailed});

  final NovelDownloadCubit? cubit;
  final Future<void> Function()? onResetFailed;

  @override
  Widget build(BuildContext context) {
    final content = _NovelDownloadContent(onResetFailed: onResetFailed);
    if (cubit != null) {
      return BlocProvider.value(value: cubit!, child: content);
    }
    return BlocProvider(
      create: (context) => NovelDownloadCubit()..loadDownloads(),
      child: content,
    );
  }
}

class _NovelDownloadContent extends StatefulWidget {
  const _NovelDownloadContent({this.onResetFailed});

  final Future<void> Function()? onResetFailed;

  @override
  State<_NovelDownloadContent> createState() => _NovelDownloadContentState();
}

class _NovelDownloadContentState extends State<_NovelDownloadContent> {
  _DownloadFilter _filter = _DownloadFilter.all;

  bool _matchesFilter(w8.NovelDownload download, _DownloadFilter filter) {
    return switch (filter) {
      _DownloadFilter.all => true,
      _DownloadFilter.active =>
        download.downloadStatus == 0 || download.downloadStatus == 3,
      _DownloadFilter.completed => download.downloadStatus == 1,
      _DownloadFilter.failed => download.downloadStatus == 2,
    };
  }

  Future<void> _resetFailed(BuildContext context) async {
    try {
      await (widget.onResetFailed ?? w8.resetFailDownloads)();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.ui('已重置所有失败的下载')),
            duration: const Duration(seconds: 2),
          ),
        );
        await context.read<NovelDownloadCubit>().loadDownloads();
      }
    } catch (e, s) {
      debugPrint('reset fail downloads error: $e, $s');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.uiField('重置失败', e)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Widget _refreshAction(BuildContext context) {
    final button = AppIconButton(
      icon: Icon(
        usesAppleGlass ? CupertinoIcons.refresh : Icons.refresh_rounded,
      ),
      tooltip: context.ui('重置失败下载'),
      onPressed: () => _resetFailed(context),
    );
    if (!usesAppleGlass) return button;
    // Mirror settingsAppBar's 60dp leading slot so the iOS title stays centered.
    return SizedBox(
      width: 60,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 16),
        child: Center(child: SizedBox.square(dimension: 44, child: button)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IosTopBarScaffold(
      appBar:
          usesAppleGlass
              ? settingsAppBar(
                context,
                context.ui('离线下载'),
                actions: [_refreshAction(context)],
              )
              : AppBar(
                title: Text(
                  usesMaterialYou ? context.ui('离线下载') : context.ui('下载'),
                ),
                actions: [_refreshAction(context)],
              ),
      body: BlocConsumer<NovelDownloadCubit, NovelDownloadState>(
        listener: (_, state) {
          if (!state.isLoading &&
              state.error == null &&
              _filter != _DownloadFilter.all &&
              !state.downloads.any((d) => _matchesFilter(d, _filter))) {
            setState(() => _filter = _DownloadFilter.all);
          }
        },
        builder: (pageContext, state) {
          if (state.isLoading) {
            return const CenteredLoadingIndicator();
          }

          if (state.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(state.error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    usesMaterialYou
                        ? AppButton.tonal(
                          onPressed: () {
                            pageContext
                                .read<NovelDownloadCubit>()
                                .loadDownloads();
                          },
                          child: Text(context.ui('重试')),
                        )
                        : AppButton.elevated(
                          onPressed: () {
                            pageContext
                                .read<NovelDownloadCubit>()
                                .loadDownloads();
                          },
                          child: Text(context.ui('重试')),
                        ),
                  ],
                ),
              ),
            );
          }

          if (state.downloads.isEmpty) {
            return AppEmptyState(
              icon: Icons.download_for_offline_outlined,
              message: context.ui('暂无下载内容'),
            );
          }

          final downloads = state.downloads;
          var activeCount = 0;
          var completedCount = 0;
          var failedCount = 0;
          var totalChapters = 0;
          for (final d in downloads) {
            totalChapters += d.downloadChapterCount;
            if (d.downloadStatus == 0 || d.downloadStatus == 3) activeCount++;
            if (d.downloadStatus == 1) completedCount++;
            if (d.downloadStatus == 2) failedCount++;
          }
          final bucketCount =
              (activeCount > 0 ? 1 : 0) +
              (completedCount > 0 ? 1 : 0) +
              (failedCount > 0 ? 1 : 0);
          final filtered =
              downloads.where((d) => _matchesFilter(d, _filter)).toList();
          final effectiveList =
              filtered.isEmpty ? downloads : filtered;
          final effectiveFilter =
              filtered.isEmpty ? _DownloadFilter.all : _filter;

          return RefreshIndicator.adaptive(
            onRefresh:
                () => pageContext.read<NovelDownloadCubit>().loadDownloads(
                  keepVisible: true,
                ),
            child: LeftAlignedListView.builder(
              topInset: 8,
              bottomInset: 20,
              itemCount: effectiveList.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _SummaryAndFilters(
                    bookCount: downloads.length,
                    totalChapters: totalChapters,
                    activeCount: activeCount,
                    completedCount: completedCount,
                    failedCount: failedCount,
                    showFilters: bucketCount >= 2,
                    selected: effectiveFilter,
                    onSelect: (next) => setState(() => _filter = next),
                    onRetryFailed: () => _resetFailed(pageContext),
                  );
                }
                final download = effectiveList[index - 1];
                return _buildDownloadCard(pageContext, download);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildDownloadCard(
    BuildContext pageContext,
    w8.NovelDownload download,
  ) {
    final theme = Theme.of(pageContext);
    final colors = theme.colorScheme;
    final coverRadius = BorderRadius.circular(
      usesMaterialYou ? materialInnerRadius : 8,
    );
    final statusPalette = _statusPalette(colors, download.downloadStatus);
    final hasProgress = download.chooseChapterCount > 0;
    final progressRatio =
        hasProgress
            ? (download.downloadChapterCount / download.chooseChapterCount)
                .clamp(0.0, 1.0)
            : 0.0;
    final percent = (progressRatio * 100).round();
    final progressColor =
        download.downloadStatus == 2 ? colors.error : colors.primary;

    final row = InkWell(
      onTap: () async {
        await pushAndWaitForPageExit(
          pageContext,
          HorizontalCoverPageRoute<void>(
            builder:
                (context) => NovelDownloadInfoPage(novelId: download.novelId),
          ),
        );
        if (pageContext.mounted) {
          await pageContext.read<NovelDownloadCubit>().loadDownloads(
            keepVisible: true,
          );
        }
      },
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: coverRadius,
              child: BookCoverImage(
                url: download.coverUrl,
                source: sourceOf(download.novelId),
                width: 80,
                height: 120,
                fit: BoxFit.cover,
                borderRadius: coverRadius,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    download.novelName,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    download.author,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.book_outlined,
                        size: 16,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          pageContext.uiFormat('{0}/{1} 章节', [
                            download.downloadChapterCount,
                            download.chooseChapterCount,
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      if (hasProgress) ...[
                        const SizedBox(width: 8),
                        Text(
                          '$percent%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color:
                                download.downloadStatus == 2
                                    ? colors.error
                                    : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (hasProgress) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      key: ValueKey('download-progress-${download.novelId}'),
                      borderRadius: BorderRadius.circular(2),
                      child: SizedBox(
                        height: 4,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: colors.outlineVariant.withValues(
                                alpha: .30,
                              ),
                            ),
                            FractionallySizedBox(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: progressRatio,
                              child: ColoredBox(color: progressColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      color: statusPalette.bg,
                      shape: const StadiumBorder(),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          statusPalette.icon,
                          size: 14,
                          color: statusPalette.fg,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            _getStatusText(
                              pageContext,
                              download.downloadStatus,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: statusPalette.fg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: colors.onSurfaceVariant),
          ],
        ),
      ),
    );
    const margin = EdgeInsets.symmetric(horizontal: 16, vertical: 8);
    return IosSolidCard(
      margin: margin,
      clipBehavior: Clip.antiAlias,
      pressFeedback: true,
      child: row,
    );
  }

  ({Color bg, Color fg, IconData icon}) _statusPalette(
    ColorScheme colors,
    int status,
  ) {
    return switch (status) {
      0 => (
        bg: colors.secondaryContainer,
        fg: colors.onSecondaryContainer,
        icon: Icons.schedule_rounded,
      ),
      1 => (
        bg: colors.primaryContainer,
        fg: colors.onPrimaryContainer,
        icon: Icons.check_circle_outline_rounded,
      ),
      2 => (
        bg: colors.errorContainer,
        fg: colors.onErrorContainer,
        icon: Icons.error_outline_rounded,
      ),
      3 => (
        bg: colors.tertiaryContainer,
        fg: colors.onTertiaryContainer,
        icon: Icons.delete_outline_rounded,
      ),
      _ => (
        bg: colors.surfaceContainerHighest,
        fg: colors.onSurfaceVariant,
        icon: Icons.help_outline_rounded,
      ),
    };
  }

  String _getStatusText(BuildContext context, int status) {
    switch (status) {
      case 0: // DOWNLOAD_STATUS_NOT_DOWNLOAD
        return context.ui('等待下载');
      case 1: // DOWNLOAD_STATUS_SUCCESS
        return context.ui('下载完成');
      case 2: // DOWNLOAD_STATUS_FAILED
        return context.ui('下载失败');
      case 3: // DOWNLOAD_STATUS_DELETING
        return context.ui('正在删除');
      default:
        return context.ui('未知状态');
    }
  }
}

class _SummaryAndFilters extends StatelessWidget {
  const _SummaryAndFilters({
    required this.bookCount,
    required this.totalChapters,
    required this.activeCount,
    required this.completedCount,
    required this.failedCount,
    required this.showFilters,
    required this.selected,
    required this.onSelect,
    required this.onRetryFailed,
  });

  final int bookCount;
  final int totalChapters;
  final int activeCount;
  final int completedCount;
  final int failedCount;
  final bool showFilters;
  final _DownloadFilter selected;
  final ValueChanged<_DownloadFilter> onSelect;
  final VoidCallback onRetryFailed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            key: const ValueKey('downloads-summary'),
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                context.uiFormat('{0} 本书 · 已缓存 {1} 章', [
                  bookCount,
                  totalChapters,
                ]),
                style: textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (failedCount > 0)
                AppButton.text(
                  key: const ValueKey('downloads-retry-failed'),
                  onPressed: onRetryFailed,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    context.ui('重试失败'),
                    style: textTheme.labelMedium?.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          if (showFilters) ...[
            const SizedBox(height: 8),
            SingleChildScrollView(
              key: const ValueKey('downloads-filter-bar'),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _FilterChip(
                    key: const ValueKey('downloads-filter-all'),
                    label: context.ui('全部'),
                    selected: selected == _DownloadFilter.all,
                    onTap: () => onSelect(_DownloadFilter.all),
                  ),
                  if (activeCount > 0) ...[
                    const SizedBox(width: 8),
                    _FilterChip(
                      key: const ValueKey('downloads-filter-active'),
                      label: '${context.ui('进行中')} $activeCount',
                      selected: selected == _DownloadFilter.active,
                      onTap: () => onSelect(_DownloadFilter.active),
                    ),
                  ],
                  if (completedCount > 0) ...[
                    const SizedBox(width: 8),
                    _FilterChip(
                      key: const ValueKey('downloads-filter-completed'),
                      label: '${context.ui('已完成')} $completedCount',
                      selected: selected == _DownloadFilter.completed,
                      onTap: () => onSelect(_DownloadFilter.completed),
                    ),
                  ],
                  if (failedCount > 0) ...[
                    const SizedBox(width: 8),
                    _FilterChip(
                      key: const ValueKey('downloads-filter-failed'),
                      label: '${context.ui('失败')} $failedCount',
                      selected: selected == _DownloadFilter.failed,
                      onTap: () => onSelect(_DownloadFilter.failed),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final apple = usesAppleGlass;
    final bg =
        selected
            ? (apple
                ? colors.primary.withValues(alpha: .14)
                : colors.secondaryContainer)
            : (apple
                ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
                : colors.surfaceContainerHigh);
    final fg =
        selected
            ? (apple ? colors.primary : colors.onSecondaryContainer)
            : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected && apple ? colors.primary : Colors.transparent,
            width: selected && apple ? 1.2 : 0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/cached_image.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';

/// Aggregated offline per-book reading statistics derived strictly from local
/// [ReadingStatisticsEvent] records.
@immutable
class WeReadBookReadingStats {
  const WeReadBookReadingStats({
    required this.totalSeconds,
    required this.readingDays,
    required this.longestDaySeconds,
    this.firstReadAt,
    this.lastReadAt,
    this.longestDayDate,
    this.monthlySeconds = const [],
  });

  const WeReadBookReadingStats.empty()
    : totalSeconds = 0,
      readingDays = 0,
      longestDaySeconds = 0,
      firstReadAt = null,
      lastReadAt = null,
      longestDayDate = null,
      monthlySeconds = const [];

  final int totalSeconds;
  final int readingDays;
  final int longestDaySeconds;
  final DateTime? firstReadAt;
  final DateTime? lastReadAt;
  final DateTime? longestDayDate;
  final List<({int year, int month, int seconds})> monthlySeconds;

  String get compactDuration {
    if (totalSeconds < 60) return '< 1分钟';
    final totalMinutes = totalSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours == 0) return '$totalMinutes 分钟';
    if (minutes == 0) return '$hours 小时';
    return '$hours 小时 $minutes 分钟';
  }

  String get shortDuration {
    if (totalSeconds < 60) return '< 1分';
    final totalMinutes = totalSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours == 0) return '$totalMinutes分';
    if (minutes == 0) return '$hours时';
    return '$hours时$minutes分';
  }
}

/// Computes offline reading details for [bookId] from [events].
WeReadBookReadingStats computeWeReadBookStats(
  List<ReadingStatisticsEvent> events,
  String bookId, {
  DateTime? now,
}) {
  var totalSeconds = 0;
  DateTime? firstReadAt;
  DateTime? lastReadAt;
  final daily = <DateTime, int>{};
  final monthly = <(int, int), int>{};

  for (final event in events) {
    if (event.bookId != bookId) continue;
    final dt = event.occurredAt;
    if (firstReadAt == null || dt.isBefore(firstReadAt)) firstReadAt = dt;
    if (lastReadAt == null || dt.isAfter(lastReadAt)) lastReadAt = dt;
    final day = DateTime(dt.year, dt.month, dt.day);
    daily.putIfAbsent(day, () => 0);
    if (event.kind == ReadingStatisticsEventKind.duration && event.seconds > 0) {
      totalSeconds += event.seconds;
      daily[day] = (daily[day] ?? 0) + event.seconds;
      final mk = (dt.year, dt.month);
      monthly[mk] = (monthly[mk] ?? 0) + event.seconds;
    }
  }

  var longestDaySeconds = 0;
  DateTime? longestDayDate;
  daily.forEach((day, seconds) {
    if (seconds > longestDaySeconds) {
      longestDaySeconds = seconds;
      longestDayDate = day;
    }
  });

  final monthEntries =
      monthly.entries
          .map(
            (e) => (year: e.key.$1, month: e.key.$2, seconds: e.value),
          )
          .toList()
        ..sort((a, b) {
          final byYear = b.year.compareTo(a.year);
          return byYear != 0 ? byYear : b.month.compareTo(a.month);
        });

  return WeReadBookReadingStats(
    totalSeconds: totalSeconds,
    readingDays: daily.length,
    longestDaySeconds: longestDaySeconds,
    firstReadAt: firstReadAt,
    lastReadAt: lastReadAt,
    longestDayDate: longestDayDate,
    monthlySeconds: monthEntries.take(6).toList(),
  );
}

/// Estimates remaining reading time strictly from local reading duration and
/// current chapter/book progress fraction.
String? estimateRemainingTimeText({
  required double bookFraction,
  required int totalSeconds,
}) {
  if (!bookFraction.isFinite ||
      bookFraction < 0.02 ||
      bookFraction >= 0.995 ||
      totalSeconds < 120) {
    return null;
  }
  final remainingSeconds = (totalSeconds * (1 - bookFraction) / bookFraction)
      .round()
      .clamp(60, 200 * 3600);
  if (remainingSeconds >= 3600) {
    final hours = (remainingSeconds / 3600).round().clamp(1, 200);
    return '约$hours小时后读完';
  }
  final minutes = (remainingSeconds / 60).round().clamp(1, 59);
  return '约$minutes分钟后读完';
}

/// Opens the offline WeRead "阅读明细" sheet modeled after Screenshot 13
/// (omitting social review/share buttons).
Future<void> showWeReadReadingDetailSheet(
  BuildContext context, {
  required NovelInfo novelInfo,
  required SourceId source,
  required String bookId,
  required WeReadBookReadingStats stats,
  required WeReadChromePalette palette,
  required int noteCount,
  String? currentReadState,
  ValueChanged<String>? onSelectReadState,
  VoidCallback? onOpenNotes,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder:
        (_) => _WeReadReadingDetailSheet(
          novelInfo: novelInfo,
          source: source,
          bookId: bookId,
          stats: stats,
          palette: palette,
          noteCount: noteCount,
          currentReadState: currentReadState,
          onSelectReadState: onSelectReadState,
          onOpenNotes: onOpenNotes,
        ),
  );
}

class _WeReadReadingDetailSheet extends StatefulWidget {
  const _WeReadReadingDetailSheet({
    required this.novelInfo,
    required this.source,
    required this.bookId,
    required this.stats,
    required this.palette,
    required this.noteCount,
    this.currentReadState,
    this.onSelectReadState,
    this.onOpenNotes,
  });

  final NovelInfo novelInfo;
  final SourceId source;
  final String bookId;
  final WeReadBookReadingStats stats;
  final WeReadChromePalette palette;
  final int noteCount;
  final String? currentReadState;
  final ValueChanged<String>? onSelectReadState;
  final VoidCallback? onOpenNotes;

  @override
  State<_WeReadReadingDetailSheet> createState() =>
      _WeReadReadingDetailSheetState();
}

class _WeReadReadingDetailSheetState extends State<_WeReadReadingDetailSheet> {
  late String _readState = widget.currentReadState ?? 'reading';

  String _formatDateLabel(DateTime? date, {bool relativeToday = false}) {
    if (date == null) return '暂无记录';
    if (relativeToday) {
      final now = DateTime.now();
      if (date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        return '今天';
      }
    }
    return '${date.month}月${date.day}日';
  }

  Widget _splitValue(
    BuildContext context,
    int totalSeconds,
    WeReadChromePalette palette,
  ) {
    final totalMinutes = totalSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    final numStyle = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      color: palette.ink,
      height: 1.15,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final unitStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    if (hours > 0) {
      return Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$hours', style: numStyle),
            TextSpan(text: ' 小时 ', style: unitStyle),
            TextSpan(text: '$minutes', style: numStyle),
            TextSpan(text: ' 分钟', style: unitStyle),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$totalMinutes', style: numStyle),
          TextSpan(text: ' 分钟', style: unitStyle),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final stats = widget.stats;
    final maxMonthSeconds =
        stats.monthlySeconds.isEmpty
            ? 1
            : stats.monthlySeconds
                .map((e) => e.seconds)
                .reduce(math.max)
                .clamp(1, 1 << 30);

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Material(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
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

                  // Card 1: Book title, cover & reading status pills
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: palette.chromeBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: palette.cardShadowColor,
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.novelInfo.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                      color: palette.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    context.ui('标记阅读状态'),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: palette.secondaryInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: SizedBox(
                                width: 52,
                                height: 72,
                                child:
                                    widget.novelInfo.imgUrl.isNotEmpty
                                        ? Image(
                                          image: CachedImageProvider(
                                            widget.novelInfo.imgUrl,
                                            source: widget.source,
                                          ),
                                          fit: BoxFit.cover,
                                          errorBuilder:
                                              (_, _, _) => _DetailCoverFallback(
                                                palette: palette,
                                              ),
                                        )
                                        : _DetailCoverFallback(
                                          palette: palette,
                                        ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (final (id, label, icon) in const [
                              (
                                'reading',
                                '在读',
                                CupertinoIcons.arrow_right_circle,
                              ),
                              ('read', '读过', CupertinoIcons.clock),
                              ('finished', '读完', CupertinoIcons.checkmark_circle),
                            ]) ...[
                              if (id != 'reading') const SizedBox(width: 8),
                              Expanded(
                                child: _StatusPill(
                                  key: ValueKey('weread-status-$id'),
                                  label: context.ui(label),
                                  icon: icon,
                                  selected: _readState == id,
                                  palette: palette,
                                  onTap: () {
                                    setState(() => _readState = id);
                                    widget.onSelectReadState?.call(id);
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Card 2: 2x2 stats grid + mint-teal monthly bars
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: palette.chromeBg,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: palette.cardShadowColor,
                          blurRadius: 12,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _DetailMetric(
                                label: context.ui('累计时长'),
                                valueWidget: _splitValue(
                                  context,
                                  stats.totalSeconds,
                                  palette,
                                ),
                                caption:
                                    stats.firstReadAt != null
                                        ? '${_formatDateLabel(stats.firstReadAt)}开始阅读'
                                        : context.ui('开始阅读后记录'),
                                palette: palette,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _DetailMetric(
                                label: context.ui('阅读天数'),
                                valueWidget: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${stats.readingDays}',
                                        style: TextStyle(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w600,
                                          color: palette.ink,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' 天',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: palette.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                caption:
                                    stats.lastReadAt != null
                                        ? '上次阅读 · ${_formatDateLabel(stats.lastReadAt, relativeToday: true)}'
                                        : context.ui('暂无记录'),
                                palette: palette,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap:
                                    widget.onOpenNotes == null
                                        ? null
                                        : () {
                                          Navigator.of(context).pop();
                                          widget.onOpenNotes!();
                                        },
                                child: _DetailMetric(
                                  label: context.ui('想法笔记'),
                                  valueWidget: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '${widget.noteCount}',
                                          style: TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w600,
                                            color: palette.ink,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        TextSpan(
                                          text: ' 条',
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w500,
                                            color: palette.ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  caption:
                                      widget.onOpenNotes != null
                                          ? context.ui('留下读过的痕迹 ›')
                                          : context.ui('本地记录'),
                                  palette: palette,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _DetailMetric(
                                label: context.ui('单日阅读最久'),
                                valueWidget: _splitValue(
                                  context,
                                  stats.longestDaySeconds,
                                  palette,
                                ),
                                caption: _formatDateLabel(stats.longestDayDate),
                                palette: palette,
                              ),
                            ),
                          ],
                        ),
                        if (stats.monthlySeconds.isNotEmpty) ...[
                          const SizedBox(height: 18),
                          for (final item in stats.monthlySeconds) ...[
                            _MonthlyBarRow(
                              monthLabel:
                                  '${item.month}月 · ${math.max(1, item.seconds ~/ 60)}分钟',
                              fraction: (item.seconds / maxMonthSeconds).clamp(
                                0.22,
                                1.0,
                              ),
                              palette: palette,
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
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
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? palette.accent : palette.ink;
    return WeReadPressable(
      pressedScale: 0.96,
      haptic: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 40,
        decoration: BoxDecoration(
          color: selected ? palette.selectedCardBg : palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.2),
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailMetric extends StatelessWidget {
  const _DetailMetric({
    required this.label,
    required this.valueWidget,
    required this.caption,
    required this.palette,
  });

  final String label;
  final Widget valueWidget;
  final String caption;
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: palette.secondaryInk),
        ),
        const SizedBox(height: 5),
        valueWidget,
        const SizedBox(height: 3),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11.5, color: palette.secondaryInk),
        ),
      ],
    );
  }
}

class _MonthlyBarRow extends StatelessWidget {
  const _MonthlyBarRow({
    required this.monthLabel,
    required this.fraction,
    required this.palette,
  });

  final String monthLabel;
  final double fraction;
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final targetWidth = (constraints.maxWidth * fraction).clamp(
          110.0,
          constraints.maxWidth,
        );
        return Container(
          height: 32,
          width: double.infinity,
          decoration: BoxDecoration(
            color:
                palette.isDark
                    ? const Color(0xFF00C9A7).withValues(alpha: 0.14)
                    : const Color(0xFFE7FAF4),
            borderRadius: BorderRadius.circular(8),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.35, end: 1.0),
                duration:
                    reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: (targetWidth * t).clamp(
                        110.0,
                        constraints.maxWidth,
                      ),
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00D69A), Color(0xFF00BFA5)],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      alignment: Alignment.centerLeft,
                      child: child,
                    ),
                  );
                },
                child: Text(
                  monthLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              Positioned(
                right: 10,
                top: 0,
                bottom: 0,
                child: Center(
                  child: Icon(
                    CupertinoIcons.chevron_down,
                    size: 13,
                    color:
                        palette.isDark
                            ? const Color(0xFF00D69A).withValues(alpha: 0.7)
                            : const Color(0xFF00BFA5).withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DetailCoverFallback extends StatelessWidget {
  const _DetailCoverFallback({required this.palette});
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.surface,
      child: Center(
        child: Icon(
          CupertinoIcons.book,
          size: 20,
          color: palette.secondaryInk,
        ),
      ),
    );
  }
}

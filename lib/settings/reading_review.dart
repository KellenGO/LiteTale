part of 'reading_statistics_page.dart';

String _reviewDuration(BuildContext context, int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  if (hours > 0 && minutes > 0) {
    return context.uiFormat('{0} 小时 {1} 分钟', [hours, minutes]);
  }
  if (hours > 0) return context.uiFormat('{0} 小时', [hours]);
  if (minutes > 0) return context.uiFormat('{0} 分钟', [minutes]);
  return context.uiFormat('{0} 秒', [seconds]);
}

/// A read-only view of the source selection at the time the review was opened.
class _ReadingReview extends StatefulWidget {
  const _ReadingReview({
    required this.snapshot,
    required this.sourceName,
    this.month,
  });

  final ReadingStatisticsSnapshot snapshot;
  final String sourceName;
  final DateTime? month;

  @override
  State<_ReadingReview> createState() => _ReadingReviewState();
}

class _ReadingReviewState extends State<_ReadingReview> {
  late final _years =
      widget.snapshot.secondsByDay.keys.map((day) => day.year).toSet().toList()
        ..sort((a, b) => b.compareTo(a));
  late int _year = widget.month?.year ?? _years.first;
  late ReadingStatisticsSnapshot _period = widget.snapshot.calendarPeriod(
    _year,
    month: widget.month?.month,
  );

  Future<void> _chooseYear() async {
    final year = await chooseSetting(context, context.ui('选择年份'), {
      for (final year in _years) year: '$year',
    }, _year);
    if (!mounted || year == null || year == _year) return;
    setState(() {
      _year = year;
      _period = widget.snapshot.calendarPeriod(year);
    });
  }

  void _copy(String heading, String period, String peak) {
    final books = _period.rankedBooks.take(3);
    final text = [
      'LiteTale · $period · $heading',
      widget.sourceName,
      context.uiField('阅读时长', _reviewDuration(context, _period.totalSeconds)),
      context.uiField('阅读天数', _period.activeDays),
      context.uiField('读过的书', _period.secondsByBook.length),
      context.uiField(
        '最长连续',
        context.uiFormat('{0} 天', [_period.longestStreak]),
      ),
      context.uiField('阅读最久的一天', peak),
      '',
      context.ui('书籍时长排行'),
      for (final book in books)
        '${_period.titlesByBook[book.key] ?? book.key} · ${_reviewDuration(context, book.value)}',
    ].join('\n');
    settingsAction(
      context,
      () => Clipboard.setData(ClipboardData(text: text)),
      success: context.ui('已复制到剪贴板'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final title = month == null ? context.ui('年度回顾') : context.ui('月度回顾');
    final local = MaterialLocalizations.of(context);
    final label = month == null ? '$_year' : local.formatMonthYear(month);
    final peakDay = _period.busiestDay!;
    final peak =
        '${local.formatMediumDate(peakDay)} · '
        '${_reviewDuration(context, _period.secondsForDay(peakDay))}';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canChangeYear = month == null && _years.length > 1;
    final periodTitle = Text(
      label,
      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    );
    return IosTopBarScaffold(
      appBar: settingsAppBar(context, title),
      body: LeftAlignedScrollView(
        maxContentWidth: 840,
        topInset: 8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  if (canChangeYear)
                    AppButton.text(
                      key: const ValueKey('review-year'),
                      onPressed: _chooseYear,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          periodTitle,
                          const SizedBox(width: 4),
                          Icon(
                            usesAppleGlass
                                ? CupertinoIcons.chevron_down
                                : Icons.arrow_drop_down_rounded,
                            size: 18,
                          ),
                        ],
                      ),
                    )
                  else
                    periodTitle,
                  Text(
                    widget.sourceName,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            SettingsCard(
              color: usesAppleGlass ? null : colors.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: LayoutBuilder(
                  builder:
                      (context, constraints) => _MetricsGrid(
                        constraints: constraints,
                        totalValue: _reviewDuration(
                          context,
                          _period.totalSeconds,
                        ),
                        totalLabel: context.ui('阅读时长'),
                        sessionLabel: context.ui('阅读天数'),
                        sessionValue: '${_period.activeDays}',
                        daysLabel: context.ui('读过的书'),
                        daysValue: '${_period.secondsByBook.length}',
                        color:
                            usesAppleGlass
                                ? colors.onSurface
                                : colors.onSecondaryContainer,
                        mutedColor:
                            usesAppleGlass
                                ? colors.onSurfaceVariant
                                : colors.onSecondaryContainer,
                      ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (month == null) ...[
              _ReviewCalendar(
                snapshot: _period,
                year: _year,
                onOpen:
                    (date) => openSettingsPage(
                      context,
                      _ReadingReview(
                        snapshot: _period,
                        sourceName: widget.sourceName,
                        month: date,
                      ),
                    ),
              ),
              const SizedBox(height: 12),
            ],
            _SectionCard(
              title: context.ui('阅读最久的一天'),
              subtitle: peak,
              child: Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  Text(
                    context.uiField(
                      '最长连续',
                      context.uiFormat('{0} 天', [_period.longestStreak]),
                    ),
                  ),
                  Text(
                    context.uiField(
                      '日均阅读',
                      _reviewDuration(context, _period.averageDailySeconds),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _TopBooksCard(snapshot: _period),
            const SizedBox(height: 12),
            Center(
              child: AppButton.tonalIcon(
                key: const ValueKey('review-copy'),
                icon: Icon(
                  usesAppleGlass
                      ? CupertinoIcons.doc_on_doc
                      : Icons.copy_rounded,
                ),
                label: Text(context.ui('复制回顾')),
                onPressed: () => _copy(title, label, peak),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCalendar extends StatelessWidget {
  const _ReviewCalendar({
    required this.snapshot,
    required this.year,
    required this.onOpen,
  });

  final ReadingStatisticsSnapshot snapshot;
  final int year;
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final base = Color.alphaBlend(
      colors.onSurface.withValues(alpha: .08),
      colors.surface,
    );
    final totals = List.filled(12, 0);
    for (final entry in snapshot.secondsByDay.entries) {
      totals[entry.key.month - 1] += entry.value;
    }
    final local = MaterialLocalizations.of(context);
    final english = AppStrings.of(context).locale == AppStrings.english;
    final formatter = english ? DateFormat.MMM('en') : null;
    return _SectionCard(
      title: context.ui('阅读日历'),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
          final columns =
              (constraints.maxWidth / (80 * scale)).floor() >= 6
                  ? 6
                  : constraints.maxWidth >= 240 * scale
                  ? 3
                  : 2;
          final width = constraints.maxWidth / columns;
          return Column(
            children: [
              Wrap(
                runSpacing: 6,
                children: [
                  for (var i = 0; i < 12; i++)
                    Builder(
                      builder: (context) {
                        final month = DateTime(year, i + 1);
                        final active = totals[i] > 0;
                        final label = formatter?.format(month) ?? '${i + 1}月';
                        final description =
                            active
                                ? _reviewDuration(context, totals[i])
                                : context.ui('这个月没有阅读记录');
                        return SizedBox(
                          width: width,
                          child: Semantics(
                            button: active,
                            label:
                                '${local.formatMonthYear(month)} · $description',
                            excludeSemantics: true,
                            onTap: active ? () => onOpen(month) : null,
                            child: Material(
                              type: MaterialType.transparency,
                              child: InkWell(
                                key: ValueKey('review-month-${i + 1}'),
                                onTap: active ? () => onOpen(month) : null,
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 5,
                                  ),
                                  child: Column(
                                    children: [
                                      Text(
                                        label,
                                        style: theme.textTheme.labelLarge
                                            ?.copyWith(
                                              color:
                                                  active
                                                      ? colors.primary
                                                      : colors.onSurfaceVariant,
                                              fontWeight:
                                                  active
                                                      ? FontWeight.bold
                                                      : FontWeight.normal,
                                            ),
                                      ),
                                      const SizedBox(height: 6),
                                      CustomPaint(
                                        size: Size.fromHeight(
                                          math.min(62, (width - 12) * 6 / 7),
                                        ),
                                        painter: _MonthPainter(
                                          month,
                                          snapshot.secondsByDay,
                                          local.firstDayOfWeekIndex,
                                          base,
                                          colors.primary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      FittedBox(
                                        child: Text(
                                          active
                                              ? _shortDuration(
                                                totals[i],
                                              ).replaceFirst('.0h', 'h')
                                              : '—',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onSurfaceVariant,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _HeatmapLegend(
                baseColor: base,
                activeColor: colors.primary,
                labelColor: colors.onSurfaceVariant,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MonthPainter extends CustomPainter {
  const _MonthPainter(
    this.month,
    this.days,
    this.weekStart,
    this.base,
    this.active,
  );
  final DateTime month;
  final Map<DateTime, int> days;
  final int weekStart;
  final Color base, active;

  @override
  void paint(Canvas canvas, Size size) {
    final first = (month.weekday - weekStart) % 7;
    final count = DateUtils.getDaysInMonth(month.year, month.month);
    final pitch = math.min(size.width / 7, size.height / 6);
    final left = (size.width - pitch * 7) / 2;
    final fill = Paint();
    for (var i = 0; i < count; i++) {
      final date = DateTime(month.year, month.month, i + 1);
      final index = first + i;
      final rect = Rect.fromLTWH(
        left + index % 7 * pitch,
        index ~/ 7 * pitch,
        pitch,
        pitch,
      ).deflate(pitch * .1);
      fill.color = Color.lerp(base, active, _level(days[date] ?? 0))!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(pitch * .18)),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) =>
      month != old.month ||
      days != old.days ||
      weekStart != old.weekStart ||
      base != old.base ||
      active != old.active;
}

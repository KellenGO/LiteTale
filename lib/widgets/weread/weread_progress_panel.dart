import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';

export 'package:wild/widgets/weread/weread_primitives.dart'
    show WeReadPillSlider;

/// WeRead Progress & Reading Stats panel modeled directly after Screenshot 11:
/// split-scale 3-column metrics (`36% / 约X小时后读完`, `1小时37分钟 / 阅读时长`,
/// `N条 / 笔记`), thick stadium chapter scrubber with `<` / `>`, and
/// `阅读明细` + `开启自动翻页`.
class WeReadProgressPanel extends StatefulWidget {
  const WeReadProgressPanel({
    super.key,
    required this.palette,
    required this.bookProgress,
    required this.chapterTitle,
    required this.chapterIndex,
    required this.chapterCount,
    required this.chapterUnit,
    required this.onSeekChapterUnit,
    required this.onSelectChapter,
    this.chapterFractionOverride,
    this.onSeekChapterFraction,
    this.onBeforeJump,
    this.readingTimeText,
    this.remainingTimeText,
    this.noteCount = 0,
    this.onOpenReadingDetail,
    this.onStartAutoRead,
    this.onOpenNotes,
  });

  final WeReadChromePalette palette;
  final WeReadBookProgress bookProgress;
  final String chapterTitle;
  final int chapterIndex;
  final int chapterCount;
  final String chapterUnit;
  final ValueChanged<int> onSeekChapterUnit;
  final ValueChanged<Chapter> onSelectChapter;
  final double? chapterFractionOverride;
  final ValueChanged<double>? onSeekChapterFraction;
  final VoidCallback? onBeforeJump;
  final String? readingTimeText;
  final String? remainingTimeText;
  final int noteCount;
  final VoidCallback? onOpenReadingDetail;
  final VoidCallback? onStartAutoRead;
  final VoidCallback? onOpenNotes;

  @override
  State<WeReadProgressPanel> createState() => _WeReadProgressPanelState();
}

class _WeReadProgressPanelState extends State<WeReadProgressPanel> {
  double? _draftValue;
  bool _wholeBookMode = false;

  int get _maxChapterIndex => math.max(0, widget.bookProgress.totalChapters - 1);

  double _currentSliderValue() {
    if (_wholeBookMode) {
      return widget.bookProgress.chapterIndex.toDouble();
    }
    if (widget.chapterFractionOverride != null) {
      return widget.chapterFractionOverride!.clamp(0.0, 1.0);
    }
    return widget.chapterIndex
        .clamp(0, math.max(0, widget.chapterCount - 1))
        .toDouble();
  }

  double _maxSliderValue() {
    if (_wholeBookMode) return math.max(1, _maxChapterIndex).toDouble();
    if (widget.chapterFractionOverride != null) return 1.0;
    return math.max(1, widget.chapterCount - 1).toDouble();
  }

  bool get _sliderEnabled {
    if (_wholeBookMode) return widget.bookProgress.totalChapters > 1;
    if (widget.chapterFractionOverride != null) return true;
    return widget.chapterCount > 1;
  }

  void _commitValue(double value) {
    if (_wholeBookMode) {
      final total = widget.bookProgress.totalChapters;
      if (total <= 0) return;
      final targetIndex = value.round().clamp(0, total - 1);
      if (targetIndex == widget.bookProgress.chapterIndex) return;
      widget.onBeforeJump?.call();
      widget.onSelectChapter(widget.bookProgress.chapters[targetIndex]);
      return;
    }
    if (widget.chapterFractionOverride != null &&
        widget.onSeekChapterFraction != null) {
      widget.onBeforeJump?.call();
      widget.onSeekChapterFraction!(value.clamp(0.0, 1.0));
      return;
    }
    final target =
        value.round().clamp(0, math.max(0, widget.chapterCount - 1)).toInt();
    if (target == widget.chapterIndex) return;
    widget.onBeforeJump?.call();
    widget.onSeekChapterUnit(target);
  }

  String _scrubTitle(double value) {
    if (_wholeBookMode && widget.bookProgress.totalChapters > 0) {
      final idx = value.round().clamp(0, _maxChapterIndex);
      return widget.bookProgress.chapters[idx].title;
    }
    return widget.chapterTitle;
  }

  String _scrubSubtitle(double value) {
    if (_wholeBookMode) {
      final total = widget.bookProgress.totalChapters;
      if (total <= 0) return widget.chapterTitle;
      final idx = value.round().clamp(0, total - 1);
      final pct = (idx / math.max(1, total) * 100).toStringAsFixed(1);
      return '第 ${idx + 1}/$total 章 · $pct%';
    }
    final book = widget.bookProgress;
    if (widget.chapterFractionOverride != null) {
      final pct = (value.clamp(0.0, 1.0) * 100).round();
      return '本章 $pct% · 全书 ${book.percentAt(value)}';
    }
    final count = math.max(1, widget.chapterCount);
    final page = value.round().clamp(0, count - 1) + 1;
    final fraction = count == 1 ? 1.0 : (page - 1) / (count - 1);
    return '第 $page/$count ${widget.chapterUnit} · 全书 ${book.percentAt(fraction)}';
  }

  /// Parses duration strings like `1时37分`, `42分`, `2小时15分钟`, `< 1分`
  /// into WeRead's split-scale numeric + unit segments.
  List<InlineSpan> _durationSpans(
    String? raw,
    TextStyle numStyle,
    TextStyle unitStyle,
  ) {
    final text = (raw ?? '< 1分').trim();
    final hourMin = RegExp(
      r'^(\d+)\s*(?:小时|时)\s*(\d+)\s*(?:分钟|分)$',
    ).firstMatch(text);
    if (hourMin != null) {
      return [
        TextSpan(text: hourMin.group(1), style: numStyle),
        TextSpan(text: '小时', style: unitStyle),
        TextSpan(text: hourMin.group(2), style: numStyle),
        TextSpan(text: '分钟', style: unitStyle),
      ];
    }
    final hourOnly = RegExp(r'^(\d+)\s*(?:小时|时)$').firstMatch(text);
    if (hourOnly != null) {
      return [
        TextSpan(text: hourOnly.group(1), style: numStyle),
        TextSpan(text: '小时', style: unitStyle),
      ];
    }
    final minOnly = RegExp(r'^(\d+)\s*(?:分钟|分)$').firstMatch(text);
    if (minOnly != null) {
      return [
        TextSpan(text: minOnly.group(1), style: numStyle),
        TextSpan(text: '分钟', style: unitStyle),
      ];
    }
    if (text.contains('<')) {
      return [
        TextSpan(text: '<1', style: numStyle),
        TextSpan(text: '分钟', style: unitStyle),
      ];
    }
    return [TextSpan(text: text, style: numStyle.copyWith(fontSize: 17))];
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final palette = widget.palette;
    final sliderValue = (_draftValue ?? _currentSliderValue()).clamp(
      0.0,
      _maxSliderValue(),
    );
    final prev = widget.bookProgress.previousChapter;
    final next = widget.bookProgress.nextChapter;
    final scrubbing = _draftValue != null;
    final wholePctInt = '${(widget.bookProgress.bookFraction * 100).round()}';
    final chapterCaption =
        widget.remainingTimeText ??
        (widget.chapterFractionOverride != null
            ? '本章 ${(widget.chapterFractionOverride! * 100).round()}%'
            : '第 ${widget.chapterIndex + 1}/${math.max(1, widget.chapterCount)} ${widget.chapterUnit}');

    final numStyle = TextStyle(
      fontSize: 23,
      fontWeight: FontWeight.w600,
      color: palette.ink,
      height: 1.1,
      letterSpacing: -0.4,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final unitStyle = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w500,
      color: palette.ink.withValues(alpha: 0.85),
      height: 1.1,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top row: Screenshot 11 split-scale 3-column metrics OR clean scrub readout
          SizedBox(
            height: 54,
            child: AnimatedSwitcher(
              duration:
                  reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              child:
                  scrubbing
                      ? Center(
                        key: const ValueKey('weread-progress-scrub-badge'),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _scrubTitle(sliderValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _scrubSubtitle(sliderValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: palette.accent,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                      : Row(
                        key: const ValueKey('weread-progress-metrics'),
                        children: [
                          Expanded(
                            child: WeReadPressable(
                              pressedScale: 0.96,
                              haptic: true,
                              onTap:
                                  () => setState(() {
                                    _wholeBookMode = !_wholeBookMode;
                                    _draftValue = null;
                                  }),
                              child: _ProgressMetric(
                                valueSpans: [
                                  TextSpan(text: wholePctInt, style: numStyle),
                                  TextSpan(
                                    text: '%',
                                    style: unitStyle.copyWith(fontSize: 12.5),
                                  ),
                                ],
                                label:
                                    _wholeBookMode
                                        ? context.ui('全书滑杆')
                                        : chapterCaption,
                                palette: palette,
                              ),
                            ),
                          ),
                          _MetricDivider(color: palette.divider),
                          Expanded(
                            flex: 12,
                            child: WeReadPressable(
                              pressedScale: 0.96,
                              onTap: widget.onOpenReadingDetail,
                              child: _ProgressMetric(
                                valueSpans: _durationSpans(
                                  widget.readingTimeText,
                                  numStyle,
                                  unitStyle,
                                ),
                                label: context.ui('阅读时长'),
                                palette: palette,
                              ),
                            ),
                          ),
                          _MetricDivider(color: palette.divider),
                          Expanded(
                            child: WeReadPressable(
                              pressedScale: 0.96,
                              onTap: widget.onOpenNotes,
                              child: _ProgressMetric(
                                valueSpans: [
                                  TextSpan(
                                    text: '${widget.noteCount}',
                                    style: numStyle,
                                  ),
                                  TextSpan(text: ' 条', style: unitStyle),
                                ],
                                label: context.ui('笔记'),
                                palette: palette,
                              ),
                            ),
                          ),
                        ],
                      ),
            ),
          ),

          const SizedBox(height: 14),

          // Thick stadium pill slider with non-overlapping < / > chapter buttons
          WeReadPillSlider(
            key: const ValueKey('weread-progress-slider'),
            value: sliderValue,
            min: 0,
            max: _maxSliderValue(),
            height: 38,
            thumbSize: 38,
            trackInsetLeading: 38,
            trackInsetTrailing: 38,
            trackColor: palette.pillTrackBg,
            thumbColor: palette.thumbColor,
            enabled: _sliderEnabled || prev != null || next != null,
            leading: WeReadPressable(
              key: const ValueKey('weread-prev-chapter'),
              pressedScale: 0.85,
              haptic: true,
              onTap:
                  prev == null
                      ? null
                      : () {
                        widget.onBeforeJump?.call();
                        widget.onSelectChapter(prev);
                      },
              child: SizedBox(
                width: 34,
                height: 34,
                child: Center(
                  child: Icon(
                    CupertinoIcons.chevron_left,
                    size: 16,
                    color:
                        prev == null
                            ? palette.ink.withValues(alpha: 0.22)
                            : palette.secondaryInk,
                  ),
                ),
              ),
            ),
            trailing: WeReadPressable(
              key: const ValueKey('weread-next-chapter'),
              pressedScale: 0.85,
              haptic: true,
              onTap:
                  next == null
                      ? null
                      : () {
                        widget.onBeforeJump?.call();
                        widget.onSelectChapter(next);
                      },
              child: SizedBox(
                width: 34,
                height: 34,
                child: Center(
                  child: Icon(
                    CupertinoIcons.chevron_right,
                    size: 16,
                    color:
                        next == null
                            ? palette.ink.withValues(alpha: 0.22)
                            : palette.secondaryInk,
                  ),
                ),
              ),
            ),
            onChangeStart:
                _sliderEnabled
                    ? (v) => setState(() => _draftValue = v)
                    : null,
            onChanged:
                _sliderEnabled
                    ? (v) => setState(() => _draftValue = v)
                    : null,
            onChangeEnd: (v) {
              setState(() => _draftValue = null);
              if (_sliderEnabled) _commitValue(v);
            },
          ),

          const SizedBox(height: 14),

          // Bottom 2 stadium action pills matching Screenshot 11
          Row(
            children: [
              Expanded(
                child: _BottomPillAction(
                  key: const ValueKey('weread-reading-detail'),
                  label: context.ui('阅读明细'),
                  palette: palette,
                  onTap: widget.onOpenReadingDetail,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BottomPillAction(
                  key: const ValueKey('weread-start-auto-read'),
                  label: context.ui('开启自动翻页'),
                  palette: palette,
                  onTap: widget.onStartAutoRead,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgressMetric extends StatelessWidget {
  const _ProgressMetric({
    required this.valueSpans,
    required this.label,
    required this.palette,
  });

  final List<InlineSpan> valueSpans;
  final String label;
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(children: valueSpans),
            maxLines: 1,
            textScaler: scaler,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: scaler,
          style: TextStyle(fontSize: 11.5, color: palette.secondaryInk),
        ),
      ],
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 0.5, height: 24, color: color);
  }
}

class _BottomPillAction extends StatelessWidget {
  const _BottomPillAction({
    super.key,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final WeReadChromePalette palette;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return WeReadPressable(
      pressedScale: 0.97,
      haptic: true,
      onTap: onTap,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: palette.pillTrackBg,
          borderRadius: BorderRadius.circular(22),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.25),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color:
                onTap == null
                    ? palette.secondaryInk.withValues(alpha: 0.5)
                    : palette.ink,
          ),
        ),
      ),
    );
  }
}

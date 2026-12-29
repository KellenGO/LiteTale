import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// Thick stadium pill slider matching WeRead iOS screenshots (brightness,
/// chapter progress, font size with numeric thumb, and compact margin/line-height
/// sliders with labeled thumbs).
class WeReadPillSlider extends StatefulWidget {
  const WeReadPillSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.trackColor,
    required this.thumbColor,
    required this.onChanged,
    this.onChangeStart,
    this.onChangeEnd,
    this.height = 38,
    this.thumbSize = 32,
    this.thumbLabel,
    this.thumbLabelStyle,
    this.leading,
    this.trailing,
    this.enabled = true,
  });

  final double value;
  final double min;
  final double max;
  final Color trackColor;
  final Color thumbColor;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeStart;
  final ValueChanged<double>? onChangeEnd;
  final double height;
  final double thumbSize;
  final String? thumbLabel;
  final TextStyle? thumbLabelStyle;
  final Widget? leading;
  final Widget? trailing;
  final bool enabled;

  @override
  State<WeReadPillSlider> createState() => _WeReadPillSliderState();
}

class _WeReadPillSliderState extends State<WeReadPillSlider> {
  double? _activeValue;

  double _valueFromDx(double dx, double width) {
    final inset = (widget.height - widget.thumbSize) / 2;
    final usable = math.max(1.0, width - widget.thumbSize - inset * 2);
    final fraction = ((dx - inset - widget.thumbSize / 2) / usable).clamp(
      0.0,
      1.0,
    );
    return widget.min + fraction * (widget.max - widget.min);
  }

  void _emitStart(double v) {
    _activeValue = v;
    widget.onChangeStart?.call(v);
    widget.onChanged?.call(v);
  }

  void _emitUpdate(double v) {
    _activeValue = v;
    widget.onChanged?.call(v);
  }

  void _emitEnd() {
    final finalVal = _activeValue ?? widget.value;
    _activeValue = null;
    widget.onChangeEnd?.call(finalVal);
  }

  @override
  Widget build(BuildContext context) {
    final span = math.max(0.0001, widget.max - widget.min);
    final clamped = widget.value.clamp(widget.min, widget.max);
    final fraction = ((clamped - widget.min) / span).clamp(0.0, 1.0);
    final inset = (widget.height - widget.thumbSize) / 2;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final travel = math.max(0.0, width - widget.thumbSize - inset * 2);
        final thumbLeft = inset + travel * fraction;

        return Opacity(
          opacity: widget.enabled ? 1.0 : 0.48,
          child: Container(
            height: widget.height,
            decoration: BoxDecoration(
              color: widget.trackColor,
              borderRadius: BorderRadius.circular(widget.height / 2),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Draggable track hit area (sits behind interactive leading/trailing buttons)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onHorizontalDragStart:
                        widget.enabled
                            ? (d) => _emitStart(
                              _valueFromDx(d.localPosition.dx, width),
                            )
                            : null,
                    onHorizontalDragUpdate:
                        widget.enabled
                            ? (d) => _emitUpdate(
                              _valueFromDx(d.localPosition.dx, width),
                            )
                            : null,
                    onHorizontalDragEnd:
                        widget.enabled ? (_) => _emitEnd() : null,
                    onHorizontalDragCancel:
                        widget.enabled ? () => _emitEnd() : null,
                    onTapUp:
                        widget.enabled
                            ? (d) {
                              final next = _valueFromDx(
                                d.localPosition.dx,
                                width,
                              );
                              widget.onChangeStart?.call(next);
                              widget.onChanged?.call(next);
                              widget.onChangeEnd?.call(next);
                            }
                            : null,
                    child: const SizedBox.expand(),
                  ),
                ),
                // Thumb
                Positioned(
                  left: thumbLeft,
                  child: IgnorePointer(
                    child: Container(
                      width: widget.thumbSize,
                      height: widget.thumbSize,
                      decoration: BoxDecoration(
                        color: widget.thumbColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.14),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child:
                          widget.thumbLabel != null
                              ? Text(
                                widget.thumbLabel!,
                                textScaler: TextScaler.noScaling,
                                style: widget.thumbLabelStyle,
                              )
                              : null,
                    ),
                  ),
                ),
                // Leading / trailing controls sit above so small taps (< / > / A / A) always work
                if (widget.leading != null)
                  Positioned(
                    left: 4,
                    top: 0,
                    bottom: 0,
                    child: Center(child: widget.leading),
                  ),
                if (widget.trailing != null)
                  Positioned(
                    right: 4,
                    top: 0,
                    bottom: 0,
                    child: Center(child: widget.trailing),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// WeRead Progress & Reading Stats panel modeled directly after Screenshot 3:
/// 3-column stats (`36% / 约X小时后读完`, `1小时37分钟 / 阅读时长`, `N条 / 笔记`),
/// thick stadium chapter scrubber with `<` / `>`, and `阅读明细` + `开启自动翻页`.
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

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final sliderValue = (_draftValue ?? _currentSliderValue()).clamp(
      0.0,
      _maxSliderValue(),
    );
    final prev = widget.bookProgress.previousChapter;
    final next = widget.bookProgress.nextChapter;
    final scrubbing = _draftValue != null;
    final wholePct = '${(widget.bookProgress.bookFraction * 100).round()}%';
    final thumbColor =
        palette.isDark ? const Color(0xFFF2F2F7) : const Color(0xFFFFFFFF);
    final chapterCaption =
        widget.remainingTimeText ??
        (widget.chapterFractionOverride != null
            ? '本章 ${(widget.chapterFractionOverride! * 100).round()}%'
            : '第 ${widget.chapterIndex + 1}/${math.max(1, widget.chapterCount)} ${widget.chapterUnit}');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top row: Screenshot 3's 3-column metrics OR live scrub preview badge
          SizedBox(
            height: 52,
            child:
                scrubbing
                    ? Center(
                      child: Container(
                        key: const ValueKey('weread-progress-scrub-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: palette.activeChipBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: palette.accent.withValues(alpha: 0.35),
                            width: 0.8,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _scrubTitle(sliderValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: palette.accent,
                              ),
                            ),
                            Text(
                              _scrubSubtitle(sliderValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: palette.ink.withValues(alpha: 0.78),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    : Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap:
                                () => setState(() {
                                  _wholeBookMode = !_wholeBookMode;
                                  _draftValue = null;
                                }),
                            child: _ProgressMetric(
                              value: wholePct,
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
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onOpenReadingDetail,
                            child: _ProgressMetric(
                              value: widget.readingTimeText ?? '< 1分',
                              label: context.ui('阅读时长'),
                              palette: palette,
                            ),
                          ),
                        ),
                        _MetricDivider(color: palette.divider),
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.onOpenNotes,
                            child: _ProgressMetric(
                              value: '${widget.noteCount} 条',
                              label: context.ui('笔记'),
                              palette: palette,
                            ),
                          ),
                        ),
                      ],
                    ),
          ),

          const SizedBox(height: 12),

          // Thick pill slider with embedded < and > chapter buttons
          WeReadPillSlider(
            key: const ValueKey('weread-progress-slider'),
            value: sliderValue,
            min: 0,
            max: _maxSliderValue(),
            height: 36,
            thumbSize: 30,
            trackColor: palette.surface,
            thumbColor: thumbColor,
            enabled: _sliderEnabled || prev != null || next != null,
            leading: GestureDetector(
              key: const ValueKey('weread-prev-chapter'),
              behavior: HitTestBehavior.opaque,
              onTap:
                  prev == null
                      ? null
                      : () {
                        widget.onBeforeJump?.call();
                        widget.onSelectChapter(prev);
                      },
              child: SizedBox(
                width: 32,
                height: 32,
                child: Center(
                  child: Icon(
                    CupertinoIcons.chevron_left,
                    size: 15,
                    color:
                        prev == null
                            ? palette.ink.withValues(alpha: 0.25)
                            : palette.secondaryInk,
                  ),
                ),
              ),
            ),
            trailing: GestureDetector(
              key: const ValueKey('weread-next-chapter'),
              behavior: HitTestBehavior.opaque,
              onTap:
                  next == null
                      ? null
                      : () {
                        widget.onBeforeJump?.call();
                        widget.onSelectChapter(next);
                      },
              child: SizedBox(
                width: 32,
                height: 32,
                child: Center(
                  child: Icon(
                    CupertinoIcons.chevron_right,
                    size: 15,
                    color:
                        next == null
                            ? palette.ink.withValues(alpha: 0.25)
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

          const SizedBox(height: 12),

          // Bottom 2 stadium action pills matching Screenshot 3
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
    required this.value,
    required this.label,
    required this.palette,
  });

  final String value;
  final String label;
  final WeReadChromePalette palette;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.2),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: palette.ink,
            height: 1.15,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.2),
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
    return Container(width: 0.6, height: 28, color: color);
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
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(20),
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
            fontSize: 13.5,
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

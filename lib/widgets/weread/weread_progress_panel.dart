import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// WeRead inline Progress sub-panel supporting both current-chapter position
/// scrubbing and whole-book chapter scrubbing, plus Prev/Next chapter buttons.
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

  @override
  State<WeReadProgressPanel> createState() => _WeReadProgressPanelState();
}

class _WeReadProgressPanelState extends State<WeReadProgressPanel> {
  bool _wholeBookMode = false;
  double? _draftValue;

  int get _maxChapterIndex => math.max(0, widget.bookProgress.totalChapters - 1);

  double _currentSliderValue() {
    if (_wholeBookMode) {
      return widget.bookProgress.chapterIndex.toDouble();
    }
    if (widget.chapterFractionOverride != null) {
      return widget.chapterFractionOverride!.clamp(0.0, 1.0);
    }
    return widget.chapterIndex.clamp(0, math.max(0, widget.chapterCount - 1)).toDouble();
  }

  double _maxSliderValue() {
    if (_wholeBookMode) {
      return math.max(1, _maxChapterIndex).toDouble();
    }
    if (widget.chapterFractionOverride != null) {
      return 1.0;
    }
    return math.max(1, widget.chapterCount - 1).toDouble();
  }

  bool get _sliderEnabled {
    if (_wholeBookMode) return widget.bookProgress.totalChapters > 1;
    if (widget.chapterFractionOverride != null) return true;
    return widget.chapterCount > 1;
  }

  String _previewSubtitle(double value) {
    if (_wholeBookMode) {
      final total = widget.bookProgress.totalChapters;
      if (total <= 0) return widget.chapterTitle;
      final index = value.round().clamp(0, total - 1);
      final chapter = widget.bookProgress.chapters[index];
      final pct = ((index + 0.0) / math.max(1, total) * 100).toStringAsFixed(1);
      return '${chapter.title} · $pct%';
    }
    if (widget.chapterFractionOverride != null) {
      final pct = (value.clamp(0.0, 1.0) * 100).toStringAsFixed(0);
      return '本章 $pct% · 全书 ${widget.bookProgress.bookPercentText}';
    }
    final count = math.max(1, widget.chapterCount);
    final page = value.round().clamp(0, count - 1) + 1;
    return '第 $page/$count ${widget.chapterUnit} · 全书 ${widget.bookProgress.bookPercentText}';
  }

  String _headerTitle(double value) {
    if (_wholeBookMode && widget.bookProgress.totalChapters > 0) {
      final index = value.round().clamp(0, _maxChapterIndex);
      return widget.bookProgress.chapters[index].title;
    }
    return widget.chapterTitle;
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
    final target = value.round().clamp(0, math.max(0, widget.chapterCount - 1)).toInt();
    if (target == widget.chapterIndex) return;
    widget.onBeforeJump?.call();
    widget.onSeekChapterUnit(target);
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child:
                    scrubbing
                        ? Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            key: const ValueKey('weread-progress-scrub-badge'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: palette.activeChipBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: palette.accent.withValues(alpha: 0.35),
                                width: 0.8,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _headerTitle(sliderValue),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.accent,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  _previewSubtitle(sliderValue),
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
                        : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _headerTitle(sliderValue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: palette.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _previewSubtitle(sliderValue),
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
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: palette.chipBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ScopePill(
                      label: context.ui('本章'),
                      selected: !_wholeBookMode,
                      palette: palette,
                      onTap: () => setState(() {
                        _wholeBookMode = false;
                        _draftValue = null;
                      }),
                    ),
                    _ScopePill(
                      label: context.ui('全书'),
                      selected: _wholeBookMode,
                      palette: palette,
                      onTap: () => setState(() {
                        _wholeBookMode = true;
                        _draftValue = null;
                      }),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton(
                key: const ValueKey('weread-prev-chapter'),
                onPressed:
                    prev == null
                        ? null
                        : () {
                          widget.onBeforeJump?.call();
                          widget.onSelectChapter(prev);
                        },
                style: TextButton.styleFrom(
                  foregroundColor: palette.ink,
                  disabledForegroundColor: palette.ink.withValues(alpha: 0.28),
                  minimumSize: const Size(52, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  context.ui('上一章'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    activeTrackColor: palette.accent,
                    inactiveTrackColor: palette.divider,
                    thumbColor: palette.accent,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 7.5,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 16,
                    ),
                    overlayColor: palette.accent.withValues(alpha: 0.14),
                  ),
                  child: Slider(
                    key: const ValueKey('weread-progress-slider'),
                    value: sliderValue,
                    min: 0,
                    max: _maxSliderValue(),
                    onChangeStart: (v) {
                      if (_sliderEnabled) setState(() => _draftValue = v);
                    },
                    onChanged:
                        _sliderEnabled
                            ? (v) => setState(() => _draftValue = v)
                            : null,
                    onChangeEnd: (v) {
                      setState(() => _draftValue = null);
                      if (_sliderEnabled) _commitValue(v);
                    },
                  ),
                ),
              ),
              TextButton(
                key: const ValueKey('weread-next-chapter'),
                onPressed:
                    next == null
                        ? null
                        : () {
                          widget.onBeforeJump?.call();
                          widget.onSelectChapter(next);
                        },
                style: TextButton.styleFrom(
                  foregroundColor: palette.ink,
                  disabledForegroundColor: palette.ink.withValues(alpha: 0.28),
                  minimumSize: const Size(52, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  context.ui('下一章'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScopePill extends StatelessWidget {
  const _ScopePill({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? palette.chromeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow:
              selected
                  ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                  : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.accent : palette.secondaryInk,
          ),
        ),
      ),
    );
  }
}

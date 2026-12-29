import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Tactile iOS press feedback wrapper with subtle scale + optional opacity
/// dip and selection haptic, replacing harsh Material splash ripples.
class WeReadPressable extends StatefulWidget {
  const WeReadPressable({
    super.key,
    required this.child,
    required this.onTap,
    this.pressedScale = 0.96,
    this.useOpacityFeedback = true,
    this.haptic = false,
    this.hitTestBehavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool useOpacityFeedback;
  final bool haptic;
  final HitTestBehavior hitTestBehavior;

  @override
  State<WeReadPressable> createState() => _WeReadPressableState();
}

class _WeReadPressableState extends State<WeReadPressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 110);

    return GestureDetector(
      behavior: widget.hitTestBehavior,
      onTapDown: enabled ? (_) => _setPressed(true) : null,
      onTapUp: enabled ? (_) => _setPressed(false) : null,
      onTapCancel: enabled ? () => _setPressed(false) : null,
      onTap:
          enabled
              ? () {
                if (widget.haptic) {
                  HapticFeedback.selectionClick();
                }
                widget.onTap!();
              }
              : null,
      child: AnimatedScale(
        scale: (_pressed && enabled && !reduceMotion) ? widget.pressedScale : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity:
              (_pressed && enabled && widget.useOpacityFeedback) ? 0.78 : 1.0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Thick stadium pill slider matching real WeRead iOS screenshots (brightness,
/// chapter progress, font size with numeric thumb, and compact margin/line-height
/// sliders with stadium oval labeled thumbs).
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
    this.thumbWidth,
    this.thumbHeight,
    this.trackInsetLeading,
    this.trackInsetTrailing,
    this.thumbLabel,
    this.dragThumbLabelBuilder,
    this.thumbLabelStyle,
    this.leading,
    this.trailing,
    this.passiveLeading,
    this.passiveTrailing,
    this.hapticStep,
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

  /// Optional oval thumb dimensions; default to [thumbSize].
  final double? thumbWidth;
  final double? thumbHeight;

  /// Horizontal inset reserved for interactive [leading] / [trailing] buttons
  /// so the thumb never collides with them.
  final double? trackInsetLeading;
  final double? trackInsetTrailing;

  final String? thumbLabel;

  /// When provided, displays a dynamic readout (e.g. `22` or `1.6`) while the
  /// user actively drags the thumb, returning to [thumbLabel] at rest.
  final String? Function(double value)? dragThumbLabelBuilder;
  final TextStyle? thumbLabelStyle;

  /// Interactive edge controls rendered above the track & thumb.
  final Widget? leading;
  final Widget? trailing;

  /// Passive edge hints (e.g. `小`/`大`, `紧`/`松`, sun icon) rendered behind
  /// the thumb and smoothly faded out when the thumb approaches them.
  final Widget? passiveLeading;
  final Widget? passiveTrailing;

  /// Triggers `HapticFeedback.selectionClick()` when crossing step boundaries
  /// during drag.
  final double? hapticStep;
  final bool enabled;

  @override
  State<WeReadPillSlider> createState() => _WeReadPillSliderState();
}

class _WeReadPillSliderState extends State<WeReadPillSlider> {
  double? _activeValue;
  int? _lastHapticBucket;

  double get _effThumbWidth => widget.thumbWidth ?? widget.thumbSize;
  double get _effThumbHeight => widget.thumbHeight ?? widget.thumbSize;

  double get _defaultInset => math.max(0.0, (widget.height - _effThumbHeight) / 2);
  double get _insetLeading => widget.trackInsetLeading ?? _defaultInset;
  double get _insetTrailing => widget.trackInsetTrailing ?? _defaultInset;

  double _valueFromDx(double dx, double width) {
    final usable = math.max(
      1.0,
      width - _insetLeading - _insetTrailing - _effThumbWidth,
    );
    final fraction = ((dx - _insetLeading - _effThumbWidth / 2) / usable).clamp(
      0.0,
      1.0,
    );
    return widget.min + fraction * (widget.max - widget.min);
  }

  void _maybeHaptic(double value) {
    final step = widget.hapticStep;
    if (step == null || step <= 0) return;
    final bucket = ((value - widget.min) / step).round();
    if (_lastHapticBucket != null && _lastHapticBucket != bucket) {
      HapticFeedback.selectionClick();
    }
    _lastHapticBucket = bucket;
  }

  void _emitStart(double v) {
    _lastHapticBucket =
        widget.hapticStep != null && widget.hapticStep! > 0
            ? ((v - widget.min) / widget.hapticStep!).round()
            : null;
    setState(() => _activeValue = v);
    widget.onChangeStart?.call(v);
    widget.onChanged?.call(v);
  }

  void _emitUpdate(double v) {
    _maybeHaptic(v);
    setState(() => _activeValue = v);
    widget.onChanged?.call(v);
  }

  void _emitEnd() {
    final finalVal = _activeValue ?? widget.value;
    _lastHapticBucket = null;
    setState(() => _activeValue = null);
    widget.onChangeEnd?.call(finalVal);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDragging = _activeValue != null;
    final span = math.max(0.0001, widget.max - widget.min);
    final rawValue = _activeValue ?? widget.value;
    final clamped = rawValue.clamp(widget.min, widget.max);
    final fraction = ((clamped - widget.min) / span).clamp(0.0, 1.0);
    final thumbW = _effThumbWidth;
    final thumbH = _effThumbHeight;
    final thumbTop = (widget.height - thumbH) / 2;

    final displayedLabel =
        isDragging && widget.dragThumbLabelBuilder != null
            ? (widget.dragThumbLabelBuilder!(clamped) ?? widget.thumbLabel)
            : widget.thumbLabel;

    final animDuration =
        (isDragging || reduceMotion)
            ? Duration.zero
            : const Duration(milliseconds: 130);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final travel = math.max(
          0.0,
          width - _insetLeading - _insetTrailing - thumbW,
        );
        final thumbLeft = _insetLeading + travel * fraction;
        final thumbRight = thumbLeft + thumbW;

        // Fade passive hints softly when the thumb overlaps their side zone.
        final leadingClearance = ((thumbLeft - 26) / 14).clamp(0.0, 1.0);
        final trailingClearance = ((width - 26 - thumbRight) / 14).clamp(
          0.0,
          1.0,
        );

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
              clipBehavior: Clip.none,
              children: [
                // Passive edge hints behind the thumb
                if (widget.passiveLeading != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: leadingClearance,
                        duration:
                            (isDragging || reduceMotion)
                                ? Duration.zero
                                : const Duration(milliseconds: 100),
                        child: Center(child: widget.passiveLeading),
                      ),
                    ),
                  ),
                if (widget.passiveTrailing != null)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: trailingClearance,
                        duration:
                            (isDragging || reduceMotion)
                                ? Duration.zero
                                : const Duration(milliseconds: 100),
                        child: Center(child: widget.passiveTrailing),
                      ),
                    ),
                  ),

                // Draggable track hit area (sits behind interactive edge buttons)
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
                              if (widget.hapticStep != null) {
                                HapticFeedback.selectionClick();
                              }
                              widget.onChangeStart?.call(next);
                              widget.onChanged?.call(next);
                              widget.onChangeEnd?.call(next);
                            }
                            : null,
                    child: const SizedBox.expand(),
                  ),
                ),

                // Floating white thumb (circular or stadium oval)
                AnimatedPositioned(
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  left: thumbLeft,
                  top: thumbTop,
                  width: thumbW,
                  height: thumbH,
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: (isDragging && !reduceMotion) ? 1.06 : 1.0,
                      duration:
                          reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 110),
                      curve: Curves.easeOutCubic,
                      child: AnimatedContainer(
                        duration:
                            reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 110),
                        decoration: BoxDecoration(
                          color: widget.thumbColor,
                          borderRadius: BorderRadius.circular(thumbH / 2),
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.05),
                            width: 0.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDragging ? 0.16 : 0.12,
                              ),
                              blurRadius: isDragging ? 12 : 9,
                              offset: Offset(0, isDragging ? 3 : 2.5),
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 2,
                              offset: const Offset(0, 0.5),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child:
                            displayedLabel != null
                                ? Text(
                                  displayedLabel,
                                  maxLines: 1,
                                  softWrap: false,
                                  textScaler: TextScaler.noScaling,
                                  style: widget.thumbLabelStyle,
                                )
                                : null,
                      ),
                    ),
                  ),
                ),

                // Interactive leading / trailing controls sit above so taps work cleanly
                if (widget.leading != null)
                  Positioned(
                    left: 2,
                    top: 0,
                    bottom: 0,
                    child: Center(child: widget.leading),
                  ),
                if (widget.trailing != null)
                  Positioned(
                    right: 2,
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

/// Sleek iOS-style compact capsule slider replacing raw Material `Slider`
/// widgets inside WeRead sub-panels.
class WeReadCompactPillSlider extends StatefulWidget {
  const WeReadCompactPillSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.activeColor,
    required this.trackColor,
    required this.thumbColor,
    required this.onChanged,
    this.onChangeEnd,
    this.trackHeight = 22,
    this.thumbSize = 18,
  });

  final double value;
  final double min;
  final double max;
  final Color activeColor;
  final Color trackColor;
  final Color thumbColor;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double trackHeight;
  final double thumbSize;

  @override
  State<WeReadCompactPillSlider> createState() =>
      _WeReadCompactPillSliderState();
}

class _WeReadCompactPillSliderState extends State<WeReadCompactPillSlider> {
  double? _activeValue;

  double _valueFromDx(double dx, double width) {
    final inset = (widget.trackHeight - widget.thumbSize) / 2;
    final usable = math.max(1.0, width - widget.thumbSize - inset * 2);
    final fraction = ((dx - inset - widget.thumbSize / 2) / usable).clamp(
      0.0,
      1.0,
    );
    return widget.min + fraction * (widget.max - widget.min);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDragging = _activeValue != null;
    final span = math.max(0.0001, widget.max - widget.min);
    final clamped = (_activeValue ?? widget.value).clamp(
      widget.min,
      widget.max,
    );
    final fraction = ((clamped - widget.min) / span).clamp(0.0, 1.0);
    final inset = (widget.trackHeight - widget.thumbSize) / 2;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final travel = math.max(0.0, width - widget.thumbSize - inset * 2);
        final thumbLeft = inset + travel * fraction;
        final fillWidth = (thumbLeft + widget.thumbSize + inset).clamp(
          widget.trackHeight,
          width,
        );
        final duration =
            (isDragging || reduceMotion)
                ? Duration.zero
                : const Duration(milliseconds: 120);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) {
            final v = _valueFromDx(d.localPosition.dx, width);
            setState(() => _activeValue = v);
            widget.onChanged?.call(v);
          },
          onHorizontalDragUpdate: (d) {
            final v = _valueFromDx(d.localPosition.dx, width);
            setState(() => _activeValue = v);
            widget.onChanged?.call(v);
          },
          onHorizontalDragEnd: (_) {
            final v = _activeValue ?? widget.value;
            setState(() => _activeValue = null);
            widget.onChangeEnd?.call(v);
          },
          onHorizontalDragCancel: () {
            final v = _activeValue ?? widget.value;
            setState(() => _activeValue = null);
            widget.onChangeEnd?.call(v);
          },
          onTapUp: (d) {
            final v = _valueFromDx(d.localPosition.dx, width);
            widget.onChanged?.call(v);
            widget.onChangeEnd?.call(v);
          },
          child: SizedBox(
            height: math.max(30, widget.trackHeight + 6),
            child: Center(
              child: Container(
                height: widget.trackHeight,
                decoration: BoxDecoration(
                  color: widget.trackColor,
                  borderRadius: BorderRadius.circular(widget.trackHeight / 2),
                ),
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      width: fillWidth,
                      height: widget.trackHeight,
                      decoration: BoxDecoration(
                        color: widget.activeColor.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(
                          widget.trackHeight / 2,
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      left: thumbLeft,
                      top: inset,
                      width: widget.thumbSize,
                      height: widget.thumbSize,
                      child: AnimatedScale(
                        scale: (isDragging && !reduceMotion) ? 1.08 : 1.0,
                        duration:
                            reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 100),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: widget.thumbColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.black.withValues(alpha: 0.05),
                              width: 0.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 5,
                                offset: const Offset(0, 1.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// iOS-style sliding white pill segmented control.
class WeReadSlidingSegmentedControl<T> extends StatelessWidget {
  const WeReadSlidingSegmentedControl({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onSelected,
    required this.trackColor,
    required this.thumbColor,
    required this.activeTextColor,
    required this.inactiveTextColor,
    this.height = 36,
    this.keyBuilder,
  });

  final List<({T value, String label})> items;
  final T selectedValue;
  final ValueChanged<T> onSelected;
  final Color trackColor;
  final Color thumbColor;
  final Color activeTextColor;
  final Color inactiveTextColor;
  final double height;
  final Key Function(T value)? keyBuilder;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final selectedIndex = items.indexWhere((e) => e.value == selectedValue);
    final effectiveIndex = selectedIndex < 0 ? 0 : selectedIndex;
    final alignX =
        items.length <= 1 ? 0.0 : -1.0 + (2.0 * effectiveIndex / (items.length - 1));

    return Container(
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(alignX, 0),
            duration:
                reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / math.max(1, items.length),
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: thumbColor,
                  borderRadius: BorderRadius.circular((height - 6) / 2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 5,
                      offset: const Offset(0, 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final item in items)
                Expanded(
                  child: WeReadPressable(
                    key: keyBuilder?.call(item.value),
                    pressedScale: 0.94,
                    haptic: true,
                    onTap: () => onSelected(item.value),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration:
                            reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 160),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight:
                              item.value == selectedValue
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                          color:
                              item.value == selectedValue
                                  ? activeTextColor
                                  : inactiveTextColor,
                        ),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textScaler: MediaQuery.textScalerOf(
                            context,
                          ).clamp(maxScaleFactor: 1.2),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

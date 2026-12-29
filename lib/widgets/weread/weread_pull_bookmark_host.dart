import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// Wraps a paginated reading canvas so dragging vertically downward pulls
/// out WeRead's signature top-right bookmark ribbon to add/remove a bookmark.
class WeReadPullBookmarkHost extends StatefulWidget {
  const WeReadPullBookmarkHost({
    super.key,
    required this.enabled,
    required this.isBookmarked,
    required this.palette,
    required this.onToggleBookmark,
    required this.child,
    this.showCornerRibbon = true,
  });

  final bool enabled;
  final bool isBookmarked;
  final WeReadChromePalette palette;
  final Future<void> Function() onToggleBookmark;
  final Widget child;
  final bool showCornerRibbon;

  static const double triggerThreshold = 56;
  static const double maxPull = 84;

  @override
  State<WeReadPullBookmarkHost> createState() => _WeReadPullBookmarkHostState();
}

class _WeReadPullBookmarkHostState extends State<WeReadPullBookmarkHost>
    with SingleTickerProviderStateMixin {
  AnimationController? _rebound;

  AnimationController _ensureRebound() {
    return _rebound ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
      if (!mounted) return;
      final value = _rebound?.value ?? 0;
      setState(
        () => _pull = _reboundStart * (1 - Curves.easeOutCubic.transform(value)),
      );
    });
  }

  double _pull = 0;
  double _reboundStart = 0;
  bool _armed = false;
  bool _dragging = false;

  @override
  void didUpdateWidget(covariant WeReadPullBookmarkHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled && !widget.enabled && _dragging) {
      _finishDrag(cancelled: true);
    }
  }

  @override
  void dispose() {
    _rebound?.dispose();
    super.dispose();
  }

  void _onDragStart(DragStartDetails details) {
    if (!widget.enabled) return;
    _rebound?.stop();
    _dragging = true;
    _armed = false;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!widget.enabled || !_dragging) return;
    final next = (_pull + details.delta.dy * 0.72).clamp(
      0.0,
      WeReadPullBookmarkHost.maxPull,
    );
    final armedNow = next >= WeReadPullBookmarkHost.triggerThreshold;
    if (armedNow && !_armed) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() {
      _pull = next;
      _armed = armedNow;
    });
  }

  void _finishDrag({required bool cancelled}) {
    if (!_dragging) return;
    _dragging = false;
    final shouldToggle = !cancelled && _armed;
    _armed = false;
    _reboundStart = _pull;
    if (_pull > 0) {
      if (MediaQuery.disableAnimationsOf(context)) {
        setState(() => _pull = 0);
      } else {
        _ensureRebound().forward(from: 0);
      }
    }
    if (shouldToggle) {
      unawaited(widget.onToggleBookmark());
    }
  }

  @override
  Widget build(BuildContext context) {
    final showRibbon = _pull > 1.0;
    final progress = (_pull / WeReadPullBookmarkHost.triggerThreshold).clamp(
      0.0,
      1.0,
    );
    final safeTop = MediaQuery.paddingOf(context).top;
    final label = context.ui(
      widget.isBookmarked
          ? (_armed ? '松手移除书签' : '下拉移除书签')
          : (_armed ? '松手添加书签' : '下拉添加书签'),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: widget.enabled ? _onDragStart : null,
      onVerticalDragUpdate: widget.enabled ? _onDragUpdate : null,
      onVerticalDragEnd: widget.enabled ? (_) => _finishDrag(cancelled: false) : null,
      onVerticalDragCancel: widget.enabled ? () => _finishDrag(cancelled: true) : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (widget.isBookmarked && widget.showCornerRibbon && !showRibbon)
            Positioned(
              top: safeTop,
              right: 24,
              child: WeReadBookmarkCornerRibbon(
                visible: widget.isBookmarked,
                color: widget.palette.accent.withValues(alpha: 0.85),
              ),
            ),
          if (showRibbon)
            Positioned(
              top: safeTop + 6,
              right: 22,
              child: IgnorePointer(
                child: Opacity(
                  opacity: math.min(1, progress * 1.15),
                  child: Transform.translate(
                    offset: Offset(0, -18 * (1 - progress) + _pull * 0.22),
                    child: Container(
                      key: const ValueKey('weread-pull-bookmark-ribbon'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color:
                            _armed
                                ? widget.palette.accent
                                : widget.palette.chromeBg,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color:
                              _armed
                                  ? widget.palette.accent
                                  : widget.palette.divider,
                          width: 0.8,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            widget.isBookmarked || _armed
                                ? CupertinoIcons.bookmark_fill
                                : CupertinoIcons.bookmark,
                            size: 15,
                            color: _armed ? Colors.white : widget.palette.accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color:
                                  _armed ? Colors.white : widget.palette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Persistent non-interactive top-right swallowtail bookmark ribbon shown
/// during immersive reading on bookmarked pages in both paged and scroll modes.
class WeReadBookmarkCornerRibbon extends StatelessWidget {
  const WeReadBookmarkCornerRibbon({
    super.key,
    required this.visible,
    required this.color,
  });

  final bool visible;
  final Color color;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration:
            MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
        child: CustomPaint(
          key: const ValueKey('weread-bookmark-corner-ribbon'),
          size: const Size(11, 18),
          painter: _CornerBookmarkPainter(color: color),
        ),
      ),
    );
  }
}

class _CornerBookmarkPainter extends CustomPainter {
  const _CornerBookmarkPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path =
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(size.width / 2, size.height - 5)
          ..lineTo(0, size.height)
          ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CornerBookmarkPainter oldDelegate) =>
      color != oldDelegate.color;
}

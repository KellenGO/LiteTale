import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_speech_scope.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';

import 'weread_chrome_controller.dart';

/// Shared icon-only 5-tab bar matching real WeRead iOS screenshots:
/// 1. 目录 (`≡`)   2. 笔记与书签 (pen-nib in circle)   3. 进度与统计 (`-○-`)
/// 4. 主题与亮度 (8-ray sun)   5. 字体与排版 (`A`)
class WeReadBottomTabStrip extends StatelessWidget {
  const WeReadBottomTabStrip({
    super.key,
    required this.palette,
    required this.activeIndex,
    required this.onCatalog,
    required this.onNotes,
    required this.onProgress,
    required this.onTheme,
    required this.onFont,
  });

  final WeReadChromePalette palette;

  /// Active tab index (`0` 目录, `1` 笔记/书签, `2` 进度, `3` 主题, `4` 字体, or `-1`).
  final int activeIndex;
  final VoidCallback onCatalog;
  final VoidCallback onNotes;
  final VoidCallback onProgress;
  final VoidCallback onTheme;
  final VoidCallback onFont;

  static const double barHeight = 52;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final inactive = palette.ink.withValues(alpha: palette.isDark ? 0.68 : 0.62);
    Color colorFor(int index) => activeIndex == index ? palette.accent : inactive;

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SizedBox(
            height: barHeight,
            child: Row(
              children: [
                _IconTab(
                  key: const ValueKey('reader-catalog'),
                  tooltip: context.ui('目录'),
                  onTap: onCatalog,
                  child: CustomPaint(
                    key: const ValueKey('weread-glyph-catalog'),
                    size: const Size(22, 20),
                    painter: _CatalogTabGlyphPainter(color: colorFor(0)),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-notes'),
                  tooltip: context.ui('笔记与书签'),
                  onTap: onNotes,
                  child: CustomPaint(
                    key: const ValueKey('weread-glyph-notes'),
                    size: const Size(22, 22),
                    painter: _NotesTabGlyphPainter(
                      active: activeIndex == 1,
                      color: colorFor(1),
                      cutoutColor: palette.chromeBg,
                    ),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-progress'),
                  tooltip: context.ui('进度'),
                  onTap: onProgress,
                  child: CustomPaint(
                    key: const ValueKey('weread-glyph-progress'),
                    size: const Size(26, 20),
                    painter: _ProgressTabGlyphPainter(
                      active: activeIndex == 2,
                      color: colorFor(2),
                    ),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-theme'),
                  tooltip: context.ui('主题'),
                  onTap: onTheme,
                  child: CustomPaint(
                    key: const ValueKey('weread-glyph-theme'),
                    size: const Size(22, 22),
                    painter: _ThemeTabGlyphPainter(
                      active: activeIndex == 3,
                      color: colorFor(3),
                    ),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-font'),
                  tooltip: context.ui('字体'),
                  onTap: onFont,
                  child: AnimatedDefaultTextStyle(
                    duration:
                        reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                    style: TextStyle(
                      fontSize: 20.5,
                      height: 1.0,
                      letterSpacing: -0.2,
                      fontWeight:
                          activeIndex == 4 ? FontWeight.w600 : FontWeight.w400,
                      color: colorFor(4),
                    ),
                    child: const Text('A', textScaler: TextScaler.noScaling),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IconTab extends StatelessWidget {
  const _IconTab({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.child,
  });

  final String tooltip;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: WeReadPressable(
          onTap: onTap,
          pressedScale: 0.88,
          haptic: true,
          child: SizedBox(
            height: WeReadBottomTabStrip.barHeight,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// Paints WeRead's crisp 3-line catalog icon (`≡`).
class _CatalogTabGlyphPainter extends CustomPainter {
  const _CatalogTabGlyphPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const halfWidth = 9.0;
    const gap = 5.5;
    final paint =
        Paint()
          ..color = color
          ..strokeWidth = 1.65
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(cx - halfWidth, cy - gap),
      Offset(cx + halfWidth, cy - gap),
      paint,
    );
    canvas.drawLine(
      Offset(cx - halfWidth, cy),
      Offset(cx + halfWidth, cy),
      paint,
    );
    canvas.drawLine(
      Offset(cx - halfWidth, cy + gap),
      Offset(cx + halfWidth, cy + gap),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CatalogTabGlyphPainter oldDelegate) =>
      color != oldDelegate.color;
}

/// Paints WeRead's exact Notes tab glyph: a circular badge containing a
/// diagonal stylized pen nib. Inactive = crisp outline ring + nib;
/// Active = solid accent circle with clean white cutout nib inside.
class _NotesTabGlyphPainter extends CustomPainter {
  const _NotesTabGlyphPainter({
    required this.active,
    required this.color,
    required this.cutoutColor,
  });

  final bool active;
  final Color color;
  final Color cutoutColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 9.7;

    if (active) {
      canvas.drawCircle(center, radius, Paint()..color = color);
    } else {
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = color
          ..strokeWidth = 1.55
          ..style = PaintingStyle.stroke,
      );
    }

    // Draw diagonal fountain/feather nib rotated around circle center.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);

    final nibPath =
        Path()
          ..moveTo(0, -6.2)
          ..quadraticBezierTo(4.2, -1.2, 2.7, 3.8)
          ..lineTo(0, 5.6)
          ..lineTo(-2.7, 3.8)
          ..quadraticBezierTo(-4.2, -1.2, 0, -6.2)
          ..close();

    if (active) {
      canvas.drawPath(
        nibPath,
        Paint()
          ..color = cutoutColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(0, 1.0),
        const Offset(0, 5.5),
        Paint()
          ..color = color
          ..strokeWidth = 1.25
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(const Offset(0, 0.2), 0.95, Paint()..color = color);
    } else {
      final stroke =
          Paint()
            ..color = color
            ..strokeWidth = 1.35
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..style = PaintingStyle.stroke;
      canvas.drawPath(nibPath, stroke);
      canvas.drawLine(
        const Offset(0, 0.8),
        const Offset(0, 5.2),
        Paint()
          ..color = color
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NotesTabGlyphPainter oldDelegate) =>
      active != oldDelegate.active ||
      color != oldDelegate.color ||
      cutoutColor != oldDelegate.cutoutColor;
}

/// Paints WeRead's iconic `-○-` middle progress tab glyph (hollow ring when
/// inactive, filled accent dot when active).
class _ProgressTabGlyphPainter extends CustomPainter {
  const _ProgressTabGlyphPainter({
    required this.active,
    required this.color,
  });

  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final cx = size.width / 2;
    const radius = 5.4;
    const gap = 2.4;
    const tick = 3.2;
    final stroke =
        Paint()
          ..color = color
          ..strokeWidth = 1.65
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(cx - radius - gap - tick, cy),
      Offset(cx - radius - gap, cy),
      stroke,
    );
    canvas.drawLine(
      Offset(cx + radius + gap, cy),
      Offset(cx + radius + gap + tick, cy),
      stroke,
    );

    if (active) {
      canvas.drawCircle(Offset(cx, cy), radius, Paint()..color = color);
    } else {
      canvas.drawCircle(Offset(cx, cy), radius, stroke);
    }
  }

  @override
  bool shouldRepaint(_ProgressTabGlyphPainter oldDelegate) =>
      active != oldDelegate.active || color != oldDelegate.color;
}

/// Paints WeRead's crisp 8-ray minimalist sun icon (`☀`).
class _ThemeTabGlyphPainter extends CustomPainter {
  const _ThemeTabGlyphPainter({
    required this.active,
    required this.color,
  });

  final bool active;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const coreRadius = 4.4;
    const rayStart = 6.7;
    const rayEnd = 9.1;

    final rayPaint =
        Paint()
          ..color = color
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    for (var i = 0; i < 8; i++) {
      final angle = i * (math.pi / 4);
      final dx = math.cos(angle);
      final dy = math.sin(angle);
      canvas.drawLine(
        Offset(center.dx + dx * rayStart, center.dy + dy * rayStart),
        Offset(center.dx + dx * rayEnd, center.dy + dy * rayEnd),
        rayPaint,
      );
    }

    if (active) {
      canvas.drawCircle(center, coreRadius + 0.5, Paint()..color = color);
    } else {
      canvas.drawCircle(center, coreRadius, rayPaint);
    }
  }

  @override
  bool shouldRepaint(_ThemeTabGlyphPainter oldDelegate) =>
      active != oldDelegate.active || color != oldDelegate.color;
}

/// Full-width WeRead iOS bottom dock: optional Jump-Back pill, seamless
/// expandable inline sub-panel (Progress / Theme / Font), and icon-only
/// 5-tab bar.
class WeReadBottomBar extends StatefulWidget {
  const WeReadBottomBar({
    super.key,
    required this.visible,
    required this.controller,
    required this.palette,
    required this.onCatalog,
    required this.onNotes,
    required this.progressPanelBuilder,
    required this.themePanelBuilder,
    required this.fontPanelBuilder,
    this.onJumpBack,
  });

  final bool visible;
  final WeReadChromeController controller;
  final WeReadChromePalette palette;
  final VoidCallback onCatalog;
  final VoidCallback onNotes;
  final WidgetBuilder progressPanelBuilder;
  final WidgetBuilder themePanelBuilder;
  final WidgetBuilder fontPanelBuilder;
  final ValueChanged<WeReadJumpAnchor>? onJumpBack;

  static const double tabBarHeight = WeReadBottomTabStrip.barHeight;

  @override
  State<WeReadBottomBar> createState() => _WeReadBottomBarState();
}

class _WeReadBottomBarState extends State<WeReadBottomBar>
    with SingleTickerProviderStateMixin {
  late bool _hasOpened = widget.visible;
  late final AnimationController _slide = AnimationController(
    vsync: this,
    value: widget.visible ? 1 : 0,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 180),
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _slide,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void didUpdateWidget(covariant WeReadBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) _hasOpened = true;
    if (oldWidget.visible != widget.visible) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _slide.value = widget.visible ? 1 : 0;
      } else if (widget.visible) {
        _slide.forward();
      } else {
        _slide.reverse();
      }
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  Widget _buildActivePanel(BuildContext context, WeReadBottomPanel panel) {
    return switch (panel) {
      WeReadBottomPanel.progress => widget.progressPanelBuilder(context),
      WeReadBottomPanel.theme => widget.themePanelBuilder(context),
      WeReadBottomPanel.font => widget.fontPanelBuilder(context),
      WeReadBottomPanel.none => const SizedBox.shrink(),
    };
  }

  int _activeTabIndex(WeReadBottomPanel panel) => switch (panel) {
    WeReadBottomPanel.progress => 2,
    WeReadBottomPanel.theme => 3,
    WeReadBottomPanel.font => 4,
    WeReadBottomPanel.none => -1,
  };

  @override
  Widget build(BuildContext context) {
    final exit = ReaderSpeechScope.exitOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final palette = widget.palette;

    final bar = ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final panel = widget.controller.activePanel;
        final anchor = widget.controller.jumpAnchor;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (anchor != null && widget.onJumpBack != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: WeReadPressable(
                    key: const ValueKey('weread-jump-back'),
                    pressedScale: 0.96,
                    haptic: true,
                    onTap: () {
                      final consumed = widget.controller.consumeJumpAnchor();
                      if (consumed != null) widget.onJumpBack!(consumed);
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
                      decoration: ShapeDecoration(
                        color: palette.chromeBg,
                        shape: StadiumBorder(
                          side: BorderSide(color: palette.divider, width: 0.5),
                        ),
                        shadows: [
                          BoxShadow(
                            color: palette.dockShadowColor,
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.arrow_uturn_left,
                            size: 13,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 210),
                            child: Text(
                              '返回「${anchor.chapterTitle}」',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: palette.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.controller.clearJumpAnchor,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                CupertinoIcons.xmark,
                                size: 12,
                                color: palette.secondaryInk,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.chromeBg,
                border: Border(
                  top: BorderSide(color: palette.divider, width: 0.5),
                ),
                boxShadow: [
                  BoxShadow(
                    color: palette.dockShadowColor,
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipRect(
                      child: AnimatedSize(
                        duration:
                            reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 230),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.bottomCenter,
                        child: AnimatedSwitcher(
                          duration:
                              reduceMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (currentChild, previousChildren) {
                            return Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                ...previousChildren,
                                if (currentChild != null) currentChild,
                              ],
                            );
                          },
                          transitionBuilder: (child, animation) {
                            if (reduceMotion) return child;
                            final slide = Tween<Offset>(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(animation);
                            return FadeTransition(
                              opacity: animation,
                              child: SlideTransition(
                                position: slide,
                                child: child,
                              ),
                            );
                          },
                          child:
                              panel == WeReadBottomPanel.none
                                  ? const SizedBox(
                                    key: ValueKey(WeReadBottomPanel.none),
                                    width: double.infinity,
                                  )
                                  : KeyedSubtree(
                                    key: ValueKey(panel),
                                    child: Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 720,
                                        ),
                                        child: _buildActivePanel(context, panel),
                                      ),
                                    ),
                                  ),
                        ),
                      ),
                    ),
                    WeReadBottomTabStrip(
                      palette: palette,
                      activeIndex: _activeTabIndex(panel),
                      onCatalog: widget.onCatalog,
                      onNotes: widget.onNotes,
                      onProgress:
                          () => widget.controller.togglePanel(
                            WeReadBottomPanel.progress,
                          ),
                      onTheme:
                          () => widget.controller.togglePanel(
                            WeReadBottomPanel.theme,
                          ),
                      onFont:
                          () => widget.controller.togglePanel(
                            WeReadBottomPanel.font,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );

    final child = _hasOpened ? bar : const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Listenable.merge([_curved, exit ?? kAlwaysDismissedAnimation]),
      child: child,
      builder: (context, child) {
        final progress = _curved.value;
        final departing = Curves.easeInOutCubic.transform(exit?.value ?? 0);
        final inactive = !widget.visible || exit != null;
        return Offstage(
          offstage: (!widget.visible && progress <= 0.001) || departing == 1,
          child: IgnorePointer(
            ignoring: inactive,
            child: ExcludeSemantics(
              excluding: inactive,
              child: ExcludeFocus(
                excluding: inactive,
                child: FractionalTranslation(
                  translation: Offset(0, (1 - progress) + departing * 1.3),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

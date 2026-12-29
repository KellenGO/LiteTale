import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_speech_scope.dart';

import 'weread_chrome_controller.dart';

/// Shared icon-only 5-tab bar matching real WeRead iOS screenshots:
/// 1. 目录 (`≡`)   2. 笔记与书签 (pen circle)   3. 进度与统计 (`-○-`)
/// 4. 主题与亮度 (`☀`)   5. 字体与排版 (`A`)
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
    final inactive = palette.ink.withValues(alpha: 0.72);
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
                  child: Icon(
                    CupertinoIcons.line_horizontal_3,
                    size: 23,
                    color: colorFor(0),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-notes'),
                  tooltip: context.ui('笔记与书签'),
                  onTap: onNotes,
                  child: Icon(
                    activeIndex == 1
                        ? CupertinoIcons.compass_fill
                        : CupertinoIcons.compass,
                    size: 23,
                    color: colorFor(1),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-progress'),
                  tooltip: context.ui('进度'),
                  onTap: onProgress,
                  child: CustomPaint(
                    size: const Size(24, 18),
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
                  child: Icon(
                    activeIndex == 3
                        ? CupertinoIcons.sun_max_fill
                        : CupertinoIcons.sun_max,
                    size: 23,
                    color: colorFor(3),
                  ),
                ),
                _IconTab(
                  key: const ValueKey('weread-tab-font'),
                  tooltip: context.ui('字体'),
                  onTap: onFont,
                  child: Text(
                    'A',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 22,
                      height: 1,
                      fontWeight:
                          activeIndex == 4 ? FontWeight.w600 : FontWeight.w400,
                      color: colorFor(4),
                    ),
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
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: WeReadBottomTabStrip.barHeight,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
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
    final radius = 5.4;
    final stroke =
        Paint()
          ..color = color
          ..strokeWidth = 1.7
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;

    // Side ticks
    canvas.drawLine(Offset(1.5, cy), Offset(cx - radius - 2.6, cy), stroke);
    canvas.drawLine(
      Offset(cx + radius + 2.6, cy),
      Offset(size.width - 1.5, cy),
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

/// Full-width WeRead iOS bottom dock: optional Jump-Back pill, expandable
/// inline sub-panel (Progress / Theme / Font), and the icon-only 5-tab bar.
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
                  child: Material(
                    color: palette.chromeBg,
                    elevation: 3,
                    shadowColor: Colors.black.withValues(alpha: 0.14),
                    shape: StadiumBorder(
                      side: BorderSide(color: palette.divider, width: 0.6),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const ValueKey('weread-jump-back'),
                      onTap: () {
                        final consumed = widget.controller.consumeJumpAnchor();
                        if (consumed != null) widget.onJumpBack!(consumed);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 7, 6, 7),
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
              ),
            Material(
              color: palette.chromeBg,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: palette.divider, width: 0.5),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration:
                          reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.bottomCenter,
                      child:
                          panel == WeReadBottomPanel.none
                              ? const SizedBox(width: double.infinity)
                              : DecoratedBox(
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: palette.divider,
                                      width: 0.5,
                                    ),
                                  ),
                                ),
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

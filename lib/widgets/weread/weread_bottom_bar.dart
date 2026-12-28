import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_speech_scope.dart';

import 'weread_chrome_controller.dart';

/// Full-width WeRead iOS bottom dock: optional Jump-Back pill, expandable
/// inline sub-panel (Progress / Theme / Font), and the 5-tab bottom bar.
class WeReadBottomBar extends StatefulWidget {
  const WeReadBottomBar({
    super.key,
    required this.visible,
    required this.controller,
    required this.palette,
    required this.isDark,
    required this.onCatalog,
    required this.onToggleNight,
    required this.progressPanelBuilder,
    required this.themePanelBuilder,
    required this.fontPanelBuilder,
    this.onJumpBack,
  });

  final bool visible;
  final WeReadChromeController controller;
  final WeReadChromePalette palette;
  final bool isDark;
  final VoidCallback onCatalog;
  final VoidCallback onToggleNight;
  final WidgetBuilder progressPanelBuilder;
  final WidgetBuilder themePanelBuilder;
  final WidgetBuilder fontPanelBuilder;
  final ValueChanged<WeReadJumpAnchor>? onJumpBack;

  static const double tabBarHeight = 56;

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
                    SafeArea(
                      top: false,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: SizedBox(
                            height: WeReadBottomBar.tabBarHeight,
                            child: Row(
                          children: [
                            _BottomTab(
                              key: const ValueKey('reader-catalog'),
                              label: context.ui('目录'),
                              icon: CupertinoIcons.list_bullet,
                              active: false,
                              palette: palette,
                              onTap: widget.onCatalog,
                            ),
                            _BottomTab(
                              key: const ValueKey('weread-tab-progress'),
                              label: context.ui('进度'),
                              icon: CupertinoIcons.slider_horizontal_3,
                              active: panel == WeReadBottomPanel.progress,
                              palette: palette,
                              onTap:
                                  () => widget.controller.togglePanel(
                                    WeReadBottomPanel.progress,
                                  ),
                            ),
                            _BottomTab(
                              key: const ValueKey('weread-tab-theme'),
                              label: context.ui('主题'),
                              icon: CupertinoIcons.sun_max,
                              active: panel == WeReadBottomPanel.theme,
                              palette: palette,
                              onTap:
                                  () => widget.controller.togglePanel(
                                    WeReadBottomPanel.theme,
                                  ),
                            ),
                            _BottomTab(
                              key: const ValueKey('weread-tab-font'),
                              label: context.ui('字体'),
                              customGlyph: Text(
                                'Aa',
                                style: TextStyle(
                                  fontSize: 18,
                                  height: 1,
                                  fontWeight:
                                      panel == WeReadBottomPanel.font
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                  color:
                                      panel == WeReadBottomPanel.font
                                          ? palette.accent
                                          : palette.ink,
                                ),
                              ),
                              active: panel == WeReadBottomPanel.font,
                              palette: palette,
                              onTap:
                                  () => widget.controller.togglePanel(
                                    WeReadBottomPanel.font,
                                  ),
                            ),
                            _BottomTab(
                              key: const ValueKey('weread-tab-night'),
                              label: context.ui(widget.isDark ? '日间' : '夜间'),
                              icon:
                                  widget.isDark
                                      ? CupertinoIcons.sun_max_fill
                                      : CupertinoIcons.moon,
                              active: false,
                              palette: palette,
                              onTap: widget.onToggleNight,
                            ),
                          ],
                        ),
                      ),
                    ),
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

class _BottomTab extends StatelessWidget {
  const _BottomTab({
    super.key,
    required this.label,
    this.icon,
    this.customGlyph,
    required this.active,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final IconData? icon;
  final Widget? customGlyph;
  final bool active;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? palette.accent : palette.ink;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: WeReadBottomBar.tabBarHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 24,
                child: Center(
                  child: customGlyph ?? Icon(icon, size: 21, color: color),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.25),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                  color: active ? palette.accent : palette.secondaryInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

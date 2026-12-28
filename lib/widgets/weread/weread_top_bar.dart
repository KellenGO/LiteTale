import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_speech_scope.dart';

/// Full-width edge-to-edge WeRead iOS top bar with offline-capable actions:
/// Back, book title, optional "加入书架" pill, Listen, Bookmark toggle,
/// Offline Search, and More menu.
class WeReadTopBar extends StatefulWidget {
  const WeReadTopBar({
    super.key,
    required this.visible,
    required this.title,
    required this.palette,
    required this.isBookmarked,
    required this.onBack,
    required this.onToggleBookmark,
    required this.onSearch,
    required this.onMore,
    this.showAddToShelf = false,
    this.onAddToShelf,
  });

  final bool visible;
  final String title;
  final WeReadChromePalette palette;
  final bool isBookmarked;
  final VoidCallback onBack;
  final VoidCallback onToggleBookmark;
  final VoidCallback onSearch;
  final VoidCallback onMore;
  final bool showAddToShelf;
  final VoidCallback? onAddToShelf;

  static const double barHeight = 48;

  @override
  State<WeReadTopBar> createState() => _WeReadTopBarState();
}

class _WeReadTopBarState extends State<WeReadTopBar> {
  late bool _hasOpened = widget.visible;

  @override
  void didUpdateWidget(covariant WeReadTopBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible) _hasOpened = true;
  }

  @override
  Widget build(BuildContext context) {
    final exit = ReaderSpeechScope.exitOf(context);
    final speech = ReaderSpeechScope.actionOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final palette = widget.palette;

    final content = Material(
      color: palette.chromeBg,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: palette.divider, width: 0.5),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: WeReadTopBar.barHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  _TopBarIconButton(
                    key: const ValueKey('weread-back'),
                    tooltip: context.ui('返回'),
                    icon: CupertinoIcons.back,
                    color: palette.ink,
                    onPressed: widget.onBack,
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (widget.showAddToShelf && widget.onAddToShelf != null) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: GestureDetector(
                        key: const ValueKey('weread-add-shelf'),
                        onTap: widget.onAddToShelf,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.activeChipBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            context.ui('加入书架'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (speech.visible)
                    _TopBarIconButton(
                      key: const ValueKey('reader-speech'),
                      tooltip: context.ui('听书'),
                      icon: CupertinoIcons.headphones,
                      color:
                          speech.open == null
                              ? palette.ink.withValues(alpha: 0.30)
                              : palette.ink,
                      onPressed: speech.open,
                    ),
                  _TopBarIconButton(
                    key: const ValueKey('weread-bookmark-toggle'),
                    tooltip: context.ui(widget.isBookmarked ? '移除书签' : '添加书签'),
                    icon:
                        widget.isBookmarked
                            ? CupertinoIcons.bookmark_fill
                            : CupertinoIcons.bookmark,
                    color: widget.isBookmarked ? palette.accent : palette.ink,
                    onPressed: widget.onToggleBookmark,
                  ),
                  _TopBarIconButton(
                    key: const ValueKey('weread-search'),
                    tooltip: context.ui('搜本书'),
                    icon: CupertinoIcons.search,
                    color: palette.ink,
                    onPressed: widget.onSearch,
                  ),
                  _TopBarIconButton(
                    key: const ValueKey('weread-more'),
                    tooltip: context.ui('更多'),
                    icon: CupertinoIcons.ellipsis,
                    color: palette.ink,
                    onPressed: widget.onMore,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: widget.visible ? 1 : 0, end: widget.visible ? 1 : 0),
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: _hasOpened ? content : const SizedBox.shrink(),
      builder:
          (context, progress, child) => AnimatedBuilder(
            animation: exit ?? kAlwaysDismissedAnimation,
            child: child,
            builder: (context, child) {
              final departing = Curves.easeInOutCubic.transform(
                exit?.value ?? 0,
              );
              final inactive = !widget.visible || exit != null;
              return Offstage(
                offstage:
                    (!widget.visible && progress <= 0.001) || departing == 1,
                child: IgnorePointer(
                  ignoring: inactive,
                  child: ExcludeSemantics(
                    excluding: inactive,
                    child: ExcludeFocus(
                      excluding: inactive,
                      child: FractionalTranslation(
                        translation: Offset(0, -(1 - progress) - departing * 1.3),
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
    );
  }
}

class _TopBarIconButton extends StatelessWidget {
  const _TopBarIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onPressed,
        radius: 22,
        child: SizedBox(
          width: 40,
          height: 44,
          child: Center(child: Icon(icon, size: 21, color: color)),
        ),
      ),
    );
  }
}

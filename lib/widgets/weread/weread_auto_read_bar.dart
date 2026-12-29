import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// Compact WeRead floating auto-reading bar with speed adjustment, pause/resume,
/// and exit controls. Works for both paginated auto-page-turn (seconds/page)
/// and continuous scroll (speed multiplier).
class WeReadAutoReadBar extends StatelessWidget {
  const WeReadAutoReadBar({
    super.key,
    required this.palette,
    required this.paused,
    required this.speedLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onSpeedChanged,
    required this.onDecrease,
    required this.onIncrease,
    required this.onTogglePause,
    required this.onExit,
  });

  final WeReadChromePalette palette;
  final bool paused;
  final String speedLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onTogglePause;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Material(
          key: const ValueKey('weread-auto-read-bar'),
          color: palette.chromeBg,
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: palette.divider, width: 0.7),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(
                        CupertinoIcons.play_rectangle,
                        size: 16,
                        color: palette.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        context.ui(paused ? '自动阅读已暂停' : '自动阅读中'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        speedLabel,
                        style: TextStyle(
                          fontSize: 12,
                          color: palette.secondaryInk,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _RoundControl(
                        key: const ValueKey('weread-auto-dec'),
                        icon: CupertinoIcons.minus,
                        semanticLabel: context.ui('减速'),
                        palette: palette,
                        onTap: onDecrease,
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 3,
                            activeTrackColor: palette.accent,
                            inactiveTrackColor: palette.divider,
                            thumbColor: palette.accent,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                            overlayShape: const RoundSliderOverlayShape(
                              overlayRadius: 14,
                            ),
                          ),
                          child: Slider(
                            value: value.clamp(min, max),
                            min: min,
                            max: max,
                            onChanged: onSpeedChanged,
                          ),
                        ),
                      ),
                      _RoundControl(
                        key: const ValueKey('weread-auto-inc'),
                        icon: CupertinoIcons.plus,
                        semanticLabel: context.ui('加速'),
                        palette: palette,
                        onTap: onIncrease,
                      ),
                      const SizedBox(width: 8),
                      _ActionPill(
                        key: const ValueKey('weread-auto-pause'),
                        label: context.ui(paused ? '继续' : '暂停'),
                        accent: true,
                        palette: palette,
                        onTap: onTogglePause,
                      ),
                      const SizedBox(width: 6),
                      _ActionPill(
                        key: const ValueKey('weread-auto-exit'),
                        label: context.ui('退出'),
                        accent: false,
                        palette: palette,
                        onTap: onExit,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoundControl extends StatelessWidget {
  const _RoundControl({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.palette,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: palette.chipBg,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 14, color: palette.ink),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    super.key,
    required this.label,
    required this.accent,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool accent;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: accent ? palette.activeChipBg : palette.chipBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: accent ? palette.accent : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Thin 2pt countdown bar pinned at the very bottom during paginated auto-turn.
class WeReadAutoReadProgressLine extends StatelessWidget {
  const WeReadAutoReadProgressLine({
    super.key,
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: 2,
        width: double.infinity,
        child: Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: progress.clamp(0.0, 1.0),
            child: ColoredBox(
              color: color.withValues(alpha: 0.72),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

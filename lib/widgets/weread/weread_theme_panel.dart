import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// WeRead inline Theme & Brightness sub-panel:
/// - Row 1: Brightness slider + "系统" toggle
/// - Row 2: 7 WeRead paper swatches with active ring
/// - Row 3: Eye-care mode toggle (+ warmth slider) & custom paper background
class WeReadThemePanel extends StatefulWidget {
  const WeReadThemePanel({
    super.key,
    required this.palette,
    required this.settings,
    required this.onSelectTheme,
    required this.onUpdateSettings,
  });

  final WeReadChromePalette palette;
  final WeReadReaderSettings settings;
  final ValueChanged<WeReadPaperTheme> onSelectTheme;
  final ValueChanged<
    WeReadReaderSettings Function(WeReadReaderSettings current)
  >
  onUpdateSettings;

  @override
  State<WeReadThemePanel> createState() => _WeReadThemePanelState();
}

class _WeReadThemePanelState extends State<WeReadThemePanel> {
  double? _systemBrightness;

  @override
  void initState() {
    super.initState();
    if (widget.settings.followSystemBrightness) {
      _syncSystemBrightness();
    }
  }

  @override
  void didUpdateWidget(covariant WeReadThemePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.settings.followSystemBrightness &&
        widget.settings.followSystemBrightness) {
      _syncSystemBrightness();
    }
  }

  void _syncSystemBrightness() {
    IosDeviceReaderBridge.instance.getScreenBrightness().then((value) {
      if (mounted && value != null) {
        setState(() => _systemBrightness = value.clamp(0.05, 1.0));
      }
    });
  }

  Future<void> _pickBackground(BuildContext context, bool isDark) async {
    final cubit = context.read<ReaderBackgroundCubit>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failText = context.ui('未能设置背景图片');
    try {
      if (isDark) {
        await cubit.updateDarkBackground();
      } else {
        await cubit.updateLightBackground();
      }
    } catch (_) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(failText),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final settings = widget.settings;
    final onSelectTheme = widget.onSelectTheme;
    final onUpdateSettings = widget.onUpdateSettings;
    final displayedBrightness =
        settings.followSystemBrightness && _systemBrightness != null
            ? _systemBrightness!
            : settings.brightness;
    final bgCubit = context.watch<ReaderBackgroundCubit?>();
    final hasBg =
        bgCubit != null &&
        (palette.isDark
            ? bgCubit.getDarkBackgroundPath() != null
            : bgCubit.getLightBackgroundPath() != null);

    final sliderTheme = SliderTheme.of(context).copyWith(
      trackHeight: 3,
      activeTrackColor: palette.accent,
      inactiveTrackColor: palette.divider,
      thumbColor: palette.accent,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
      overlayColor: palette.accent.withValues(alpha: 0.14),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                CupertinoIcons.sun_min,
                size: 18,
                color: palette.secondaryInk,
              ),
              Expanded(
                child: SliderTheme(
                  data: sliderTheme,
                  child: Slider(
                    key: const ValueKey('weread-brightness-slider'),
                    value: displayedBrightness.clamp(0.05, 1.0),
                    min: 0.05,
                    max: 1.0,
                    onChanged:
                        (value) => onUpdateSettings(
                          (current) => current.copyWith(
                            followSystemBrightness: false,
                            brightness: value,
                          ),
                        ),
                  ),
                ),
              ),
              Icon(
                CupertinoIcons.sun_max,
                size: 20,
                color: palette.secondaryInk,
              ),
              const SizedBox(width: 10),
              GestureDetector(
                key: const ValueKey('weread-system-brightness'),
                onTap:
                    () => onUpdateSettings(
                      (current) => current.copyWith(
                        followSystemBrightness: !current.followSystemBrightness,
                      ),
                    ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        settings.followSystemBrightness
                            ? palette.activeChipBg
                            : palette.chipBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color:
                          settings.followSystemBrightness
                              ? palette.accent
                              : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    context.ui('系统'),
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.25),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color:
                          settings.followSystemBrightness
                              ? palette.accent
                              : palette.ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var index = 0; index < wereadPaperThemes.length; index++) ...[
                  if (index > 0) const SizedBox(width: 10),
                  Builder(
                    builder: (context) {
                      final theme = wereadPaperThemes[index];
                      final selected = palette.matchedThemeId == theme.id;
                      return GestureDetector(
                        key: ValueKey('weread-theme-${theme.id}'),
                        onTap: () => onSelectTheme(theme),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 54,
                              height: 38,
                              decoration: BoxDecoration(
                                color: theme.paper,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color:
                                      selected
                                          ? palette.accent
                                          : (theme.dark
                                              ? Colors.white.withValues(
                                                alpha: 0.14,
                                              )
                                              : Colors.black.withValues(
                                                alpha: 0.10,
                                              )),
                                  width: selected ? 2 : 0.8,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  'Aa',
                                  textScaler: MediaQuery.textScalerOf(
                                    context,
                                  ).clamp(maxScaleFactor: 1.2),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: theme.ink,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              context.ui(theme.label),
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.25),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight:
                                    selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                color:
                                    selected
                                        ? palette.accent
                                        : palette.secondaryInk,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              GestureDetector(
                key: const ValueKey('weread-eyecare-toggle'),
                onTap:
                    () => onUpdateSettings(
                      (current) =>
                          current.copyWith(eyeCareMode: !current.eyeCareMode),
                    ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color:
                        settings.eyeCareMode
                            ? palette.activeChipBg
                            : palette.chipBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color:
                          settings.eyeCareMode
                              ? palette.accent
                              : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        CupertinoIcons.eye,
                        size: 14,
                        color:
                            settings.eyeCareMode ? palette.accent : palette.ink,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        context.ui('护眼模式'),
                        textScaler: MediaQuery.textScalerOf(
                          context,
                        ).clamp(maxScaleFactor: 1.25),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color:
                              settings.eyeCareMode
                                  ? palette.accent
                                  : palette.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (settings.eyeCareMode && !hasBg) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: SliderTheme(
                    data: sliderTheme,
                    child: Slider(
                      key: const ValueKey('weread-eyecare-slider'),
                      value: settings.eyeCareStrength.clamp(0.05, 0.35),
                      min: 0.05,
                      max: 0.35,
                      onChanged:
                          (v) => onUpdateSettings(
                            (current) => current.copyWith(eyeCareStrength: v),
                          ),
                    ),
                  ),
                ),
              ] else
                const Spacer(),
              if (bgCubit != null) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  key: const ValueKey('weread-bg-image'),
                  onTap: () => _pickBackground(context, palette.isDark),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: palette.chipBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      context.ui(hasBg ? '换背景图' : '背景图'),
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.25),
                      style: TextStyle(fontSize: 12, color: palette.ink),
                    ),
                  ),
                ),
                if (hasBg) ...[
                  const SizedBox(width: 6),
                  GestureDetector(
                    key: const ValueKey('weread-bg-clear'),
                    onTap:
                        () =>
                            palette.isDark
                                ? bgCubit.deleteDarkBackground()
                                : bgCubit.deleteLightBackground(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: palette.chipBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        CupertinoIcons.xmark,
                        size: 13,
                        color: palette.secondaryInk,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
          if (settings.eyeCareMode && hasBg) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  context.ui('色温'),
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.25),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.secondaryInk,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: SliderTheme(
                    data: sliderTheme,
                    child: Slider(
                      key: const ValueKey('weread-eyecare-slider'),
                      value: settings.eyeCareStrength.clamp(0.05, 0.35),
                      min: 0.05,
                      max: 0.35,
                      onChanged:
                          (v) => onUpdateSettings(
                            (current) => current.copyWith(eyeCareStrength: v),
                          ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

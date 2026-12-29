import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/theme/weread_reader_theme.dart';

/// WeRead inline Font & Typography sub-panel:
/// - Row 1: Font size A- / slider / A+
/// - Row 2: Font family selector + weight pills (细 / 标准 / 粗)
/// - Row 3: 4 spacing density cards (紧凑 / 适中 / 宽松 / 自定义)
/// - Row 4: Page turn mode pills (仿真 / 覆盖 / 平移 / 上下滚动)
class WeReadFontPanel extends StatefulWidget {
  const WeReadFontPanel({
    super.key,
    required this.palette,
    required this.settings,
    required this.onUpdateSettings,
    required this.onLayoutChanged,
    required this.onSwitchReaderType,
    this.allowScrollMode = true,
  });

  final WeReadChromePalette palette;
  final WeReadReaderSettings settings;
  final ValueChanged<
    WeReadReaderSettings Function(WeReadReaderSettings current)
  >
  onUpdateSettings;
  final Future<void> Function() onLayoutChanged;
  final ValueChanged<ReaderType> onSwitchReaderType;
  final bool allowScrollMode;

  @override
  State<WeReadFontPanel> createState() => _WeReadFontPanelState();
}

class _WeReadFontPanelState extends State<WeReadFontPanel> {
  bool _showCustomSpacing = false;
  double? _draftFontSize;

  Future<void> _setFontSize(BuildContext context, double value) async {
    final clamped = value.roundToDouble().clamp(12.0, 34.0);
    await context.read<FontSizeCubit>().updateFontSize(clamped);
    await widget.onLayoutChanged();
  }

  Future<void> _setWeight(BuildContext context, int weight) async {
    final cubit = context.read<FontWeightCubit?>();
    if (cubit == null) return;
    await cubit.updateWeight(weight);
    await widget.onLayoutChanged();
  }

  Future<void> _applySpacingPreset(
    BuildContext context,
    WeReadSpacingPreset preset,
  ) async {
    setState(() => _showCustomSpacing = false);
    final line = context.read<LineHeightCubit>();
    final para = context.read<ParagraphSpacingCubit>();
    final left = context.read<LeftPaddingCubit>();
    final right = context.read<RightPaddingCubit>();
    await Future.wait([
      line.updateLineHeight(preset.lineHeight),
      para.updateSpacing(preset.paragraphSpacing),
      left.updatePadding(preset.horizontalPadding),
      right.updatePadding(preset.horizontalPadding),
    ]);
    await widget.onLayoutChanged();
  }

  Future<void> _importCustomFont(BuildContext context) async {
    final cubit = context.read<FontSettingsCubit?>();
    if (cubit == null) return;
    try {
      final imported = await cubit.importFont(FontScope.reader);
      if (imported) {
        widget.onUpdateSettings(
          (current) => current.copyWith(readerFontPreset: 'custom'),
        );
        await widget.onLayoutChanged();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(context.uiField('无法导入字体', e)),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(milliseconds: 1800),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final fontSize = context.watch<FontSizeCubit>().state;
    final fontWeight = context.watch<FontWeightCubit?>()?.state ?? 400;
    final lineHeight = context.watch<LineHeightCubit>().state;
    final paragraphSpacing = context.watch<ParagraphSpacingCubit>().state;
    final leftPadding = context.watch<LeftPaddingCubit>().state;
    final rightPadding = context.watch<RightPaddingCubit>().state;
    final topPadding = context.watch<TopBarHeightCubit>().state;
    final readerType = context.watch<ReaderTypeCubit>().state;
    final pageEffect = context.watch<ReaderCurlCubit>().state;
    final fontSettings = context.watch<FontSettingsCubit?>()?.state;

    final effectivePreset =
        fontSettings?.reader != null &&
                widget.settings.readerFontPreset == 'custom'
            ? 'custom'
            : widget.settings.readerFontPreset == 'system'
            ? 'system'
            : 'default';

    final matchedSpacing = wereadSpacingPresets.where(
      (preset) => preset.matches(
        lineHeight: lineHeight,
        paragraphSpacing: paragraphSpacing,
        leftPadding: leftPadding,
        rightPadding: rightPadding,
      ),
    );
    final activeSpacingId =
        _showCustomSpacing
            ? 'custom'
            : (matchedSpacing.firstOrNull?.id ?? 'custom');

    final sliderTheme = SliderTheme.of(context).copyWith(
      trackHeight: 3,
      activeTrackColor: palette.accent,
      inactiveTrackColor: palette.divider,
      thumbColor: palette.accent,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
      overlayColor: palette.accent.withValues(alpha: 0.14),
    );

    final displayedFontSize = (_draftFontSize ?? fontSize).clamp(12.0, 34.0);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 340),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 1: Font size A- / slider / A+
            Row(
              children: [
                _SizeStepButton(
                  key: const ValueKey('weread-font-dec'),
                  label: 'A-',
                  palette: palette,
                  enabled: fontSize > 12,
                  onTap: () => _setFontSize(context, fontSize - 1),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SliderTheme(
                    data: sliderTheme,
                    child: Slider(
                      key: const ValueKey('weread-font-slider'),
                      value: displayedFontSize,
                      min: 12,
                      max: 34,
                      divisions: 22,
                      onChanged: (v) => setState(() => _draftFontSize = v),
                      onChangeEnd: (v) {
                        setState(() => _draftFontSize = null);
                        _setFontSize(context, v);
                      },
                    ),
                  ),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    '${displayedFontSize.round()}',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                _SizeStepButton(
                  key: const ValueKey('weread-font-inc'),
                  label: 'A+',
                  palette: palette,
                  enabled: fontSize < 34,
                  onTap: () => _setFontSize(context, fontSize + 1),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Row 2: Font family + weight
            Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _ChoiceChip(
                          key: const ValueKey('weread-font-default'),
                          label: context.ui('致宋体'),
                          selected: effectivePreset == 'default',
                          palette: palette,
                          onTap: () async {
                            widget.onUpdateSettings(
                              (c) => c.copyWith(readerFontPreset: 'default'),
                            );
                            await widget.onLayoutChanged();
                          },
                        ),
                        const SizedBox(width: 6),
                        _ChoiceChip(
                          key: const ValueKey('weread-font-system'),
                          label: context.ui('系统黑体'),
                          selected: effectivePreset == 'system',
                          palette: palette,
                          onTap: () async {
                            widget.onUpdateSettings(
                              (c) => c.copyWith(readerFontPreset: 'system'),
                            );
                            await widget.onLayoutChanged();
                          },
                        ),
                        if (fontSettings != null) ...[
                          const SizedBox(width: 6),
                          _ChoiceChip(
                            key: const ValueKey('weread-font-custom'),
                            label:
                                fontSettings.reader?.name ??
                                context.ui('+ 导入'),
                            selected: effectivePreset == 'custom',
                            palette: palette,
                            onTap: () async {
                              if (fontSettings.reader != null &&
                                  effectivePreset != 'custom') {
                                widget.onUpdateSettings(
                                  (c) => c.copyWith(readerFontPreset: 'custom'),
                                );
                                await widget.onLayoutChanged();
                              } else {
                                await _importCustomFont(context);
                              }
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: palette.chipBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (label, w) in const [
                        ('细', 300),
                        ('标准', 400),
                        ('粗', 600),
                      ])
                        GestureDetector(
                          key: ValueKey('weread-weight-$w'),
                          onTap: () => _setWeight(context, w),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  fontWeight == w
                                      ? palette.chromeBg
                                      : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              context.ui(label),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight:
                                    fontWeight == w
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                color:
                                    fontWeight == w
                                        ? palette.accent
                                        : palette.secondaryInk,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Row 3: Spacing density cards
            Row(
              children: [
                for (final preset in wereadSpacingPresets) ...[
                  Expanded(
                    child: _SpacingCard(
                      key: ValueKey('weread-spacing-${preset.id}'),
                      label: context.ui(preset.label),
                      densityGap:
                          preset.id == 'compact'
                              ? 2.5
                              : preset.id == 'standard'
                              ? 4.0
                              : 5.5,
                      selected: activeSpacingId == preset.id,
                      palette: palette,
                      onTap: () => _applySpacingPreset(context, preset),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: _SpacingCard(
                    key: const ValueKey('weread-spacing-custom'),
                    label: context.ui('自定义'),
                    densityGap: null,
                    selected:
                        activeSpacingId == 'custom' || _showCustomSpacing,
                    palette: palette,
                    onTap:
                        () => setState(
                          () => _showCustomSpacing = !_showCustomSpacing,
                        ),
                  ),
                ),
              ],
            ),

            if (_showCustomSpacing) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    _CompactSliderRow(
                      label: context.ui('行距'),
                      formatValue: (v) => v.toStringAsFixed(1),
                      value: lineHeight.clamp(1.0, 2.5),
                      min: 1.0,
                      max: 2.5,
                      sliderTheme: sliderTheme,
                      palette: palette,
                      onCommit: (v) async {
                        await context
                            .read<LineHeightCubit>()
                            .updateLineHeight(double.parse(v.toStringAsFixed(1)));
                        await widget.onLayoutChanged();
                      },
                    ),
                    _CompactSliderRow(
                      label: context.ui('段距'),
                      formatValue: (v) => '${v.round()}',
                      value: paragraphSpacing.clamp(0.0, 60.0),
                      min: 0,
                      max: 60,
                      sliderTheme: sliderTheme,
                      palette: palette,
                      onCommit: (v) async {
                        await context
                            .read<ParagraphSpacingCubit>()
                            .updateSpacing(v.roundToDouble());
                        await widget.onLayoutChanged();
                      },
                    ),
                    _CompactSliderRow(
                      label: context.ui('左右边距'),
                      formatValue: (v) => '${v.round()}',
                      value: leftPadding.clamp(8.0, 60.0),
                      min: 8,
                      max: 60,
                      sliderTheme: sliderTheme,
                      palette: palette,
                      onCommit: (v) async {
                        final rounded = v.roundToDouble();
                        await Future.wait([
                          context.read<LeftPaddingCubit>().updatePadding(rounded),
                          context.read<RightPaddingCubit>().updatePadding(rounded),
                        ]);
                        await widget.onLayoutChanged();
                      },
                    ),
                    _CompactSliderRow(
                      label: context.ui('上下边距'),
                      formatValue: (v) => '${v.round()}',
                      value: topPadding.clamp(0.0, 60.0),
                      min: 0,
                      max: 60,
                      sliderTheme: sliderTheme,
                      palette: palette,
                      onCommit: (v) async {
                        final rounded = v.roundToDouble();
                        await Future.wait([
                          context.read<TopBarHeightCubit>().updateHeight(rounded),
                          context
                              .read<BottomBarHeightCubit>()
                              .updateHeight(rounded),
                        ]);
                        await widget.onLayoutChanged();
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Row 4: Page turn mode selector
            Row(
              children: [
                for (final (keyId, label, effect, isScroll) in const [
                  ('paper', '仿真', ReaderPageEffect.paper, false),
                  ('cover', '覆盖', ReaderPageEffect.cover, false),
                  ('slide', '平移', ReaderPageEffect.slide, false),
                  ('scroll', '上下滚动', null, true),
                ]) ...[
                  Expanded(
                    child:
                        isScroll && !widget.allowScrollMode
                            ? Tooltip(
                              message: context.ui('当前书籍仅支持分页模式'),
                              child: _TurnModePill(
                                key: ValueKey('weread-turn-$keyId'),
                                label: context.ui(label),
                                selected: false,
                                enabled: false,
                                palette: palette,
                                onTap: null,
                              ),
                            )
                            : _TurnModePill(
                              key: ValueKey('weread-turn-$keyId'),
                              label: context.ui(label),
                              selected:
                                  isScroll
                                      ? (widget.allowScrollMode &&
                                          readerType == ReaderType.html)
                                      : ((!widget.allowScrollMode ||
                                              readerType ==
                                                  ReaderType.normal) &&
                                          pageEffect == effect),
                              palette: palette,
                              onTap: () async {
                                if (isScroll) {
                                  widget.onSwitchReaderType(ReaderType.html);
                                } else {
                                  await context
                                      .read<ReaderCurlCubit>()
                                      .setEffect(effect!);
                                  if (readerType != ReaderType.normal) {
                                    widget.onSwitchReaderType(
                                      ReaderType.normal,
                                    );
                                  }
                                }
                              },
                            ),
                  ),
                  if (keyId != 'scroll') const SizedBox(width: 8),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SizeStepButton extends StatelessWidget {
  const _SizeStepButton({
    super.key,
    required this.label,
    required this.palette,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final WeReadChromePalette palette;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 56,
        height: 34,
        decoration: BoxDecoration(
          color: palette.chipBg,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color:
                  enabled ? palette.ink : palette.ink.withValues(alpha: 0.28),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    super.key,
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
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? palette.activeChipBg : palette.chipBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.accent : palette.ink,
          ),
        ),
      ),
    );
  }
}

class _SpacingCard extends StatelessWidget {
  const _SpacingCard({
    super.key,
    required this.label,
    required this.densityGap,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final double? densityGap;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final barColor = selected ? palette.accent : palette.secondaryInk;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.activeChipBg : palette.chipBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 18,
              child: Center(
                child:
                    densityGap == null
                        ? Icon(
                          CupertinoIcons.slider_horizontal_3,
                          size: 16,
                          color: barColor,
                        )
                        : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(width: 24, height: 1.8, color: barColor),
                            SizedBox(height: densityGap),
                            Container(width: 24, height: 1.8, color: barColor),
                            SizedBox(height: densityGap),
                            Container(width: 16, height: 1.8, color: barColor),
                          ],
                        ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? palette.accent : palette.secondaryInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactSliderRow extends StatefulWidget {
  const _CompactSliderRow({
    required this.label,
    required this.formatValue,
    required this.value,
    required this.min,
    required this.max,
    required this.sliderTheme,
    required this.palette,
    required this.onCommit,
  });

  final String label;
  final String Function(double value) formatValue;
  final double value;
  final double min;
  final double max;
  final SliderThemeData sliderTheme;
  final WeReadChromePalette palette;
  final ValueChanged<double> onCommit;

  @override
  State<_CompactSliderRow> createState() => _CompactSliderRowState();
}

class _CompactSliderRowState extends State<_CompactSliderRow> {
  double? _draft;

  @override
  Widget build(BuildContext context) {
    final displayed = (_draft ?? widget.value).clamp(widget.min, widget.max);
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(
              widget.label,
              style: TextStyle(fontSize: 11.5, color: widget.palette.secondaryInk),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: widget.sliderTheme,
              child: Slider(
                value: displayed,
                min: widget.min,
                max: widget.max,
                onChanged: (v) => setState(() => _draft = v),
                onChangeEnd: (v) {
                  setState(() => _draft = null);
                  widget.onCommit(v);
                },
              ),
            ),
          ),
          SizedBox(
            width: 32,
            child: Text(
              widget.formatValue(displayed),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11.5,
                color: widget.palette.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnModePill extends StatelessWidget {
  const _TurnModePill({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final pill = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 34,
      decoration: BoxDecoration(
        color: selected ? palette.activeChipBg : palette.chipBg,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: selected ? palette.accent : Colors.transparent,
          width: 1,
        ),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.25),
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.accent : palette.ink,
          ),
        ),
      ),
    );
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: enabled ? pill : Opacity(opacity: 0.38, child: pill),
    );
  }
}

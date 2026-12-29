import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_primitives.dart';

enum _FontSubView { main, fontPicker, spacing, turnMode }

/// Clean WeRead Font & Typography panel faithfully aligned with Screenshots
/// 1, 2, 8, and 9 — fluid drill-in transitions, stadium oval labeled thumbs
/// with live drag readouts, real font previews, sliding segmented font weight,
/// and exact numeric sliders using iOS capsule styling.
class WeReadFontPanel extends StatefulWidget {
  const WeReadFontPanel({
    super.key,
    required this.palette,
    required this.settings,
    required this.onUpdateSettings,
    required this.onLayoutChanged,
    required this.onSwitchReaderType,
    this.allowScrollMode = true,
    this.onStartAutoRead,
    this.onResetTypography,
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
  final VoidCallback? onStartAutoRead;
  final Future<void> Function()? onResetTypography;

  @override
  State<WeReadFontPanel> createState() => _WeReadFontPanelState();
}

class _WeReadFontPanelState extends State<WeReadFontPanel> {
  _FontSubView _view = _FontSubView.main;
  double? _draftFontSize;
  double? _draftMargin;
  double? _draftLineHeight;

  Future<void> _setFontSize(BuildContext context, double value) async {
    final clamped = value.roundToDouble().clamp(12.0, 34.0);
    await context.read<FontSizeCubit>().updateFontSize(clamped);
    await widget.onLayoutChanged();
  }

  Future<void> _setMargin(BuildContext context, double value) async {
    final rounded = value.roundToDouble().clamp(8.0, 60.0);
    await Future.wait([
      context.read<LeftPaddingCubit>().updatePadding(rounded),
      context.read<RightPaddingCubit>().updatePadding(rounded),
    ]);
    await widget.onLayoutChanged();
  }

  Future<void> _setLineHeight(BuildContext context, double value) async {
    final rounded = double.parse(value.clamp(1.0, 2.5).toStringAsFixed(1));
    await context.read<LineHeightCubit>().updateLineHeight(rounded);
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
    await Future.wait([
      context.read<LineHeightCubit>().updateLineHeight(preset.lineHeight),
      context
          .read<ParagraphSpacingCubit>()
          .updateSpacing(preset.paragraphSpacing),
      context.read<LeftPaddingCubit>().updatePadding(preset.horizontalPadding),
      context.read<RightPaddingCubit>().updatePadding(preset.horizontalPadding),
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

  String _turnModeLabel(ReaderType readerType, ReaderPageEffect effect) {
    if (widget.allowScrollMode && readerType == ReaderType.html) {
      return '上下滚动';
    }
    return switch (effect) {
      ReaderPageEffect.paper || ReaderPageEffect.nativeCurl => '仿真翻页',
      ReaderPageEffect.cover => '覆盖翻页',
      ReaderPageEffect.slide => '左右滑动',
      ReaderPageEffect.fade => '淡入淡出',
      ReaderPageEffect.none => '无动画',
    };
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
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
    final fontLabel = switch (effectivePreset) {
      'system' => '系统字体',
      'custom' => fontSettings?.reader?.name ?? '自定义字体',
      _ => '致宋体',
    };

    final content = switch (_view) {
      _FontSubView.fontPicker => _buildFontPicker(
        context,
        palette,
        effectivePreset,
        fontLabel,
        fontWeight,
        fontSettings,
      ),
      _FontSubView.spacing => _buildSpacingSubView(
        context,
        palette,
        lineHeight,
        paragraphSpacing,
        leftPadding,
        rightPadding,
        topPadding,
      ),
      _FontSubView.turnMode => _buildTurnModeSubView(
        context,
        palette,
        readerType,
        pageEffect,
      ),
      _FontSubView.main => _buildMainView(
        context,
        palette,
        fontSize,
        leftPadding,
        lineHeight,
        fontLabel,
        readerType,
        pageEffect,
      ),
    };

    return AnimatedSwitcher(
      duration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 210),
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
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: KeyedSubtree(key: ValueKey(_view), child: content),
    );
  }

  // Main View matching Screenshot 2
  Widget _buildMainView(
    BuildContext context,
    WeReadChromePalette palette,
    double fontSize,
    double leftPadding,
    double lineHeight,
    String fontLabel,
    ReaderType readerType,
    ReaderPageEffect pageEffect,
  ) {
    final displayedFontSize = (_draftFontSize ?? fontSize).clamp(12.0, 34.0);
    final displayedMargin = (_draftMargin ?? leftPadding).clamp(8.0, 60.0);
    final displayedLine = (_draftLineHeight ?? lineHeight).clamp(1.0, 2.5);
    const thumbInk = Color(0xFF1C1C1E);
    final numericThumbStyle = const TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      color: thumbInk,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    final labelThumbStyle = const TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
      color: thumbInk,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 10),
            child: Text(
              context.ui('字体大小'),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: palette.ink,
              ),
            ),
          ),

          // Row 1: Thick pill font-size slider with numeric value inside thumb
          WeReadPillSlider(
            key: const ValueKey('weread-font-slider'),
            value: displayedFontSize,
            min: 12,
            max: 34,
            height: 40,
            thumbSize: 40,
            trackInsetLeading: 38,
            trackInsetTrailing: 38,
            hapticStep: 1.0,
            trackColor: palette.pillTrackBg,
            thumbColor: palette.thumbColor,
            thumbLabel: '${displayedFontSize.round()}',
            thumbLabelStyle: numericThumbStyle,
            leading: WeReadPressable(
              key: const ValueKey('weread-font-dec'),
              pressedScale: 0.85,
              haptic: true,
              onTap:
                  fontSize > 12
                      ? () => _setFontSize(context, fontSize - 1)
                      : null,
              child: SizedBox(
                width: 34,
                height: 36,
                child: Center(
                  child: Text(
                    'A',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color:
                          fontSize > 12
                              ? palette.ink
                              : palette.ink.withValues(alpha: 0.28),
                    ),
                  ),
                ),
              ),
            ),
            trailing: WeReadPressable(
              key: const ValueKey('weread-font-inc'),
              pressedScale: 0.85,
              haptic: true,
              onTap:
                  fontSize < 34
                      ? () => _setFontSize(context, fontSize + 1)
                      : null,
              child: SizedBox(
                width: 34,
                height: 36,
                child: Center(
                  child: Text(
                    'A',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 18.5,
                      fontWeight: FontWeight.w500,
                      color:
                          fontSize < 34
                              ? palette.ink
                              : palette.ink.withValues(alpha: 0.28),
                    ),
                  ),
                ),
              ),
            ),
            onChanged: (v) => setState(() => _draftFontSize = v),
            onChangeEnd: (v) {
              setState(() => _draftFontSize = null);
              _setFontSize(context, v);
            },
          ),

          const SizedBox(height: 14),

          // Row 2: Dual compact pill sliders (边距 + 行距) with stadium oval thumbs
          Row(
            children: [
              Expanded(
                child: WeReadPillSlider(
                  key: const ValueKey('weread-margin-slider'),
                  value: displayedMargin,
                  min: 8,
                  max: 60,
                  height: 38,
                  thumbWidth: 46,
                  thumbHeight: 38,
                  hapticStep: 4.0,
                  trackColor: palette.pillTrackBg,
                  thumbColor: palette.thumbColor,
                  thumbLabel: context.ui('边距'),
                  dragThumbLabelBuilder: (v) => '${v.round()}',
                  thumbLabelStyle: labelThumbStyle,
                  passiveLeading: Padding(
                    padding: const EdgeInsets.only(left: 11),
                    child: Text(
                      context.ui('小'),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryInk,
                      ),
                    ),
                  ),
                  passiveTrailing: Padding(
                    padding: const EdgeInsets.only(right: 11),
                    child: Text(
                      context.ui('大'),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryInk,
                      ),
                    ),
                  ),
                  onChanged: (v) => setState(() => _draftMargin = v),
                  onChangeEnd: (v) {
                    setState(() => _draftMargin = null);
                    _setMargin(context, v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: WeReadPillSlider(
                  key: const ValueKey('weread-line-slider'),
                  value: displayedLine,
                  min: 1.0,
                  max: 2.5,
                  height: 38,
                  thumbWidth: 46,
                  thumbHeight: 38,
                  hapticStep: 0.1,
                  trackColor: palette.pillTrackBg,
                  thumbColor: palette.thumbColor,
                  thumbLabel: context.ui('行距'),
                  dragThumbLabelBuilder: (v) => v.toStringAsFixed(1),
                  thumbLabelStyle: labelThumbStyle,
                  passiveLeading: Padding(
                    padding: const EdgeInsets.only(left: 11),
                    child: Text(
                      context.ui('紧'),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryInk,
                      ),
                    ),
                  ),
                  passiveTrailing: Padding(
                    padding: const EdgeInsets.only(right: 11),
                    child: Text(
                      context.ui('松'),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryInk,
                      ),
                    ),
                  ),
                  onChanged: (v) => setState(() => _draftLineHeight = v),
                  onChangeEnd: (v) {
                    setState(() => _draftLineHeight = null);
                    _setLineHeight(context, v);
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Row 3: 3 capsule navigation pills matching Screenshot 2
          Row(
            children: [
              Expanded(
                child: _SubViewCapsule(
                  key: const ValueKey('weread-open-font-picker'),
                  label: fontLabel,
                  palette: palette,
                  onTap: () => setState(() => _view = _FontSubView.fontPicker),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _SubViewCapsule(
                  key: const ValueKey('weread-open-spacing-picker'),
                  label: context.ui('排版间距'),
                  palette: palette,
                  onTap: () => setState(() => _view = _FontSubView.spacing),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _SubViewCapsule(
                  key: const ValueKey('weread-open-turn-picker'),
                  label: context.ui(_turnModeLabel(readerType, pageEffect)),
                  palette: palette,
                  onTap: () => setState(() => _view = _FontSubView.turnMode),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubHeader(
    BuildContext context,
    WeReadChromePalette palette, {
    required String title,
    String? subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: WeReadPressable(
              key: const ValueKey('weread-font-sub-back'),
              pressedScale: 0.85,
              haptic: true,
              onTap: () => setState(() => _view = _FontSubView.main),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  CupertinoIcons.chevron_down,
                  size: 19,
                  color: palette.ink,
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  color: palette.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 11.5, color: palette.secondaryInk),
                ),
              ],
            ],
          ),
          if (trailing != null)
            Align(alignment: Alignment.centerRight, child: trailing),
        ],
      ),
    );
  }

  // Sub-View 1: 字体 (Screenshot 9)
  Widget _buildFontPicker(
    BuildContext context,
    WeReadChromePalette palette,
    String effectivePreset,
    String fontLabel,
    int fontWeight,
    FontSettingsState? fontSettings,
  ) {
    final customFamily = fontSettings?.reader?.family;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSubHeader(
            context,
            palette,
            title: context.ui('字体'),
            subtitle: '当前选择 · $fontLabel',
          ),
          Row(
            children: [
              Expanded(
                child: _FontGridCard(
                  key: const ValueKey('weread-font-default'),
                  label: context.ui('致宋体'),
                  fontFamily: appFontFamily,
                  selected: effectivePreset == 'default',
                  palette: palette,
                  onTap: () async {
                    widget.onUpdateSettings(
                      (c) => c.copyWith(readerFontPreset: 'default'),
                    );
                    await widget.onLayoutChanged();
                  },
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _FontGridCard(
                  key: const ValueKey('weread-font-system'),
                  label: context.ui('系统字体'),
                  fontFamily: 'PingFang SC',
                  selected: effectivePreset == 'system',
                  palette: palette,
                  onTap: () async {
                    widget.onUpdateSettings(
                      (c) => c.copyWith(readerFontPreset: 'system'),
                    );
                    await widget.onLayoutChanged();
                  },
                ),
              ),
              if (fontSettings != null) ...[
                const SizedBox(width: 9),
                Expanded(
                  child: _FontGridCard(
                    key: const ValueKey('weread-font-custom'),
                    label: fontSettings.reader?.name ?? context.ui('+ 导入'),
                    fontFamily: customFamily,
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
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Text(
                context.ui('字重'),
                style: TextStyle(fontSize: 12.5, color: palette.secondaryInk),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: WeReadSlidingSegmentedControl<int>(
                  items: [
                    (value: 300, label: context.ui('细')),
                    (value: 400, label: context.ui('标准')),
                    (value: 600, label: context.ui('粗')),
                  ],
                  selectedValue: fontWeight,
                  onSelected: (w) => _setWeight(context, w),
                  trackColor: palette.pillTrackBg,
                  thumbColor: palette.thumbColor,
                  activeTextColor: palette.accent,
                  inactiveTextColor: palette.secondaryInk,
                  keyBuilder: (w) => ValueKey('weread-weight-$w'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Sub-View 2: 排版与间距 (Screenshot 8 + exact numeric sliders)
  Widget _buildSpacingSubView(
    BuildContext context,
    WeReadChromePalette palette,
    double lineHeight,
    double paragraphSpacing,
    double leftPadding,
    double rightPadding,
    double topPadding,
  ) {
    final matchedSpacing = wereadSpacingPresets.where(
      (preset) => preset.matches(
        lineHeight: lineHeight,
        paragraphSpacing: paragraphSpacing,
        leftPadding: leftPadding,
        rightPadding: rightPadding,
      ),
    );
    final activeId = matchedSpacing.firstOrNull?.id;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 340),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildSubHeader(
              context,
              palette,
              title: context.ui('排版与间距'),
              trailing:
                  widget.onResetTypography == null
                      ? null
                      : WeReadPressable(
                        pressedScale: 0.94,
                        haptic: true,
                        onTap: widget.onResetTypography,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: palette.pillTrackBg,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            context.ui('恢复默认'),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: palette.accent,
                            ),
                          ),
                        ),
                      ),
            ),
            Row(
              children: [
                for (var i = 0; i < wereadSpacingPresets.length; i++) ...[
                  if (i > 0) const SizedBox(width: 9),
                  Expanded(
                    child: _SpacingPresetCard(
                      key: ValueKey(
                        'weread-spacing-${wereadSpacingPresets[i].id}',
                      ),
                      label: context.ui(wereadSpacingPresets[i].label),
                      gap: i == 0 ? 2.5 : (i == 1 ? 4.2 : 6.0),
                      selected: activeId == wereadSpacingPresets[i].id,
                      palette: palette,
                      onTap:
                          () => _applySpacingPreset(
                            context,
                            wereadSpacingPresets[i],
                          ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
              decoration: BoxDecoration(
                color: palette.pillTrackBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  _ExactSliderRow(
                    label: context.ui('行距'),
                    formatValue: (v) => v.toStringAsFixed(1),
                    value: lineHeight.clamp(1.0, 2.5),
                    min: 1.0,
                    max: 2.5,
                    palette: palette,
                    onCommit: (v) => _setLineHeight(context, v),
                  ),
                  _ExactSliderRow(
                    label: context.ui('段距'),
                    formatValue: (v) => '${v.round()}',
                    value: paragraphSpacing.clamp(0.0, 60.0),
                    min: 0,
                    max: 60,
                    palette: palette,
                    onCommit: (v) async {
                      await context
                          .read<ParagraphSpacingCubit>()
                          .updateSpacing(v.roundToDouble());
                      await widget.onLayoutChanged();
                    },
                  ),
                  _ExactSliderRow(
                    label: context.ui('左右边距'),
                    formatValue: (v) => '${v.round()}',
                    value: leftPadding.clamp(8.0, 60.0),
                    min: 8,
                    max: 60,
                    palette: palette,
                    onCommit: (v) => _setMargin(context, v),
                  ),
                  _ExactSliderRow(
                    label: context.ui('上下边距'),
                    formatValue: (v) => '${v.round()}',
                    value: topPadding.clamp(0.0, 60.0),
                    min: 0,
                    max: 60,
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
        ),
      ),
    );
  }

  // Sub-View 3: 翻页方式 (Screenshot 1)
  Widget _buildTurnModeSubView(
    BuildContext context,
    WeReadChromePalette palette,
    ReaderType readerType,
    ReaderPageEffect pageEffect,
  ) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final options = [
      ('paper', '仿真翻页', ReaderPageEffect.paper, false),
      ('cover', '覆盖翻页', ReaderPageEffect.cover, false),
      ('slide', '左右滑动', ReaderPageEffect.slide, false),
      ('scroll', '上下滚动', null, true),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSubHeader(
            context,
            palette,
            title: context.ui('翻页方式'),
            trailing:
                widget.onStartAutoRead == null
                    ? null
                    : WeReadPressable(
                      pressedScale: 0.94,
                      haptic: true,
                      onTap: widget.onStartAutoRead,
                      child: Container(
                        height: 30,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        decoration: BoxDecoration(
                          color: palette.pillTrackBg,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          context.ui('开启自动翻页'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
          ),
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            () {
              final (keyId, label, effect, isScroll) = options[i];
              final disabled = isScroll && !widget.allowScrollMode;
              final selected =
                  isScroll
                      ? (widget.allowScrollMode &&
                          readerType == ReaderType.html)
                      : ((!widget.allowScrollMode ||
                              readerType == ReaderType.normal) &&
                          pageEffect == effect);
              final card = WeReadPressable(
                key: ValueKey('weread-turn-$keyId'),
                pressedScale: 0.98,
                haptic: true,
                onTap:
                    disabled
                        ? null
                        : () async {
                          if (isScroll) {
                            widget.onSwitchReaderType(ReaderType.html);
                          } else {
                            await context
                                .read<ReaderCurlCubit>()
                                .setEffect(effect!);
                            if (readerType != ReaderType.normal) {
                              widget.onSwitchReaderType(ReaderType.normal);
                            }
                          }
                        },
                child: AnimatedContainer(
                  duration:
                      reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 160),
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  decoration: BoxDecoration(
                    color:
                        selected ? palette.selectedCardBg : palette.pillTrackBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? palette.accent : Colors.transparent,
                      width: 1.4,
                    ),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    context.ui(label),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                      color: selected ? palette.accent : palette.ink,
                    ),
                  ),
                ),
              );
              return disabled
                  ? Tooltip(
                    message: context.ui('当前书籍仅支持分页模式'),
                    child: Opacity(opacity: 0.4, child: card),
                  )
                  : card;
            }(),
          ],
        ],
      ),
    );
  }
}

class _SubViewCapsule extends StatelessWidget {
  const _SubViewCapsule({
    super.key,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return WeReadPressable(
      pressedScale: 0.96,
      haptic: true,
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: palette.pillTrackBg,
          borderRadius: BorderRadius.circular(21),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.2),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: palette.ink,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              CupertinoIcons.chevron_right,
              size: 12,
              color: palette.secondaryInk,
            ),
          ],
        ),
      ),
    );
  }
}

class _FontGridCard extends StatelessWidget {
  const _FontGridCard({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
    this.fontFamily,
  });

  final String label;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return WeReadPressable(
      pressedScale: 0.96,
      haptic: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? palette.selectedCardBg : palette.pillTrackBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1.4,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: MediaQuery.textScalerOf(
            context,
          ).clamp(maxScaleFactor: 1.15),
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? palette.accent : palette.ink,
          ),
        ),
      ),
    );
  }
}

class _SpacingPresetCard extends StatelessWidget {
  const _SpacingPresetCard({
    super.key,
    required this.label,
    required this.gap,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final double gap;
  final bool selected;
  final WeReadChromePalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fg = selected ? palette.accent : palette.ink;
    return WeReadPressable(
      pressedScale: 0.96,
      haptic: true,
      onTap: onTap,
      child: AnimatedContainer(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: selected ? palette.selectedCardBg : palette.pillTrackBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? palette.accent : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: fg,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                SizedBox(height: gap),
                Container(
                  width: 24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: fg,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                SizedBox(height: gap),
                Container(
                  width: 24,
                  height: 2,
                  decoration: BoxDecoration(
                    color: fg,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                SizedBox(height: gap),
                Container(
                  width: 15,
                  height: 2,
                  decoration: BoxDecoration(
                    color: fg,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.2),
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExactSliderRow extends StatefulWidget {
  const _ExactSliderRow({
    required this.label,
    required this.formatValue,
    required this.value,
    required this.min,
    required this.max,
    required this.palette,
    required this.onCommit,
  });

  final String label;
  final String Function(double value) formatValue;
  final double value;
  final double min;
  final double max;
  final WeReadChromePalette palette;
  final ValueChanged<double> onCommit;

  @override
  State<_ExactSliderRow> createState() => _ExactSliderRowState();
}

class _ExactSliderRowState extends State<_ExactSliderRow> {
  double? _draft;

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final displayed = (_draft ?? widget.value).clamp(widget.min, widget.max);
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          SizedBox(
            width: 58,
            child: Text(
              widget.label,
              style: TextStyle(fontSize: 12, color: palette.secondaryInk),
            ),
          ),
          Expanded(
            child: WeReadCompactPillSlider(
              value: displayed,
              min: widget.min,
              max: widget.max,
              activeColor: palette.accent,
              trackColor:
                  palette.isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.06),
              thumbColor: palette.thumbColor,
              onChanged: (v) => setState(() => _draft = v),
              onChangeEnd: (v) {
                setState(() => _draft = null);
                widget.onCommit(v);
              },
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 34,
            child: Text(
              widget.formatValue(displayed),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: palette.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

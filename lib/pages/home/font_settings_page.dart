import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/services/imported_fonts.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';
import 'package:wild/widgets/platform_controls.dart';

class FontSettingsPage extends StatefulWidget {
  const FontSettingsPage({super.key});

  @override
  State<FontSettingsPage> createState() => _FontSettingsPageState();
}

class _FontSettingsPageState extends State<FontSettingsPage> {
  static const _samples = <(String label, String text)>[
    ('标准', '山海有故事，字里有光。\nLiteTale · Aa Bb 0123456789'),
    ('小说', '「今晚的月色真好。」她合上书页，窗外的晚风正好吹过。'),
    ('数字', '第 12 卷 · 2026/12/28\n123,456.78 — 00:45'),
  ];
  static const _sizes = <double>[16, 20, 24];

  int _sampleIndex = 0;
  double _previewSize = 20;

  void _notice(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _change(
    BuildContext context,
    FontScope scope, {
    bool reset = false,
  }) async {
    final cubit = context.read<FontSettingsCubit>();
    try {
      final applied =
          await (reset ? cubit.reset(scope) : cubit.importFont(scope));
      if (!context.mounted || !applied) return;
      _notice(
        context,
        reset ? context.ui('已恢复默认字体') : context.ui('字体已应用'),
      );
    } catch (error) {
      if (!context.mounted) return;
      _notice(
        context,
        error is FontImportException
            ? error.message
            : context.ui('字体导入失败，请重试'),
      );
    }
  }

  @override
  Widget build(BuildContext context) => IosTopBarScaffold(
    appBar: settingsAppBar(context, context.ui('字体设置')),
    body: BlocBuilder<FontSettingsCubit, FontSettingsState>(
      builder: (context, state) {
        final colors = Theme.of(context).colorScheme;
        final textTheme = Theme.of(context).textTheme;
        final sampleText = _samples[_sampleIndex].$2;
        return LeftAlignedScrollView(
          topInset: 10,
          bottomInset: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                key: const ValueKey('font-specimen-controls'),
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (var i = 0; i < _samples.length; i++)
                    _SpecimenPill(
                      key: ValueKey('font-sample-$i'),
                      label: context.ui(_samples[i].$1),
                      selected: _sampleIndex == i,
                      onTap: () => setState(() => _sampleIndex = i),
                    ),
                  for (final size in _sizes)
                    _SpecimenPill(
                      key: ValueKey('font-size-${size.round()}'),
                      label: '${size.round()}',
                      tabular: true,
                      selected: _previewSize == size,
                      onTap: () => setState(() => _previewSize = size),
                    ),
                  Text(
                    'TTF / OTF · ≤ 64 MB',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (state.restoreWarning != null) ...[
                const SizedBox(height: 12),
                Container(
                  key: const ValueKey('font-restore-warning'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.errorContainer.withValues(
                      alpha:
                          Theme.of(context).brightness == Brightness.dark
                              ? 0.42
                              : 0.72,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 18,
                        color: colors.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.restoreWarning!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              for (final scope in FontScope.values) ...[
                const SizedBox(height: 16),
                SettingsCard(
                  filled: true,
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              scope == FontScope.app
                                  ? Icons.text_fields_rounded
                                  : Icons.menu_book_rounded,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                scope == FontScope.app
                                    ? context.ui('全局界面字体')
                                    : context.ui('小说阅读字体'),
                                style: textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _StatusPill(
                              imported: state.fontFor(scope) != null,
                              label:
                                  state.fontFor(scope) != null
                                      ? context.ui('已导入')
                                      : context.ui('默认'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.fontFor(scope)?.name ??
                              (scope == FontScope.app
                                  ? context.ui('默认 · 系统界面字体')
                                  : context.ui('默认 · 霞鹜新致宋')),
                          key: ValueKey('font-name-${scope.name}'),
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: .45,
                              ),
                            ),
                          ),
                          child: Text(
                            sampleText,
                            key: ValueKey('font-preview-${scope.name}'),
                            style: TextStyle(
                              fontFamily:
                                  scope == FontScope.app
                                      ? state.appFamily
                                      : state.readerFamily,
                              fontFamilyFallback:
                                  scope == FontScope.reader ||
                                          state.appFamily != null
                                      ? const [appFontFamily]
                                      : null,
                              fontSize: _previewSize,
                              height: 1.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (usesAppleGlass)
                              IosAccentPillButton(
                                key: ValueKey('font-import-${scope.name}'),
                                icon: CupertinoIcons.doc_on_doc,
                                busy: state.busy == scope,
                                label:
                                    state.busy == scope
                                        ? context.ui('正在处理…')
                                        : context.ui('导入字体'),
                                onPressed:
                                    state.busy != null
                                        ? null
                                        : () => _change(context, scope),
                              )
                            else
                              AppButton.filledIcon(
                                key: ValueKey('font-import-${scope.name}'),
                                onPressed:
                                    state.busy != null
                                        ? null
                                        : () => _change(context, scope),
                                icon:
                                    state.busy == scope
                                        ? Builder(
                                          builder:
                                              (context) => AppLoadingIndicator(
                                                size: 18,
                                                color:
                                                    IconTheme.of(context).color,
                                              ),
                                        )
                                        : const Icon(Icons.file_open_outlined),
                                label: Text(
                                  state.busy == scope
                                      ? context.ui('正在处理…')
                                      : context.ui('导入字体'),
                                ),
                              ),
                            AppButton.text(
                              key: ValueKey('font-reset-${scope.name}'),
                              onPressed:
                                  state.busy != null ||
                                          state.fontFor(scope) == null
                                      ? null
                                      : () =>
                                          _change(context, scope, reset: true),
                              child: Text(context.ui('恢复默认')),
                            ),
                          ],
                        ),
                        if (scope == FontScope.reader) ...[
                          const SizedBox(height: 8),
                          Text(
                            context.ui('轻书架加密正文使用书源字体，章节标题沿用所选字体。'),
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _SpecimenPill extends StatelessWidget {
  const _SpecimenPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tabular = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final apple = usesAppleGlass;
    final bg =
        selected
            ? (apple
                ? colors.primary.withValues(alpha: .14)
                : colors.secondaryContainer)
            : (apple
                ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
                : colors.surfaceContainerHigh);
    final fg =
        selected
            ? (apple ? colors.primary : colors.onSecondaryContainer)
            : colors.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected && apple ? colors.primary : Colors.transparent,
            width: selected && apple ? 1.2 : 0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: fg,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFeatures:
                    tabular ? const [FontFeature.tabularFigures()] : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.imported, required this.label});

  final bool imported;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bg =
        imported
            ? (usesAppleGlass
                ? colors.primary.withValues(alpha: .12)
                : colors.primaryContainer)
            : colors.surfaceContainerHighest;
    final fg =
        imported
            ? (usesAppleGlass ? colors.primary : colors.onPrimaryContainer)
            : colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: ShapeDecoration(color: bg, shape: const StadiumBorder()),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

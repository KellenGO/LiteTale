import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/app_logs.dart';
import 'package:wild/settings/settings_platform.dart';
import 'package:wild/settings/settings_widgets.dart' show settingsAppBar;
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';
import 'package:wild/widgets/platform_controls.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key, this.logs});

  final AppLogs? logs;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  static final _timeFormat = DateFormat('MM-dd HH:mm:ss');

  AppLogs get _logs => widget.logs ?? AppLogs.instance;
  bool _saving = false;
  String? _levelFilter;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final done = await saveSettingsDocument(
        'LiteTale-log.txt',
        utf8.encode(_logs.exportText()),
        mime: 'text/plain',
      );
      if (done && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.ui('日志已导出'))));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.ui('日志导出失败，请重试'))));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copy() async {
    final text = _logs.exportText();
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.ui('日志已复制'))));
  }

  String _levelLabel(BuildContext context, String level) => switch (level) {
    'error' => context.ui('错误'),
    'info' => context.ui('信息'),
    'debug' => context.ui('调试'),
    _ => level,
  };

  ({Color bg, Color fg}) _levelPalette(ColorScheme colors, String level) =>
      switch (level) {
        'error' => (bg: colors.errorContainer, fg: colors.onErrorContainer),
        'info' => (bg: colors.primaryContainer, fg: colors.onPrimaryContainer),
        _ => (bg: colors.surfaceContainerHighest, fg: colors.onSurfaceVariant),
      };

  @override
  Widget build(BuildContext context) {
    final actions = [
      AppIconButton(
        key: const ValueKey('logs-copy'),
        tooltip: context.ui('复制日志'),
        onPressed: _logs.entries.isEmpty ? null : _copy,
        icon: Icon(
          usesAppleGlass ? CupertinoIcons.doc_on_doc : Icons.copy_all_rounded,
        ),
      ),
      AppIconButton(
        tooltip: context.ui('导出日志'),
        onPressed: _saving ? null : _save,
        icon: Icon(
          usesAppleGlass
              ? CupertinoIcons.square_arrow_up
              : Icons.save_alt_outlined,
        ),
      ),
    ];

    final body = AnimatedBuilder(
      animation: _logs,
      builder: (context, _) {
        final entries = _logs.entries;
        if (entries.isEmpty) {
          return AppEmptyState(
            icon: Icons.receipt_long_outlined,
            message: context.ui('还没有操作记录。可在设置中调整日志级别。'),
          );
        }

        final counts = <String, int>{};
        for (final entry in entries) {
          counts.update(entry.level, (v) => v + 1, ifAbsent: () => 1);
        }
        final orderedLevels = [
          for (final level in const ['error', 'info', 'debug'])
            if ((counts[level] ?? 0) > 0) level,
        ];
        final showFilters = orderedLevels.length >= 2;
        final activeFilter =
            _levelFilter != null && (counts[_levelFilter] ?? 0) > 0
                ? _levelFilter
                : null;
        final filtered =
            activeFilter == null
                ? entries
                : entries.where((e) => e.level == activeFilter).toList();

        return LeftAlignedListView.builder(
          topInset: 8,
          bottomInset: 24,
          itemCount: filtered.length + (showFilters ? 1 : 0),
          itemBuilder: (context, index) {
            if (showFilters && index == 0) {
              return Padding(
                key: const ValueKey('logs-filter-bar'),
                padding: const EdgeInsets.fromLTRB(0, 0, 0, 10),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _LogFilterChip(
                        key: const ValueKey('logs-filter-all'),
                        label: '${context.ui('全部')} ${entries.length}',
                        selected: activeFilter == null,
                        onTap: () => setState(() => _levelFilter = null),
                      ),
                      for (final level in orderedLevels) ...[
                        const SizedBox(width: 8),
                        _LogFilterChip(
                          key: ValueKey('logs-filter-$level'),
                          label:
                              '${_levelLabel(context, level)} ${counts[level]}',
                          selected: activeFilter == level,
                          onTap:
                              () => setState(
                                () =>
                                    _levelFilter =
                                        activeFilter == level ? null : level,
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
            final entry = filtered[index - (showFilters ? 1 : 0)];
            final theme = Theme.of(context);
            final colors = theme.colorScheme;
            final palette = _levelPalette(colors, entry.level);
            final cardColor =
                usesAppleGlass
                    ? CupertinoColors.secondarySystemGroupedBackground
                        .resolveFrom(context)
                    : colors.surfaceContainerLow;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: .45),
                  width: .8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: ShapeDecoration(
                          color: palette.bg,
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          _levelLabel(context, entry.level),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: palette.fg,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _timeFormat.format(entry.time.toLocal()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    entry.message,
                    style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (usesAppleGlass) {
      return IosTopBarScaffold(
        appBar: settingsAppBar(context, context.ui('应用日志'), actions: actions),
        body: body,
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.ui('应用日志')), actions: actions),
      body: body,
    );
  }
}

class _LogFilterChip extends StatelessWidget {
  const _LogFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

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
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

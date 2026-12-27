import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:wild/comics/venera/comic_source_registry.dart';
import 'package:wild/comics/venera/source_catalog.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/left_aligned_scrollable.dart';
import 'package:wild/widgets/platform_controls.dart';

class ComicCatalogPage extends StatefulWidget {
  const ComicCatalogPage({
    super.key,
    required this.entries,
    required this.registry,
    required this.fetch,
  });

  final List<VeneraCatalogEntry> entries;
  final ComicSourceRegistry registry;
  final Future<String> Function(Uri) fetch;

  @override
  State<ComicCatalogPage> createState() => _ComicCatalogPageState();
}

class _ComicCatalogPageState extends State<ComicCatalogPage> {
  final _searchController = TextEditingController();
  final selected = <VeneraCatalogEntry>{};
  final errors = <VeneraCatalogEntry, String>{};
  String _query = '';
  String? progress;
  int _done = 0;
  int _total = 0;
  int saved = 0;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VeneraCatalogEntry> get _filteredEntries {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return widget.entries;
    return [
      for (final entry in widget.entries)
        if (entry.name.toLowerCase().contains(needle) ||
            entry.key.toLowerCase().contains(needle))
          entry,
    ];
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  Future<void> _save() async {
    if (progress != null || selected.isEmpty) return;
    final pending = selected.toList();
    errors.clear();
    var completed = false;
    setState(() {
      _done = 0;
      _total = pending.length;
      progress = '1 / ${pending.length}';
    });
    // Only keep one script and one inspection runtime alive at a time.
    try {
      for (final (i, entry) in pending.indexed) {
        setState(() => progress = '${i + 1} / ${pending.length}');
        try {
          final script = await widget.fetch(entry.url);
          if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
          await widget.registry.importText(script, expectedVeneraKey: entry.key);
          selected.remove(entry);
          saved++;
        } catch (error) {
          if (!mounted) return;
          errors[entry] =
              error is FormatException
                  ? context.ui(error.message)
                  : context.ui('导入失败');
        } finally {
          if (mounted) {
            setState(() => _done = i + 1);
          }
        }
        if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      }
      completed = true;
    } finally {
      if (mounted) {
        setState(() {
          progress = null;
          _done = 0;
          _total = 0;
        });
      }
    }
    if (completed &&
        errors.isEmpty &&
        mounted &&
        ModalRoute.of(context)?.isCurrent != false) {
      Navigator.pop(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final apple = usesAppleGlass;
    final colors = Theme.of(context).colorScheme;
    final installed = {
      for (final source in widget.registry.entries)
        if (source.kind == 'venera') source.key: source.version,
    };
    final filtered = _filteredEntries;
    final allVisibleSelected =
        filtered.isNotEmpty && filtered.every(selected.contains);
    final appBar = settingsAppBar(
      context,
      context.ui('选择漫画源'),
      actions: [
        AppButton.text(
          onPressed: selected.isEmpty || progress != null ? null : _save,
          child: Text(progress ?? '${context.ui('导入')} (${selected.length})'),
        ),
      ],
    );
    final rows = [for (final e in filtered) _row(e, installed[e.key])];
    final host = widget.entries.isEmpty ? '' : widget.entries.first.url.host;
    final body = LeftAlignedScrollView(
      topInset: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              context.ui('仅导入你信任的脚本。勾选已安装的源会替换原版本。'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: ClipRRect(
                key: const ValueKey('comic-catalog-progress'),
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  minHeight: 4,
                  value: _total == 0 ? null : (_done / _total).clamp(0.0, 1.0),
                ),
              ),
            ),
          ],
          if (widget.entries.length > 3) ...[
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: TextField(
                key: const ValueKey('comic-catalog-search'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: colors.surfaceContainerHighest.withValues(
                    alpha: .55,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  hintText: context.ui('搜索漫画源'),
                  suffixIconConstraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  suffixIcon:
                      _query.isNotEmpty
                          ? IconButton(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                            tooltip: context.ui('清除搜索'),
                            onPressed: _clearSearch,
                            icon: const Icon(Icons.close_rounded, size: 16),
                          )
                          : null,
                ),
              ),
            ),
          ],
          if (filtered.length > 1) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                runSpacing: 4,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      context.uiFormat('已选 {0} 项', [selected.length]),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AppButton.text(
                    key: const ValueKey('comic-catalog-toggle-all'),
                    onPressed:
                        progress != null
                            ? null
                            : () => setState(() {
                              if (allVisibleSelected) {
                                selected.removeAll(filtered);
                              } else {
                                selected.addAll(filtered);
                              }
                            }),
                    child: Text(context.ui(allVisibleSelected ? '取消全选' : '全选')),
                  ),
                ],
              ),
            ),
          ],
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              key: const ValueKey('comic-catalog-error-banner'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.errorContainer,
                borderRadius: BorderRadius.circular(12),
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
                      context.uiFormat('已导入 {0} 个，失败 {1} 个。可重试失败项。', [
                        saved,
                        errors.length,
                      ]),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (filtered.isEmpty) ...[
            const SizedBox(height: 36),
            AppEmptyState(
              icon: Icons.search_off_rounded,
              message: context.ui('未找到匹配的漫画源'),
            ),
            const SizedBox(height: 12),
            Center(
              child: AppButton.tonal(
                key: const ValueKey('comic-catalog-search-reset'),
                onPressed: _clearSearch,
                child: Text(context.ui('清除搜索')),
              ),
            ),
          ] else if (apple)
            IosSettingsSection(title: host, rows: rows)
          else
            MaterialSettingsSection(title: host, rows: rows),
        ],
      ),
    );
    return apple
        ? IosTopBarScaffold(appBar: appBar, body: body)
        : Scaffold(appBar: appBar, body: body);
  }

  Widget _row(VeneraCatalogEntry entry, String? installed) {
    final checked = selected.contains(entry);
    final detail = [
      if (entry.version.isNotEmpty) entry.version,
      if (installed != null) '${context.ui('已安装')} $installed',
      if (errors[entry] case final error?) error,
    ].join(' · ');
    void toggle() => setState(() {
      if (!selected.add(entry)) selected.remove(entry);
      errors.remove(entry);
    });
    final tap = progress == null ? toggle : null;
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      checked: checked,
      child:
          usesAppleGlass
              ? IosSettingsRow(
                icon:
                    checked
                        ? CupertinoIcons.check_mark_circled_solid
                        : CupertinoIcons.circle,
                iconColor: checked ? colors.primary : colors.onSurfaceVariant,
                title: entry.name,
                description: detail.isEmpty ? null : detail,
                trailing: null,
                onTap: tap,
              )
              : MaterialSettingsRow(
                icon: checked ? Icons.check_box : Icons.check_box_outline_blank,
                title: entry.name,
                description: detail.isEmpty ? null : detail,
                trailing: null,
                onTap: tap,
              ),
    );
  }
}

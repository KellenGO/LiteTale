import 'dart:async';
import 'dart:math' as math;

import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/services/epub/epub_import_queue.dart';
import 'package:wild/services/epub/local_epub_library.dart';
import 'package:wild/services/epub/local_epub_organization.dart';
import 'package:wild/settings/settings_widgets.dart' show settingsAppBar;
import 'package:wild/widgets/app_loading_indicator.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/platform_controls.dart';

Future<String?> chooseEpubCollection(
  BuildContext context,
  LocalEpubOrganizationStore store, {
  required String title,
  String? initial,
  bool allowUnfiled = false,
}) {
  var selected = initial != null && store.hasCollection(initial) ? initial : '';
  return showAdaptiveDialog<String>(
    context: context,
    builder:
        (ctx) => StatefulBuilder(
          builder:
              (ctx, setState) => AlertDialog.adaptive(
                title: Text(title),
                content: SizedBox(
                  width: 420,
                  height: math.min(300, MediaQuery.sizeOf(ctx).height * .4),
                  child: ListView(
                    children: [
                      if (allowUnfiled)
                        AppRadioListTile<String>(
                          value: '',
                          groupValue: selected,
                          onChanged:
                              (value) => setState(() => selected = value!),
                          title: Text(context.ui('不指定分类')),
                        ),
                      for (final collection in store.collections)
                        AppRadioListTile<String>(
                          value: collection.id,
                          groupValue: selected,
                          onChanged:
                              (value) => setState(() => selected = value!),
                          title: Text(collection.name),
                        ),
                      if (store.collections.isEmpty)
                        Padding(
                          padding: EdgeInsets.all(12),
                          child: Text(context.ui('请先通过「管理分类」创建分类。')),
                        ),
                    ],
                  ),
                ),
                actions: [
                  AppButton.text(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(context.ui('取消')),
                  ),
                  AppButton.filled(
                    onPressed:
                        selected.isEmpty && !allowUnfiled
                            ? null
                            : () => Navigator.pop(ctx, selected),
                    child: Text(
                      allowUnfiled ? context.ui('开始导入') : context.ui('加入分类'),
                    ),
                  ),
                ],
              ),
        ),
  );
}

Future<String?> editEpubCollectionName(BuildContext context, {String? name}) =>
    showAdaptiveDialog<String>(
      context: context,
      builder: (_) => _CollectionNameDialog(name: name),
    );

class _CollectionNameDialog extends StatefulWidget {
  const _CollectionNameDialog({this.name});
  final String? name;
  @override
  State<_CollectionNameDialog> createState() => _CollectionNameDialogState();
}

class _CollectionNameDialogState extends State<_CollectionNameDialog> {
  late final _controller = TextEditingController(text: widget.name);
  String? _error;
  void _save() {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = context.ui('请输入分类名称'));
    } else {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog.adaptive(
    title: Text(widget.name == null ? context.ui('新建分类') : context.ui('重命名分类')),
    content: Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppTextField(
        key: const ValueKey('epub-collection-name'),
        controller: _controller,
        autofocus: true,
        inputFormatters: [LengthLimitingTextInputFormatter(80)],
        decoration: InputDecoration(
          hintText: context.ui('例如：待看、校园、某个系列'),
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
    ),
    actions: [
      AppButton.text(
        onPressed: () => Navigator.pop(context),
        child: Text(context.ui('取消')),
      ),
      AppButton.filled(onPressed: _save, child: Text(context.ui('保存'))),
    ],
  );
}

class LocalEpubCollectionsPage extends StatefulWidget {
  const LocalEpubCollectionsPage({super.key, required this.library});
  final LocalEpubLibrary library;
  @override
  State<LocalEpubCollectionsPage> createState() =>
      _LocalEpubCollectionsPageState();
}

class _LocalEpubCollectionsPageState extends State<LocalEpubCollectionsPage> {
  bool _busy = false;
  String? _error;
  LocalEpubOrganizationStore get store => widget.library.organization;

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () =>
              _error =
                  error is EpubOrganizationException
                      ? error.message
                      : context.ui('未能保存分类，请稍后重试。'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final name = await editEpubCollectionName(context);
    if (name != null && mounted) {
      await _perform(() async {
        await store.createCollection(name);
      });
    }
  }

  Future<void> _action(EpubCollection collection, String action) async {
    if (action == 'rename') {
      final name = await editEpubCollectionName(context, name: collection.name);
      if (name != null && mounted) {
        await _perform(() => store.renameCollection(collection.id, name));
      }
    } else if (action == 'remove') {
      final confirmed = await showAdaptiveDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog.adaptive(
              title: Text(context.ui('移除分类')),
              content: Text(
                context.uiFormat('移除「{0}」？书籍仍保留在「全部」和其他分类中。', [
                  collection.name,
                ]),
              ),
              actions: [
                AppButton.text(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(context.ui('取消')),
                ),
                AppButton.filled(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(context.ui('移除分类')),
                ),
              ],
            ),
      );
      if (confirmed == true && mounted) {
        await _perform(() => store.removeCollection(collection.id));
      }
    } else {
      await _perform(
        () => store.moveCollection(collection.id, action == 'up' ? -1 : 1),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      store,
      widget.library,
      widget.library.imports,
    ]),
    builder: (context, _) {
      final enabled =
          store.isReady && !_busy && !widget.library.imports.isRunning;
      final body = SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(context.ui('一本书可以加入多个分类。整理分类不会复制或移动文件，也不会改变阅读记录。')),
            const SizedBox(height: 16),
            usesAppleGlass
                ? IosAccentPillButton(
                  onPressed: enabled ? _create : null,
                  label: context.ui('新建分类'),
                )
                : AppButton.filledIcon(
                  onPressed: enabled ? _create : null,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(context.ui('新建分类')),
                ),
            if (_error ?? store.loadError case final String error)
              Builder(
                builder: (context) {
                  final colors = Theme.of(context).colorScheme;
                  final dark = Theme.of(context).brightness == Brightness.dark;
                  return Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.errorContainer.withValues(
                        alpha: dark ? 0.42 : 0.72,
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
                            error,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onErrorContainer),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            if (widget.library.imports.isRunning)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(context.ui('正在导入书籍，完成后即可调整分类。')),
              ),
            const SizedBox(height: 12),
            for (var i = 0; i < store.collections.length; i++)
              AppleGlassCard(
                margin: const EdgeInsets.only(bottom: 12),
                child: ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(store.collections[i].name),
                  subtitle: Text(
                    context.uiFormat('{0} 本', [
                      widget.library.books
                          .where(
                            (b) =>
                                store.contains(store.collections[i].id, b.id),
                          )
                          .length,
                    ]),
                  ),
                  trailing: AppPopupMenuButton<String>(
                    tooltip: context.uiFormat('{0}的分类操作', [
                      store.collections[i].name,
                    ]),
                    enabled: enabled,
                    onSelected:
                        (action) => _action(store.collections[i], action),
                    itemBuilder:
                        (_) => [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text(context.ui('重命名')),
                          ),
                          PopupMenuItem(
                            value: 'up',
                            enabled: i > 0,
                            child: Text(context.ui('上移')),
                          ),
                          PopupMenuItem(
                            value: 'down',
                            enabled: i < store.collections.length - 1,
                            child: Text(context.ui('下移')),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Text(context.ui('移除分类')),
                          ),
                        ],
                  ),
                ),
              ),
            if (store.collections.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: AppEmptyState(
                  icon: Icons.folder_open_rounded,
                  message: context.ui('还没有分类，创建一个来整理你的书籍。'),
                ),
              ),
          ],
        ),
      );
      if (usesAppleGlass) {
        return IosTopBarScaffold(
          appBar: settingsAppBar(context, context.ui('管理分类')),
          body: body,
        );
      }
      return Scaffold(
        appBar: settingsAppBar(context, context.ui('管理分类')),
        body: body,
      );
    },
  );
}

class EpubImportPanel extends StatelessWidget {
  const EpubImportPanel({super.key, required this.queue});
  final EpubImportQueue queue;
  @override
  Widget build(BuildContext context) {
    if (!queue.hasResults) return const SizedBox.shrink();
    final current =
        queue.items
            .where((i) => i.status == EpubImportStatus.importing)
            .firstOrNull;
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    final failures = queue.items.where(
      (i) => i.status == EpubImportStatus.failed,
    );
    final counts = [
      for (final entry
          in {
            '成功 {0}': EpubImportStatus.imported,
            '重复 {0}': EpubImportStatus.duplicate,
            '失败 {0}': EpubImportStatus.failed,
            '停止 {0}': EpubImportStatus.cancelled,
          }.entries)
        if (queue.count(entry.value) > 0)
          context.uiFormat(entry.key, [queue.count(entry.value)]),
    ];
    final summary = [
      context.uiFormat('成功 {0}', [queue.count(EpubImportStatus.imported)]),
      context.uiFormat('重复 {0}', [queue.count(EpubImportStatus.duplicate)]),
      context.uiFormat('失败 {0}', [queue.count(EpubImportStatus.failed)]),
      context.uiFormat('停止 {0}', [queue.count(EpubImportStatus.cancelled)]),
    ].join(' · ');
    return AppleGlassCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (queue.isRunning)
                  const AppLoadingIndicator(size: 24)
                else
                  Icon(
                    queue.count(EpubImportStatus.failed) == 0
                        ? Icons.check_circle_outline
                        : Icons.info_outline,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        queue.isRunning
                            ? context.uiFormat('正在导入 {0}/{1}', [
                              queue.completed,
                              queue.items.length,
                            ])
                            : context.ui('导入完成'),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      if (ios && !queue.isRunning)
                        Wrap(
                          spacing: 10,
                          children: [for (final count in counts) Text(count)],
                        )
                      else
                        Text(
                          current?.name ?? summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (queue.isRunning) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          key: const ValueKey('epub-import-progress'),
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            minHeight: 4,
                            value:
                                queue.items.isEmpty
                                    ? null
                                    : (queue.completed / queue.items.length)
                                        .clamp(0.0, 1.0),
                          ),
                        ),
                      ],
                      if (ios && !queue.isRunning && failures.isNotEmpty)
                        Text(
                          failures.first.error ?? context.ui('无法导入文件'),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (queue.classificationFailures > 0)
                        Text(
                          context.uiFormat('{0} 本分类未保存', [
                            queue.classificationFailures,
                          ]),
                        ),
                    ],
                  ),
                ),
                if (ios && queue.isRunning)
                  AppIconButton(
                    tooltip: context.ui('停止导入'),
                    icon: const Icon(Icons.stop_circle_outlined),
                    onPressed: queue.stop,
                  ),
                if (ios && !queue.isRunning && failures.isNotEmpty)
                  AppIconButton(
                    tooltip: context.ui('重试失败项'),
                    icon: const Icon(Icons.refresh),
                    onPressed: queue.retryFailed,
                  ),
                if (!queue.isRunning)
                  AppIconButton(
                    tooltip: context.ui('关闭导入结果'),
                    icon: const Icon(Icons.close),
                    onPressed: queue.dismiss,
                  ),
              ],
            ),
            if (!ios)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AppButton.text(
                  onPressed: () => showEpubImportResults(context, queue),
                  child: Text(context.ui('详情')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<void> showEpubImportResults(
  BuildContext context,
  EpubImportQueue queue,
) => showAdaptiveDialog<void>(
  context: context,
  builder:
      (ctx) => AnimatedBuilder(
        animation: queue,
        builder:
            (ctx, _) => AlertDialog.adaptive(
              title: Text(
                queue.isRunning
                    ? ctx.uiFormat('导入中 {0}/{1}', [
                      queue.completed,
                      queue.items.length,
                    ])
                    : ctx.ui('导入结果'),
              ),
              content: SizedBox(
                width: 440,
                height: math.min(360, MediaQuery.sizeOf(ctx).height * .45),
                child: ListView.builder(
                  itemCount: queue.items.length,
                  itemBuilder: (_, index) {
                    final item = queue.items[index];
                    final (label, icon) = switch (item.status) {
                      EpubImportStatus.queued => (
                        ctx.ui('等待导入'),
                        Icons.schedule,
                      ),
                      EpubImportStatus.importing => (
                        ctx.ui('正在导入'),
                        Icons.hourglass_top,
                      ),
                      EpubImportStatus.imported => (
                        ctx.ui(
                          item.result?.upgraded == true
                              ? '原书样式已更新，记录已保留'
                              : '导入成功',
                        ),
                        Icons.check_circle_outline,
                      ),
                      EpubImportStatus.duplicate => (
                        ctx.ui('已在书库中，已跳过'),
                        Icons.library_add_check_outlined,
                      ),
                      EpubImportStatus.failed => (
                        item.error ?? ctx.ui('导入失败'),
                        Icons.error_outline,
                      ),
                      EpubImportStatus.cancelled => (
                        ctx.ui('已停止，可继续导入'),
                        Icons.pause_circle_outline,
                      ),
                    };
                    return ListTile(
                      leading: Icon(icon),
                      title: Text(item.name),
                      subtitle: Text(
                        [
                          label,
                          if (item.classificationError != null)
                            item.classificationError!,
                          if (item.warning != null) item.warning!,
                        ].join('\n'),
                      ),
                    );
                  },
                ),
              ),
              actions: [
                if (queue.isRunning && queue.count(EpubImportStatus.queued) > 0)
                  AppButton.text(
                    onPressed: queue.stop,
                    child: Text(context.ui('停止后续导入')),
                  ),
                if (!queue.isRunning &&
                    queue.count(EpubImportStatus.failed) > 0)
                  AppButton.text(
                    onPressed: () => unawaited(queue.retryFailed()),
                    child: Text(context.ui('重试失败项')),
                  ),
                if (!queue.isRunning &&
                    queue.count(EpubImportStatus.cancelled) > 0)
                  AppButton.text(
                    onPressed: () => unawaited(queue.resumeCancelled()),
                    child: Text(context.ui('继续未完成')),
                  ),
                if (!queue.isRunning && queue.classificationFailures > 0)
                  AppButton.text(
                    onPressed: () => unawaited(queue.retryClassification()),
                    child: Text(context.ui('重试分类')),
                  ),
                AppButton.filled(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    queue.isRunning ? context.ui('返回书库') : context.ui('完成'),
                  ),
                ),
              ],
            ),
      ),
);

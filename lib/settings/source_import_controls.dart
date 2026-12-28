import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/platform_controls.dart';

enum SourceImportInput { file, link }

Future<SourceImportInput?> chooseSourceImport(
  BuildContext context,
  String title,
) {
  final choices = {
    SourceImportInput.file: context.ui('本地文件'),
    SourceImportInput.link: context.ui('链接导入'),
  };
  if (usesAppleGlass) {
    return showCupertinoModalPopup<SourceImportInput>(
      context: context,
      builder:
          (sheet) => CupertinoActionSheet(
            title: Text(sheet.ui(title)),
            actions: [
              for (final choice in choices.entries)
                CupertinoActionSheetAction(
                  onPressed: () => Navigator.pop(sheet, choice.key),
                  child: Text(choice.value),
                ),
            ],
            cancelButton: CupertinoActionSheetAction(
              onPressed: () => Navigator.pop(sheet),
              child: Text(sheet.ui('取消')),
            ),
          ),
    );
  }
  return showModalBottomSheet<SourceImportInput>(
    context: context,
    showDragHandle: true,
    builder:
        (sheet) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sheet.ui(title),
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
              for (final choice in choices.entries)
                ListTile(
                  leading: Icon(
                    choice.key == SourceImportInput.file
                        ? Icons.file_open_outlined
                        : Icons.link,
                  ),
                  title: Text(choice.value),
                  onTap: () => Navigator.pop(sheet, choice.key),
                ),
            ],
          ),
        ),
  );
}

Future<String?> showSourceInput(
  BuildContext context,
  String title,
  String label, {
  String initial = '',
  bool url = false,
}) => showAdaptiveDialog<String>(
  context: context,
  builder:
      (dialog) => _SourceInputDialog(
        title: dialog.ui(title),
        label: dialog.ui(label),
        initial: initial,
        url: url,
      ),
);

class _SourceInputDialog extends StatefulWidget {
  const _SourceInputDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.url,
  });

  final String title, label, initial;
  final bool url;

  @override
  State<_SourceInputDialog> createState() => _SourceInputDialogState();
}

class _SourceInputDialogState extends State<_SourceInputDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isNotEmpty) Navigator.pop(context, value);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _controller,
    builder: (context, value, _) {
      return AlertDialog.adaptive(
        title: Text(widget.title),
        scrollable: true,
        content: AppTextField(
          controller: _controller,
          autofocus: true,
          autocorrect: !widget.url,
          enableSuggestions: !widget.url,
          keyboardType: widget.url ? TextInputType.url : TextInputType.text,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          maxLines: 1,
          decoration: InputDecoration(
            labelText: widget.label,
            suffixIcon:
                value.text.isNotEmpty
                    ? AppIconButton(
                      key: const ValueKey('source-input-clear'),
                      tooltip: context.ui('清空'),
                      padding: const EdgeInsets.all(6),
                      icon: Icon(
                        usesAppleGlass
                            ? CupertinoIcons.clear_circled_solid
                            : Icons.close_rounded,
                        size: 18,
                      ),
                      onPressed: _controller.clear,
                    )
                    : widget.url
                    ? AppIconButton(
                      key: const ValueKey('source-input-paste'),
                      tooltip: context.ui('粘贴'),
                      padding: const EdgeInsets.all(6),
                      icon: Icon(
                        usesAppleGlass
                            ? CupertinoIcons.doc_on_clipboard
                            : Icons.content_paste_rounded,
                        size: 18,
                      ),
                      onPressed: _paste,
                    )
                    : null,
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(context),
            child: Text(context.ui('取消')),
          ),
          AppButton.filled(
            onPressed: _submit,
            child: Text(context.ui('确定')),
          ),
        ],
      );
    },
  );
}

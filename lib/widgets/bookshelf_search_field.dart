import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/platform_controls.dart';

class BookshelfSearchField extends StatefulWidget {
  const BookshelfSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.fieldKey = const ValueKey('bookshelf-search'),
    this.tooltip,
    this.hintText,
    this.onShuffle,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Key fieldKey;
  final String? tooltip;
  final String? hintText;
  final VoidCallback? onShuffle;

  @override
  State<BookshelfSearchField> createState() => _BookshelfSearchFieldState();
}

class _BookshelfSearchFieldState extends State<BookshelfSearchField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: ValueListenableBuilder<TextEditingValue>(
      valueListenable: widget.controller,
      builder:
          (context, value, _) => AppTextField(
            key: widget.fieldKey,
            controller: widget.controller,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              prefixIcon:
                  usesAppleGlass
                      ? AppIconButton(
                        tooltip: widget.tooltip ?? context.ui('搜索书架'),
                        icon: const Icon(Icons.search),
                        onPressed: _focus.requestFocus,
                      )
                      : const Icon(Icons.search_rounded),
              hintText: widget.hintText ?? context.ui('查找书名、作者'),
              border:
                  usesMaterialYou
                      ? null
                      : const OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(28)),
                      ),
              suffixIcon:
                  value.text.isEmpty
                      ? widget.onShuffle == null
                          ? null
                          : AppIconButton(
                            key: const ValueKey('shelf-shuffle'),
                            tooltip: context.ui('随机挑书'),
                            icon: const Icon(Icons.shuffle_rounded),
                            onPressed: () {
                              _focus.unfocus();
                              widget.onShuffle!();
                            },
                          )
                      : AppIconButton(
                        tooltip: context.ui('清除搜索'),
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          widget.controller.clear();
                          widget.onChanged('');
                        },
                      ),
            ),
            onChanged: widget.onChanged,
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
          ),
    ),
  );
}

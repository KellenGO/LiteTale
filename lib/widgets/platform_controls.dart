import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wild/theme/ios_glass_theme.dart'
    show IosGroupedCardBorder, iosGroupedCardShape;
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart'
    show IosPressFeedback, iosHairlineBorderSide;
import 'package:wild/theme/ios_system_colors.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/material_choice_controls.dart';
import 'package:wild/widgets/damped_slider.dart';

enum _ButtonKind { filled, tonal, outlined, text, elevated }

/// Keeps Android controls intact; iOS uses Cupertino interaction over real glass.
class AppButton extends StatelessWidget {
  const AppButton.filled({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    required this.child,
  }) : _kind = _ButtonKind.filled,
       icon = null;
  const AppButton.tonal({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    required this.child,
  }) : _kind = _ButtonKind.tonal,
       icon = null;
  const AppButton.outlined({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    required this.child,
  }) : _kind = _ButtonKind.outlined,
       icon = null;
  const AppButton.text({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    required this.child,
  }) : _kind = _ButtonKind.text,
       icon = null;
  const AppButton.elevated({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    required this.child,
  }) : _kind = _ButtonKind.elevated,
       icon = null;
  const AppButton.filledIcon({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    required Widget label,
  }) : _kind = _ButtonKind.filled,
       child = label;
  const AppButton.tonalIcon({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    required Widget label,
  }) : _kind = _ButtonKind.tonal,
       child = label;
  const AppButton.outlinedIcon({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    required Widget label,
  }) : _kind = _ButtonKind.outlined,
       child = label;
  const AppButton.textIcon({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    required Widget label,
  }) : _kind = _ButtonKind.text,
       child = label;
  const AppButton.elevatedIcon({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.icon,
    required Widget label,
  }) : _kind = _ButtonKind.elevated,
       child = label;

  final VoidCallback? onPressed, onLongPress;
  final ButtonStyle? style;
  final FocusNode? focusNode;
  final bool autofocus;
  final Widget child;
  final Widget? icon;
  final _ButtonKind _kind;

  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      if (icon != null) {
        return switch (_kind) {
          _ButtonKind.filled => FilledButton.icon(
            onPressed: onPressed,
            onLongPress: onLongPress,
            style: style,
            focusNode: focusNode,
            autofocus: autofocus,
            icon: icon,
            label: child,
          ),
          _ButtonKind.tonal => FilledButton.tonalIcon(
            onPressed: onPressed,
            onLongPress: onLongPress,
            style: style,
            focusNode: focusNode,
            autofocus: autofocus,
            icon: icon,
            label: child,
          ),
          _ButtonKind.outlined => OutlinedButton.icon(
            onPressed: onPressed,
            onLongPress: onLongPress,
            style: style,
            focusNode: focusNode,
            autofocus: autofocus,
            icon: icon,
            label: child,
          ),
          _ButtonKind.text => TextButton.icon(
            onPressed: onPressed,
            onLongPress: onLongPress,
            style: style,
            focusNode: focusNode,
            autofocus: autofocus,
            icon: icon,
            label: child,
          ),
          _ButtonKind.elevated => ElevatedButton.icon(
            onPressed: onPressed,
            onLongPress: onLongPress,
            style: style,
            focusNode: focusNode,
            autofocus: autofocus,
            icon: icon,
            label: child,
          ),
        };
      }
      return switch (_kind) {
        _ButtonKind.filled => FilledButton(
          onPressed: onPressed,
          onLongPress: onLongPress,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
        _ButtonKind.tonal => FilledButton.tonal(
          onPressed: onPressed,
          onLongPress: onLongPress,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
        _ButtonKind.outlined => OutlinedButton(
          onPressed: onPressed,
          onLongPress: onLongPress,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
        _ButtonKind.text => TextButton(
          onPressed: onPressed,
          onLongPress: onLongPress,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
        _ButtonKind.elevated => ElevatedButton(
          onPressed: onPressed,
          onLongPress: onLongPress,
          style: style,
          focusNode: focusNode,
          autofocus: autofocus,
          child: child,
        ),
      };
    }
    final states = <WidgetState>{if (onPressed == null) WidgetState.disabled};
    final colors = Theme.of(context).colorScheme;
    final color = style?.foregroundColor?.resolve(states) ?? colors.primary;
    if (context.findAncestorWidgetOfExactType<CupertinoAlertDialog>() != null) {
      return CupertinoDialogAction(onPressed: onPressed, child: child);
    }
    Widget content = child;
    if (icon != null) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        children: [icon!, const SizedBox(width: 8), Flexible(child: child)],
      );
    }
    final buttonForeground =
        onPressed == null ? colors.onSurfaceVariant : color;
    if (_kind == _ButtonKind.text) {
      return CupertinoButton(
        padding:
            style?.padding?.resolve(states) ??
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        onPressed: onPressed,
        focusNode: focusNode,
        autofocus: autofocus,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: buttonForeground, fontSize: 17),
          child: IconTheme.merge(
            data: IconThemeData(color: buttonForeground, size: 20),
            child: content,
          ),
        ),
      );
    }
    final baseFill = style?.backgroundColor?.resolve(states) ?? colors.primary;
    final fill =
        onPressed == null ? baseFill.withValues(alpha: 0.52) : baseFill;
    final explicitBg = style?.backgroundColor?.resolve(states) != null;
    final baseInk =
        explicitBg
            ? (style?.foregroundColor?.resolve(states) ?? colors.onPrimary)
            : colors.onPrimary;
    final ink = onPressed == null ? baseInk.withValues(alpha: 0.65) : baseInk;
    final resolvedMinHeight =
        style?.minimumSize?.resolve(states)?.height ?? 44.0;
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: CupertinoButton(
        padding:
            style?.padding?.resolve(states) ??
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        minSize: resolvedMinHeight,
        borderRadius: BorderRadius.circular(999),
        pressedOpacity: 0.9,
        onPressed: onPressed,
        focusNode: focusNode,
        autofocus: autofocus,
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: ink,
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: ink, size: 19),
            child: content,
          ),
        ),
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.color,
    this.iconSize,
    this.padding,
    this.constraints,
    this.style,
    this.alignment = Alignment.center,
    this.visualDensity,
  });
  final Widget icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final Color? color;
  final double? iconSize;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;
  final ButtonStyle? style;
  final AlignmentGeometry alignment;
  final VisualDensity? visualDensity;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return IconButton(
        icon: icon,
        onPressed: onPressed,
        tooltip: tooltip,
        color: color,
        iconSize: iconSize,
        padding: padding,
        constraints: constraints,
        style: style,
        alignment: alignment,
        visualDensity: visualDensity,
      );
    }
    final button = CupertinoButton(
      padding: padding ?? const EdgeInsets.all(8),
      onPressed: onPressed,
      child: IconTheme.merge(
        data: IconThemeData(
          size: iconSize ?? 24,
          color: color ?? Theme.of(context).colorScheme.primary,
        ),
        child: icon,
      ),
    );
    return tooltip == null ? button : Semantics(label: tooltip, child: button);
  }
}

class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.activeColor,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Color? activeColor;
  @override
  Widget build(BuildContext context) =>
      usesAppleGlass
          ? CupertinoSwitch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: IosSystemColors.color(
              'ios-green',
              Theme.of(context).brightness,
            ),
          )
          : Switch(
            value: value,
            onChanged: onChanged,
            activeColor: activeColor,
          );
}

class AppSwitchListTile extends StatelessWidget {
  const AppSwitchListTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.secondary,
    this.contentPadding,
    this.dense,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? title, subtitle, secondary;
  final EdgeInsetsGeometry? contentPadding;
  final bool? dense;
  @override
  Widget build(BuildContext context) =>
      usesAppleGlass
          ? ListTile(
            leading: secondary,
            title: title,
            subtitle: subtitle,
            contentPadding: contentPadding,
            dense: dense,
            trailing: AppSwitch(value: value, onChanged: onChanged),
            onTap: onChanged == null ? null : () => onChanged!(!value),
          )
          : SwitchListTile(
            value: value,
            onChanged: onChanged,
            title: title,
            subtitle: subtitle,
            secondary: secondary,
            contentPadding: contentPadding,
            dense: dense,
          );
}

class AppSlider extends StatelessWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.onChangeStart,
    this.onChangeEnd,
    this.onChangeCancel,
    this.interactionRevision,
    this.activeColor,
    this.inactiveColor,
    this.syncOnEnd = true,
  });
  final double value, min, max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged, onChangeStart, onChangeEnd;
  final VoidCallback? onChangeCancel;
  final Object? interactionRevision;
  final Color? activeColor, inactiveColor;
  final bool syncOnEnd;
  @override
  Widget build(BuildContext context) =>
      usesAppleGlass
          ? AppleGlassSlider(
            syncOnEnd: syncOnEnd,
            animateUpdates: !MediaQuery.disableAnimationsOf(context),
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeStart: onChangeStart,
            onChangeEnd: onChangeEnd,
            onChangeCancel: onChangeCancel,
            interactionRevision: interactionRevision,
            activeColor: activeColor ?? Theme.of(context).colorScheme.primary,
          )
          : DampedSlider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            label: label,
            onChanged: onChanged,
            onChangeStart: onChangeStart,
            onChangeEnd: onChangeEnd,
            onChangeCancel: onChangeCancel,
            interactionRevision: interactionRevision,
            activeColor: activeColor,
            inactiveColor: inactiveColor,
          );
}

String controlLabel(Widget? child) => switch (child) {
  Text() => child.data ?? child.textSpan?.toPlainText() ?? '',
  ListTile() => controlLabel(child.title),
  Row() => child.children
      .map(controlLabel)
      .where((s) => s.isNotEmpty)
      .join(' '),
  _ => '',
};

class AppSegmentedButton<T> extends StatelessWidget {
  const AppSegmentedButton({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
    this.showSelectedIcon = true,
    this.multiSelectionEnabled = false,
    this.emptySelectionAllowed = false,
    this.style,
  });
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool showSelectedIcon, multiSelectionEnabled, emptySelectionAllowed;
  final ButtonStyle? style;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      if (usesMaterialYou) {
        return MaterialChoiceBar<T>(
          segments: segments,
          selected: selected,
          onSelectionChanged: onSelectionChanged,
          showSelectedIcon: showSelectedIcon,
          multiSelectionEnabled: multiSelectionEnabled,
          emptySelectionAllowed: emptySelectionAllowed,
          style: style,
        );
      }
      return SegmentedButton<T>(
        segments: segments,
        selected: selected,
        onSelectionChanged: onSelectionChanged,
        showSelectedIcon: showSelectedIcon,
        multiSelectionEnabled: multiSelectionEnabled,
        emptySelectionAllowed: emptySelectionAllowed,
        style: style,
      );
    }
    return AppleGlassChoiceBar(
      labels: segments.map((s) => controlLabel(s.label)).toList(),
      index: segments.indexWhere((s) => selected.contains(s.value)),
      enabled:
          segments.map((s) => s.enabled && onSelectionChanged != null).toList(),
      onSelect: (index) {
        if (segments[index].enabled) {
          onSelectionChanged?.call({segments[index].value});
        }
      },
    );
  }
}

class AppCheckboxListTile extends StatelessWidget {
  const AppCheckboxListTile({
    super.key,
    required this.value,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.controlAffinity = ListTileControlAffinity.platform,
    this.contentPadding,
    this.dense,
  });
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  final Widget? title, subtitle;
  final ListTileControlAffinity controlAffinity;
  final EdgeInsetsGeometry? contentPadding;
  final bool? dense;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return CheckboxListTile(
        value: value,
        onChanged: onChanged,
        title: title,
        subtitle: subtitle,
        controlAffinity: controlAffinity,
        contentPadding: contentPadding,
        dense: dense,
      );
    }
    final check = CupertinoCheckbox(value: value, onChanged: onChanged);
    return ListTile(
      title: title,
      subtitle: subtitle,
      contentPadding: contentPadding,
      dense: dense,
      leading:
          controlAffinity == ListTileControlAffinity.leading ? check : null,
      trailing:
          controlAffinity == ListTileControlAffinity.leading ? null : check,
      onTap: onChanged == null ? null : () => onChanged!(!(value ?? false)),
    );
  }
}

class AppRadioListTile<T> extends StatelessWidget {
  const AppRadioListTile({
    super.key,
    required this.value,
    required this.groupValue,
    required this.onChanged,
    this.title,
    this.subtitle,
    this.contentPadding,
    this.dense,
  });
  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final Widget? title, subtitle;
  final EdgeInsetsGeometry? contentPadding;
  final bool? dense;
  @override
  Widget build(BuildContext context) =>
      usesAppleGlass
          ? ListTile(
            title: title,
            subtitle: subtitle,
            dense: dense,
            contentPadding: contentPadding,
            trailing: CupertinoRadio<T>(
              value: value,
              groupValue: groupValue,
              onChanged: onChanged,
            ),
            onTap: onChanged == null ? null : () => onChanged!(value),
          )
          : RadioListTile<T>(
            value: value,
            groupValue: groupValue,
            onChanged: onChanged,
            title: title,
            subtitle: subtitle,
            dense: dense,
            contentPadding: contentPadding,
          );
}

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.enabled,
    this.style,
    this.readOnly = false,
    this.inputFormatters,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofillHints,
  });
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText, autofocus, readOnly, autocorrect, enableSuggestions;
  final bool? enabled;
  final Iterable<String>? autofillHints;
  final int? maxLines, minLines;
  final ValueChanged<String>? onChanged, onSubmitted;
  final VoidCallback? onEditingComplete;
  final TextStyle? style;
  final List<TextInputFormatter>? inputFormatters;
  @override
  Widget build(BuildContext context) {
    // Mobile text fields keep focus on outside touch by default. Limit
    // this behavior to search, and keep prefix/clear taps in the same region.
    void dismissSearch(PointerDownEvent event) {
      (focusNode ?? FocusManager.instance.primaryFocus)?.unfocus();
    }

    final dismiss =
        textInputAction == TextInputAction.search ? dismissSearch : null;
    if (!usesAppleGlass) {
      return TextField(
        onTapOutside: dismiss,
        controller: controller,
        focusNode: focusNode,
        decoration: decoration,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        obscureText: obscureText,
        autofocus: autofocus,
        maxLines: maxLines,
        minLines: minLines,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onEditingComplete: onEditingComplete,
        enabled: enabled,
        style: style,
        readOnly: readOnly,
        inputFormatters: inputFormatters,
        autocorrect: autocorrect,
        enableSuggestions: enableSuggestions,
        autofillHints: autofillHints,
      );
    }
    final colors = Theme.of(context).colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (decoration.labelText != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              decoration.labelText!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        CupertinoTextField(
          onTapOutside: dismiss,
          controller: controller,
          focusNode: focusNode,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          obscureText: obscureText,
          autofocus: autofocus,
          maxLines: maxLines,
          minLines: minLines,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          enabled: enabled ?? true,
          style: style ?? Theme.of(context).textTheme.bodyLarge,
          readOnly: readOnly,
          inputFormatters: inputFormatters,
          autocorrect: autocorrect,
          enableSuggestions: enableSuggestions,
          autofillHints: autofillHints,
          placeholder: decoration.hintText,
          prefix: decoration.prefixIcon,
          suffix: decoration.suffixIcon,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.outlineVariant),
          ),
        ),
        if (decoration.errorText != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              decoration.errorText!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ),
      ],
    );
  }
}

class AppTextFormField extends StatelessWidget {
  const AppTextFormField({
    super.key,
    this.controller,
    this.initialValue,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.obscureText = false,
    this.autofocus = false,
    this.maxLines = 1,
    this.validator,
    this.onSaved,
    this.onChanged,
    this.onFieldSubmitted,
    this.enabled,
    this.autovalidateMode,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.autofillHints,
  });
  final TextEditingController? controller;
  final String? initialValue;
  final FocusNode? focusNode;
  final InputDecoration decoration;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText, autofocus, autocorrect, enableSuggestions;
  final bool? enabled;
  final Iterable<String>? autofillHints;
  final int? maxLines;
  final FormFieldValidator<String>? validator;
  final FormFieldSetter<String>? onSaved;
  final ValueChanged<String>? onChanged, onFieldSubmitted;
  final AutovalidateMode? autovalidateMode;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return TextFormField(
        controller: controller,
        initialValue: initialValue,
        focusNode: focusNode,
        decoration: decoration,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        obscureText: obscureText,
        autofocus: autofocus,
        maxLines: maxLines,
        validator: validator,
        onSaved: onSaved,
        onChanged: onChanged,
        onFieldSubmitted: onFieldSubmitted,
        enabled: enabled,
        autovalidateMode: autovalidateMode ?? AutovalidateMode.disabled,
        autocorrect: autocorrect,
        enableSuggestions: enableSuggestions,
        autofillHints: autofillHints,
      );
    }
    final field = CupertinoTextFormFieldRow(
      controller: controller,
      initialValue: initialValue,
      focusNode: focusNode,
      placeholder: decoration.hintText ?? decoration.labelText,
      prefix: decoration.prefixIcon,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      autofocus: autofocus,
      maxLines: maxLines,
      validator: validator,
      onSaved: onSaved,
      onChanged: onChanged,
      onFieldSubmitted: onFieldSubmitted,
      enabled: enabled,
      autovalidateMode: autovalidateMode ?? AutovalidateMode.disabled,
      autocorrect: autocorrect,
      enableSuggestions: enableSuggestions,
      autofillHints: autofillHints,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
    if (decoration.suffixIcon == null) return field;
    return Row(children: [Expanded(child: field), decoration.suffixIcon!]);
  }
}

class AppPopupMenuButton<T> extends StatelessWidget {
  const AppPopupMenuButton({
    super.key,
    required this.itemBuilder,
    this.onSelected,
    this.icon,
    this.child,
    this.tooltip,
    this.enabled = true,
    this.constraints,
  });
  final PopupMenuItemBuilder<T> itemBuilder;
  final PopupMenuItemSelected<T>? onSelected;
  final Widget? icon, child;
  final String? tooltip;
  final bool enabled;
  final BoxConstraints? constraints;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return PopupMenuButton<T>(
        constraints: constraints,
        itemBuilder: itemBuilder,
        onSelected: onSelected,
        icon: icon,
        tooltip: tooltip,
        enabled: enabled,
        child: child,
      );
    }
    final entries = itemBuilder(context).whereType<PopupMenuItem<T>>().toList();
    return AppleGlassMenu(
      label: child == null ? '' : controlLabel(child),
      symbol: 'ellipsis',
      width: child == null ? 44 : 130,
      items: [
        for (var i = 0; i < entries.length; i++)
          {
            'label': controlLabel(entries[i].child),
            'value': '$i',
            if (!entries[i].enabled || !enabled) 'disabled': 'true',
          },
      ],
      onSelect: (value) {
        final entry = entries[int.parse(value)];
        if (!entry.enabled || !enabled) return;
        entry.onTap?.call();
        if (entry.value != null) onSelected?.call(entry.value as T);
      },
    );
  }
}

class AppDropdownButtonFormField<T> extends StatelessWidget {
  const AppDropdownButtonFormField({
    super.key,
    required this.items,
    this.value,
    this.onChanged,
    this.decoration = const InputDecoration(),
    this.isExpanded = false,
    this.validator,
    this.onSaved,
  });
  final List<DropdownMenuItem<T>>? items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final InputDecoration decoration;
  final bool isExpanded;
  final FormFieldValidator<T>? validator;
  final FormFieldSetter<T>? onSaved;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return DropdownButtonFormField<T>(
        items: items,
        value: value,
        onChanged: onChanged,
        decoration: decoration,
        isExpanded: isExpanded,
        validator: validator,
        onSaved: onSaved,
      );
    }
    final entries = items ?? [];
    return FormField<T>(
      key: ValueKey(value),
      initialValue: value,
      validator: validator,
      onSaved: onSaved,
      builder: (state) {
        final index = entries.indexWhere(
          (item) => item.value == (state.value ?? value),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (decoration.labelText != null)
              Text(
                decoration.labelText!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            AppleGlassMenu(
              label:
                  index < 0
                      ? context.ui('请选择')
                      : controlLabel(entries[index].child),
              width: 240,
              selected: '$index',
              items: [
                for (var i = 0; i < entries.length; i++)
                  {
                    'label': controlLabel(entries[i].child),
                    'value': '$i',
                    if (!entries[i].enabled || onChanged == null)
                      'disabled': 'true',
                  },
              ],
              onSelect: (selected) {
                final entry = entries[int.parse(selected)];
                if (!entry.enabled || onChanged == null) return;
                state.didChange(entry.value);
                onChanged!(entry.value);
              },
            ),
            if (state.errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  state.errorText!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.avatar,
    this.backgroundColor,
    this.padding,
    this.labelStyle,
    this.capsule = false,
  });
  final Widget label;
  final TextStyle? labelStyle;
  final Widget? avatar;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;
  final bool capsule;
  @override
  Widget build(BuildContext context) {
    if (!usesAppleGlass) {
      return Chip(
        label: label,
        labelStyle: labelStyle,
        avatar: avatar,
        backgroundColor: backgroundColor,
        padding: padding,
        shape: capsule ? const StadiumBorder() : null,
        side: capsule ? BorderSide.none : null,
      );
    }
    final colors = Theme.of(context).colorScheme;
    final usesAccentFill =
        backgroundColor == null ||
        backgroundColor == colors.primaryContainer ||
        backgroundColor == colors.primary;
    final fill = usesAccentFill ? colors.primary : backgroundColor!;
    final ink = usesAccentFill ? colors.onPrimary : labelStyle?.color;
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Padding(
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (avatar != null) ...[avatar!, const SizedBox(width: 6)],
            DefaultTextStyle.merge(
              style:
                  ink == null
                      ? labelStyle
                      : (labelStyle ?? const TextStyle()).copyWith(color: ink),
              child: IconTheme.merge(
                data: IconThemeData(color: ink, size: 16),
                child: label,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AppCheckbox extends StatelessWidget {
  const AppCheckbox({super.key, required this.value, required this.onChanged});
  final bool? value;
  final ValueChanged<bool?>? onChanged;
  @override
  Widget build(BuildContext context) =>
      usesAppleGlass
          ? CupertinoCheckbox(value: value, onChanged: onChanged)
          : Checkbox(value: value, onChanged: onChanged);
}

/// Shared expressive empty/placeholder view that upgrades Android Material You
/// empty states with a tonal icon container while staying overflow-safe in
/// short/landscape viewports and keeping exact text labels for widget finders.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String message;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    if (!usesMaterialYou) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (action != null) ...[const SizedBox(height: 16), action!],
            ],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.hasBoundedHeight && constraints.maxHeight < 180;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: 24,
              vertical: compact ? 8 : 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!compact) ...[
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: colors.secondaryContainer.withValues(
                          alpha: 0.78,
                        ),
                        borderRadius: BorderRadius.circular(
                          materialControlRadius,
                        ),
                      ),
                      child: Icon(
                        icon,
                        size: 30,
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle!,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (action != null) ...[const SizedBox(height: 16), action!],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  Color? backgroundColor,
  bool useSafeArea = false,
  bool useRootNavigator = false,
  bool isDismissible = true,
  bool enableDrag = true,
  bool? showDragHandle,
  BoxConstraints? constraints,
  RouteSettings? routeSettings,
  bool useGlass = true,
}) {
  if (!usesAppleGlass) {
    return showModalBottomSheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
      useSafeArea: useSafeArea,
      useRootNavigator: useRootNavigator,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      showDragHandle: showDragHandle,
      constraints: constraints,
      routeSettings: routeSettings,
    );
  }
  return showCupertinoModalPopup<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: isDismissible,
    routeSettings: routeSettings,
    builder:
        (sheetContext) => AnimatedPadding(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints:
                  constraints ??
                  BoxConstraints(
                    maxHeight:
                        MediaQuery.sizeOf(sheetContext).height *
                        (isScrollControlled ? .92 : .6),
                  ),
              child:
                  useGlass
                      ? AppleGlassSurface(
                        child: Material(
                          type: MaterialType.transparency,
                          child: SafeArea(
                            top: false,
                            child: builder(sheetContext),
                          ),
                        ),
                      )
                      : Material(
                        color:
                            backgroundColor ??
                            Theme.of(
                              sheetContext,
                            ).colorScheme.surfaceContainerLowest,
                        shape: iosGroupedCardShape,
                        clipBehavior: Clip.antiAlias,
                        child: SafeArea(
                          top: false,
                          child: builder(sheetContext),
                        ),
                      ),
            ),
          ),
        ),
  );
}

/// Compact platform-native search field aligned with iOS inset-grouped
/// capsule bars (`CupertinoTextField`) and Android Material You tonal fields.
class AppCompactSearchField extends StatelessWidget {
  const AppCompactSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    this.onChanged,
    this.onClear,
    this.onSubmitted,
    this.focusNode,
    this.autofocus = false,
    this.clearButtonKey,
    this.clearTooltip,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final bool autofocus;
  final Key? clearButtonKey;
  final String? clearTooltip;

  void _handleClear() {
    if (onClear != null) {
      onClear!();
    } else {
      controller.clear();
      onChanged?.call('');
    }
  }

  void _dismissFocus(PointerDownEvent event) {
    (focusNode ?? FocusManager.instance.primaryFocus)?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tooltip = clearTooltip ?? context.ui('清除搜索');
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        if (usesAppleGlass) {
          return CupertinoTextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            textInputAction: TextInputAction.search,
            onTapOutside: _dismissFocus,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            placeholder: hintText,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurface,
            ),
            placeholderStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
            prefix: Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
              child: Icon(
                CupertinoIcons.search,
                size: 17,
                color: colors.onSurfaceVariant,
              ),
            ),
            suffix:
                value.text.isEmpty
                    ? null
                    : Semantics(
                      button: true,
                      label: tooltip,
                      child: CupertinoButton(
                        key: clearButtonKey,
                        padding: const EdgeInsetsDirectional.only(
                          start: 4,
                          end: 10,
                        ),
                        minSize: 32,
                        onPressed: _handleClear,
                        child: Icon(
                          CupertinoIcons.clear_circled_solid,
                          size: 17,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: iosHairlineBorderSide(context).color,
                width: 0.5,
              ),
            ),
          );
        }
        final borderSide = BorderSide(
          color:
              usesMaterialYou
                  ? materialTonalOutline(colors)
                  : colors.outlineVariant,
        );
        return TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          textInputAction: TextInputAction.search,
          onTapOutside: _dismissFocus,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor:
                usesMaterialYou
                    ? materialRaisedSurface(colors)
                    : colors.surfaceContainerHigh,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: borderSide,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: borderSide,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide(color: colors.primary, width: 1.5),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 40,
              minHeight: 40,
            ),
            prefixIcon: Icon(
              Icons.search_rounded,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
            hintText: hintText,
            suffixIconConstraints: const BoxConstraints(
              minWidth: 38,
              minHeight: 38,
            ),
            suffixIcon:
                value.text.isEmpty
                    ? null
                    : IconButton(
                      key: clearButtonKey,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      tooltip: tooltip,
                      onPressed: _handleClear,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
          ),
        );
      },
    );
  }
}

/// Compact circular action button matching iOS hairline/solid circles and
/// Android Material You tonal circles. Renders zero Material `IconButton` on iOS.
class AppCompactIconButton extends StatelessWidget {
  const AppCompactIconButton({
    super.key,
    required this.icon,
    this.iosIcon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.size = 40,
    this.tonal = true,
  });

  final IconData icon;
  final IconData? iosIcon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;
  final double size;
  final bool tonal;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (usesAppleGlass) {
      final bg =
          !tonal
              ? Colors.transparent
              : selected
              ? colors.primary.withValues(alpha: .16)
              : colors.surface;
      final side =
          !tonal || selected
              ? BorderSide.none
              : iosHairlineBorderSide(context);
      final fg =
          onPressed == null
              ? colors.onSurfaceVariant.withValues(alpha: .35)
              : selected
              ? colors.primary
              : colors.onSurface;
      return Tooltip(
        message: tooltip,
        child: Semantics(
          button: true,
          selected: selected,
          enabled: onPressed != null,
          label: tooltip,
          child: IosPressFeedback(
            onTap: onPressed,
            enabled: onPressed != null,
            shape: const CircleBorder(),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: bg,
                shape: CircleBorder(side: side),
              ),
              child: SizedBox.square(
                dimension: size,
                child: Icon(
                  iosIcon ?? icon,
                  size: size >= 38 ? 18 : 17,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      );
    }
    final bg =
        !tonal
            ? Colors.transparent
            : selected
            ? colors.secondaryContainer
            : (usesMaterialYou
                ? materialRaisedSurface(colors)
                : colors.surfaceContainerHigh);
    final side =
        !tonal || selected
            ? BorderSide.none
            : BorderSide(
              color:
                  usesMaterialYou
                      ? materialTonalOutline(colors)
                      : colors.outlineVariant,
            );
    final fg =
        onPressed == null
            ? colors.onSurfaceVariant.withValues(alpha: .38)
            : selected
            ? colors.onSecondaryContainer
            : colors.onSurfaceVariant;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        child: Material(
          color: bg,
          shape: CircleBorder(side: side),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: size,
              child: Icon(icon, size: size >= 38 ? 20 : 18, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// Unified capsule filter pill aligned with `AppChip` / `IosAccentPillButton`
/// on iOS (solid primary when selected, borderless) and Material You tonal
/// pills on Android (`secondaryContainer` when selected).
class AppFilterPill extends StatelessWidget {
  const AppFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dotColor,
    this.tabular = false,
    this.inCard = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? dotColor;
  final bool tabular;
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final apple = usesAppleGlass;
    final bg =
        selected
            ? (apple ? colors.primary : colors.secondaryContainer)
            : apple
            ? (inCard
                ? CupertinoColors.tertiarySystemFill.resolveFrom(context)
                : colors.surface)
            : (inCard
                ? colors.surfaceContainerHigh
                : (usesMaterialYou
                    ? materialRaisedSurface(colors)
                    : colors.surfaceContainerHigh));
    final fg =
        selected
            ? (apple ? colors.onPrimary : colors.onSecondaryContainer)
            : (apple ? colors.onSurface : colors.onSurfaceVariant);
    final side =
        selected || inCard
            ? BorderSide.none
            : apple
            ? iosHairlineBorderSide(context)
            : BorderSide(
              color:
                  usesMaterialYou
                      ? materialTonalOutline(colors)
                      : colors.outlineVariant,
            );
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: (selected && apple
                          ? colors.onPrimary
                          : colors.onSurface)
                      .withValues(alpha: .18),
                  width: .5,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: fg,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ],
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child:
          apple
              ? IosPressFeedback(
                onTap: onTap,
                shape: const StadiumBorder(),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    color: bg,
                    shape: StadiumBorder(side: side),
                  ),
                  child: content,
                ),
              )
              : Material(
                color: bg,
                shape: StadiumBorder(side: side),
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: content),
              ),
    );
  }
}

/// Unified tinted error/status banner using iOS continuous squircle corners
/// (`IosGroupedCardBorder(radius: 18)`) and Android `materialInnerRadius`.
class AppStatusBanner extends StatelessWidget {
  const AppStatusBanner({
    super.key,
    required this.message,
    this.isError = true,
    this.onDismiss,
    this.dismissKey,
    this.margin,
  });

  final String message;
  final bool isError;
  final VoidCallback? onDismiss;
  final Key? dismissKey;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final apple = usesAppleGlass;
    final bg =
        isError
            ? (apple
                ? colors.errorContainer
                : colors.errorContainer.withValues(alpha: dark ? 0.42 : 0.78))
            : (apple
                ? colors.primary.withValues(alpha: .10)
                : colors.secondaryContainer.withValues(alpha: .72));
    final fg = apple
        ? colors.onSurface
        : (isError ? colors.onErrorContainer : colors.onSecondaryContainer);
    final iconColor = apple && isError ? colors.error : fg;
    final icon =
        apple
            ? (isError
                ? CupertinoIcons.exclamationmark_circle_fill
                : CupertinoIcons.checkmark_circle_fill)
            : (isError
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded);
    final ShapeBorder shape =
        apple
            ? const IosGroupedCardBorder(radius: 18)
            : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(materialInnerRadius),
            );
    Widget banner = DecoratedBox(
      decoration: ShapeDecoration(color: bg, shape: shape),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          10,
          onDismiss == null ? 14 : 6,
          10,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: fg,
                  fontSize: apple ? 13 : null,
                ),
              ),
            ),
            if (onDismiss != null)
              apple
                  ? Semantics(
                    button: true,
                    label: context.ui('关闭'),
                    child: CupertinoButton(
                      key: dismissKey,
                      padding: const EdgeInsets.all(6),
                      minSize: 28,
                      onPressed: onDismiss,
                      child: Icon(CupertinoIcons.xmark, size: 15, color: fg),
                    ),
                  )
                  : IconButton(
                    key: dismissKey,
                    visualDensity: VisualDensity.compact,
                    tooltip: context.ui('关闭'),
                    onPressed: onDismiss,
                    icon: Icon(Icons.close_rounded, size: 18, color: fg),
                  ),
          ],
        ),
      ),
    );
    if (margin != null) {
      banner = Padding(padding: margin!, child: banner);
    }
    return banner;
  }
}

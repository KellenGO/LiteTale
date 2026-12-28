import 'dart:async';

import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:wild/pages/update_cubit.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/theme/ios_glass_theme.dart' show IosGroupedCardBorder;
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';

Future<void> showUpdatePrompt(
  BuildContext context,
  VersionInfo info, {
  bool automatic = false,
}) async {
  final firstPrompt = context.read<UpdateCubit>().markPromptShown(info);
  if (automatic && !firstPrompt) return;
  final open = await showDialog<bool>(
    context: context,
    builder: (dialog) {
      final theme = Theme.of(dialog);
      final colors = theme.colorScheme;
      final apple = usesAppleGlass;
      final dark = theme.brightness == Brightness.dark;
      final notes = info.body.trim();
      final buttonStyle =
          apple
              ? FilledButton.styleFrom(
                foregroundColor: colors.onSurface,
                backgroundColor: colors.onSurface.withValues(alpha: .12),
                shape: const StadiumBorder(),
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
              )
              : null;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        backgroundColor: apple ? Colors.transparent : null,
        elevation: apple ? 0 : null,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: AppleGlassSurface(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.ui('检测到新版本'), style: theme.textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey('update-prompt-version'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: ShapeDecoration(
                      color:
                          apple
                              ? colors.primary.withValues(
                                alpha: dark ? 0.22 : 0.12,
                              )
                              : colors.primaryContainer,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      info.version,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color:
                            apple ? colors.primary : colors.onPrimaryContainer,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.ui('要更新吗？'),
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      key: const ValueKey('update-prompt-notes'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: ShapeDecoration(
                        color:
                            apple
                                ? CupertinoColors.tertiarySystemFill
                                    .resolveFrom(dialog)
                                : (usesMaterialYou
                                    ? materialRaisedSurface(colors)
                                    : colors.surfaceContainerHighest.withValues(
                                      alpha: 0.6,
                                    )),
                        shape:
                            apple
                                ? const IosGroupedCardBorder(radius: 14)
                                : RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    materialInnerRadius,
                                  ),
                                ),
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: SingleChildScrollView(
                          child: Text(
                            notes,
                            style: theme.textTheme.bodySmall?.copyWith(
                              height: 1.45,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          style: buttonStyle,
                          onPressed: () => Navigator.pop(dialog, false),
                          child: Text(
                            context.ui('暂不'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          style: buttonStyle,
                          onPressed: () => Navigator.pop(dialog, true),
                          child: Text(
                            context.ui('打开 GitHub'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  if (open != true || !context.mounted) return;
  try {
    if (await launchUrl(
      Uri.parse(info.url),
      mode: LaunchMode.externalApplication,
    )) {
      return;
    }
  } catch (_) {
    // Report link failures in the same page that opened the prompt.
  }
  if (context.mounted) {
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(SnackBar(content: Text(context.ui('无法打开 GitHub 发布页'))));
  }
}

class UpdateChecker extends StatefulWidget {
  final Widget child;
  final bool forceCheck;

  const UpdateChecker({
    super.key,
    required this.child,
    this.forceCheck = false,
  });

  @override
  State<UpdateChecker> createState() => _UpdateCheckerState();
}

class _UpdateCheckerState extends State<UpdateChecker> {
  VersionInfo? _availableUpdate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = ModalRoute.isCurrentOf(context);
    if (current != false && _availableUpdate != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showIfCurrent());
    }
  }

  void _showIfCurrent() {
    final info = _availableUpdate;
    if (!mounted || info == null || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    _availableUpdate = null;
    unawaited(showUpdatePrompt(context, info, automatic: true));
  }

  Future<void> _checkUpdate() async {
    if (!mounted) return;
    final settings = settingsPreferencesOf(context, listen: false);
    if (!settings.autoUpdate && !widget.forceCheck) return;
    final updateInfo = await context.read<UpdateCubit>().checkUpdate(
      force: widget.forceCheck,
      channel: settings.updateChannel,
    );
    if (!mounted) return;
    _availableUpdate = updateInfo;
    _showIfCurrent();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_checkUpdate());
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

import 'package:flutter/material.dart';

/// Non-interactive warm eye-care tint and software dimming fallback overlay.
/// Only applies dimming when native iOS screen brightness is not active.
class WeReadEyeCareOverlay extends StatelessWidget {
  const WeReadEyeCareOverlay({
    super.key,
    required this.eyeCareMode,
    required this.eyeCareStrength,
    required this.followSystemBrightness,
    required this.brightness,
    required this.nativeBrightnessActive,
  });

  final bool eyeCareMode;
  final double eyeCareStrength;
  final bool followSystemBrightness;
  final double brightness;
  final bool nativeBrightnessActive;

  @override
  Widget build(BuildContext context) {
    final dimAlpha =
        (!followSystemBrightness && !nativeBrightnessActive)
            ? ((1.0 - brightness.clamp(0.05, 1.0)) * 0.65).clamp(0.0, 0.62)
            : 0.0;
    final warmAlpha = eyeCareMode ? eyeCareStrength.clamp(0.0, 0.38) : 0.0;
    if (dimAlpha <= 0.001 && warmAlpha <= 0.001) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (warmAlpha > 0.001)
            ColoredBox(
              key: const ValueKey('weread-eyecare-overlay'),
              color: const Color(0xFFFFB84D).withValues(alpha: warmAlpha),
            ),
          if (dimAlpha > 0.001)
            ColoredBox(
              key: const ValueKey('weread-dim-overlay'),
              color: Colors.black.withValues(alpha: dimAlpha),
            ),
        ],
      ),
    );
  }
}

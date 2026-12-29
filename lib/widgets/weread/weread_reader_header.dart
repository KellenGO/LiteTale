import 'package:flutter/widgets.dart';
import 'package:wild/theme/app_fonts.dart';

/// Subtle WeRead-style chapter running header used above scroll content.
/// Non-interactive so taps always pass straight through to the reading canvas.
class WeReadReaderHeader extends StatelessWidget {
  const WeReadReaderHeader({
    super.key,
    required this.title,
    required this.color,
    required this.horizontalPadding,
    required this.topOffset,
    this.rightHorizontalPadding,
    this.backgroundColor,
    this.fontFamily = appFontFamily,
  });

  final String title;
  final Color color;
  final double horizontalPadding;
  final double? rightHorizontalPadding;
  final double topOffset;
  final Color? backgroundColor;
  final String fontFamily;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final header = Padding(
      padding: EdgeInsets.fromLTRB(
        padding.left + horizontalPadding,
        padding.top + topOffset,
        padding.right + (rightHorizontalPadding ?? horizontalPadding),
        6,
      ),
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color.withValues(alpha: 0.48),
          fontFamily: fontFamily,
          fontFamilyFallback: const [appFontFamily],
          fontSize: 11.5,
          height: 1.25,
        ),
      ),
    );
    return IgnorePointer(
      child:
          backgroundColor == null
              ? header
              : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.72, 1],
                    colors: [
                      backgroundColor!,
                      backgroundColor!.withValues(alpha: 0.94),
                      backgroundColor!.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: header,
              ),
    );
  }
}

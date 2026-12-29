import 'dart:async';

import 'package:flutter/material.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/services/reader_viewport_layout.dart';
import 'package:wild/theme/app_fonts.dart';

/// Authentic WeRead iOS footer: time + compact battery glyph on the left,
/// chapter/whole-book progress label on the right.
/// Lives outside rasterized/moving page layers so minute ticks never reflow text.
class WeReadReaderFooter extends StatefulWidget {
  const WeReadReaderFooter({
    super.key,
    required this.pageLabel,
    required this.color,
    this.layout,
    this.horizontalPadding = 22,
    this.rightHorizontalPadding,
    this.bottomPadding,
    this.backgroundColor,
    this.showBatteryAndTime = true,
    this.fontFamily = appFontFamily,
    this.now,
    this.bridge,
  });

  final String pageLabel;
  final Color color;
  final ReaderViewportLayout? layout;
  final double horizontalPadding;
  final double? rightHorizontalPadding;
  final double? bottomPadding;
  final Color? backgroundColor;
  final bool showBatteryAndTime;
  final String fontFamily;
  final DateTime Function()? now;
  final IosDeviceReaderBridge? bridge;

  @override
  State<WeReadReaderFooter> createState() => _WeReadReaderFooterState();
}

class _WeReadReaderFooterState extends State<WeReadReaderFooter>
    with WidgetsBindingObserver {
  Timer? _timer;
  late DateTime _time;
  BatteryStatus? _battery;

  IosDeviceReaderBridge get _bridge =>
      widget.bridge ?? IosDeviceReaderBridge.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  void _refresh() {
    _timer?.cancel();
    _time = (widget.now ?? DateTime.now)();
    if (widget.showBatteryAndTime) {
      unawaited(_refreshBattery());
    }
    final next = DateTime(
      _time.year,
      _time.month,
      _time.day,
      _time.hour,
      _time.minute + 1,
    );
    _timer = Timer(next.difference(_time), () {
      if (mounted) setState(_refresh);
    });
  }

  Future<void> _refreshBattery() async {
    final status = await _bridge.getBatteryStatus();
    if (!mounted) return;
    if (status != _battery) {
      setState(() => _battery = status);
    }
  }

  @override
  void didUpdateWidget(covariant WeReadReaderFooter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.showBatteryAndTime && widget.showBatteryAndTime) {
      unawaited(_refreshBattery());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(_refresh);
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clock =
        '${_time.hour.toString().padLeft(2, '0')}:'
        '${_time.minute.toString().padLeft(2, '0')}';
    final mediaPadding = MediaQuery.paddingOf(context);
    final left =
        widget.layout?.insets.left ??
        (mediaPadding.left + widget.horizontalPadding);
    final right =
        widget.layout?.insets.right ??
        (mediaPadding.right +
            (widget.rightHorizontalPadding ?? widget.horizontalPadding));
    final bottom =
        widget.layout?.footerBottom ??
        widget.bottomPadding ??
        (mediaPadding.bottom + 10);
    final height = widget.layout?.footerHeight ?? 18;
    final muted = widget.color.withValues(alpha: 0.48);

    final content = Padding(
      padding: EdgeInsets.fromLTRB(
        left,
        widget.backgroundColor == null ? 0 : 10,
        right,
        bottom,
      ),
      child: SizedBox(
        height: height,
        child: DefaultTextStyle(
          style: TextStyle(
            color: muted,
            fontFamily: widget.fontFamily,
            fontFamilyFallback: const [appFontFamily],
            fontSize: 11,
            height: 1.2,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              if (widget.showBatteryAndTime) ...[
                Text(clock, key: const ValueKey('reader-clock')),
                if (_battery case final battery?) ...[
                  const SizedBox(width: 6),
                  WeReadBatteryGlyph(
                    level: battery.level,
                    charging: battery.charging,
                    color: muted,
                  ),
                ],
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Text(
                  widget.pageLabel,
                  key: const ValueKey('reader-page-number'),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final bg = widget.backgroundColor;
    return IgnorePointer(
      child:
          bg == null
              ? content
              : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const [0, 0.72, 1],
                    colors: [
                      bg,
                      bg.withValues(alpha: 0.94),
                      bg.withValues(alpha: 0),
                    ],
                  ),
                ),
                child: content,
              ),
    );
  }
}

/// Crisp iOS-style miniature battery indicator matching WeRead's status footer.
class WeReadBatteryGlyph extends StatelessWidget {
  const WeReadBatteryGlyph({
    super.key,
    required this.level,
    required this.charging,
    required this.color,
  });

  final double level;
  final bool charging;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = (level.clamp(0.0, 1.0) * 100).round();
    return Semantics(
      label: charging ? '电量 $pct%，充电中' : '电量 $pct%',
      child: CustomPaint(
        size: const Size(21, 10),
        painter: _BatteryPainter(
          level: level.clamp(0.0, 1.0),
          charging: charging,
          color: color,
        ),
      ),
    );
  }
}

class _BatteryPainter extends CustomPainter {
  const _BatteryPainter({
    required this.level,
    required this.charging,
    required this.color,
  });

  final double level;
  final bool charging;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final bodyWidth = size.width - 2.5;
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, bodyWidth - 1, size.height - 1),
      const Radius.circular(2.4),
    );
    final outline =
        Paint()
          ..color = color.withValues(alpha: (color.a * 0.92).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9;
    canvas.drawRRect(bodyRect, outline);

    final nubRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(bodyWidth + 0.6, size.height * 0.30, 1.6, size.height * 0.40),
      topRight: const Radius.circular(1),
      bottomRight: const Radius.circular(1),
    );
    canvas.drawRRect(
      nubRect,
      Paint()..color = color.withValues(alpha: (color.a * 0.8).clamp(0.0, 1.0)),
    );

    final innerMax = bodyWidth - 4.0;
    final fillWidth = (innerMax * level).clamp(level > 0 ? 1.5 : 0.0, innerMax);
    final fillColor =
        charging
            ? const Color(0xFF34C759)
            : level <= 0.20
            ? const Color(0xFFFF3B30)
            : color;
    if (fillWidth > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(2.0, 2.0, fillWidth, size.height - 4.0),
          const Radius.circular(1.2),
        ),
        Paint()..color = fillColor,
      );
    }

    if (charging) {
      final bolt =
          Path()
            ..moveTo(bodyWidth * 0.56, 1.4)
            ..lineTo(bodyWidth * 0.36, size.height * 0.54)
            ..lineTo(bodyWidth * 0.50, size.height * 0.54)
            ..lineTo(bodyWidth * 0.44, size.height - 1.4)
            ..lineTo(bodyWidth * 0.66, size.height * 0.46)
            ..lineTo(bodyWidth * 0.51, size.height * 0.46)
            ..close();
      canvas.drawPath(
        bolt,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
    }
  }

  @override
  bool shouldRepaint(_BatteryPainter oldDelegate) =>
      oldDelegate.level != level ||
      oldDelegate.charging != charging ||
      oldDelegate.color != color;
}

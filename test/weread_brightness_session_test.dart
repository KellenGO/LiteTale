import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';

void main() {
  for (final exit in [false, true]) {
    test('restore after pending native write (dispose: $exit)', () async {
      final started = Completer<void>();
      final gate = Completer<void>();
      var screen = 0.7;
      final session = WeReadBrightnessSession(bridge: IosDeviceReaderBridge(
        readBrightness: () async => screen,
        writeBrightness: (value) async {
          if (!started.isCompleted) {
            started.complete();
            await gate.future;
          }
          screen = value;
          return true;
        },
      ));
      final apply = session.apply(followSystem: false, brightness: 0.2);
      await started.future;
      final restore = exit ? null : session.restore();
      if (exit) session.dispose();
      gate.complete();
      await apply;
      await restore;
      expect(screen, 0.7);
      if (!exit) session.dispose();
    });
  }

  test(
    'WeReadBrightnessSession captures, overrides, restores on system mode, and restores on dispose',
    () async {
      double screen = 0.65;
      final writes = <double>[];
      final bridge = IosDeviceReaderBridge(
        readBrightness: () async => screen,
        writeBrightness: (value) async {
          screen = value;
          writes.add(value);
          return true;
        },
        readBattery: () async => (level: 0.42, charging: true),
      );
      final session = WeReadBrightnessSession(bridge: bridge);

      await session.apply(followSystem: false, brightness: 0.25);
      expect(session.nativeActive, isTrue);
      expect(screen, closeTo(0.25, 0.001));

      await session.apply(followSystem: false, brightness: 0.80);
      expect(screen, closeTo(0.80, 0.001));

      await session.apply(followSystem: true, brightness: 0.80);
      expect(session.nativeActive, isFalse);
      expect(screen, closeTo(0.65, 0.001));

      // Re-override then dispose -> must restore original 0.65
      await session.apply(followSystem: false, brightness: 0.15);
      expect(screen, closeTo(0.15, 0.001));
      session.dispose();
      expect(screen, closeTo(0.65, 0.001));

      final battery = await bridge.getBatteryStatus();
      expect(battery?.level, closeTo(0.42, 0.001));
      expect(battery?.charging, isTrue);
      expect(writes, [0.25, 0.80, 0.65, 0.15, 0.65]);
    },
  );

  test(
    'WeReadBrightnessSession falls back cleanly when native brightness write fails',
    () async {
      final bridge = IosDeviceReaderBridge(
        readBrightness: () async => null,
        writeBrightness: (_) async => false,
        readBattery: () async => null,
      );
      final session = WeReadBrightnessSession(bridge: bridge);

      await session.apply(followSystem: false, brightness: 0.2);
      expect(session.nativeActive, isFalse);
      expect(await bridge.getBatteryStatus(), isNull);
      session.dispose();
    },
  );

  test(
    'WeReadBrightnessSession cancels an in-flight apply when restore runs',
    () async {
      final readGate = Completer<double?>();
      final writes = <double>[];
      final bridge = IosDeviceReaderBridge(
        readBrightness: () => readGate.future,
        writeBrightness: (value) async {
          writes.add(value);
          return true;
        },
        readBattery: () async => null,
      );
      final session = WeReadBrightnessSession(bridge: bridge);

      final pendingApply = session.apply(followSystem: false, brightness: 0.2);
      await session.restore(resetOriginal: false);
      readGate.complete(0.75);
      await pendingApply;

      expect(session.nativeActive, isFalse);
      expect(writes, isEmpty);
      session.dispose();
    },
  );
}

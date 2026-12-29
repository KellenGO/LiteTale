import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef BatteryStatus = ({double level, bool charging});

/// Bridges iOS screen brightness and battery status over the existing `methods`
/// channel in `AppDelegate.swift`. Gracefully falls back when unavailable.
class IosDeviceReaderBridge {
  IosDeviceReaderBridge({
    Future<double?> Function()? readBrightness,
    Future<bool> Function(double value)? writeBrightness,
    Future<BatteryStatus?> Function()? readBattery,
  }) : _readBrightness = readBrightness ?? _defaultReadBrightness,
       _writeBrightness = writeBrightness ?? _defaultWriteBrightness,
       _readBattery = readBattery ?? _defaultReadBattery;

  static const MethodChannel _channel = MethodChannel('methods');
  static IosDeviceReaderBridge instance = IosDeviceReaderBridge();

  final Future<double?> Function() _readBrightness;
  final Future<bool> Function(double value) _writeBrightness;
  final Future<BatteryStatus?> Function() _readBattery;

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<double?> _defaultReadBrightness() async {
    if (!_supported) return null;
    try {
      final value = await _channel.invokeMethod<double>('getScreenBrightness');
      if (value == null || !value.isFinite || value < 0) return null;
      return value.clamp(0.0, 1.0);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _defaultWriteBrightness(double value) async {
    if (!_supported || !value.isFinite) return false;
    try {
      await _channel.invokeMethod<void>(
        'setScreenBrightness',
        value.clamp(0.0, 1.0),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<BatteryStatus?> _defaultReadBattery() async {
    if (!_supported) return null;
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>(
        'getBatteryStatus',
      );
      if (map == null) return null;
      final level = map['level'];
      final charging = map['charging'];
      if (level is! num || !level.isFinite || level < 0) return null;
      return (
        level: level.toDouble().clamp(0.0, 1.0),
        charging: charging == true,
      );
    } catch (_) {
      return null;
    }
  }

  // A new reader view must wait for the previous view's restore.
  Future<bool>? _pendingWrite;

  Future<double?> getScreenBrightness() async {
    if (_pendingWrite != null) await _pendingWrite;
    return _readBrightness();
  }

  Future<bool> setScreenBrightness(double value) {
    final level = value.isFinite ? value.clamp(0.0, 1.0) : 0.7;
    final previous = _pendingWrite;
    final write = previous == null
        ? _writeBrightness(level)
        : previous.then((_) => _writeBrightness(level));
    _pendingWrite = write;
    return write.whenComplete(() {
      if (identical(_pendingWrite, write)) _pendingWrite = null;
    });
  }

  Future<BatteryStatus?> getBatteryStatus() => _readBattery();
}

/// Manages temporary reader brightness overrides and restores the user's
/// original system brightness on exit, backgrounding, or when returning to
/// system brightness mode.
class WeReadBrightnessSession extends ChangeNotifier {
  WeReadBrightnessSession({IosDeviceReaderBridge? bridge})
    : _bridge = bridge ?? IosDeviceReaderBridge.instance;

  final IosDeviceReaderBridge _bridge;
  double? _originalBrightness;
  Future<double?>? _capture;
  Future<bool>? _writing;
  bool _nativeActive = false;
  bool _disposed = false;
  int _generation = 0;

  bool get nativeActive => _nativeActive;

  Future<void> apply({
    required bool followSystem,
    required double brightness,
  }) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (followSystem) {
      await restore();
      return;
    }
    final current = await (_capture ??= _bridge.getScreenBrightness());
    if (current == null) {
      _capture = null;
      return;
    }
    if (_disposed || generation != _generation) return;
    _originalBrightness = current;
    if (_writing != null) await _writing;
    if (_disposed || generation != _generation) return;
    final write = _bridge.setScreenBrightness(brightness.clamp(0.05, 1.0));
    _writing = write;
    final ok = await write;
    if (identical(_writing, write)) _writing = null;
    if (_disposed || generation != _generation) return;
    if (_nativeActive != ok) {
      _nativeActive = ok;
      notifyListeners();
    }
  }

  Future<void> restore({bool resetOriginal = true}) async {
    _generation++;
    final original = _originalBrightness;
    final wasActive = _nativeActive;
    _nativeActive = false;
    if (resetOriginal) {
      _originalBrightness = null;
      _capture = null;
    }
    final pending = _writing;
    if ((wasActive || pending != null) && original != null) {
      await _bridge.setScreenBrightness(original);
    }
    if (wasActive && !_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    restore();
    super.dispose();
  }
}

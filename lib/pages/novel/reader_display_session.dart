import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/screen_keep_on.dart';
import 'package:wild/cubits/screen_up_on_reading_property.dart'
    show currentScreenUpOnReading;
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/services/ios_device_reader_bridge.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';

import 'theme_cubit.dart';

/// Owns device settings for one mounted reader, regardless of page layout.
class ReaderDisplaySession {
  ReaderDisplaySession(BuildContext context)
    : _settings =
          useWeReadIosReader(context) ? weReadSettingsCubitOf(context) : null,
      _theme = context.read<ThemeCubit?>() {
    final settings = _settings;
    setKeepScreenUpOnReading(
      this,
      settings?.state.keepScreenOn ?? currentScreenUpOnReading,
    );
    if (settings == null) return;
    var previous = settings.state;
    _subscription = settings.stream.listen((next) {
      if (previous.keepScreenOn != next.keepScreenOn) {
        setKeepScreenUpOnReading(this, next.keepScreenOn);
      }
      if (previous.brightness != next.brightness ||
          previous.followSystemBrightness != next.followSystemBrightness) {
        _applyBrightness();
      }
      previous = next;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyBrightness());
  }

  final WeReadReaderSettingsCubit? _settings;
  final ThemeCubit? _theme;
  final brightness = WeReadBrightnessSession();
  StreamSubscription<WeReadReaderSettings>? _subscription;
  bool _active = true;

  void _applyBrightness() {
    final settings = _settings?.state;
    if (!_active || settings == null) return;
    unawaited(
      brightness.apply(
        followSystem: settings.followSystemBrightness,
        brightness: settings.brightness,
      ),
    );
  }

  void onLifecycle(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) {
      _applyBrightness();
    } else {
      unawaited(brightness.restore());
    }
  }

  void update(WeReadReaderSettings Function(WeReadReaderSettings) change) {
    unawaited(_settings?.update(change));
  }

  Future<void> applyTheme(WeReadPaperTheme preset) async {
    final theme = _theme;
    if (theme == null) return;
    await theme.setThemeMode(
      preset.dark ? ReaderThemeMode.dark : ReaderThemeMode.light,
    );
    await theme.updatePaperColors(
      dark: preset.dark,
      background: preset.paper,
      text: preset.ink,
    );
    update(
      (current) =>
          preset.dark
              ? current.copyWith(lastDarkPaperId: preset.id)
              : current.copyWith(lastLightPaperId: preset.id),
    );
  }

  void dispose() {
    _active = false;
    unawaited(_subscription?.cancel());
    brightness.dispose();
    setKeepScreenUpOnReading(this, false);
  }
}

String? weReadTimeText(BuildContext context, String aid) {
  final stats = context.read<ReadingStatisticsCubit?>();
  if (stats == null) return null;
  final seconds = stats.state.events.fold<int>(
    0,
    (sum, event) =>
        event.bookId == aid && event.kind == ReadingStatisticsEventKind.duration
            ? sum + event.seconds
            : sum,
  );
  return formatWeReadBookReadingTime(seconds);
}

WeReadBookReadingStats weReadBookStats(BuildContext context, String aid) {
  final stats = context.read<ReadingStatisticsCubit?>();
  if (stats == null) return const WeReadBookReadingStats.empty();
  return computeWeReadBookStats(stats.state.events, aid);
}

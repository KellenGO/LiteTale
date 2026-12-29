import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/src/rust/api/database.dart';

enum WeReadProgressDisplay {
  chapterAndBook('本章与全书'),
  bookPercentOnly('仅全书进度'),
  chapterPagesOnly('仅本章页码');

  const WeReadProgressDisplay(this.label);
  final String label;

  WeReadProgressDisplay get next =>
      values[(index + 1) % values.length];
}

const Set<String> _validReaderFontPresets = {'default', 'system', 'custom'};

@immutable
class WeReadReaderSettings {
  const WeReadReaderSettings({
    this.followSystemBrightness = true,
    this.brightness = 0.7,
    this.eyeCareMode = false,
    this.eyeCareStrength = 0.14,
    this.leftTapNextPage = false,
    this.showHeader = true,
    this.showBatteryAndTime = true,
    this.progressDisplay = WeReadProgressDisplay.chapterAndBook,
    this.autoPageTurnSeconds = 8.0,
    this.keepScreenOn = true,
    this.pullDownBookmark = true,
    this.lastLightPaperId = 'white',
    this.lastDarkPaperId = 'dark',
    this.readerFontPreset = 'default',
    this.recentSearchQueries = const [],
  });

  final bool followSystemBrightness;
  final double brightness;
  final bool eyeCareMode;
  final double eyeCareStrength;
  final bool leftTapNextPage;
  final bool showHeader;
  final bool showBatteryAndTime;
  final WeReadProgressDisplay progressDisplay;
  final double autoPageTurnSeconds;
  final bool keepScreenOn;
  final bool pullDownBookmark;
  final String lastLightPaperId;
  final String lastDarkPaperId;
  final String readerFontPreset;
  final List<String> recentSearchQueries;

  static const int maxRecentQueries = 8;
  static const int maxQueryLength = 40;

  static List<String> normalizeRecentQueries(Iterable<String> raw) {
    final result = <String>[];
    final seen = <String>{};
    for (final entry in raw) {
      var trimmed = entry.trim();
      if (trimmed.isEmpty) continue;
      if (trimmed.length > maxQueryLength) {
        trimmed = trimmed.substring(0, maxQueryLength);
      }
      final key = trimmed.toLowerCase();
      if (seen.add(key)) {
        result.add(trimmed);
        if (result.length >= maxRecentQueries) break;
      }
    }
    return List.unmodifiable(result);
  }

  WeReadReaderSettings withSearchQuery(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return this;
    return copyWith(
      recentSearchQueries: normalizeRecentQueries([
        trimmed,
        ...recentSearchQueries,
      ]),
    );
  }

  WeReadReaderSettings clearSearchQueries() =>
      recentSearchQueries.isEmpty
          ? this
          : copyWith(recentSearchQueries: const []);

  static double clampBrightness(double value) =>
      value.isFinite ? value.clamp(0.05, 1.0) : 0.7;

  static double clampEyeCareStrength(double value) =>
      value.isFinite ? value.clamp(0.05, 0.35) : 0.14;

  static double clampAutoPageTurnSeconds(double value) =>
      value.isFinite ? value.clamp(3.0, 30.0) : 8.0;

  Map<String, Object> toJson() => {
    'version': 1,
    'followSystemBrightness': followSystemBrightness,
    'brightness': clampBrightness(brightness),
    'eyeCareMode': eyeCareMode,
    'eyeCareStrength': clampEyeCareStrength(eyeCareStrength),
    'leftTapNextPage': leftTapNextPage,
    'showHeader': showHeader,
    'showBatteryAndTime': showBatteryAndTime,
    'progressDisplay': progressDisplay.name,
    'autoPageTurnSeconds': clampAutoPageTurnSeconds(autoPageTurnSeconds),
    'keepScreenOn': keepScreenOn,
    'pullDownBookmark': pullDownBookmark,
    'lastLightPaperId': lastLightPaperId,
    'lastDarkPaperId': lastDarkPaperId,
    'readerFontPreset':
        _validReaderFontPresets.contains(readerFontPreset)
            ? readerFontPreset
            : 'default',
    'recentSearchQueries': recentSearchQueries,
  };

  factory WeReadReaderSettings.fromJson(Map<String, dynamic> value) {
    if (value['version'] != 1) {
      throw const FormatException('WeRead reader settings version unsupported');
    }
    const defaults = WeReadReaderSettings();
    bool flag(String key, bool fallback) {
      final raw = value[key];
      if (raw == null) return fallback;
      if (raw is! bool) throw FormatException('Invalid bool for $key');
      return raw;
    }

    double number(
      String key,
      double fallback,
      double Function(double) clamp,
    ) {
      final raw = value[key];
      if (raw == null) return fallback;
      if (raw is! num) throw FormatException('Invalid number for $key');
      return clamp(raw.toDouble());
    }

    String text(String key, String fallback) {
      final raw = value[key];
      if (raw == null) return fallback;
      if (raw is! String || raw.isEmpty) {
        throw FormatException('Invalid string for $key');
      }
      return raw;
    }

    final displayRaw = value['progressDisplay'];
    final progressDisplay =
        displayRaw is String
            ? (WeReadProgressDisplay.values.asNameMap()[displayRaw] ??
                defaults.progressDisplay)
            : defaults.progressDisplay;

    final presetRaw = text('readerFontPreset', defaults.readerFontPreset);
    final recentRaw = value['recentSearchQueries'];
    final recentQueries =
        recentRaw is List
            ? normalizeRecentQueries(recentRaw.whereType<String>())
            : const <String>[];
    return WeReadReaderSettings(
      followSystemBrightness: flag(
        'followSystemBrightness',
        defaults.followSystemBrightness,
      ),
      brightness: number('brightness', defaults.brightness, clampBrightness),
      eyeCareMode: flag('eyeCareMode', defaults.eyeCareMode),
      eyeCareStrength: number(
        'eyeCareStrength',
        defaults.eyeCareStrength,
        clampEyeCareStrength,
      ),
      leftTapNextPage: flag('leftTapNextPage', defaults.leftTapNextPage),
      showHeader: flag('showHeader', defaults.showHeader),
      showBatteryAndTime: flag(
        'showBatteryAndTime',
        defaults.showBatteryAndTime,
      ),
      progressDisplay: progressDisplay,
      autoPageTurnSeconds: number(
        'autoPageTurnSeconds',
        defaults.autoPageTurnSeconds,
        clampAutoPageTurnSeconds,
      ),
      keepScreenOn: flag('keepScreenOn', defaults.keepScreenOn),
      pullDownBookmark: flag('pullDownBookmark', defaults.pullDownBookmark),
      lastLightPaperId: text('lastLightPaperId', defaults.lastLightPaperId),
      lastDarkPaperId: text('lastDarkPaperId', defaults.lastDarkPaperId),
      readerFontPreset:
          _validReaderFontPresets.contains(presetRaw) ? presetRaw : 'default',
      recentSearchQueries: recentQueries,
    );
  }

  WeReadReaderSettings copyWith({
    bool? followSystemBrightness,
    double? brightness,
    bool? eyeCareMode,
    double? eyeCareStrength,
    bool? leftTapNextPage,
    bool? showHeader,
    bool? showBatteryAndTime,
    WeReadProgressDisplay? progressDisplay,
    double? autoPageTurnSeconds,
    bool? keepScreenOn,
    bool? pullDownBookmark,
    String? lastLightPaperId,
    String? lastDarkPaperId,
    String? readerFontPreset,
    List<String>? recentSearchQueries,
  }) => WeReadReaderSettings(
    followSystemBrightness:
        followSystemBrightness ?? this.followSystemBrightness,
    brightness:
        brightness == null ? this.brightness : clampBrightness(brightness),
    eyeCareMode: eyeCareMode ?? this.eyeCareMode,
    eyeCareStrength:
        eyeCareStrength == null
            ? this.eyeCareStrength
            : clampEyeCareStrength(eyeCareStrength),
    leftTapNextPage: leftTapNextPage ?? this.leftTapNextPage,
    showHeader: showHeader ?? this.showHeader,
    showBatteryAndTime: showBatteryAndTime ?? this.showBatteryAndTime,
    progressDisplay: progressDisplay ?? this.progressDisplay,
    autoPageTurnSeconds:
        autoPageTurnSeconds == null
            ? this.autoPageTurnSeconds
            : clampAutoPageTurnSeconds(autoPageTurnSeconds),
    keepScreenOn: keepScreenOn ?? this.keepScreenOn,
    pullDownBookmark: pullDownBookmark ?? this.pullDownBookmark,
    lastLightPaperId: lastLightPaperId ?? this.lastLightPaperId,
    lastDarkPaperId: lastDarkPaperId ?? this.lastDarkPaperId,
    readerFontPreset:
        readerFontPreset == null
            ? this.readerFontPreset
            : (_validReaderFontPresets.contains(readerFontPreset)
                ? readerFontPreset
                : 'default'),
    recentSearchQueries:
        recentSearchQueries == null
            ? this.recentSearchQueries
            : normalizeRecentQueries(recentSearchQueries),
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is WeReadReaderSettings &&
        other.followSystemBrightness == followSystemBrightness &&
        other.brightness == brightness &&
        other.eyeCareMode == eyeCareMode &&
        other.eyeCareStrength == eyeCareStrength &&
        other.leftTapNextPage == leftTapNextPage &&
        other.showHeader == showHeader &&
        other.showBatteryAndTime == showBatteryAndTime &&
        other.progressDisplay == progressDisplay &&
        other.autoPageTurnSeconds == autoPageTurnSeconds &&
        other.keepScreenOn == keepScreenOn &&
        other.pullDownBookmark == pullDownBookmark &&
        other.lastLightPaperId == lastLightPaperId &&
        other.lastDarkPaperId == lastDarkPaperId &&
        other.readerFontPreset == readerFontPreset &&
        listEquals(other.recentSearchQueries, recentSearchQueries);
  }

  @override
  int get hashCode => Object.hash(
    followSystemBrightness,
    brightness,
    eyeCareMode,
    eyeCareStrength,
    leftTapNextPage,
    showHeader,
    showBatteryAndTime,
    progressDisplay,
    autoPageTurnSeconds,
    keepScreenOn,
    pullDownBookmark,
    lastLightPaperId,
    lastDarkPaperId,
    readerFontPreset,
    Object.hashAll(recentSearchQueries),
  );
}

WeReadReaderSettings weReadSettingsOf(
  BuildContext context, {
  bool listen = true,
}) {
  try {
    return BlocProvider.of<WeReadReaderSettingsCubit>(
      context,
      listen: listen,
    ).state;
  } catch (_) {
    return const WeReadReaderSettings();
  }
}

WeReadReaderSettingsCubit? weReadSettingsCubitOf(BuildContext context) {
  try {
    return BlocProvider.of<WeReadReaderSettingsCubit>(context, listen: false);
  } catch (_) {
    return null;
  }
}

class WeReadReaderSettingsCubit extends Cubit<WeReadReaderSettings> {
  WeReadReaderSettingsCubit({
    Future<String> Function()? read,
    Future<void> Function(String)? write,
  }) : _read = read ?? (() => loadProperty(key: propertyKey)),
       _write = write ?? ((v) => saveProperty(key: propertyKey, value: v)),
       super(const WeReadReaderSettings());

  static const propertyKey = 'litetale.weread_reader_v1';
  final Future<String> Function() _read;
  final Future<void> Function(String) _write;
  Future<void> _pending = Future<void>.value();
  int _revision = 0;

  Future<void> initialize() async {
    final revision = _revision;
    var value = const WeReadReaderSettings();
    try {
      final raw = await _read();
      if (raw.isNotEmpty) {
        value = WeReadReaderSettings.fromJson(
          Map<String, dynamic>.from(jsonDecode(raw) as Map),
        );
      }
    } catch (_) {
      // Corrupt optional preference must never block app startup.
    }
    if (!isClosed && revision == _revision) {
      emit(value);
    }
  }

  Future<void> update(
    WeReadReaderSettings Function(WeReadReaderSettings current) change,
  ) {
    if (isClosed) return Future<void>.value();
    _revision++;
    final next = change(state);
    emit(next);
    final queued = _pending.then((_) async {
      if (isClosed) return;
      try {
        await _write(jsonEncode(next.toJson()));
      } catch (_) {
        // Retain in-memory choice if storage write temporarily fails.
      }
    });
    _pending = queued.catchError((Object _) {});
    return queued;
  }
}

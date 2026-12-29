import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/settings/reading_statistics.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/theme/reader_paper_presets.dart' show wcagContrastRatio;
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';

void main() {
  group('WeReadPaperTheme & WeReadChromePalette', () {
    test('all 7 WeRead paper presets have strong readability contrast', () {
      expect(wereadPaperThemes.length, 7);
      for (final preset in wereadPaperThemes) {
        final ratio = wcagContrastRatio(preset.paper, preset.ink);
        expect(
          ratio,
          greaterThanOrEqualTo(6.0),
          reason: '${preset.id} contrast ratio was $ratio',
        );
      }
    });

    test('resolve returns exact preset tokens when matching', () {
      final warm = findWeReadPaperThemeById('warm')!;
      final palette = WeReadChromePalette.resolve(
        paperColor: warm.paper,
        textColor: warm.ink,
        isDark: false,
      );
      expect(palette.matchedThemeId, 'warm');
      expect(palette.chromeBg, warm.chromeBg);
      expect(palette.accent, weReadLightAccent);
    });

    test('resolve derives harmonized chrome for custom paper colors', () {
      final palette = WeReadChromePalette.resolve(
        paperColor: const Color(0xFFE8E0D5),
        textColor: const Color(0xFF2B241D),
        isDark: false,
      );
      expect(palette.matchedThemeId, isNull);
      expect(palette.isDark, isFalse);
      expect(palette.accent, weReadLightAccent);
      expect(palette.chromeBg.a, 1.0);
    });

    test('resolveWeReadPaperPreset falls back safely on mismatch', () {
      expect(resolveWeReadPaperPreset(id: 'warm', dark: true).id, 'dark');
      expect(resolveWeReadPaperPreset(id: 'oled', dark: false).id, 'white');
      expect(resolveWeReadPaperPreset(id: 'unknown', dark: true).id, 'dark');
    });
  });

  group('WeReadReaderSettingsCubit', () {
    test('persists updates and reloads cleanly', () async {
      String stored = '';
      final cubit = WeReadReaderSettingsCubit(
        read: () async => stored,
        write: (value) async => stored = value,
      );

      await cubit.update(
        (c) => c.copyWith(
          followSystemBrightness: false,
          brightness: 0.35,
          eyeCareMode: true,
          leftTapNextPage: true,
          progressDisplay: WeReadProgressDisplay.bookPercentOnly,
          autoPageTurnSeconds: 12,
          readerFontPreset: 'system',
        ),
      );
      expect(stored, isNotEmpty);
      expect(stored, isNot(contains('PaperId')));
      // Previous versions also stored two unused preset names.
      stored = stored.replaceFirst(
        '{',
        '{"lastLightPaperId":"warm","lastDarkPaperId":"oled",',
      );

      final reloaded = WeReadReaderSettingsCubit(
        read: () async => stored,
        write: (_) async {},
      );
      await reloaded.initialize();
      expect(reloaded.state.followSystemBrightness, isFalse);
      expect(reloaded.state.brightness, closeTo(0.35, 0.001));
      expect(reloaded.state.eyeCareMode, isTrue);
      expect(reloaded.state.leftTapNextPage, isTrue);
      expect(
        reloaded.state.progressDisplay,
        WeReadProgressDisplay.bookPercentOnly,
      );
      expect(reloaded.state.autoPageTurnSeconds, 12);
      expect(reloaded.state.readerFontPreset, 'system');

      await cubit.close();
      await reloaded.close();
    });

    test('clamps invalid numeric values and survives corrupt storage', () async {
      final cubit = WeReadReaderSettingsCubit(
        read: () async => '{corrupt json',
        write: (_) async {},
      );
      await cubit.initialize();
      expect(cubit.state.followSystemBrightness, isTrue);
      expect(cubit.state.brightness, closeTo(0.7, 0.001));

      await cubit.update(
        (c) => c.copyWith(
          brightness: -2,
          eyeCareStrength: 9,
          autoPageTurnSeconds: 999,
          readerFontPreset: 'bogus',
        ),
      );
      expect(cubit.state.brightness, 0.05);
      expect(cubit.state.eyeCareStrength, 0.35);
      expect(cubit.state.autoPageTurnSeconds, 30.0);
      expect(cubit.state.readerFontPreset, 'default');
      await cubit.close();
    });
  });

  group('WeReadBookProgress', () {
    final volumes = [
      Volume(
        id: 'v1',
        title: '第一卷',
        chapters: [
          Chapter(title: '第一章', url: '', cid: 'c1', aid: 'a1'),
          Chapter(title: '第二章', url: '', cid: 'c2', aid: 'a1'),
        ],
      ),
      Volume(
        id: 'v2',
        title: '第二卷',
        chapters: [
          Chapter(title: '第三章', url: '', cid: 'c3', aid: 'a1'),
          Chapter(title: '第四章', url: '', cid: 'c4', aid: 'a1'),
        ],
      ),
    ];

    test('calculates multi-volume fraction and navigation correctly', () {
      final progress = WeReadBookProgress(
        volumes: volumes,
        currentAid: 'a1',
        currentCid: 'c2',
        chapterFraction: 0.5,
      );
      expect(progress.totalChapters, 4);
      expect(progress.chapterIndex, 1);
      expect(progress.bookFraction, closeTo(1.5 / 4, 0.0001));
      final preview = progress.atFraction(0.75);
      expect(preview.chapters, same(progress.chapters));
      expect(preview.currentChapter?.cid, 'c2');
      expect(preview.bookPercentText, '43.8%');
      expect(preview.atFraction(double.nan).chapterFraction, 0);
      expect(progress.percentAt(0), '25.0%');
      expect(progress.percentAt(0.75), '43.8%');
      expect(progress.percentAt(1), '50.0%');
      expect(progress.bookPercentText, '37.5%');
      expect(progress.previousChapter?.cid, 'c1');
      expect(progress.nextChapter?.cid, 'c3');
      expect(
        progress.formatFooterLabel(
          chapterPageText: '本章 2/4',
          mode: WeReadProgressDisplay.chapterAndBook,
        ),
        '本章 2/4 · 37.5%',
      );
      expect(
        progress.formatFooterLabel(
          chapterPageText: '本章 2/4',
          mode: WeReadProgressDisplay.bookPercentOnly,
        ),
        '37.5%',
      );
      expect(
        progress.formatFooterLabel(
          chapterPageText: '本章 2/4',
          mode: WeReadProgressDisplay.chapterPagesOnly,
        ),
        '本章 2/4',
      );
    });

    test('handles single-chapter edge cases gracefully', () {
      final single = [
        Volume(
          id: 'v1',
          title: '目录',
          chapters: [Chapter(title: '序', url: '', cid: 'only', aid: 'a1')],
        ),
      ];
      final progress = WeReadBookProgress(
        volumes: single,
        currentAid: 'a1',
        currentCid: 'only',
        chapterFraction: 1.0,
      );
      expect(progress.hasPrevious, isFalse);
      expect(progress.hasNext, isFalse);
      expect(progress.bookFraction, 1.0);
      expect(progress.bookPercentText, '100.0%');
    });

    test('formatWeReadBookReadingTime formats durations cleanly', () {
      expect(formatWeReadBookReadingTime(0), isNull);
      expect(formatWeReadBookReadingTime(59), isNull);
      expect(formatWeReadBookReadingTime(60), '已读 1 分钟');
      expect(formatWeReadBookReadingTime(900), '已读 15 分钟');
      expect(formatWeReadBookReadingTime(3600), '已读 1 小时');
      expect(formatWeReadBookReadingTime(4320), '已读 1 小时 12 分');
    });

    test('recentSearchQueries normalizes, deduplicates, caps to 8, and round-trips JSON backward-compatibly', () {
      const defaults = WeReadReaderSettings();
      expect(defaults.recentSearchQueries, isEmpty);

      // Missing recentSearchQueries in legacy JSON defaults to empty list
      final legacy = WeReadReaderSettings.fromJson({
        'version': 1,
        'brightness': 0.8,
      });
      expect(legacy.recentSearchQueries, isEmpty);

      // Deduplicates case-insensitively in MRU order and caps at 8
      var s = defaults;
      for (final q in [
        '  ',
        'alpha',
        'beta',
        'gamma',
        'delta',
        'epsilon',
        'zeta',
        'eta',
        'theta',
        'iota',
        'ALPHA',
      ]) {
        s = s.withSearchQuery(q);
      }
      expect(s.recentSearchQueries.length, 8);
      expect(s.recentSearchQueries.first, 'ALPHA');
      expect(s.recentSearchQueries, isNot(contains('alpha')));
      expect(s.recentSearchQueries, isNot(contains('beta')));

      // Long query is capped to 40 chars
      final overlong = 'x' * 60;
      s = s.withSearchQuery(overlong);
      expect(s.recentSearchQueries.first.length, 40);

      // JSON round-trip and equality
      final decoded = WeReadReaderSettings.fromJson(s.toJson());
      expect(decoded, equals(s));
      expect(decoded.hashCode, equals(s.hashCode));
      expect(decoded.recentSearchQueries, equals(s.recentSearchQueries));

      // Clear resets to empty
      expect(s.clearSearchQueries().recentSearchQueries, isEmpty);
    });

    test('resolveWeReadReaderFontFamily honors explicit presets over custom font', () {
      expect(
        resolveWeReadReaderFontFamily(
          preset: 'default',
          fallbackFamily: 'CustomUserFont',
        ),
        appFontFamily,
      );
      expect(
        resolveWeReadReaderFontFamily(
          preset: 'system',
          fallbackFamily: 'CustomUserFont',
          isApplePlatform: true,
        ),
        'PingFang SC',
      );
      expect(
        resolveWeReadReaderFontFamily(
          preset: 'system',
          fallbackFamily: 'CustomUserFont',
          isApplePlatform: false,
        ),
        'sans-serif',
      );
      expect(
        resolveWeReadReaderFontFamily(
          preset: 'custom',
          fallbackFamily: 'CustomUserFont',
        ),
        'CustomUserFont',
      );
      expect(
        resolveWeReadReaderFontFamily(
          preset: null,
          fallbackFamily: 'CustomUserFont',
        ),
        'CustomUserFont',
      );
      expect(
        resolveWeReadReaderFontFamily(
          preset: 'system',
          fallbackFamily: 'CustomUserFont',
          chapterFont: 'BookEmbeddedFont',
          isApplePlatform: true,
        ),
        'BookEmbeddedFont',
      );
    });

    test('bookReadStates validates values, round-trips JSON, and supports equality', () {
      const defaults = WeReadReaderSettings();
      expect(defaults.bookReadStates, isEmpty);

      final updated = defaults
          .withBookReadState('b1', 'reading')
          .withBookReadState('b2', 'finished')
          .withBookReadState('b3', 'invalid-ignored');
      expect(updated.bookReadStates, {'b1': 'reading', 'b2': 'finished'});

      final decoded = WeReadReaderSettings.fromJson(updated.toJson());
      expect(decoded, equals(updated));
      expect(decoded.hashCode, equals(updated.hashCode));
      expect(decoded.bookReadStates['b2'], 'finished');

      final legacy = WeReadReaderSettings.fromJson({'version': 1});
      expect(legacy.bookReadStates, isEmpty);
    });

    test('computeWeReadBookStats and estimateRemainingTimeText aggregate offline records', () {
      final events = [
        ReadingStatisticsEvent(
          id: 'e1',
          sessionId: 's1',
          kind: ReadingStatisticsEventKind.duration,
          bookId: 'b1',
          title: '雪国',
          occurredAt: DateTime(2026, 11, 20, 22, 0),
          seconds: 1800,
          source: 'wenku8',
        ),
        ReadingStatisticsEvent(
          id: 'e2',
          sessionId: 's2',
          kind: ReadingStatisticsEventKind.duration,
          bookId: 'b1',
          title: '雪国',
          occurredAt: DateTime(2026, 12, 10, 21, 0),
          seconds: 3600,
          source: 'wenku8',
        ),
        ReadingStatisticsEvent(
          id: 'e3',
          sessionId: 's3',
          kind: ReadingStatisticsEventKind.duration,
          bookId: 'b2',
          title: '古都',
          occurredAt: DateTime(2026, 12, 10, 21, 0),
          seconds: 9999,
          source: 'wenku8',
        ),
      ];
      final stats = computeWeReadBookStats(events, 'b1');
      expect(stats.totalSeconds, 5400);
      expect(stats.readingDays, 2);
      expect(stats.longestDaySeconds, 3600);
      expect(stats.monthlySeconds.length, 2);
      expect(stats.monthlySeconds.first.month, 12);
      expect(stats.monthlySeconds.first.seconds, 3600);
      expect(stats.compactDuration, '1 小时 30 分钟');
      expect(stats.shortDuration, '1时30分');

      expect(
        estimateRemainingTimeText(bookFraction: 0.01, totalSeconds: 3600),
        isNull,
      );
      expect(
        estimateRemainingTimeText(bookFraction: 0.5, totalSeconds: 60),
        isNull,
      );
      expect(
        estimateRemainingTimeText(bookFraction: 0.5, totalSeconds: 1800),
        '约30分钟后读完',
      );
      expect(
        estimateRemainingTimeText(bookFraction: 0.25, totalSeconds: 3600),
        '约3小时后读完',
      );
    });
  });
}

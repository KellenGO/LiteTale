import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/app_accent_cubit.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/volume_control_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/novel/bottom_bar_height_cubit.dart';
import 'package:wild/pages/novel/font_size_cubit.dart';
import 'package:wild/pages/novel/font_weight_cubit.dart';
import 'package:wild/pages/novel/left_padding_cubit.dart';
import 'package:wild/pages/novel/line_height_cubit.dart';
import 'package:wild/pages/novel/paragraph_spacing_cubit.dart';
import 'package:wild/pages/novel/reader_type_cubit.dart';
import 'package:wild/pages/novel/right_padding_cubit.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/pages/novel/top_bar_height_cubit.dart';
import 'package:wild/settings/reader_settings_page.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/settings/theme_paper_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/theme/reader_paper_presets.dart';
import 'package:wild/widgets/reader_settings_binding.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'native typography form applies presets and refreshes preview slider values',
    (tester) async {
      final writes = <String, String>{};
      final harness = _TestHarness(
        write: ({required key, required value}) async => writes[key] = value,
      );
      addTearDown(harness.close);
      await tester.pumpWidget(
        harness.app(platform: TargetPlatform.iOS, child: const SizedBox.shrink(key: ValueKey('root'))),
      );
      final context = tester.element(find.byKey(const ValueKey('root')));
      var layouts = 0;
      final binding = ReaderSettingsBinding(
        context,
        section: ReaderSettingsSection.typography,
        onLayoutChanged: () async { layouts++; },
      );
      List<Map> rows(Map config) => (config['sections'] as List)
          .cast<Map>()
          .expand((s) => s['rows'] as List)
          .cast<Map>()
          .toList();
      final preview = rows(binding.snapshot()).first;
      expect(preview['kind'], 'typography');
      expect(preview['samples'], hasLength(2));
      expect(preview['paper'], harness.theme.state.lightBackgroundColor.toARGB32());
      expect(preview['ink'], harness.theme.state.lightTextColor.toARGB32());
      expect((preview['presets'] as List).map((p) => p['label']),
          ['紧凑', '标准', '宽松', '大字']);
      expect(rows(ReaderSettingsBinding(context).snapshot())
          .any((r) => r['kind'] == 'typography'), isFalse);

      Future<Map<String, Object?>> select(String id) =>
          binding.change({'id': 'typographyPreset', 'value': id});
      expect(await select('invalid'), isEmpty);
      expect(writes, isEmpty);
      for (final preset in readerTypographyPresets) {
        final response = await select(preset.id);
        final refreshed = rows(response['configuration'] as Map);
        final selected = (refreshed.first['presets'] as List)
            .singleWhere((p) => p['selected'] == true);
        expect(selected['id'], preset.id);
        final values = {for (final row in refreshed) row['id']: row['value']};
        expect(values['size'], preset.fontSize);
        expect(values['line'], preset.lineHeight);
        expect(values['spacing'], preset.paragraphSpacing);
        expect(double.parse(writes['font_size']!), preset.fontSize);
        expect(double.parse(writes['line_height']!), preset.lineHeight);
        expect(double.parse(writes['paragraph_spacing']!), preset.paragraphSpacing);
      }
      expect(layouts, 4);
      final manual = await binding.change({'id': 'size', 'value': 21.0});
      final changed = rows(manual['configuration'] as Map);
      expect((changed.first['presets'] as List).any((p) => p['selected'] == true), isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final dark in [false, true]) {
    test('paper pair writes once and preserves state on failure (dark=$dark)', () async {
      final writes = <String>[];
      final theme = ThemeCubit(write: ({required key, required value}) async {
        writes.add('$key=$value');
        throw StateError('storage full');
      });
      addTearDown(theme.close);
      final before = theme.state;
      await expectLater(
        theme.updatePaperColors(
          dark: dark,
          background: Colors.white,
          text: Colors.black,
        ),
        throwsStateError,
      );
      expect(theme.state, same(before));
      expect(writes, [
        'reader_${dark ? 'dark' : 'light'}_paper_pair=[4294967295,4278190080]',
      ]);
    });
  }

  group('wcagContrastRatio & curated presets', () {
    test('computes accurate contrast ratios and all presets meet AAA', () {
      expect(wcagContrastRatio(Colors.white, Colors.black), closeTo(21.0, 0.1));
      expect(wcagContrastRatio(Colors.white, Colors.white), closeTo(1.0, 0.01));
      expect(
        wcagContrastRatio(const Color(0xFFCCCCCC), const Color(0xFFEEEEEE)),
        lessThan(4.5),
      );
      for (final preset in [...lightPaperPresets, ...darkPaperPresets]) {
        expect(
          wcagContrastRatio(preset.background, preset.text),
          greaterThanOrEqualTo(7.0),
          reason: 'Preset ${preset.id} should meet WCAG AAA contrast',
        );
      }
    });
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform ThemePaperPage presets switch atomically, show low-contrast warning, and reset',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final saved = <String, String>{};
        final harness = _TestHarness(
          read: ({required key}) async => saved[key] ?? '',
          write: ({required key, required value}) async => saved[key] = value,
        );
        addTearDown(harness.close);
        await harness.preferences.initialize();

        await tester.pumpWidget(
          harness.app(platform: platform, child: const ThemePaperPage()),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('paper-preset-pure_white')), findsOneWidget);
        expect(find.byKey(const ValueKey('paper-preset-warm_paper')), findsOneWidget);
        expect(find.byKey(const ValueKey('paper-contrast-warning')), findsNothing);
        expect(find.byKey(const ValueKey('paper-preset-reset')), findsNothing);

        await tester.ensureVisible(
          find.byKey(const ValueKey('paper-preset-warm_paper')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('paper-preset-warm_paper')));
        await tester.pumpAndSettle();
        final warm = lightPaperPresets.firstWhere((p) => p.id == 'warm_paper');
        expect(harness.theme.state.lightBackgroundColor, warm.background);
        expect(harness.theme.state.lightTextColor, warm.text);
        expect(find.byKey(const ValueKey('paper-preset-reset')), findsOneWidget);

        // Low-contrast custom paper pair surfaces the quiet warning pill.
        await harness.theme.updatePaperColors(
          dark: false,
          background: const Color(0xFFEEEEEE),
          text: const Color(0xFFCCCCCC),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('paper-contrast-warning')), findsOneWidget);

        // Reset restores pure white and hides the warning pill.
        await tester.ensureVisible(
          find.byKey(const ValueKey('paper-preset-reset')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('paper-preset-reset')));
        await tester.pumpAndSettle();
        expect(harness.theme.state.lightBackgroundColor, Colors.white);
        expect(harness.theme.state.lightTextColor, Colors.black87);
        expect(find.byKey(const ValueKey('paper-contrast-warning')), findsNothing);

        // Switch to dark paper and apply night ink preset.
        await tester.ensureVisible(find.text('深色纸张'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('深色纸张'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('paper-preset-night_ink')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('paper-preset-night_ink')));
        await tester.pumpAndSettle();
        final nightInk = darkPaperPresets.firstWhere((p) => p.id == 'night_ink');
        expect(harness.theme.state.darkBackgroundColor, nightInk.background);
        expect(harness.theme.state.darkTextColor, nightInk.text);

        // Narrow viewport + large textScale + disableAnimations has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          harness.app(
            platform: platform,
            textScale: 1.6,
            disableAnimations: true,
            child: const ThemePaperPage(),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform Typography section renders live preview and applies quick presets',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final harness = _TestHarness();
        addTearDown(harness.close);
        await harness.preferences.initialize();

        await tester.pumpWidget(
          harness.app(
            platform: platform,
            child: const ReaderSettingsSectionPage(
              section: ReaderSettingsSection.typography,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('reader-typography-preview')),
          findsOneWidget,
        );
        for (final preset in readerTypographyPresets) {
          expect(
            find.byKey(ValueKey('typography-preset-${preset.id}')),
            findsOneWidget,
          );
        }

        await tester.tap(find.byKey(const ValueKey('typography-preset-relaxed')));
        await tester.pumpAndSettle();
        expect(harness.fontSize.state, 19);
        expect(harness.lineHeight.state, 1.9);
        expect(harness.paragraphSpacing.state, 20);

        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          harness.app(
            platform: platform,
            textScale: 1.6,
            child: const ReaderSettingsSectionPage(
              section: ReaderSettingsSection.typography,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

class _TestHarness {
  _TestHarness({
    Future<String> Function({required String key})? read,
    Future<void> Function({required String key, required String value})? write,
  }) : theme = ThemeCubit(read: read, write: write),
       accent = AppAccentCubit(read: () async => 'iris', write: (_) async {}),
       preferences = SettingsPreferencesCubit(
         read: () async => '',
         write: (_) async {},
       ),
       background = ReaderBackgroundCubit(),
       fonts = FontSettingsCubit(read: () async => '', write: (_) async {}),
       fontSize = FontSizeCubit(read: read, write: write),
       fontWeight = FontWeightCubit(),
       lineHeight = LineHeightCubit(read: read, write: write),
       paragraphSpacing = ParagraphSpacingCubit(read: read, write: write),
       topPadding = TopBarHeightCubit(read: read, write: write),
       bottomPadding = BottomBarHeightCubit(read: read, write: write),
       leftPadding = LeftPaddingCubit(read: read, write: write),
       rightPadding = RightPaddingCubit(read: read, write: write),
       readerType = ReaderTypeCubit(read: read, write: write),
       readerCurl = ReaderCurlCubit(
         read: () async => 'false',
         write: (_) async {},
       ),
       volumeControl = VolumeControlCubit();

  final ThemeCubit theme;
  final AppAccentCubit accent;
  final SettingsPreferencesCubit preferences;
  final ReaderBackgroundCubit background;
  final FontSettingsCubit fonts;
  final FontSizeCubit fontSize;
  final FontWeightCubit fontWeight;
  final LineHeightCubit lineHeight;
  final ParagraphSpacingCubit paragraphSpacing;
  final TopBarHeightCubit topPadding;
  final BottomBarHeightCubit bottomPadding;
  final LeftPaddingCubit leftPadding;
  final RightPaddingCubit rightPadding;
  final ReaderTypeCubit readerType;
  final ReaderCurlCubit readerCurl;
  final VolumeControlCubit volumeControl;

  Widget app({
    required TargetPlatform platform,
    required Widget child,
    double textScale = 1.0,
    bool disableAnimations = false,
  }) {
    final themeData =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: theme),
        BlocProvider.value(value: accent),
        BlocProvider.value(value: preferences),
        BlocProvider.value(value: background),
        BlocProvider.value(value: fonts),
        BlocProvider.value(value: fontSize),
        BlocProvider.value(value: fontWeight),
        BlocProvider.value(value: lineHeight),
        BlocProvider.value(value: paragraphSpacing),
        BlocProvider.value(value: topPadding),
        BlocProvider.value(value: bottomPadding),
        BlocProvider.value(value: leftPadding),
        BlocProvider.value(value: rightPadding),
        BlocProvider.value(value: readerType),
        BlocProvider.value(value: readerCurl),
        BlocProvider.value(value: volumeControl),
      ],
      child: MaterialApp(
        theme: themeData,
        locale: AppStrings.simplified,
        supportedLocales: AppStrings.locales,
        localizationsDelegates: const [
          AppStrings.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, content) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
            ),
            child: content ?? const SizedBox.shrink(),
          );
        },
        home: child,
      ),
    );
  }

  Future<void> close() async {
    await theme.close();
    await accent.close();
    await preferences.close();
    await background.close();
    await fonts.close();
    await fontSize.close();
    await fontWeight.close();
    await lineHeight.close();
    await paragraphSpacing.close();
    await topPadding.close();
    await bottomPadding.close();
    await leftPadding.close();
    await rightPadding.close();
    await readerType.close();
    await readerCurl.close();
    await volumeControl.close();
  }
}

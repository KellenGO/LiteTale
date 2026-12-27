import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/source_picker_sheet.dart';
import 'package:wild/widgets/source_settings.dart';

Widget _wrap(
  Widget child, {
  Locale locale = AppStrings.simplified,
  ThemeData? theme,
  double textScale = 1.0,
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [
    AppStrings.simplified,
    AppStrings.traditional,
    Locale('en'),
  ],
  localizationsDelegates: const [
    AppStrings.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: theme ?? materialYouTheme(Brightness.light),
  builder:
      (context, body) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: body!,
      ),
  home: child,
);

void main() {
  final sevenDiscoveryEntries = [
    const DiscoverySourceEntry(value: 'wenku8', label: '轻小说文库'),
    const DiscoverySourceEntry(value: 'bili', label: '哔哩轻小说'),
    const DiscoverySourceEntry(value: 'lnovel', label: '轻之国度'),
    const DiscoverySourceEntry(value: 'huanmeng', label: '幻梦轻小说'),
    const DiscoverySourceEntry(value: 'esj', label: 'ESJ Zone'),
    const DiscoverySourceEntry(
      value: 'src:alpha',
      label: 'Alpha Novel',
      isImported: true,
    ),
    const DiscoverySourceEntry(
      value: 'comics:copy',
      label: '拷贝漫画（漫画）',
      isComic: true,
    ),
  ];

  final sevenSources = [
    SourceId.wenku8,
    SourceId.bili,
    SourceId.lnovel,
    SourceId.huanmeng,
    SourceId.esj,
    SourceId.rule('alpha'),
    SourceId.rule('beta'),
  ];

  group('showDiscoverySourcePickerSheet search & l10n', () {
    testWidgets('hides search when <= 6 sources', (tester) async {
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed:
                        () => showDiscoverySourcePickerSheet(
                          context,
                          selectedValue: 'wenku8',
                          entries: sevenDiscoveryEntries.take(6).toList(),
                        ),
                    child: const Text('open'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('discovery-source-search-toggle')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('discovery-source-search')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'filters by label and localized badge, resets empty state, and fits 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => TextButton(
                      onPressed:
                          () => showDiscoverySourcePickerSheet(
                            context,
                            selectedValue: 'wenku8',
                            entries: sevenDiscoveryEntries,
                          ),
                      child: const Text('open'),
                    ),
              ),
            ),
            locale: const Locale('en'),
            textScale: 1.6,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final toggle = find.byKey(
          const ValueKey('discovery-source-search-toggle'),
        );
        expect(toggle, findsOneWidget);
        expect(
          find.byKey(const ValueKey('discovery-source-search')),
          findsNothing,
        );
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        final search = find.byKey(const ValueKey('discovery-source-search'));
        expect(search, findsOneWidget);

        // Filter by localized badge "Comic".
        await tester.enterText(search, 'Comic');
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('discovery-source-option-comics:copy')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('discovery-source-option-wenku8')),
          findsNothing,
        );

        // Empty search shows empty state and reset restores list.
        await tester.enterText(search, 'zzz_no_match');
        await tester.pumpAndSettle();
        expect(find.text('No matching sources'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('discovery-source-search-reset')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('discovery-source-option-wenku8')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('showSourcePicker search & layout', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform filters sources, resets empty state, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: Builder(
                  builder:
                      (context) => TextButton(
                        onPressed:
                            () => showSourcePicker(
                              context,
                              value: SourceId.wenku8,
                              sources: sevenSources,
                            ),
                        child: const Text('open'),
                      ),
                ),
              ),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();

          final toggle = find.byKey(
            const ValueKey('source-picker-search-toggle'),
          );
          expect(toggle, findsOneWidget);
          expect(find.byKey(const ValueKey('source-picker-search')), findsNothing);
          await tester.tap(toggle);
          await tester.pumpAndSettle();

          final search = find.byKey(const ValueKey('source-picker-search'));
          expect(search, findsOneWidget);

          await tester.enterText(search, 'esj');
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('source-option-esj')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('source-option-wenku8')),
            findsNothing,
          );

          await tester.enterText(search, 'zzz_no_match');
          await tester.pumpAndSettle();
          expect(find.text('No matching sources'), findsOneWidget);
          final reset = find.byKey(const ValueKey('source-picker-search-reset'));
          await tester.ensureVisible(reset);
          await tester.pumpAndSettle();
          await tester.tap(reset);
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey('source-option-wenku8')),
            findsOneWidget,
          );

          // Toggling off clears search and collapses field.
          await tester.enterText(search, 'esj');
          await tester.pumpAndSettle();
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('source-picker-search')), findsNothing);
          expect(
            find.byKey(const ValueKey('source-option-wenku8')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

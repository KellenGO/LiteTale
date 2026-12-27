import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_library_tabs.dart';
import 'package:wild/settings/reader_settings_page.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/reader_settings_binding.dart';

import 'reader_controls_test.dart' show providers;

Widget _wrap(
  Widget child, {
  required ThemeData theme,
  Locale locale = const Locale('en'),
  Size? size,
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
  theme: theme,
  builder: (context, body) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        size: size ?? media.size,
        textScaler: TextScaler.linear(textScale),
      ),
      child: body!,
    );
  },
  home: child,
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform promptNumericSettingValue localizes error, clears on edit, and clamps result at 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        double? result;
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => TextButton(
                      onPressed: () async {
                        result = await promptNumericSettingValue(
                          context,
                          title: 'Opacity',
                          value: 50,
                          min: 0,
                          max: 100,
                          unit: '%',
                        );
                      },
                      child: const Text('open'),
                    ),
              ),
            ),
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
            size: const Size(320, 640),
            textScale: 1.6,
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final input = find.byKey(const ValueKey('numeric-setting-input'));
        await tester.enterText(input, 'abc');
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid number'), findsOneWidget);

        await tester.enterText(input, '120');
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid number'), findsNothing);

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(result, 100.0);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'iOS ReaderSettingsSectionPage uses IosTopBarScaffold',
    (tester) async {
      await tester.pumpWidget(
        providers(
          _wrap(
            const ReaderSettingsSectionPage(
              section: ReaderSettingsSection.typography,
            ),
            theme: iosGlassTheme(Brightness.light),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(IosTopBarScaffold), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'ComicHistoryEntryCard shows localized error snackbar when deletion throws',
    (tester) async {
      final entry = ComicProgress(
        site: ComicSite.copy,
        comicId: 'comic-1',
        comicTitle: 'Starlight Chronicle',
        coverUrl: '',
        groupId: 'default',
        chapterId: 'ch-1',
        chapterName: 'Ch 1',
        pageIndex: 0,
        pageCount: 10,
        updatedAt: DateTime(2026, 12, 27, 12),
      );

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: ComicHistoryEntryCard(
              entry: entry,
              now: DateTime(2026, 12, 27, 13),
              resolveRepository: () async => null,
              onDelete: () async => throw StateError('disk full'),
            ),
          ),
          theme: materialYouTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Starlight Chronicle'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(
        find.text('Could not delete history. Please retry.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

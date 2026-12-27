import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/venera/comic_source_registry.dart';
import 'package:wild/comics/venera/source_catalog.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_catalog_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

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
  final entries = [
    VeneraCatalogEntry(
      key: 'alpha_src',
      name: 'Alpha Comics',
      version: '1.0.0',
      url: Uri.parse('https://example.com/alpha.js'),
    ),
    VeneraCatalogEntry(
      key: 'beta_src',
      name: 'Beta Reader',
      version: '1.2.0',
      url: Uri.parse('https://example.com/beta.js'),
    ),
    VeneraCatalogEntry(
      key: 'gamma_src',
      name: 'Gamma Manga',
      version: '2.0.0',
      url: Uri.parse('https://example.com/gamma.js'),
    ),
    VeneraCatalogEntry(
      key: 'delta_src',
      name: 'Delta Archive',
      version: '0.9.0',
      url: Uri.parse('https://example.com/delta.js'),
    ),
  ];

  group('ComicCatalogPage studio controls', () {
    testWidgets(
      'supports search filtering, empty state reset, bulk select, progress bar, and error banner',
      (tester) async {
        final dir = Directory.systemTemp.createTempSync('litetale_catalog_');
        addTearDown(() => dir.deleteSync(recursive: true));
        final registry = ComicSourceRegistry(directory: dir);
        addTearDown(registry.dispose);

        final gate = Completer<String>();
        await tester.pumpWidget(
          _wrap(
            ComicCatalogPage(
              entries: entries,
              registry: registry,
              fetch: (_) => gate.future,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Bulk toggle selects all 4 entries.
        await tester.tap(find.byKey(const ValueKey('comic-catalog-toggle-all')));
        await tester.pumpAndSettle();
        expect(find.text('已选 4 项'), findsOneWidget);
        expect(find.text('取消全选'), findsOneWidget);

        // Search by key narrows list.
        await tester.enterText(
          find.byKey(const ValueKey('comic-catalog-search')),
          'beta_src',
        );
        await tester.pumpAndSettle();
        expect(find.text('Beta Reader'), findsOneWidget);
        expect(find.text('Alpha Comics'), findsNothing);

        // Empty search shows empty state and reset restores list.
        await tester.enterText(
          find.byKey(const ValueKey('comic-catalog-search')),
          'nomatchXYZ',
        );
        await tester.pumpAndSettle();
        expect(find.text('未找到匹配的漫画源'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('comic-catalog-search-reset')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Alpha Comics'), findsOneWidget);

        // Deselect all, select Alpha only, and trigger import to check progress + error banner.
        await tester.tap(find.byKey(const ValueKey('comic-catalog-toggle-all')));
        await tester.pumpAndSettle();
        expect(find.text('已选 0 项'), findsOneWidget);

        await tester.tap(find.text('Alpha Comics'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('导入 (1)'));
        await tester.pump();
        expect(
          find.byKey(const ValueKey('comic-catalog-progress')),
          findsOneWidget,
        );

        gate.completeError(const FormatException('bad script'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('comic-catalog-progress')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('comic-catalog-error-banner')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform localizes in English and fits 320px @ 1.6x without overflow',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final dir = Directory.systemTemp.createTempSync('litetale_catalog_');
          addTearDown(() => dir.deleteSync(recursive: true));
          final registry = ComicSourceRegistry(directory: dir);
          addTearDown(registry.dispose);

          await tester.pumpWidget(
            _wrap(
              ComicCatalogPage(
                entries: entries,
                registry: registry,
                fetch: (_) async => '',
              ),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('0 selected'), findsOneWidget);
          expect(find.text('Select all'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

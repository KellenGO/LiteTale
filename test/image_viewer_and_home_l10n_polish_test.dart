import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/recommend_page.dart';
import 'package:wild/pages/novel/reader_image_viewer.dart';
import 'package:wild/services/reader_images.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_solid_surface.dart';

// 1x1 transparent PNG.
final Uint8List _tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
);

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
  group('ReaderImageViewer l10n & dismissible feedback pill', () {
    testWidgets('localizes load error, retry, and action tooltips in English', (
      tester,
    ) async {
      final failing = ReaderImageRef(
        source: SourceId.bili,
        url: 'local://fail',
        readLocal: () async => throw StateError('boom'),
      );
      await tester.pumpWidget(
        _wrap(
          ReaderImageViewer(image: failing),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Image unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byTooltip('Close preview'), findsOneWidget);
      expect(find.byTooltip('Save to photos'), findsOneWidget);
      expect(find.byTooltip('Export original'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping save feedback pill dismisses it cleanly', (
      tester,
    ) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        ReaderImageExporter.channel,
        (call) async => 'saved',
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          ReaderImageExporter.channel,
          null,
        ),
      );

      final image = ReaderImageRef(
        source: SourceId.bili,
        url: 'local://ok',
        readLocal: () async => _tinyPng,
      );
      await tester.pumpWidget(
        _wrap(
          ReaderImageViewer(image: image),
          locale: const Locale('en'),
        ),
      );
      final picture = find.descendant(
        of: find.byType(ReaderImageViewer),
        matching: find.byType(Image),
      );
      for (var i = 0; i < 10 && picture.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 40)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Save to photos'));
      await tester.pumpAndSettle();
      expect(find.text('Saved to photos'), findsOneWidget);

      await tester.tap(find.text('Saved to photos'));
      await tester.pumpAndSettle();
      expect(find.text('Saved to photos'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('SearchOnlySourceNotice dual-platform polish', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform renders platform button, invokes onSearch, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          var searched = 0;
          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: SearchOnlySourceNotice(
                  name: 'Test Source',
                  onSearch: () => searched++,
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
          await tester.pumpAndSettle();

          if (platform == TargetPlatform.iOS) {
            expect(find.byType(IosAccentPillButton), findsOneWidget);
          } else {
            expect(
              find.byWidgetPredicate((w) => w is FilledButton),
              findsOneWidget,
            );
          }
          await tester.tap(find.text('Search by title or author'));
          expect(searched, 1);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

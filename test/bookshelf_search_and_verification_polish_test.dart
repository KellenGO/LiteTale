import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/bili_browser.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/bili_verification_page.dart';
import 'package:wild/widgets/bookshelf_search_field.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/wenku8_verification_page.dart';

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
  group('BookshelfSearchField reactive clear button', () {
    testWidgets(
      'shows/hides clear button when controller changes externally without parent setState',
      (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final changed = <String>[];

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: BookshelfSearchField(
                controller: controller,
                onChanged: changed.add,
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.close_rounded), findsNothing);

        controller.text = '三体';
        await tester.pump();
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pump();
        expect(controller.text, isEmpty);
        expect(changed, ['']);
        expect(find.byIcon(Icons.close_rounded), findsNothing);

        controller.text = '龙族';
        await tester.pump();
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);
        controller.clear();
        await tester.pump();
        expect(find.byIcon(Icons.close_rounded), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('BiliVerificationPage & Wenku8VerificationPage l10n & iOS parity', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform BiliVerificationPage localizes prompt/CTA and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final prev = activeSource.value;
          activeSource.value = SourceId.bili;
          addTearDown(() => activeSource.value = prev);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final request = BiliSiteVerificationRequired(
            target: Uri.parse('https://example.com/chapter'),
            kind: BiliProbeKind.chapter,
            revision: sourceRevision.value,
            contentRequired: true,
          );
          await tester.pumpWidget(
            _wrap(
              BiliVerificationPage(request: request),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.pump();

          expect(
            find.text(
              'Follow the site prompts to load the full chapter, then continue.',
            ),
            findsOneWidget,
          );
          expect(find.text('Chapter loaded, continue reading'), findsOneWidget);
          if (platform == TargetPlatform.iOS) {
            expect(find.byType(IosAccentPillButton), findsOneWidget);
          } else {
            expect(
              find.byWidgetPredicate((w) => w is FilledButton),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );

      testWidgets(
        '$platform Wenku8VerificationPage localizes prompt/CTA and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final prev = activeSource.value;
          activeSource.value = SourceId.wenku8;
          addTearDown(() => activeSource.value = prev);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            _wrap(
              const Wenku8VerificationPage(
                apiHost: 'https://www.wenku8.net',
                sessionOnly: false,
              ),
              locale: const Locale('en'),
              theme:
                  platform == TargetPlatform.iOS
                      ? iosGlassTheme(Brightness.light)
                      : materialYouTheme(Brightness.light),
              textScale: 1.6,
            ),
          );
          await tester.pump();

          expect(
            find.text(
              'Once the homepage catalog appears, tap below to return. Wenku8 pages will reuse this site session.',
            ),
            findsOneWidget,
          );
          expect(find.text('Use web homepage and return'), findsOneWidget);
          if (platform == TargetPlatform.iOS) {
            expect(find.byType(IosAccentPillButton), findsOneWidget);
          } else {
            expect(
              find.byWidgetPredicate((w) => w is FilledButton),
              findsOneWidget,
            );
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 16));
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

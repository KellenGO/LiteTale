import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/theme/reader_paper_presets.dart';
import 'package:wild/widgets/comics/comic_reader_menus.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/reader_chapter_sheet.dart';

Widget _host(
  Widget child, {
  required TargetPlatform platform,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) => MaterialApp(
  locale: AppStrings.simplified,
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
  theme:
      platform == TargetPlatform.iOS
          ? iosGlassTheme(brightness)
          : materialYouTheme(brightness),
  builder:
      (context, body) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: body!,
      ),
  home: Scaffold(body: child),
);

void main() {
  testWidgets(
    'selected iOS pills adapt to custom and system accents',
    (tester) async {
      for (final accent in [
        Colors.white,
        Colors.black,
        const Color(0xFFFFCC00),
        const Color(0xFF757575),
        const Color(0xFF007AFF),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: iosGlassTheme(Brightness.light, accent: accent),
            home: Scaffold(
              body: AppFilterPill(label: '已选', selected: true, onTap: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final fg = tester.widget<Text>(find.text('已选')).style!.color!;
        expect(wcagContrastRatio(accent, fg), greaterThanOrEqualTo(4.5));
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'iOS status messages stay legible over light and dark grouped surfaces',
    (tester) async {
      for (final brightness in Brightness.values) {
        final colors = iosGlassTheme(brightness).colorScheme;
        for (final error in [true, false]) {
          await tester.pumpWidget(
            _host(
              AppStatusBanner(message: '状态', isError: error),
              platform: TargetPlatform.iOS,
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          final shape = tester.widget<DecoratedBox>(find.descendant(
            of: find.byType(AppStatusBanner),
            matching: find.byType(DecoratedBox),
          )).decoration as ShapeDecoration;
          final fg = tester.widget<Text>(find.text('状态')).style!.color!;
          if (error) expect(shape.color, colors.errorContainer);
          for (final base in [colors.surface, colors.surfaceContainerLowest]) {
            final bg = Color.alphaBlend(shape.color!, base);
            expect(wcagContrastRatio(bg, fg), greaterThanOrEqualTo(4.5));
          }
        }
      }
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      testWidgets(
        'ReaderChapterPanel uses cohesive controls on $platform ($brightness) at 320px @ 1.6x',
        variant: TargetPlatformVariant.only(platform),
        (tester) async {
          tester.view.physicalSize = const Size(320, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final controller = ScrollController();
          addTearDown(controller.dispose);
          final volumes = [
            Volume(
              id: 'v1',
              title: '第一卷',
              chapters: [
                for (var i = 1; i <= 10; i++)
                  Chapter(aid: 'bili:1', cid: 'c$i', title: '第$i章', url: ''),
              ],
            ),
          ];

          await tester.pumpWidget(
            _host(
              ReaderChapterPanel(
                volumes: volumes,
                currentAid: 'bili:1',
                currentCid: 'c8',
                scrollController: controller,
                onSelect: (_) {},
              ),
              platform: platform,
              brightness: brightness,
              textScale: 1.6,
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey('reader-chapter-search')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('reader-chapter-locate')),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('reader-chapter-reverse')),
            findsOneWidget,
          );
          expect(find.byType(AppCompactSearchField), findsOneWidget);
          expect(find.byType(AppCompactIconButton), findsWidgets);

          if (platform == TargetPlatform.iOS) {
            expect(find.byType(CupertinoTextField), findsOneWidget);
            expect(find.byType(TextField), findsNothing);
            expect(find.byType(IconButton), findsNothing);
          } else {
            expect(find.byType(TextField), findsOneWidget);
          }

          await tester.enterText(
            find.byKey(const ValueKey('reader-chapter-search')),
            '第3章',
          );
          await tester.pumpAndSettle();
          expect(find.text('第3章'), findsWidgets);

          await tester.tap(find.byKey(const ValueKey('reader-chapter-reverse')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('reader-chapter-locate')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );

      testWidgets(
        'ComicChapterPanel uses cohesive controls on $platform ($brightness) at 320px @ 1.6x',
        variant: TargetPlatformVariant.only(platform),
        (tester) async {
          tester.view.physicalSize = const Size(320, 720);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final controller = ScrollController();
          addTearDown(controller.dispose);
          final chapters = [
            for (var i = 1; i <= 10; i++)
              ComicChapter(
                site: ComicSite.copy,
                comicId: 'c1',
                id: 'ch$i',
                groupId: 'default',
                index: i,
                name: '第$i话',
              ),
          ];

          await tester.pumpWidget(
            _host(
              ComicChapterPanel(
                chapters: chapters,
                currentChapterId: 'ch7',
                descending: false,
                scrollController: controller,
                onSelect: (_) {},
              ),
              platform: platform,
              brightness: brightness,
              textScale: 1.6,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byType(AppCompactSearchField), findsOneWidget);
          if (platform == TargetPlatform.iOS) {
            expect(find.byType(CupertinoTextField), findsOneWidget);
            expect(find.byType(TextField), findsNothing);
            expect(find.byType(IconButton), findsNothing);
          } else {
            expect(find.byType(TextField), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'AppFilterPill and AppStatusBanner match platform styling on $platform',
      variant: TargetPlatformVariant.only(platform),
      (tester) async {
        var dismissed = false;
        var tapped = false;

        await tester.pumpWidget(
          _host(
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppFilterPill(
                    key: const ValueKey('test-pill'),
                    label: '进行中',
                    selected: true,
                    onTap: () => tapped = true,
                  ),
                  const SizedBox(height: 12),
                  AppStatusBanner(
                    key: const ValueKey('test-banner'),
                    message: '加载失败，请重试',
                    dismissKey: const ValueKey('test-banner-dismiss'),
                    onDismiss: () => dismissed = true,
                  ),
                ],
              ),
            ),
            platform: platform,
          ),
        );
        await tester.pumpAndSettle();

        if (platform == TargetPlatform.iOS) {
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('test-pill')),
              matching: find.byType(IosPressFeedback),
            ),
            findsOneWidget,
          );
          final box = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byKey(const ValueKey('test-pill')),
              matching: find.byType(DecoratedBox),
            ),
          );
          final shape = box.decoration as ShapeDecoration;
          expect(shape.color, iosGlassTheme(Brightness.light).colorScheme.primary);
          expect(shape.shape, const StadiumBorder(side: BorderSide.none));
        } else {
          final mat = tester.widget<Material>(
            find.descendant(
              of: find.byKey(const ValueKey('test-pill')),
              matching: find.byType(Material),
            ),
          );
          expect(
            mat.color,
            materialYouTheme(Brightness.light).colorScheme.secondaryContainer,
          );
        }

        await tester.tap(find.byKey(const ValueKey('test-pill')));
        await tester.tap(find.byKey(const ValueKey('test-banner-dismiss')));
        expect(tapped, isTrue);
        expect(dismissed, isTrue);
      },
    );
  }
}

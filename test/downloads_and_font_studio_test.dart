import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/font_settings_page.dart';
import 'package:wild/pages/novel/novel_download_cubit.dart';
import 'package:wild/pages/novel/novel_download_page.dart';
import 'package:wild/src/rust/api/wenku8.dart';
import 'package:wild/theme/app_fonts.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  NovelDownload makeDownload({
    required String id,
    required String name,
    required String author,
    required int status,
    required int downloaded,
    required int total,
  }) => NovelDownload(
    novelId: id,
    novelName: name,
    downloadStatus: status,
    coverUrl: '',
    coverDownloadStatus: 0,
    author: author,
    tags: '',
    chooseChapterCount: total,
    downloadChapterCount: downloaded,
    createTime: 0,
    downloadTime: 0,
    introduce: '',
    trending: '',
    isAnimated: false,
    finUpdate: '',
    status: '',
  );

  Widget wrap({
    required TargetPlatform platform,
    required Widget child,
    double textScale = 1.0,
  }) {
    final theme =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return MaterialApp(
      theme: theme,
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
          data: media.copyWith(textScaler: TextScaler.linear(textScale)),
          child: content ?? const SizedBox.shrink(),
        );
      },
      home: child,
    );
  }

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform NovelDownloadPage renders summary, progress bars, status filters, and retries failed',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        var resetCalls = 0;
        var loadCalls = 0;
        var failedStatus = 2;
        final cubit = NovelDownloadCubit(
          load: () async {
            loadCalls++;
            return [
              makeDownload(
                id: '101',
                name: '春物',
                author: '渡航',
                status: 1,
                downloaded: 10,
                total: 10,
              ),
              makeDownload(
                id: '102',
                name: '冰菓',
                author: '米泽穗信',
                status: failedStatus,
                downloaded: 3,
                total: 8,
              ),
              makeDownload(
                id: '103',
                name: '凉宫春日',
                author: '谷川流',
                status: 0,
                downloaded: 0,
                total: 5,
              ),
            ];
          },
        );
        addTearDown(cubit.close);
        await cubit.loadDownloads();

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: NovelDownloadPage(
              cubit: cubit,
              onResetFailed: () async {
                resetCalls++;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('downloads-summary')), findsOneWidget);
        expect(find.text('3 本书 · 已缓存 13 章'), findsOneWidget);
        expect(find.byKey(const ValueKey('downloads-filter-bar')), findsOneWidget);
        expect(find.byKey(const ValueKey('download-progress-101')), findsOneWidget);
        expect(find.byKey(const ValueKey('download-progress-102')), findsOneWidget);
        expect(find.text('100%'), findsOneWidget);
        expect(find.text('38%'), findsOneWidget);

        // Filter by failed.
        await tester.ensureVisible(
          find.byKey(const ValueKey('downloads-filter-failed')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('downloads-filter-failed')));
        await tester.pumpAndSettle();
        expect(find.text('冰菓'), findsOneWidget);
        expect(find.text('春物'), findsNothing);
        expect(find.text('凉宫春日'), findsNothing);

        // Filter back to all.
        await tester.ensureVisible(
          find.byKey(const ValueKey('downloads-filter-all')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('downloads-filter-all')));
        await tester.pumpAndSettle();
        expect(find.text('春物'), findsOneWidget);
        expect(find.text('凉宫春日'), findsOneWidget);

        // If the last failure clears, a later failure must not hide other books.
        await tester.tap(find.byKey(const ValueKey('downloads-filter-failed')));
        await tester.pumpAndSettle();
        for (final status in [0, 2]) {
          failedStatus = status;
          await cubit.loadDownloads(keepVisible: true);
          await tester.pumpAndSettle();
          expect(find.text('春物'), findsOneWidget);
          expect(find.text('冰菓'), findsOneWidget);
        }

        // Retry failed triggers callback and reloads.
        final beforeLoads = loadCalls;
        await tester.tap(find.byKey(const ValueKey('downloads-retry-failed')));
        await tester.pumpAndSettle();
        expect(resetCalls, 1);
        expect(loadCalls, greaterThan(beforeLoads));

        // Narrow 320px @ 1.6x textScale has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.6,
            child: NovelDownloadPage(
              cubit: cubit,
              onResetFailed: () async {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform FontSettingsPage specimen controls switch sample text and size cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = FontSettingsCubit(
          read: () async => '',
          write: (_) async {},
        );
        addTearDown(cubit.close);

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: BlocProvider.value(
              value: cubit,
              child: const FontSettingsPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('font-specimen-controls')),
          findsOneWidget,
        );
        expect(find.text('默认'), findsNWidgets(2));

        await tester.tap(find.byKey(const ValueKey('font-sample-1')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('font-preview-app'))).data,
          contains('今晚的月色真好'),
        );
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('font-preview-reader')))
              .data,
          contains('今晚的月色真好'),
        );

        await tester.tap(find.byKey(const ValueKey('font-size-24')));
        await tester.pumpAndSettle();
        final appText = tester.widget<Text>(
          find.byKey(const ValueKey('font-preview-app')),
        );
        final readerText = tester.widget<Text>(
          find.byKey(const ValueKey('font-preview-reader')),
        );
        expect(appText.style!.fontSize, 24);
        expect(appText.style!.fontFamily, isNull);
        expect(readerText.style!.fontSize, 24);
        expect(readerText.style!.fontFamily, appFontFamily);

        tester.view.physicalSize = const Size(320, 640);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.8,
            child: BlocProvider.value(
              value: cubit,
              child: const FontSettingsPage(),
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

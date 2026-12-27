import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/about_page.dart';
import 'package:wild/pages/novel/novel_download_info_cubit.dart';
import 'package:wild/pages/novel/novel_download_info_page.dart';
import 'package:wild/pages/novel/reader_listening_page.dart';
import 'package:wild/pages/update_cubit.dart';
import 'package:wild/src/rust/api/wenku8.dart' as rust;
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  testWidgets('formatListeningSleepLabel formats all states cleanly', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      wrap(
        platform: TargetPlatform.android,
        child: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(formatListeningSleepLabel(ctx, 0, null), '定时停止');
    expect(formatListeningSleepLabel(ctx, -1, null), '本章结束');
    expect(
      formatListeningSleepLabel(ctx, 15, const Duration(minutes: 14, seconds: 5)),
      '14:05',
    );
    expect(formatListeningSleepLabel(ctx, 15, null), '定时已设置');
  });

  testWidgets('AboutPage version label copies app name and version', (tester) async {
    String? copiedText;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    final updates = UpdateCubit();
    addTearDown(updates.close);
    await tester.pumpWidget(
      wrap(
        platform: TargetPlatform.android,
        child: BlocProvider.value(value: updates, child: const AboutPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('about-copy-version')));
    await tester.pumpAndSettle();
    expect(copiedText, contains(' v'));
    expect(find.text('已复制版本信息'), findsOneWidget);
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform NovelDownloadInfoPage renders stats progress, resume CTA, collapsible volumes, and stays responsive',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = NovelDownloadInfoCubit(
          '101',
          loadDownload: ({required novelId}) async => const rust.ExistsDownload(
            novelDownload: rust.NovelDownload(
              novelId: '101',
              novelName: '冰菓',
              downloadStatus: 1,
              coverUrl: '',
              coverDownloadStatus: 0,
              author: '米泽穗信',
              tags: '校园,推理',
              chooseChapterCount: 4,
              downloadChapterCount: 3,
              createTime: 0,
              downloadTime: 0,
              introduce: '',
              trending: '98',
              isAnimated: true,
              finUpdate: '2026-12-01',
              status: '完结',
            ),
            novelDownloadVolume: [
              rust.NovelDownloadVolume(
                id: 'v1',
                novelId: '101',
                volumeIdx: 0,
                title: '第一卷',
                downloadStatus: 1,
                createTime: 0,
              ),
              rust.NovelDownloadVolume(
                id: 'v2',
                novelId: '101',
                volumeIdx: 1,
                title: '第二卷',
                downloadStatus: 1,
                createTime: 0,
              ),
              rust.NovelDownloadVolume(
                id: 'v3',
                novelId: '101',
                volumeIdx: 2,
                title: '第三卷',
                downloadStatus: 1,
                createTime: 0,
              ),
            ],
            novelDownloadChapter: [
              rust.NovelDownloadChapter(
                id: 'c1',
                title: '第一章',
                url: '',
                aid: '101',
                volumeId: 'v1',
                downloadStatus: 1,
                totalPicture: 0,
                chapterIdx: 0,
              ),
              rust.NovelDownloadChapter(
                id: 'c2',
                title: '第二章',
                url: '',
                aid: '101',
                volumeId: 'v2',
                downloadStatus: 1,
                totalPicture: 0,
                chapterIdx: 0,
              ),
              rust.NovelDownloadChapter(
                id: 'c3',
                title: '第三章',
                url: '',
                aid: '101',
                volumeId: 'v3',
                downloadStatus: 1,
                totalPicture: 0,
                chapterIdx: 0,
              ),
            ],
          ),
          loadHistoryById: ({required novelId}) async => const rust.ReadingHistory(
            novelId: '101',
            novelName: '冰菓',
            author: '米泽穗信',
            cover: '',
            volumeId: 'v2',
            volumeName: '第二卷',
            chapterId: 'c2',
            chapterTitle: '第二章',
            progressPage: 1,
            progress: 0,
            lastReadAt: 1000,
          ),
          removeDownload: ({required novelId}) async {},
        );
        addTearDown(cubit.close);
        await cubit.load();

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: NovelDownloadInfoPage(novelId: '101', cubit: cubit),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('download-info-progress')), findsOneWidget);
        expect(find.byKey(const ValueKey('download-info-resume')), findsOneWidget);
        expect(find.text('简介'), findsNothing); // Empty description hidden cleanly.

        // 3 volumes: only v2 (containing active chapter c2) starts expanded!
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('download-volume-v2')),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('第二章'), findsOneWidget);
        expect(find.text('第一章'), findsNothing);

        // Tap v1 header to expand it.
        await tester.ensureVisible(
          find.byKey(const ValueKey('download-volume-v1')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('download-volume-v1')));
        await tester.pumpAndSettle();
        expect(find.text('第一章'), findsOneWidget);

        // Narrow 320px @ 1.6x textScale has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.6,
            child: NovelDownloadInfoPage(novelId: '101', cubit: cubit),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

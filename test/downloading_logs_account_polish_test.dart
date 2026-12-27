import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/account_cubit.dart';
import 'package:wild/pages/home/account_page.dart';
import 'package:wild/pages/novel/novel_downloading_page.dart';
import 'package:wild/settings/app_logs.dart';
import 'package:wild/settings/logs_page.dart';
import 'package:wild/src/rust/api/wenku8.dart' as rust;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap({
    required TargetPlatform platform,
    required Widget child,
    double textScale = 1.0,
    Locale locale = AppStrings.simplified,
  }) {
    final theme =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return MaterialApp(
      theme: theme,
      locale: locale,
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

  const sampleInfo = NovelInfo(
    title: '冰菓',
    author: '米泽穗信',
    status: '完结',
    imgUrl: '',
    introduce: '',
    finUpdate: '',
    isAnimated: false,
    tags: [],
    trending: '',
    heat: '',
  );

  const sampleVolumes = [
    Volume(
      id: 'v1',
      title: '第一卷',
      chapters: [
        Chapter(aid: '101', cid: 'c1', title: '第一章', url: ''),
        Chapter(aid: '101', cid: 'c2', title: '第二章', url: ''),
      ],
    ),
    Volume(
      id: 'v2',
      title: '第二卷',
      chapters: [Chapter(aid: '101', cid: 'c3', title: '第三章', url: '')],
    ),
  ];

  const existingDownload = rust.ExistsDownload(
    novelDownload: rust.NovelDownload(
      novelId: '101',
      novelName: '冰菓',
      downloadStatus: 1,
      coverUrl: '',
      coverDownloadStatus: 0,
      author: '米泽穗信',
      tags: '',
      chooseChapterCount: 3,
      downloadChapterCount: 1,
      createTime: 0,
      downloadTime: 0,
      introduce: '',
      trending: '',
      isAnimated: false,
      finUpdate: '',
      status: '完结',
    ),
    novelDownloadVolume: [],
    novelDownloadChapter: [
      rust.NovelDownloadChapter(
        id: 'c2',
        title: '第二章',
        url: '',
        aid: '101',
        volumeId: 'v1',
        downloadStatus: 1,
        totalPicture: 0,
        chapterIdx: 1,
      ),
    ],
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform NovelDownloadingPage supports per-volume toggle skipping downloaded chapters and bottom dock start',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        List<String>? startedCids;
        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: Scaffold(
              body: Builder(
                builder:
                    (context) => Center(
                      child: TextButton(
                        onPressed:
                            () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder:
                                    (_) => NovelDownloadingPage(
                                      novelId: '101',
                                      existsDownload: existingDownload,
                                      novelInfo: sampleInfo,
                                      volumes: sampleVolumes,
                                      onDownload:
                                          (_, cids) async => startedCids = cids,
                                    ),
                              ),
                            ),
                        child: const Text('open'),
                      ),
                    ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        expect(find.text('已选择 0 章'), findsOneWidget);
        expect(find.text('全选本卷'), findsNWidgets(2));

        // Select volume 1 (only c1 is selectable; c2 is already downloaded).
        await tester.tap(find.byKey(const ValueKey('download-volume-toggle-v1')));
        await tester.pumpAndSettle();
        expect(find.text('已选择 1 章'), findsOneWidget);
        expect(find.text('取消本卷'), findsOneWidget);

        // Start download sends only ['c1'].
        await tester.tap(find.byKey(const ValueKey('download-start-button')));
        await tester.pumpAndSettle();
        expect(startedCids, ['c1']);

        // Narrow 320px @ 1.6x textScale has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.6,
            child: const NovelDownloadingPage(
              novelId: '101',
              existsDownload: existingDownload,
              novelInfo: sampleInfo,
              volumes: sampleVolumes,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform LogsPage filters by severity and copies logs cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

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

        final logs = AppLogs()..level = 'debug';
        addTearDown(logs.dispose);
        await logs.record('error', '导出失败事件');
        await logs.record('info', '书架同步完成');

        await tester.pumpWidget(
          wrap(platform: platform, child: LogsPage(logs: logs)),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('logs-filter-bar')), findsOneWidget);
        expect(find.text('导出失败事件'), findsOneWidget);
        expect(find.text('书架同步完成'), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('logs-filter-error')));
        await tester.pumpAndSettle();
        expect(find.text('导出失败事件'), findsOneWidget);
        expect(find.text('书架同步完成'), findsNothing);

        await tester.tap(find.byKey(const ValueKey('logs-copy')));
        await tester.pumpAndSettle();
        expect(copiedText, contains('导出失败事件'));
        expect(find.text('日志已复制'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform AccountPage renders hero header and localized sections cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 800);
        addTearDown(tester.view.reset);

        final cubit = AccountCubit(
          loadDetail: () async => const UserDetail(
            username: 'kellen',
            userId: '42',
            nickname: 'Kellen',
            level: 'Lv.5',
            title: '书虫',
            sex: '',
            email: '',
            qq: '',
            msn: '',
            web: '',
            registerDate: '2024-01-01',
            contributePoint: '10',
            experienceValue: '200',
            holdingPoints: '50',
            quantityOfFriends: '3',
            quantityOfMail: '0',
            quantityOfCollection: '12',
            quantityOfRecommendDaily: '1',
            personalizedSignature: '',
            personalizedDescription: '',
          ),
        );
        addTearDown(cubit.close);
        await cubit.loadUserDetail();

        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.6,
            locale: AppStrings.english,
            child: AccountPage(cubit: cubit),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Kellen'), findsNWidgets(2));
        expect(find.text('Profile'), findsOneWidget);
        expect(find.text('Contact'), findsOneWidget);
        expect(find.text('Account info'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

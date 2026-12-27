import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_library_tabs.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_solid_surface.dart';

class _FakeComicRepo implements ComicRepository {
  _FakeComicRepo(this._history);

  final List<ComicProgress> _history;

  @override
  ComicSourceConfig get config => ComicSourceConfig.copy;

  @override
  List<ComicProgress> get history => _history;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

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
  final fixedNow = DateTime(2026, 12, 28, 15, 0);
  final entries = [
    ComicProgress(
      site: ComicSite.copy,
      comicId: 'today-1',
      comicTitle: 'Today Comic',
      coverUrl: '',
      chapterId: 'c1',
      chapterName: 'Ch 1',
      groupId: 'default',
      pageIndex: 2,
      pageCount: 20,
      updatedAt: DateTime(2026, 12, 28, 13, 30),
    ),
    ComicProgress(
      site: ComicSite.copy,
      comicId: 'yest-1',
      comicTitle: 'Yesterday Comic',
      coverUrl: '',
      chapterId: 'c2',
      chapterName: 'Ch 2',
      groupId: 'default',
      pageIndex: 4,
      pageCount: 18,
      updatedAt: DateTime(2026, 12, 27, 21, 15),
    ),
    ComicProgress(
      site: ComicSite.copy,
      comicId: 'old-1',
      comicTitle: 'Older Comic',
      coverUrl: '',
      chapterId: 'c3',
      chapterName: 'Ch 3',
      groupId: 'default',
      pageIndex: 0,
      pageCount: 10,
      updatedAt: DateTime(2026, 12, 10, 9, 5),
    ),
  ];

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform ComicHistoryView groups by recency, formats relative times, localizes semantics, and fits 320px @ 1.6x',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        tester.view.physicalSize = const Size(320, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: ComicHistoryView(
                repository: _FakeComicRepo(entries),
                now: fixedNow,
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

        expect(
          find.byKey(const ValueKey('comic-history-group-today')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('comic-history-group-yesterday')),
          findsOneWidget,
        );
        expect(
          find.textContaining('Today 13:30'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Yesterday 21:15'),
          findsOneWidget,
        );
        if (platform == TargetPlatform.iOS) {
          final pill = tester.widget<IosAccentPillButton>(
            find.byKey(const ValueKey('comic-history-chapter-capsule-today-1')),
          );
          expect(pill.semanticsLabel, startsWith('Continue reading:'));
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant({platform}),
    );
  }
}

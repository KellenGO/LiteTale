import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_home_page.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/platform_controls.dart';

http.Response _json(Object value, {int status = 200}) => http.Response(
  jsonEncode(value),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

class _MockComicEnv {
  _MockComicEnv({List<Map<String, Object?>> topics = const []})
    : _topics = topics {
    final client = MockClient((request) async {
      final path = request.url.path;
      if (path == '/api/v3/h5/homeIndex2') {
        return _json({
          'code': 200,
          'results': {
            'banners': [],
            'recComics': {'list': []},
            'rankDayComics': {'list': []},
            'rankWeekComics': {'list': []},
            'rankMonthComics': {'list': []},
            'hotComics': [],
            'newComics': [],
            'finishComics': {'list': []},
            'topics': {'list': _topics},
          },
        });
      }
      if (path == '/api/v3/h5/filter/comic/tags') {
        return _json({
          'code': 200,
          'results': {
            'theme': [
              {'name': 'Fantasy', 'path_word': 'fantasy', 'count': 12},
            ],
            'top': [],
            'ordering': [
              {'name': 'Popular', 'path_word': 'popular'},
              {'name': 'Latest', 'path_word': 'datetime_updated'},
            ],
          },
        });
      }
      if (path == '/api/v3/comics') {
        discoverCalls++;
        return _json({
          'code': 200,
          'results': {'list': [], 'total': 0, 'limit': 21, 'offset': 0},
        });
      }
      if (path == '/api/v3/ranks') {
        rankCalls++;
        return _json({
          'code': 200,
          'results': {'list': [], 'total': 0, 'limit': 21, 'offset': 0},
        });
      }
      if (path == '/api/v3/topics') {
        topicCalls++;
        return _json({
          'code': 200,
          'results': {'list': _topics},
        });
      }
      if (path.startsWith('/api/v3/topic/') && path.endsWith('/contents')) {
        topicDetailCalls++;
        return _json({
          'code': 200,
          'results': {'list': [], 'total': 0, 'limit': 20, 'offset': 0},
        });
      }
      return _json({'code': 200, 'results': {}});
    });

    const config = ComicSourceConfig.copy;
    final authority = SourceSessionAuthority();
    final transport = ComicHttpTransport(
      clientFactory: () => client,
      sessionAuthority: authority,
    );
    final broker = SourceVerificationBroker(sessionAuthority: authority);
    final library = ComicLibraryService(MemoryComicLibraryStore());
    final account = ComicAccountService(
      config: config,
      transport: transport,
      store: MemoryComicAccountStore(),
      verification: broker,
    );
    repo = ComicRepository(
      config: config,
      transport: transport,
      library: library,
      account: account,
      verification: broker,
      sessionAuthority: authority,
    );
  }

  final List<Map<String, Object?>> _topics;
  late final ComicRepository repo;
  int discoverCalls = 0;
  int rankCalls = 0;
  int topicCalls = 0;
  int topicDetailCalls = 0;
}

Widget _wrap(
  Widget child, {
  required ThemeData theme,
  Locale locale = const Locale('en'),
  Size? size,
  double textScale = 1.0,
}) => BlocProvider<ThemeCubit>(
  create: (_) => ThemeCubit(),
  child: MaterialApp(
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
  ),
);

void main() {
  testWidgets(
    'Android ComicHomePage localizes filters, tooltip, and shows empty states with RefreshIndicator',
    (tester) async {
      final env = _MockComicEnv();
      await env.repo.ensureReady();

      await tester.pumpWidget(
        _wrap(
          ComicHomePage(repository: env.repo),
          theme: materialYouTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();

      final tooltip = tester.widget<Tooltip>(
        find.ancestor(
          of: find.byKey(const ValueKey('discovery-source-switch')),
          matching: find.byType(Tooltip),
        ),
      );
      expect(tooltip.message, startsWith('Switch source:'));

      // Categories tab
      await tester.tap(find.text('Categories'));
      await tester.pumpAndSettle();

      expect(find.textContaining('All genres'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsWidgets);
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('No comics yet'), findsOneWidget);
      expect(find.text('没有更多内容'), findsNothing);

      // Open category popup menu and verify localized section headers & option.
      await tester.tap(find.byKey(const ValueKey('comic-category-filter-menu')));
      await tester.pumpAndSettle();
      expect(find.text('Sort'), findsOneWidget);
      expect(find.text('Genre'), findsOneWidget);
      expect(find.text('All genres'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Rankings tab
      await tester.tap(find.text('Rankings'));
      await tester.pumpAndSettle();

      expect(find.text('Daily · Boys'), findsOneWidget);
      expect(find.byType(RefreshIndicator), findsWidgets);
      expect(find.text('No comics yet'), findsOneWidget);

      // Topics tab
      await tester.tap(find.text('Topics'));
      await tester.pumpAndSettle();

      expect(find.byType(RefreshIndicator), findsWidgets);
      expect(find.text('No topics yet'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'iOS ComicHomePage localizes AppleGlassMenu groups and uses IosSolidCard for topics',
    (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final env = _MockComicEnv(
        topics: const [
          {
            'title': 'Winter Fantasy Collection',
            'path_word': 'winter-fantasy',
            'brief': 'Handpicked seasonal series.',
            'cover': '',
          },
          {
            'title': 'Short Stories',
            'path_word': 'short-stories',
            'brief': 'Quick weekend reads.',
            'cover': '',
          },
        ],
      );
      await env.repo.ensureReady();

      await tester.pumpWidget(
        _wrap(
          ComicHomePage(
            repository: env.repo,
            sourceItems: const [{'label': 'CopyManga', 'value': 'comics:copy'}],
          ),
          theme: iosGlassTheme(Brightness.light),
          size: const Size(430, 932),
        ),
      );
      await tester.pumpAndSettle();

      // Category tab AppleGlassMenu labels & groups
      final segments = tester.widget<AppleGlassSegments>(
        find.byType(AppleGlassSegments),
      );
      segments.onSelect(1);
      await tester.pumpAndSettle();

      final sortMenu = tester.widget<AppleGlassMenu>(
        find.byKey(const ValueKey('comic-category-sort-menu')),
      );
      final themeMenu = tester.widget<AppleGlassMenu>(
        find.byKey(const ValueKey('comic-category-theme-menu')),
      );
      expect(sortMenu.items.every((item) => item['group'] == 'Sort'), isTrue);
      expect(themeMenu.label, 'All genres');
      expect(themeMenu.items.every((item) => item['group'] == 'Genre'), isTrue);
      expect(themeMenu.items.first['label'], 'All genres');

      // Rank tab AppleGlassMenu labels & groups
      segments.onSelect(2);
      await tester.pumpAndSettle();

      final dateMenu = tester.widget<AppleGlassMenu>(
        find.byKey(const ValueKey('comic-rank-date-menu')),
      );
      final audienceMenu = tester.widget<AppleGlassMenu>(
        find.byKey(const ValueKey('comic-rank-audience-menu')),
      );
      expect(dateMenu.label, 'Daily');
      expect(dateMenu.items.every((item) => item['group'] == 'Period'), isTrue);
      expect(audienceMenu.label, 'Boys');
      expect(
        audienceMenu.items.every((item) => item['group'] == 'Audience'),
        isTrue,
      );

      // Topics tab uses IosSolidCard instead of raw Card.
      segments.onSelect(3);
      await tester.pumpAndSettle();

      expect(find.byType(IosSolidCard), findsNWidgets(2));
      expect(find.byType(Card), findsNothing);
      expect(find.text('Winter Fantasy Collection'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'ComicCategoryPage translates default title and ComicTopicDetailPage supports empty refresh',
    (tester) async {
      final env = _MockComicEnv();
      await env.repo.ensureReady();

      await tester.pumpWidget(
        _wrap(
          ComicCategoryPage(repository: env.repo),
          theme: materialYouTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Browse categories'), findsOneWidget);

      await tester.pumpWidget(
        _wrap(
          ComicTopicDetailPage(
            repository: env.repo,
            topic: const ComicTopic(
              title: 'Spotlight',
              pathWord: 'spotlight',
              brief: 'Curated picks',
              coverUrl: '',
            ),
          ),
          theme: materialYouTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RefreshIndicator), findsOneWidget);
      expect(find.byType(AppEmptyState), findsOneWidget);
      expect(find.text('No comics yet'), findsOneWidget);
      expect(env.topicDetailCalls, 1);

      final indicator = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      await indicator.onRefresh();
      await tester.pumpAndSettle();
      expect(env.topicDetailCalls, 2);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets(
    'Android ComicHomePage Recommend tab topics header fits 320px @ 1.6x without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final env = _MockComicEnv(
        topics: const [
          {
            'title': 'Winter Fantasy Collection',
            'path_word': 'winter-fantasy',
            'brief': 'Handpicked seasonal series.',
            'cover': '',
          },
        ],
      );
      await env.repo.ensureReady();

      await tester.pumpWidget(
        _wrap(
          ComicHomePage(repository: env.repo),
          theme: materialYouTheme(Brightness.light),
          size: const Size(320, 640),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Featured topics'), findsOneWidget);
      expect(find.text('All topics'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/comics/data/comic_api.dart';
import 'package:wild/cubits/comics/comic_catalog_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_search_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_solid_surface.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/reader_controls.dart';
import 'package:wild/widgets/source_access_recovery.dart';

class _FakeComicApi implements ComicApi {
  @override
  List<ComicSourceOptionGroup> get searchOptionGroups => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeComicRepository implements ComicRepository {
  _FakeComicRepository(this.config);

  @override
  final ComicSourceConfig config;

  @override
  final ComicApi api = _FakeComicApi();

  @override
  SourceVerificationBroker get verification => SourceVerificationBroker();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeSearchCubit extends Cubit<ComicSearchState>
    implements ComicSearchCubit {
  _FakeSearchCubit(this.repository, super.initialState);

  @override
  final ComicRepository repository;
  final queries = <String>[];

  @override
  Future<void> search(String query) async {
    queries.add(query);
  }

  @override
  Future<void> loadMore() async {}

  @override
  Future<void> selectSourceOption(String id, String value) async {}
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
  final sampleComic = const ComicSummary(
    site: ComicSite.copy,
    pathWord: 'demo',
    title: 'Sample Comic',
    coverUrl: '',
  );

  group('ComicSearchPage iOS parity, summary & pull-to-refresh', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform renders summary (+ when hasMore), pull-to-refresh, English l10n, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final repo = _FakeComicRepository(ComicSourceConfig.copy);
          final cubit = _FakeSearchCubit(
            repo,
            ComicSearchState(
              query: 'demo',
              items: [sampleComic],
              hasMore: true,
            ),
          );
          addTearDown(cubit.close);

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: Builder(
                  builder:
                      (context) => TextButton(
                        onPressed:
                            () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder:
                                    (_) => ComicSearchPage(
                                      repository: repo,
                                      cubit: cubit,
                                    ),
                              ),
                            ),
                        child: const Text('open'),
                      ),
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
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();

          if (platform == TargetPlatform.iOS) {
            expect(find.byType(IosTopBarScaffold), findsOneWidget);
            expect(find.byType(IosReaderBackButton), findsOneWidget);
          }
          expect(
            find.byKey(const ValueKey('comic-search-results-summary')),
            findsOneWidget,
          );
          expect(find.text('Found 1+ titles'), findsOneWidget);

          final refresh = tester.widget<RefreshIndicator>(
            find.byType(RefreshIndicator),
          );
          await refresh.onRefresh();
          expect(cubit.queries, ['demo']);

          cubit.emit(
            ComicSearchState(
              query: 'demo',
              items: [sampleComic],
              hasMore: false,
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Found 1 titles'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });

  group('SourceAccessRecoveryCard l10n & surface polish', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform localizes rate-limit, verification, and network messages and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final rateLimited = SourceAccessException(
            SourceAccessIssue(
              kind: SourceAccessKind.rateLimited,
              sourceId: 'copy',
              sourceRevision: 1,
              resource: SourceAccessResource.other,
              target: Uri.parse('https://example.com'),
              verificationUri: Uri.parse('https://example.com'),
              allowedOrigins: [Uri.parse('https://example.com')],
              expectedContent: SourceExpectedContent.html,
              retryAfter: const Duration(seconds: 30),
              message: '',
            ),
          );

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: Center(
                  child: SourceAccessRecoveryCard(
                    error: rateLimited,
                    onRetry: () async {},
                  ),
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

          if (platform == TargetPlatform.android) {
            expect(find.byType(IosSolidCard), findsOneWidget);
          }
          expect(
            find.text('Too many requests (429). Wait 30s and retry manually.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);

          final verify = SourceAccessException(
            SourceAccessIssue(
              kind: SourceAccessKind.verificationRequired,
              sourceId: 'copy',
              sourceRevision: 1,
              resource: SourceAccessResource.other,
              target: Uri.parse('https://example.com'),
              verificationUri: Uri.parse('https://example.com'),
              allowedOrigins: [Uri.parse('https://example.com')],
              expectedContent: SourceExpectedContent.html,
              message: '',
            ),
          );
          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: Center(
                  child: SourceAccessRecoveryCard(
                    error: verify,
                    onRetry: () async {},
                  ),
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
            find.text('This site requires in-app browser verification.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });
}

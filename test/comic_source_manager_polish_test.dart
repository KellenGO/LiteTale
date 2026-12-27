import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/comics/venera/comic_source_registry.dart';
import 'package:wild/comics/venera/venera_runtime.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/comics/comic_source_manager_page.dart';
import 'package:wild/pages/local_epub_library_page.dart';
import 'package:wild/services/epub/local_epub_library.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';

class _FakeRegistry extends ChangeNotifier implements ComicSourceRegistry {
  _FakeRegistry(this._items);

  final List<ImportedComicSource> _items;

  @override
  List<ImportedComicSource> get entries => List.unmodifiable(_items);

  @override
  Future<void> ensureLoaded() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRuntime implements VeneraRuntime {
  @override
  final Map<String, dynamic> data = <String, dynamic>{};

  @override
  String baseUrl = 'https://example.invalid';

  @override
  Future<void> close() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

OpenComicSource _buildOpenSource() {
  const config = ComicSourceConfig.copy;
  final authority = SourceSessionAuthority();
  final transport = ComicHttpTransport(
    clientFactory: () => MockClient((_) async => http.Response('{}', 200)),
    sessionAuthority: authority,
  );
  final broker = SourceVerificationBroker(sessionAuthority: authority);
  final repo = ComicRepository(
    config: config,
    transport: transport,
    library: ComicLibraryService(MemoryComicLibraryStore()),
    account: ComicAccountService(
      config: config,
      transport: transport,
      store: MemoryComicAccountStore(),
      verification: broker,
    ),
    verification: broker,
    sessionAuthority: authority,
  );
  const entry = ImportedComicSource(
    key: 'demo',
    name: 'Demo Source',
    version: '1.2.0',
    kind: 'venera',
    digest: 'abc',
  );
  return OpenComicSource(
    entry,
    repo,
    runtime: _FakeRuntime(),
    metadata: const {'account': true, 'settings': {}},
  );
}

Widget _wrap(
  Widget child, {
  required ThemeData theme,
  Locale locale = const Locale('en'),
  Size? size,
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
);

void main() {
  final fiveSources = const [
    ImportedComicSource(
      key: 'alpha',
      name: 'Alpha Comic',
      version: '1.2.0',
      kind: 'venera',
      digest: 'd1',
    ),
    ImportedComicSource(
      key: 'manga',
      name: 'Pixiv Manga',
      version: '1700000000',
      kind: 'pixiv',
      digest: 'd2',
    ),
    ImportedComicSource(
      key: 'beta',
      name: 'Beta Reader',
      version: '2.0.1',
      kind: 'venera',
      digest: 'd3',
    ),
    ImportedComicSource(
      key: 'gamma',
      name: 'Gamma Press',
      version: '',
      kind: 'venera',
      digest: 'd4',
    ),
    ImportedComicSource(
      key: 'delta',
      name: 'Delta Vault',
      version: '0.9.5',
      kind: 'venera',
      digest: 'd5',
    ),
  ];

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform ComicSourceManagerPage shows metadata, filters sources, dismisses error banner at 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final registry = _FakeRegistry(fiveSources);
        await tester.pumpWidget(
          _wrap(
            ComicSourceManagerPage(
              registry: registry,
              openSource: (_, __) async => throw StateError('boom'),
            ),
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
            size: const Size(320, 740),
            textScale: 1.6,
          ),
        );
        await tester.pumpAndSettle();

        // Metadata subtitles render concise version and hide Unix timestamps.
        expect(find.text('Venera · 1.2.0'), findsOneWidget);
        expect(find.text('Pixiv'), findsOneWidget);
        expect(find.textContaining('1700000000'), findsNothing);

        // Search filters results and reset restores them.
        final search = find.byKey(const ValueKey('comic-source-search'));
        expect(search, findsOneWidget);
        await tester.enterText(search, 'pixiv');
        await tester.pumpAndSettle();
        expect(find.text('Pixiv Manga'), findsOneWidget);
        expect(find.text('Alpha Comic'), findsNothing);

        await tester.enterText(search, 'zzz_no_match');
        await tester.pumpAndSettle();
        expect(find.text('No matching comic sources'), findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey('comic-source-search-reset')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Alpha Comic'), findsOneWidget);

        // Tapping a row that throws renders dismissible tinted error banner.
        final firstRow = find.byKey(
          ValueKey('comic-source-row-${fiveSources.first.identity}'),
        );
        await tester.ensureVisible(firstRow);
        await tester.tap(firstRow);
        await tester.pumpAndSettle();
        expect(find.textContaining('boom'), findsOneWidget);

        final dismiss = find.byKey(const ValueKey('comic-source-error-dismiss'));
        await tester.ensureVisible(dismiss);
        await tester.pumpAndSettle();
        await tester.tap(dismiss);
        await tester.pumpAndSettle();
        expect(find.textContaining('boom'), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform ImportedComicSourceSettingsPage login dialog toggles password visibility',
      (tester) async {
        final opened = _buildOpenSource();
        await tester.pumpWidget(
          _wrap(
            ImportedComicSourceSettingsPage(
              source: opened,
              registry: _FakeRegistry([opened.entry]),
            ),
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const ValueKey('comic-source-account-row')),
        );
        await tester.pumpAndSettle();

        bool isObscured() {
          if (platform == TargetPlatform.iOS) {
            return tester
                .widgetList<CupertinoTextField>(find.byType(CupertinoTextField))
                .last
                .obscureText;
          }
          return tester
              .widgetList<TextField>(find.byType(TextField))
              .last
              .obscureText;
        }

        expect(isObscured(), isTrue);
        await tester.tap(
          find.byKey(const ValueKey('comic-source-login-password-toggle')),
        );
        await tester.pumpAndSettle();
        expect(isObscured(), isFalse);
        await tester.tap(
          find.byKey(const ValueKey('comic-source-login-password-toggle')),
        );
        await tester.pumpAndSettle();
        expect(isObscured(), isTrue);

        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'Android LocalEpubLibraryPage localizes empty-state hints at 320px @ 1.6x',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          LocalEpubLibraryPage(library: LocalEpubLibrary(useIsolates: false)),
          theme: materialYouTheme(Brightness.light),
          size: const Size(320, 740),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Supports EPUB, TXT, PDF, Markdown, HTML, DOCX, FB2, CBZ and ZIP.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

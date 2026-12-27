import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/articlelist_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/articlelist/articlelist_page.dart';
import 'package:wild/pages/local_epub_library_controls.dart';
import 'package:wild/services/epub/epub_import_queue.dart';
import 'package:wild/services/epub/epub_models.dart';
import 'package:wild/services/epub/local_epub_organization.dart';
import 'package:wild/settings/rule_source_manager.dart';
import 'package:wild/src/rust/api/wenku8.dart';
import 'package:wild/sources/rule_source_registry.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_solid_surface.dart';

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
  group('RuleImportPreviewPage bulk toggle & iOS parity', () {
    List<SourceImportItem> twoValidOneInvalid() {
      final raw =
          jsonDecode(
                File('assets/book_sources/bundled.json').readAsStringSync(),
              )
              as List;
      final template = Map<String, dynamic>.from(raw.first as Map);
      final source = Map<String, dynamic>.from(template['source'] as Map);
      final second = {
        ...template,
        'source': {...source, 'id': 'second_rule', 'name': '第二书源'},
      };
      return inspectSourceImport(
        jsonEncode([
          template,
          second,
          {'schema': 'litetale-rule-source', 'schemaVersion': 999},
        ]),
      );
    }

    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform toggles all selectable items, localizes English, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final registry = RuleSourceRegistry(read: () async => '');
          addTearDown(registry.dispose);
          await registry.load(builtIns: []);

          await tester.pumpWidget(
            _wrap(
              RuleImportPreviewPage(
                items: twoValidOneInvalid(),
                registry: registry,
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

          final toggle = find.byKey(const ValueKey('rule-import-toggle-all'));
          expect(toggle, findsOneWidget);
          expect(find.text('Item 3 failed validation'), findsOneWidget);
          if (platform == TargetPlatform.iOS) {
            expect(find.byType(IosAccentPillButton), findsOneWidget);
          }

          await tester.tap(toggle);
          await tester.pumpAndSettle();
          for (final cb in tester.widgetList<CheckboxListTile>(
            find.byType(CheckboxListTile),
          )) {
            expect(cb.value, isFalse);
          }

          await tester.tap(toggle);
          await tester.pumpAndSettle();
          for (final cb in tester.widgetList<CheckboxListTile>(
            find.byType(CheckboxListTile),
          )) {
            expect(cb.value, isTrue);
          }
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }
  });

  group('EpubImportPanel progress & l10n', () {
    testWidgets(
      'shows progress bar while running and localized summary when done at 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final gate = Completer<EpubImportResult>();
        final queue = EpubImportQueue(
          organization: LocalEpubOrganizationStore(),
          importFile: (_) => gate.future,
        );
        addTearDown(queue.dispose);

        final file = XFile.fromData(
          Uint8List.fromList(const [1, 2, 3]),
          name: 'novel.epub',
        );
        final run = queue.start([file]);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: AnimatedBuilder(
                animation: queue,
                builder: (_, __) => EpubImportPanel(queue: queue),
              ),
            ),
            locale: const Locale('en'),
            textScale: 1.6,
          ),
        );
        await tester.pump();
        expect(find.byKey(const ValueKey('epub-import-progress')), findsOneWidget);
        expect(find.text('Importing 0/1'), findsOneWidget);
        expect(tester.takeException(), isNull);

        gate.completeError(const EpubImportException('bad epub'));
        await tester.pump(const Duration(milliseconds: 10));
        await run;
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('epub-import-progress')), findsNothing);
        expect(find.textContaining('Failed 1'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('ArticlelistPage empty & error states', () {
    testWidgets('shows empty state instead of spinner when loaded with no novels', (
      tester,
    ) async {
      final cubit = ArticlelistCubit(
        loadArticlelist: ({required fullflag, required page}) async =>
            const PageStatsNovelCover(currentPage: 1, maxPage: 1, records: []),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: const ArticlelistPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('暂无书目'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows error icon and retry button on load failure', (
      tester,
    ) async {
      var calls = 0;
      final cubit = ArticlelistCubit(
        loadArticlelist: ({required fullflag, required page}) async {
          calls++;
          throw StateError('network down');
        },
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: const ArticlelistPage(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);
      final before = calls;
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      expect(calls, greaterThan(before));
      expect(tester.takeException(), isNull);
    });
  });
}

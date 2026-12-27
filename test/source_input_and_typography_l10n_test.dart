import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/bili_browser.dart';
import 'package:wild/settings/source_import_controls.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/bili_recovery_button.dart';
import 'package:wild/widgets/reader_settings_binding.dart';
import 'package:wild/widgets/reader_settings_panel.dart';

import 'reader_controls_test.dart' show providers;

Widget _wrap(Widget child, {Locale locale = AppStrings.simplified}) =>
    MaterialApp(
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
      theme: materialYouTheme(Brightness.light),
      home: child,
    );

void main() {
  group('showSourceInput paste & empty guard', () {
    testWidgets(
      'disables confirm when empty, pastes trimmed URL, clears, and returns pasted URL',
      (tester) async {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.getData') {
              return <String, dynamic>{'text': '  https://example.com/s.json  '};
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null),
        );

        String? result;
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => TextButton(
                      onPressed: () async {
                        result = await showSourceInput(
                          context,
                          '导入书源链接',
                          'HTTPS JSON 文件地址',
                          url: true,
                        );
                      },
                      child: const Text('open'),
                    ),
              ),
            ),
            locale: const Locale('en'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        // Confirm starts disabled while empty.
        final confirmButton = tester.widget<FilledButton>(
          find.byWidgetPredicate((w) => w is FilledButton),
        );
        expect(confirmButton.onPressed, isNull);

        // Paste fills trimmed URL and enables confirm.
        await tester.tap(find.byKey(const ValueKey('source-input-paste')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          'https://example.com/s.json',
        );
        expect(
          tester
              .widget<FilledButton>(
                find.byWidgetPredicate((w) => w is FilledButton),
              )
              .onPressed,
          isNotNull,
        );

        // Clear resets field and disables confirm again.
        await tester.tap(find.byKey(const ValueKey('source-input-clear')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(
                find.byWidgetPredicate((w) => w is FilledButton),
              )
              .onPressed,
          isNull,
        );

        // Paste again and confirm.
        await tester.tap(find.byKey(const ValueKey('source-input-paste')));
        await tester.pumpAndSettle();
        await tester.tap(find.byWidgetPredicate((w) => w is FilledButton));
        await tester.pumpAndSettle();
        expect(result, 'https://example.com/s.json');
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('BiliRecoveryButton & typography preview l10n', () {
    testWidgets('BiliRecoveryButton localizes labels in English', (
      tester,
    ) async {
      final fullChapter = BiliSiteVerificationRequired(
        target: Uri.parse('https://example.com/chapter'),
        kind: BiliProbeKind.chapter,
        revision: sourceRevision.value,
        contentRequired: true,
      );
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: BiliRecoveryButton(
              error: fullChapter,
              source: SourceId.bili,
              onRecovered: () async {},
            ),
          ),
          locale: const Locale('en'),
        ),
      );
      expect(find.text('Open site to load full chapter'), findsOneWidget);

      final verify = BiliSiteVerificationRequired(
        target: Uri.parse('https://example.com/book'),
        kind: BiliProbeKind.document,
        revision: sourceRevision.value,
      );
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: BiliRecoveryButton(
              error: verify,
              source: SourceId.bili,
              onRecovered: () async {},
            ),
          ),
          locale: const Locale('en'),
        ),
      );
      expect(find.text('Open Bili site verification'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Typography live preview localizes sample paragraphs in English',
      (tester) async {
        await tester.pumpWidget(
          providers(
            _wrap(
              const Scaffold(
                body: ReaderSettingsPanel(
                  section: ReaderSettingsSection.typography,
                ),
              ),
              locale: const Locale('en'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            'A morning breeze brushed the old pages as cherry blossoms fell outside.',
          ),
          findsOneWidget,
        );
        expect(
          find.text(
            'As the journal closed, the bell at the end of the corridor began to chime.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}

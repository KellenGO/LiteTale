import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/services/reader_listening_audio.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/reader_listening_voice_panel.dart';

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
  const secureStorageChannel = MethodChannel(
    'plugins.it_nomads.com/flutter_secure_storage',
  );

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, (call) async => null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(secureStorageChannel, null);
  });

  group('showListeningVoicePanel polish', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      testWidgets(
        '$platform shows active preview spinner, tinted error banner, English l10n, and fits 320px @ 1.6x',
        (tester) async {
          debugDefaultTargetPlatformOverride = platform;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);

          tester.view.physicalSize = const Size(320, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);

          final gate = Completer<void>();
          final voice = ListeningVoice.xiaoxiao;

          await tester.pumpWidget(
            _wrap(
              Scaffold(
                body: Builder(
                  builder:
                      (context) => TextButton(
                        onPressed:
                            () => showListeningVoicePanel(
                              context,
                              voice,
                              (_) => gate.future,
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

          expect(find.text('Configure Bailian API Key'), findsOneWidget);
          await tester.tap(
            find
                .byIcon(
                  platform == TargetPlatform.iOS
                      ? CupertinoIcons.play
                      : Icons.play_arrow,
                )
                .first,
          );
          await tester.pump();
          expect(
            find.byKey(ValueKey('voice-preview-loading-${voice.id}')),
            findsOneWidget,
          );

          gate.completeError(StateError('audio failed'));
          await tester.pumpAndSettle();
          expect(
            find.byKey(ValueKey('voice-preview-loading-${voice.id}')),
            findsNothing,
          );
          final banner = find.byKey(const ValueKey('voice-panel-error-banner'));
          if (banner.evaluate().isEmpty) {
            await tester.drag(find.byType(ListView), const Offset(0, -400));
            await tester.pumpAndSettle();
          }
          expect(banner, findsOneWidget);
          expect(find.text('Preview failed. Try again.'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
        variant: TargetPlatformVariant({platform}),
      );
    }

    testWidgets(
      'Qwen API Key dialog toggles obscurity and shows localized validation error',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => TextButton(
                      onPressed:
                          () => showListeningVoicePanel(
                            context,
                            ListeningVoice.xiaoxiao,
                            (_) async {},
                          ),
                      child: const Text('open'),
                    ),
              ),
            ),
            locale: const Locale('en'),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        final config = find.text('Configure Bailian API Key');
        await tester.ensureVisible(config);
        await tester.tap(config);
        await tester.pumpAndSettle();

        final field = find.byType(TextField);
        expect(tester.widget<TextField>(field).obscureText, isTrue);

        await tester.tap(find.byKey(const ValueKey('qwen-apikey-toggle')));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).obscureText, isFalse);

        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid Bailian API Key'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

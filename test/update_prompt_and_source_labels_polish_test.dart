import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/about_page.dart';
import 'package:wild/pages/update_cubit.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/update_checker.dart';

Widget _wrap(
  Widget child, {
  required UpdateCubit updates,
  required ThemeData theme,
  Locale locale = const Locale('en'),
  Size? size,
  double textScale = 1.0,
}) => BlocProvider<UpdateCubit>.value(
  value: updates,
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

UpdateCubit _mockUpdates(List<Map<String, Object?>> releases) => UpdateCubit(
  client: MockClient((_) async => http.Response(jsonEncode(releases), 200)),
  version: () => '1.3.2',
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform showUpdatePrompt displays version pill and optional release notes at 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final updates = _mockUpdates(const []);
        addTearDown(updates.close);

        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: Builder(
                builder:
                    (context) => Column(
                      children: [
                        TextButton(
                          onPressed:
                              () => showUpdatePrompt(
                                context,
                                const VersionInfo(
                                  version: 'v2.0.0',
                                  url:
                                      'https://github.com/metaMMY07/LiteTale/releases/tag/v2.0.0',
                                  body: 'Bug fixes and polish.',
                                ),
                              ),
                          child: const Text('open-notes'),
                        ),
                        TextButton(
                          onPressed:
                              () => showUpdatePrompt(
                                context,
                                const VersionInfo(
                                  version: 'v2.0.1',
                                  url:
                                      'https://github.com/metaMMY07/LiteTale/releases/tag/v2.0.1',
                                  body: '   ',
                                ),
                              ),
                          child: const Text('open-empty'),
                        ),
                      ],
                    ),
              ),
            ),
            updates: updates,
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
            size: const Size(320, 640),
            textScale: 1.6,
          ),
        );

        await tester.tap(find.text('open-notes'));
        await tester.pumpAndSettle();

        expect(find.text('Update available'), findsOneWidget);
        expect(find.text('Update now?'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('update-prompt-version')),
          findsOneWidget,
        );
        expect(find.text('v2.0.0'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('update-prompt-notes')),
          findsOneWidget,
        );
        expect(find.text('Bug fixes and polish.'), findsOneWidget);
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();

        await tester.tap(find.text('open-empty'));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('update-prompt-version')),
          findsOneWidget,
        );
        expect(find.text('v2.0.1'), findsOneWidget);
        expect(find.byKey(const ValueKey('update-prompt-notes')), findsNothing);
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'AboutPage localizes update status messages at 320px @ 1.6x',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final current = _mockUpdates([
        {
          'tag_name': 'v1.3.2',
          'draft': false,
          'prerelease': false,
          'html_url':
              'https://github.com/metaMMY07/LiteTale/releases/tag/v1.3.2',
          'body': '',
        },
      ]);
      addTearDown(current.close);
      await current.checkUpdate(force: true, channel: 'stable');

      await tester.pumpWidget(
        _wrap(
          const AboutPage(),
          updates: current,
          theme: materialYouTheme(Brightness.light),
          size: const Size(320, 640),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Up to date'), findsOneWidget);

      final empty = _mockUpdates(const []);
      addTearDown(empty.close);
      await empty.checkUpdate(force: true, channel: 'stable');

      await tester.pumpWidget(
        _wrap(
          const AboutPage(),
          updates: empty,
          theme: materialYouTheme(Brightness.light),
          size: const Size(320, 640),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No releases on this channel'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

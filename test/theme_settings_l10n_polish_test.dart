import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/cubits/app_accent_cubit.dart';
import 'package:wild/cubits/font_settings_cubit.dart';
import 'package:wild/cubits/reader_background_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/novel/theme_cubit.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/settings/theme_paper_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/app_color_settings.dart';
import 'package:wild/widgets/launcher_icon_settings.dart';

Widget _wrap(
  Widget child, {
  required ThemeData theme,
  Locale locale = const Locale('en'),
  Size? size,
  double textScale = 1.0,
  String accent = 'iris',
}) {
  final accentCubit = AppAccentCubit()..emit(accent);
  return MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => ThemeCubit()),
      BlocProvider.value(value: accentCubit),
      BlocProvider(create: (_) => SettingsPreferencesCubit()),
      BlocProvider(create: (_) => ReaderBackgroundCubit()),
      BlocProvider(create: (_) => FontSettingsCubit()),
    ],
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
}

void main() {
  testWidgets(
    'SettingsSectionLabel and pickSettingsColor localize in English',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: Builder(
              builder:
                  (context) => Column(
                    children: [
                      const SettingsSectionLabel('应用'),
                      const SettingsSectionLabel('纸张'),
                      const SettingsSectionLabel('文本'),
                      TextButton(
                        onPressed:
                            () => pickSettingsColor(
                              context,
                              '自定义主题颜色',
                              Colors.blue,
                              hexInputBar: false,
                              labelTypes: const [],
                            ),
                        child: const Text('open-picker'),
                      ),
                    ],
                  ),
            ),
          ),
          theme: materialYouTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('App'), findsOneWidget);
      expect(find.text('Paper'), findsOneWidget);
      expect(find.text('Text'), findsOneWidget);

      await tester.tap(find.text('open-picker'));
      await tester.pumpAndSettle();
      expect(find.text('Custom accent color'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform ThemePaperPage localizes section labels & mode tiles',
      (tester) async {
        final size =
            platform == TargetPlatform.iOS
                ? const Size(390, 844)
                : const Size(320, 900);
        final scale = platform == TargetPlatform.iOS ? 1.0 : 1.6;
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            const ThemePaperPage(),
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
            size: size,
            textScale: scale,
            accent: platform == TargetPlatform.iOS ? 'ios-indigo' : 'iris',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('App'), findsOneWidget);
        expect(find.text('Always light'), findsOneWidget);
        expect(find.text('Always dark'), findsOneWidget);
        expect(find.text('System default'), findsOneWidget);
        expect(find.text('Paper'), findsOneWidget);
        if (platform == TargetPlatform.iOS) {
          expect(find.text('Indigo'), findsOneWidget);
        } else {
          expect(find.text('Iris'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform AppColorSettings localizes color names at 320px @ 1.6x',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          _wrap(
            const Scaffold(
              body: SingleChildScrollView(child: AppColorSettings()),
            ),
            theme:
                platform == TargetPlatform.iOS
                    ? iosGlassTheme(Brightness.light)
                    : materialYouTheme(Brightness.light),
            size: const Size(320, 740),
            textScale: 1.6,
            accent: platform == TargetPlatform.iOS ? 'ios-indigo' : 'custom:#336699',
          ),
        );
        await tester.pumpAndSettle();

        if (platform == TargetPlatform.iOS) {
          expect(find.text('Indigo'), findsOneWidget);
          expect(find.text('Red'), findsOneWidget);
          expect(find.text('Orange'), findsOneWidget);
          expect(find.text('Teal'), findsOneWidget);
        } else {
          expect(find.text('Iris'), findsOneWidget);
          expect(find.text('Sky blue'), findsOneWidget);
          expect(find.text('Custom color (selected)'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'LauncherIconSettings localizes icon labels at 320px @ 1.6x',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: SingleChildScrollView(child: LauncherIconSettings()),
          ),
          theme: materialYouTheme(Brightness.light),
          size: const Size(320, 740),
          textScale: 1.6,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Iris'), findsOneWidget);
      expect(find.text('Sky blue'), findsOneWidget);
      expect(find.text('Forest'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}

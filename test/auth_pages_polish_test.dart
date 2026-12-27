import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/auth_cubit.dart';
import 'package:wild/pages/login_page.dart';
import 'package:wild/pages/shelf_login_page.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/ios_solid_surface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget wrap({
    required TargetPlatform platform,
    required Widget child,
    double textScale = 1.0,
  }) {
    final theme =
        platform == TargetPlatform.iOS
            ? iosGlassTheme(Brightness.light)
            : materialYouTheme(Brightness.light);
    return MaterialApp(
      theme: theme,
      locale: AppStrings.simplified,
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

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform LoginPage toggles password visibility and handles narrow layouts cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        final cubit = AuthCubit(
          login:
              ({
                required username,
                required password,
                required checkcode,
              }) async {},
          preLoginState: () async => false,
          downloadCheckcode: () async => Uint8List(0),
        );
        addTearDown(cubit.close);
        await cubit.init();

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: BlocProvider.value(
              value: cubit,
              child: const LoginPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final passwordEditable = find.byType(EditableText).at(1);
        expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);

        await tester.tap(find.byKey(const ValueKey('login-password-toggle')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<EditableText>(passwordEditable).obscureText,
          isFalse,
        );

        await tester.tap(find.byKey(const ValueKey('login-password-toggle')));
        await tester.pumpAndSettle();
        expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);

        if (platform == TargetPlatform.iOS) {
          expect(find.byType(IosAccentPillButton), findsOneWidget);
        } else {
          expect(
            find.byWidgetPredicate((w) => w is FilledButton),
            findsOneWidget,
          );
        }

        // Narrow 320px @ 1.6x textScale has zero overflow.
        tester.view.physicalSize = const Size(320, 800);
        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.6,
            child: BlocProvider.value(
              value: cubit,
              child: const LoginPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );

    testWidgets(
      '$platform ShelfLoginPage renders styled error banner and native CTA cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 800);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          wrap(
            platform: platform,
            textScale: 1.4,
            child: ShelfLoginPage(
              login: (_, __) async => throw StateError('账号或密码错误'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final fields = find.byType(EditableText);
        await tester.enterText(fields.first, 'reader@example.com');
        await tester.enterText(fields.last, 'secret123');

        if (platform == TargetPlatform.iOS) {
          expect(find.byType(IosAccentPillButton), findsOneWidget);
          await tester.tap(find.byType(IosAccentPillButton));
        } else {
          expect(find.byType(FilledButton), findsOneWidget);
          await tester.tap(find.byType(FilledButton));
        }
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('shelf-login-error')), findsOneWidget);
        expect(find.text('账号或密码错误'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

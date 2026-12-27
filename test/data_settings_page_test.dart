import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/settings/data_settings_page.dart';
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
      '$platform DataSettingsPage groups export domains, guards empty selection, and switches modes cleanly',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          wrap(
            platform: platform,
            child: const DataSettingsPage(initialExport: true),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('snapshot-domain-bookshelves')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('snapshot-domain-reading')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('snapshot-domain-settings')),
          findsOneWidget,
        );
        expect(find.text('保存到文件'), findsOneWidget);

        // Uncheck all 3 domains -> primary action becomes disabled.
        for (final id in ['bookshelves', 'reading', 'settings']) {
          await tester.tap(find.byKey(ValueKey('snapshot-domain-$id')));
          await tester.pumpAndSettle();
        }
        if (platform == TargetPlatform.iOS) {
          final btn = tester.widget<CupertinoButton>(
            find.descendant(
              of: find.byType(IosAccentPillButton),
              matching: find.byType(CupertinoButton),
            ),
          );
          expect(btn.onPressed, isNull);
        } else {
          final btn = tester.widget<FilledButton>(
            find.descendant(
              of: find.byKey(const ValueKey('snapshot-primary-action')),
              matching: find.byWidgetPredicate((w) => w is FilledButton),
            ),
          );
          expect(btn.onPressed, isNull);
        }

        // Re-check one -> enabled again.
        await tester.tap(find.byKey(const ValueKey('snapshot-domain-reading')));
        await tester.pumpAndSettle();
        if (platform == TargetPlatform.iOS) {
          final btn = tester.widget<CupertinoButton>(
            find.descendant(
              of: find.byType(IosAccentPillButton),
              matching: find.byType(CupertinoButton),
            ),
          );
          expect(btn.onPressed, isNotNull);
        } else {
          final btn = tester.widget<FilledButton>(
            find.descendant(
              of: find.byKey(const ValueKey('snapshot-primary-action')),
              matching: find.byWidgetPredicate((w) => w is FilledButton),
            ),
          );
          expect(btn.onPressed, isNotNull);
        }

        // Switch to import mode -> domain checkboxes hidden, CTA changes.
        await tester.tap(find.text('导入数据'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('snapshot-domain-bookshelves')),
          findsNothing,
        );
        expect(find.text('选择快照文件'), findsOneWidget);

        // Narrow 320px @ 1.6x textScale & wide 1024px have zero overflow.
        for (final (size, scale) in [
          (const Size(320, 800), 1.6),
          (const Size(1024, 900), 1.0),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpWidget(
            wrap(
              platform: platform,
              textScale: scale,
              child: const DataSettingsPage(initialExport: true),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }
}

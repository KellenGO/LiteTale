import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/reader_images.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/platform_controls.dart';
import 'package:wild/widgets/reader_quote_card.dart';

Widget card({String quote = '灯火越过桥面。', bool dark = false}) => MaterialApp(
  theme:
      dark
          ? iosGlassTheme(Brightness.dark)
          : materialYouTheme(Brightness.light),
  home: ReaderQuoteCardPage(
    bookTitle: '夜间列车',
    excerpt: quote,
    mark: ReaderMark(
      id: 'test',
      createdAt: DateTime(2026, 12, 28),
      location: const ReaderMarkLocation(
        (aid: '1', cid: '2'),
        '第一章',
        ReaderMarkAxis.text,
        0,
      ),
      quote: quote,
      note: '私人笔记',
      color: ReaderMarkColor.blue,
    ),
  ),
);

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      '$platform private notes are opt-in, paper and long quote paging work at 320px',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 1.6;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          card(quote: '风吹过长桥。🌿' * 80, dark: platform == TargetPlatform.iOS),
        );
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('私人笔记')), findsNothing);
        expect(find.byKey(const ValueKey('quote-next')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('quote-next')));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('quote-paper-sage')));
        await tester.pumpAndSettle();
        expect(find.textContaining('2 / '), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('quote-note')));
        await tester.tap(find.text('附上笔记'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('私人笔记')), findsOneWidget);
        expect(find.textContaining('1 / '), findsOneWidget);
        await tester.tap(find.text('附上笔记'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('私人笔记')), findsNothing);
        expect(tester.takeException(), isNull);
      },
      variant: TargetPlatformVariant.only(platform),
    );
  }

  testWidgets(
    'exports real PNG, locks duplicate saves and handles native results',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 950);
      addTearDown(tester.view.reset);
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      late Completer<void> received;
      String result = 'cancelled';
      messenger.setMockMethodCallHandler(ReaderImageExporter.channel, (
        call,
      ) async {
        calls.add(call);
        received.complete();
        return result;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(
          ReaderImageExporter.channel,
          null,
        ),
      );
      await tester.pumpWidget(card());
      await tester.pumpAndSettle();
      Future<void> save(String key) async {
        final button = tester.widget<AppButton>(find.byKey(ValueKey(key)));
        await tester.runAsync(() async {
          received = Completer<void>();
          button.onPressed!();
          button.onPressed!();
          await received.future.timeout(const Duration(seconds: 5));
        });
        await tester.pumpAndSettle();
      }

      await save('quote-export');
      expect(calls.single.method, 'export');
      expect(calls.single.arguments['mime'], 'image/png');
      expect(find.text('已导出图片'), findsNothing);
      final bytes = calls.single.arguments['bytes'] as Uint8List;
      final png = ByteData.sublistView(bytes);
      expect(png.getUint32(16), 1080);
      expect(png.getUint32(20), 1440);
      result = 'saved';
      await save('quote-save');
      expect(calls.length, 2);
      expect(calls.last.method, 'save');
      expect(find.text('已保存到相册'), findsOneWidget);
      await tester.tap(find.text('附上笔记'));
      await tester.pumpAndSettle();
      result = 'exported';
      await save('quote-export');
      expect(calls.last.arguments['bytes'], isNot(orderedEquals(bytes)));
      expect(find.text('已导出图片'), findsOneWidget);
      await tester.tap(find.text('附上笔记'));
      await tester.pumpAndSettle();
      result = 'failed';
      await save('quote-save');
      expect(calls.last.arguments['bytes'], orderedEquals(bytes));
      expect(find.text('保存失败，请重试'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

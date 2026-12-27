import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/cubits/comics/comic_reader_cubit.dart';
import 'package:wild/cubits/comics/comic_repository_scope.dart';
import 'package:wild/widgets/comics/comic_reader_view.dart';

void main() {
  final content = ComicChapterContent(
    chapter: const ComicChapter(
      site: ComicSite.copy,
      comicId: 'book',
      id: 'chapter',
      groupId: 'default',
      index: 0,
      name: 'Chapter',
      size: 29,
    ),
    pages: List.generate(
      29,
      (i) => ComicImage(
        site: ComicSite.copy,
        comicId: 'book',
        chapterId: 'chapter',
        index: i,
        url: 'https://cdn/$i.png',
      ),
    ),
  );
  final bytes = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
  );
  final images = {
    for (final image in content.pages)
      image.index: ComicPageImageState(
        data: ComicImageBytes(page: image, bytes: bytes, mimeType: 'image/png'),
      ),
  };

  testWidgets(
    'strip stays still when the initial image leaves the cache window',
    (tester) async {
      tester.view.physicalSize = const Size(600, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final states = {...images};
      final reports = <int>[];
      var page = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder:
                  (context, rebuild) => ComicReaderView(
                    content: content,
                    pageStates: {...states},
                    currentPage: page,
                    mode: ComicReaderMode.verticalStrip,
                    broker: null,
                    onPageChanged:
                        (i) => rebuild(() {
                          reports.add(i);
                          page = i;
                          states.removeWhere(
                            (index, _) => (index - i).abs() > 10,
                          );
                        }),
                    onLoadPage: (i) async {
                      await Future<void>.delayed(
                        const Duration(milliseconds: 32),
                      );
                      rebuild(() => states[i] = images[i]!);
                    },
                    onRetryPage: (_) async {},
                    onToggleMenu: () {},
                    onPreviousChapter: () {},
                    onNextChapter: () {},
                  ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          MemoryImage(bytes),
          tester.element(find.byType(ComicReaderView)),
        ),
      );
      await tester.pumpAndSettle();
      final position =
          tester.state<ScrollableState>(find.byType(Scrollable)).position;
      for (var i = 1; i <= 11; i++) {
        position.jumpTo(i * 600.0 + 200);
        await tester.pump();
        if (i < 11) await tester.pump();
      }
      for (var i = 0; i < 16; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getTopLeft(find.byKey(const ValueKey('strip-chapter-11'))).dy,
          -200,
          reason: 'frame $i',
        );
      }
      expect(reports, List.generate(11, (i) => i + 1));
    },
  );

  testWidgets(
    'continuous strip progress acknowledgement never snaps the scroll back to a page boundary',
    (tester) async {
      tester.view.physicalSize = const Size(400, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var page = 0;
      late StateSetter rebuild;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ComicReaderView(
                  content: content,
                  pageStates: images,
                  currentPage: page,
                  mode: ComicReaderMode.verticalStrip,
                  broker: SourceVerificationBroker(),
                  onPageChanged: (i) => setState(() => page = i),
                  onRetryPage: (_) async {},
                  onToggleMenu: () {},
                  onPreviousChapter: () {},
                  onNextChapter: () {},
                );
              },
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => precacheImage(
          MemoryImage(bytes),
          tester.element(find.byType(ComicReaderView)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ComicReaderView), const Offset(0, -550));
      await tester.pumpAndSettle();
      expect(page, greaterThan(0));
      final focused = find.byKey(ValueKey('strip-chapter-$page'));
      expect(
        tester.getTopLeft(focused).dy.abs(),
        greaterThan(25),
        reason:
            'A progress echo must preserve the fractional position within an image.',
      );
      rebuild(() => page = 15);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('strip-chapter-15')),
        findsOneWidget,
        reason:
            'Explicit seeks still reach pages beyond the old five-page preview.',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}

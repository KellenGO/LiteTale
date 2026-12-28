import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/theme/ios_glass_theme.dart';
import 'package:wild/widgets/apple_reader_panel.dart';
import 'package:wild/src/rust/wenku8/models.dart' show Chapter, Volume;
import 'package:wild/widgets/reader_chapter_sheet.dart';
import 'package:wild/widgets/comics/comic_reader_menus.dart';

void main() {
  for (final (comic, descending) in [
    (false, false),
    (true, false),
    (true, true),
  ]) {
    testWidgets(
      'native directory controls and stable selection (comic=$comic, descending=$descending)',
      (tester) async {
        AppleReaderPanel.debugAvailableOverride = true;
        final calls = <MethodCall>[];
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(AppleReaderPanel.channel, (
          call,
        ) async {
          calls.add(call);
          return null;
        });
        addTearDown(() {
          AppleReaderPanel.debugAvailableOverride = null;
          messenger.setMockMethodCallHandler(AppleReaderPanel.channel, null);
        });
        String? picked;
        await tester.pumpWidget(
          MaterialApp(
            theme: iosGlassTheme(Brightness.dark),
            home: Builder(
              builder:
                  (context) => Scaffold(
                    body: TextButton(
                      onPressed: () async {
                        if (comic) {
                          final chapter = await showComicChapterPickerSheet(
                            context,
                            chapters: [
                              for (final i in [0, 1])
                                ComicChapter(
                                  site: ComicSite.copy,
                                  comicId: 'book',
                                  id: 'c$i',
                                  groupId: 'main',
                                  index: i,
                                  name: 'Chapter $i',
                                ),
                            ],
                            currentChapterId: 'c1',
                            reverseOrder: descending,
                          );
                          picked = chapter?.id;
                        } else {
                          final chapter = await showReaderChapterSheet(
                            context,
                            volumes: [
                              Volume(
                                id: 'v',
                                title: 'Vol',
                                chapters: [
                                  for (final i in [0, 1])
                                    Chapter(
                                      aid: 'a',
                                      cid: 'c$i',
                                      title: 'Chapter $i',
                                      url: '',
                                    ),
                                ],
                              ),
                            ],
                            currentAid: 'a',
                            currentCid: 'c0',
                          );
                          picked = chapter?.cid;
                        }
                      },
                      child: const Text('open'),
                    ),
                  ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final present =
            calls.lastWhere((c) => c.method == 'present').arguments as Map;
        final config = present['configuration'] as Map;
        final labels = config['directory'] as Map;
        expect(labels['search'], '搜索章节');
        expect(labels['clear'], '清除搜索');
        expect(labels['locate'], '定位当前章节');
        expect(labels['initialDescending'], descending);
        final rows =
            ((config['sections'] as List).single as Map)['rows'] as List;
        expect(rows.first['title'], descending ? 'Chapter 1' : 'Chapter 0');
        expect(rows.first['value'], !comic || descending);
        await messenger.handlePlatformMessage(
          AppleReaderPanel.channel.name,
          AppleReaderPanel.channel.codec.encodeMethodCall(
            MethodCall('dismissed', {
              'session': present['session'],
              'selection': {'id': rows.last['id']},
            }),
          ),
          (_) {},
        );
        await tester.pumpAndSettle();
        expect(picked, descending ? 'c0' : 'c1');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }
}

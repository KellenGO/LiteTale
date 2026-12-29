import 'dart:io';

import 'package:wild/sources/source_api.dart' as api;
import 'package:flutter_test/flutter_test.dart';
import 'package:wild/services/weread_book_search.dart';
import 'package:wild/src/rust/wenku8/models.dart';

void main() {
  test('cold Wenku8 search uses downloaded files and normalized offsets', () async {
    final root = await Directory.systemTemp.createTemp('weread-search-');
    api.setWenkuDownloadRoot(root.path);
    addTearDown(() async {
      api.setWenkuDownloadRoot(null);
      await root.delete(recursive: true);
    });
    final dir = await Directory('${root.path}/download/123').create(recursive: true);
    await File('${dir.path}/chapter_456').writeAsString('开头\r\n  \r\n甲\t星空');
    final result = await searchBookOffline(
      volumes: [
        Volume(id: '1', title: '卷', chapters: [
          Chapter(title: '章', url: '', cid: '456', aid: '123'),
          Chapter(title: '缺失', url: '', cid: '457', aid: '123'),
        ]),
      ],
      query: '星空',
      currentAid: '123',
      currentCid: '455',
      currentChapterText: null,
      loadChapterText: api.readCachedReaderChapterText,
    ).last;
    expect(result.availableCount, 1);
    expect(result.matches.single.offset, '开头\n甲 '.length);
    expect(await api.readCachedReaderChapterText('../123', '456'), isNull);
  });

  final volumes = [
    Volume(
      id: 'v1',
      title: '第一卷',
      chapters: [
        Chapter(title: '第一章 黎明', url: '', cid: 'c1', aid: 'book1'),
        Chapter(title: '第二章 星空', url: '', cid: 'c2', aid: 'book1'),
        Chapter(title: '第三章 远航', url: '', cid: 'c3', aid: 'book1'),
      ],
    ),
  ];

  test('searches current and cached chapters and skips unavailable ones', () async {
    const c1 = '黎明之前，主角抬头望向窗外的星空，想起了远方的约定。';
    const c2 = '<!--image-->https://example.com/a.jpg<!--image-->第二章里星空再次出现。';
    final results = await searchBookOffline(
      volumes: volumes,
      query: '星空',
      currentAid: 'book1',
      currentCid: 'c1',
      currentChapterText: c1,
      loadChapterText: (aid, cid) async => cid == 'c2' ? c2 : null,
    ).last;

    expect(results.done, isTrue);
    expect(results.scannedCount, 3);
    expect(results.availableCount, 2);
    expect(results.matches.length, 2);

    // Hit 1 offset maps directly to original c1 string
    final h1 = results.matches[0];
    expect(h1.cid, 'c1');
    expect(c1.substring(h1.offset, h1.offset + h1.matchLength), '星空');
    expect(
      h1.snippet.substring(
        h1.snippetMatchStart,
        h1.snippetMatchStart + h1.snippetMatchLength,
      ),
      '星空',
    );

    // Hit 2 offset skips image marker cleanly and maps to original c2 string
    final h2 = results.matches[1];
    expect(h2.cid, 'c2');
    expect(c2.substring(h2.offset, h2.offset + h2.matchLength), '星空');
    expect(h2.snippet.contains('<!--image-->'), isFalse);
  });

  test('empty query terminates immediately with zero hits', () async {
    final results = await searchBookOffline(
      volumes: volumes,
      query: '   ',
      loadChapterText: (_, _) async => '不应被读取',
    ).last;

    expect(results.done, isTrue);
    expect(results.matches, isEmpty);
    expect(results.scannedCount, 0);
  });

  test('supports cancellation mid-scan', () async {
    var loads = 0;
    final results = await searchBookOffline(
      volumes: volumes,
      query: '测试',
      loadChapterText: (_, _) async {
        loads++;
        return '测试文本';
      },
      isCancelled: () => loads >= 1,
    ).last;

    expect(results.done, isTrue);
    expect(loads, 1);
  });

  bool hasLoneSurrogate(String s) {
    for (var i = 0; i < s.length; i++) {
      final u = s.codeUnitAt(i);
      if ((u & 0xFC00) == 0xD800) {
        if (i + 1 >= s.length || (s.codeUnitAt(i + 1) & 0xFC00) != 0xDC00) {
          return true;
        }
        i++;
      } else if ((u & 0xFC00) == 0xDC00) {
        return true;
      }
    }
    return false;
  }

  test('keeps UTF-16 surrogate pairs intact at snippet boundaries and matches regex-special literals', () async {
    // Place an emoji (2 UTF-16 code units) right across hit - 24 and hitEnd + 40.
    final before = '${'前' * 5}😀${'甲' * 23}';
    final after = '${'乙' * 39}🚀${'后' * 5}';
    final text = '$before[a-z](.*)+?$after';
    final results = await searchBookOffline(
      volumes: volumes,
      query: '[a-z](.*)+?',
      currentAid: 'book1',
      currentCid: 'c1',
      currentChapterText: text,
      loadChapterText: (_, _) async => null,
    ).last;

    expect(results.matches, hasLength(1));
    final hit = results.matches.first;
    expect(hasLoneSurrogate(hit.snippet), isFalse);
    expect(
      hit.snippet.substring(
        hit.snippetMatchStart,
        hit.snippetMatchStart + hit.snippetMatchLength,
      ),
      '[a-z](.*)+?',
    );
    expect(
      text.substring(hit.offset, hit.offset + hit.matchLength),
      '[a-z](.*)+?',
    );
  });
}

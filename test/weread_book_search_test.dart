import 'package:flutter_test/flutter_test.dart';
import 'package:wild/services/weread_book_search.dart';
import 'package:wild/src/rust/wenku8/models.dart';

void main() {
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
}

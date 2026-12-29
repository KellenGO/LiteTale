import 'dart:async';

import 'package:wild/src/rust/wenku8/models.dart';

/// One offline text match inside a chapter, with UTF-16 offset mapped back to
/// the original chapter string so jumps land on the exact page or paragraph.
class WeReadSearchMatch {
  const WeReadSearchMatch({
    required this.aid,
    required this.cid,
    required this.chapterTitle,
    required this.offset,
    required this.matchLength,
    required this.snippet,
    required this.snippetMatchStart,
    required this.snippetMatchLength,
  });

  final String aid;
  final String cid;
  final String chapterTitle;
  final int offset;
  final int matchLength;
  final String snippet;
  final int snippetMatchStart;
  final int snippetMatchLength;
}

class WeReadSearchProgress {
  const WeReadSearchProgress({
    required this.matches,
    required this.scannedCount,
    required this.availableCount,
    required this.totalCount,
    required this.done,
  });

  final List<WeReadSearchMatch> matches;
  final int scannedCount;
  final int availableCount;
  final int totalCount;
  final bool done;
}

typedef OfflineChapterTextLoader = Future<String?> Function(String aid, String cid);

final RegExp _imageMarkerPattern = RegExp(
  r'<!--image-->.*?<!--image-->',
  dotAll: true,
);

/// Strips `<!--image-->...<!--image-->` markers while tracking the original
/// UTF-16 index for each emitted code unit so search hits always jump accurately.
({String plain, List<int> offsetMap}) _stripImageMarkersWithMap(String raw) {
  final buffer = StringBuffer();
  final offsets = <int>[];
  var cursor = 0;
  for (final match in _imageMarkerPattern.allMatches(raw)) {
    if (match.start > cursor) {
      for (var i = cursor; i < match.start; i++) {
        final unit = raw.codeUnitAt(i);
        buffer.writeCharCode(unit);
        offsets.add(i);
      }
    }
    if (buffer.isNotEmpty) {
      buffer.write(' ');
      offsets.add(match.start);
    }
    cursor = match.end;
  }
  if (cursor < raw.length) {
    for (var i = cursor; i < raw.length; i++) {
      buffer.writeCharCode(raw.codeUnitAt(i));
      offsets.add(i);
    }
  }
  return (plain: buffer.toString(), offsetMap: offsets);
}

String _collapseWhitespace(String input) =>
    input.replaceAll(RegExp(r'\s+'), ' ').trim();

int _safeUtf16Start(String s, int index) {
  final clamped = index.clamp(0, s.length);
  if (clamped > 0 &&
      clamped < s.length &&
      (s.codeUnitAt(clamped) & 0xFC00) == 0xDC00 &&
      (s.codeUnitAt(clamped - 1) & 0xFC00) == 0xD800) {
    return clamped - 1;
  }
  return clamped;
}

int _safeUtf16End(String s, int index) {
  final clamped = index.clamp(0, s.length);
  if (clamped > 0 &&
      clamped < s.length &&
      (s.codeUnitAt(clamped - 1) & 0xFC00) == 0xD800 &&
      (s.codeUnitAt(clamped) & 0xFC00) == 0xDC00) {
    return clamped + 1;
  }
  return clamped;
}

/// Scans available (current + cached / local EPUB) chapters strictly offline
/// and yields progressive match batches. Supports cancellation via stream
/// subscription cancel or returning `true` from [isCancelled].
Stream<WeReadSearchProgress> searchBookOffline({
  required List<Volume> volumes,
  required String query,
  required OfflineChapterTextLoader loadChapterText,
  String? currentAid,
  String? currentCid,
  String? currentChapterText,
  bool Function()? isCancelled,
  int maxMatches = 200,
  int maxMatchesPerChapter = 40,
}) async* {
  final trimmed = query.trim();
  final needle = trimmed.toLowerCase();
  final chapters = [for (final volume in volumes) ...volume.chapters];
  if (needle.isEmpty || chapters.isEmpty) {
    yield WeReadSearchProgress(
      matches: const [],
      scannedCount: 0,
      availableCount: 0,
      totalCount: chapters.length,
      done: true,
    );
    return;
  }

  final matches = <WeReadSearchMatch>[];
  var scanned = 0;
  var available = 0;

  for (final chapter in chapters) {
    if (isCancelled?.call() == true || matches.length >= maxMatches) break;

    String? raw;
    if (chapter.aid == currentAid &&
        chapter.cid == currentCid &&
        currentChapterText != null &&
        currentChapterText.isNotEmpty) {
      raw = currentChapterText;
    } else {
      try {
        raw = await loadChapterText(chapter.aid, chapter.cid);
      } catch (_) {
        raw = null;
      }
    }

    scanned++;
    if (raw == null || raw.isEmpty) {
      if (scanned % 8 == 0) {
        yield WeReadSearchProgress(
          matches: List.unmodifiable(matches),
          scannedCount: scanned,
          availableCount: available,
          totalCount: chapters.length,
          done: false,
        );
        await Future<void>.delayed(Duration.zero);
      }
      continue;
    }

    available++;
    final mapped = _stripImageMarkersWithMap(raw);
    final plain = mapped.plain;
    final lower = plain.toLowerCase();
    var start = 0;
    var chapterHits = 0;
    final beforeCount = matches.length;

    while (chapterHits < maxMatchesPerChapter && matches.length < maxMatches) {
      final hit = lower.indexOf(needle, start);
      if (hit < 0) break;
      final hitEnd = (hit + needle.length).clamp(0, plain.length);
      final rawOffset =
          hit < mapped.offsetMap.length ? mapped.offsetMap[hit] : hit;
      final rawEnd =
          hitEnd > 0 && hitEnd - 1 < mapped.offsetMap.length
              ? mapped.offsetMap[hitEnd - 1] + 1
              : rawOffset + trimmed.length;

      final snippetStart = _safeUtf16Start(plain, hit - 24).clamp(0, hit);
      final snippetEnd = _safeUtf16End(plain, hitEnd + 40).clamp(
        hitEnd,
        plain.length,
      );
      final prefix = _collapseWhitespace(
        plain.substring(snippetStart, hit),
      );
      final matched = plain.substring(hit, hitEnd);
      final suffix = _collapseWhitespace(
        plain.substring(hitEnd, snippetEnd),
      );

      final leadEllipsis = snippetStart > 0 ? '…' : '';
      final trailEllipsis = snippetEnd < plain.length ? '…' : '';
      final snippet = '$leadEllipsis$prefix$matched$suffix$trailEllipsis';
      final snippetMatchStart = leadEllipsis.length + prefix.length;

      matches.add(
        WeReadSearchMatch(
          aid: chapter.aid,
          cid: chapter.cid,
          chapterTitle: chapter.title,
          offset: rawOffset,
          matchLength: (rawEnd - rawOffset).clamp(1, raw.length),
          snippet: snippet,
          snippetMatchStart: snippetMatchStart,
          snippetMatchLength: matched.length,
        ),
      );
      chapterHits++;
      start = hit + (needle.isEmpty ? 1 : needle.length);
    }

    if (matches.length > beforeCount || scanned % 8 == 0) {
      yield WeReadSearchProgress(
        matches: List.unmodifiable(matches),
        scannedCount: scanned,
        availableCount: available,
        totalCount: chapters.length,
        done: false,
      );
      await Future<void>.delayed(Duration.zero);
    }
  }

  yield WeReadSearchProgress(
    matches: List.unmodifiable(matches),
    scannedCount: scanned,
    availableCount: available,
    totalCount: chapters.length,
    done: true,
  );
}

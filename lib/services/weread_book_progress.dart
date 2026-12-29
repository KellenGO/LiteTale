import 'dart:math' as math;

import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/src/rust/wenku8/models.dart';

/// Whole-book chapter index & reading progress calculator shared across
/// paginated/scroll readers, footer, progress panel, and catalog drawer.
class WeReadBookProgress {
  WeReadBookProgress({
    required List<Volume> volumes,
    required this.currentAid,
    required this.currentCid,
    required double chapterFraction,
  }) : chapters = _flatten(volumes),
       chapterFraction = _clampFraction(chapterFraction) {
    final index = chapters.indexWhere(
      (chapter) => chapter.aid == currentAid && chapter.cid == currentCid,
    );
    chapterIndex = index < 0 ? 0 : index;
  }

  WeReadBookProgress._at(WeReadBookProgress current, double fraction)
    : chapters = current.chapters,
      currentAid = current.currentAid,
      currentCid = current.currentCid,
      chapterIndex = current.chapterIndex,
      chapterFraction = _clampFraction(fraction);

  static double _clampFraction(double value) =>
      value.isFinite ? value.clamp(0.0, 1.0) : 0.0;

  // Scrolling changes only the fraction, not the chapter list or index.
  WeReadBookProgress atFraction(double fraction) =>
      fraction == chapterFraction ? this : WeReadBookProgress._at(this, fraction);

  final List<Chapter> chapters;
  final String currentAid;
  final String currentCid;
  final double chapterFraction;
  late final int chapterIndex;

  static List<Chapter> _flatten(List<Volume> volumes) => [
    for (final volume in volumes) ...volume.chapters,
  ];

  int get totalChapters => chapters.length;
  bool get hasPrevious => chapterIndex > 0 && chapters.isNotEmpty;
  bool get hasNext =>
      chapters.isNotEmpty && chapterIndex < chapters.length - 1;

  Chapter? get currentChapter =>
      chapters.isEmpty ? null : chapters[chapterIndex];
  Chapter? get previousChapter =>
      hasPrevious ? chapters[chapterIndex - 1] : null;
  Chapter? get nextChapter => hasNext ? chapters[chapterIndex + 1] : null;

  double _fractionAt(double fraction) =>
      ((chapterIndex + fraction.clamp(0.0, 1.0)) / math.max(1, totalChapters))
          .clamp(0.0, 1.0);

  double get bookFraction => _fractionAt(chapterFraction);

  String percentAt(double fraction) =>
      '${(_fractionAt(fraction) * 100).toStringAsFixed(1)}%';

  String get bookPercentText => percentAt(chapterFraction);

  String formatFooterLabel({
    required String chapterPageText,
    required WeReadProgressDisplay mode,
  }) {
    final percent = bookPercentText;
    return switch (mode) {
      WeReadProgressDisplay.chapterAndBook =>
        chapterPageText.isEmpty ? percent : '$chapterPageText · $percent',
      WeReadProgressDisplay.bookPercentOnly => percent,
      WeReadProgressDisplay.chapterPagesOnly =>
        chapterPageText.isEmpty ? percent : chapterPageText,
    };
  }
}

/// Formats an offline per-book reading duration for WeRead book header cards.
/// Returns `null` under 1 minute so fresh books remain uncluttered.
String? formatWeReadBookReadingTime(int totalSeconds) {
  if (totalSeconds < 60) return null;
  final totalMinutes = totalSeconds ~/ 60;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours == 0) return '已读 $totalMinutes 分钟';
  if (minutes == 0) return '已读 $hours 小时';
  return '已读 $hours 小时 $minutes 分';
}

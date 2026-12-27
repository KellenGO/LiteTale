import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:wild/l10n/app_strings.dart';

enum HistoryRecencyBucket { today, yesterday, thisWeek, earlier }

HistoryRecencyBucket historyRecencyBucket(DateTime timestamp, DateTime now) {
  final nowDay = DateTime.utc(now.year, now.month, now.day);
  final itemDay = DateTime.utc(timestamp.year, timestamp.month, timestamp.day);
  final diff = nowDay.difference(itemDay).inDays;
  if (diff <= 0) return HistoryRecencyBucket.today;
  if (diff == 1) return HistoryRecencyBucket.yesterday;
  if (diff <= 6) return HistoryRecencyBucket.thisWeek;
  return HistoryRecencyBucket.earlier;
}

String historyRecencyLabelKey(HistoryRecencyBucket bucket) => switch (bucket) {
  HistoryRecencyBucket.today => '今天',
  HistoryRecencyBucket.yesterday => '昨天',
  HistoryRecencyBucket.thisWeek => '近 7 天',
  HistoryRecencyBucket.earlier => '更早',
};

sealed class HistoryTimelineEntry<T> {
  const HistoryTimelineEntry();
}

final class HistoryTimelineHeader<T> extends HistoryTimelineEntry<T> {
  const HistoryTimelineHeader(this.bucket, this.count);

  final HistoryRecencyBucket bucket;
  final int count;
}

final class HistoryTimelineItem<T> extends HistoryTimelineEntry<T> {
  const HistoryTimelineItem(this.item);

  final T item;
}

List<HistoryTimelineEntry<T>> groupHistoryByRecency<T>(
  List<T> items, {
  required DateTime Function(T item) timestampOf,
  DateTime? now,
}) {
  if (items.isEmpty) return const [];
  final current = now ?? DateTime.now();
  final result = <HistoryTimelineEntry<T>>[];
  var index = 0;
  while (index < items.length) {
    final bucket = historyRecencyBucket(timestampOf(items[index]), current);
    var end = index + 1;
    while (end < items.length &&
        historyRecencyBucket(timestampOf(items[end]), current) == bucket) {
      end++;
    }
    result.add(HistoryTimelineHeader<T>(bucket, end - index));
    for (var i = index; i < end; i++) {
      result.add(HistoryTimelineItem<T>(items[i]));
    }
    index = end;
  }
  return result;
}

String formatHistoryRelativeTime(
  BuildContext context,
  DateTime at, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final diff = current.difference(at);
  if (diff.inSeconds < 60 && !diff.isNegative) {
    return context.ui('刚刚');
  }
  if (diff.inMinutes >= 1 && diff.inMinutes < 60) {
    return context.uiFormat('{0} 分钟前', [diff.inMinutes]);
  }
  final bucket = historyRecencyBucket(at, current);
  final hhmm = DateFormat('HH:mm').format(at);
  if (bucket == HistoryRecencyBucket.today) {
    return context.uiFormat('今天 {0}', [hhmm]);
  }
  if (bucket == HistoryRecencyBucket.yesterday) {
    return context.uiFormat('昨天 {0}', [hhmm]);
  }
  if (at.year == current.year) {
    return DateFormat('MM-dd HH:mm').format(at);
  }
  return DateFormat('yyyy-MM-dd HH:mm').format(at);
}

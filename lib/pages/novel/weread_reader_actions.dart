import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:wild/cubits/reader_curl_cubit.dart';
import 'package:wild/cubits/weread_reader_settings_cubit.dart';
import 'package:wild/l10n/app_strings.dart';
import 'package:wild/pages/home/bookshelf_cubit.dart';
import 'package:wild/models/reader_mark.dart';
import 'package:wild/services/weread_book_progress.dart';
import 'package:wild/services/weread_book_search.dart';
import 'package:wild/widgets/weread/weread_catalog_drawer.dart';
import 'package:wild/widgets/weread/weread_reading_detail_sheet.dart';
import 'package:wild/widgets/weread/weread_search_sheet.dart';
import 'package:wild/settings/settings_preferences.dart';
import 'package:wild/sources/book_source.dart';
import 'package:wild/sources/source_api.dart' as source_api;
import 'package:wild/src/rust/wenku8/models.dart';
import 'package:wild/theme/weread_reader_theme.dart';
import 'package:wild/widgets/reader_mark_selection.dart';
import 'package:wild/widgets/reader_marks_panel.dart';
import 'package:wild/widgets/reader_speech_scope.dart';
import 'package:wild/widgets/weread/weread_book_info_sheet.dart';
import 'package:wild/widgets/weread/weread_bottom_bar.dart';
import 'package:wild/widgets/weread/weread_more_sheet.dart';
import 'package:wild/widgets/weread/weread_top_bar.dart';

import 'bottom_bar_height_cubit.dart';
import 'font_size_cubit.dart';
import 'font_weight_cubit.dart';
import 'left_padding_cubit.dart';
import 'line_height_cubit.dart';
import 'novel_downloading_page.dart';
import 'paragraph_spacing_cubit.dart';
import 'reader_display_session.dart';
import 'right_padding_cubit.dart';
import 'top_bar_height_cubit.dart';

/// The panel context survives repagination. Speech and toasts belong to
/// the visible reader view, which may be replaced while a sheet is open.
class WeReadReaderActions {
  WeReadReaderActions({
    required this.panelContext,
    required this.display,
    required this.novelInfo,
    required this.aid,
    required this.source,
    required this.volumes,
    required this.chapter,
    required this.palette,
    required this.marks,
  });

  final BuildContext panelContext;
  final ReaderDisplaySession display;
  final NovelInfo novelInfo;
  final String aid;
  final SourceId source;
  final List<Volume> volumes;
  final ReaderMarkChapter chapter;
  final WeReadChromePalette palette;
  final ReaderMarkSelection marks;

  Future<WeReadSearchMatch?> search(String query, String? chapterText) =>
      showWeReadSearchSheet(
        panelContext,
        volumes: volumes,
        source: source,
        palette: palette,
        currentAid: chapter.aid,
        currentCid: chapter.cid,
        currentChapterText: chapterText,
        initialQuery: query,
        recentQueries:
            weReadSettingsOf(panelContext, listen: false).recentSearchQueries,
        onRecordQuery: (q) => display.update((c) => c.withSearchQuery(q)),
        onClearRecentQueries:
            () => display.update((c) => c.clearSearchQueries()),
      );

  Future<void> readingDetail(VoidCallback openNotes) =>
      showWeReadReadingDetailSheet(
        panelContext,
        novelInfo: novelInfo,
        source: source,
        bookId: chapter.aid,
        stats: weReadBookStats(panelContext, chapter.aid),
        palette: palette,
        noteCount:
            marks.store.marks(marks.book).where((m) => !m.isBookmark).length,
        currentReadState:
            weReadSettingsOf(panelContext, listen: false).bookReadStates[chapter
                .aid],
        onSelectReadState:
            (state) =>
                display.update((c) => c.withBookReadState(chapter.aid, state)),
        onOpenNotes: openNotes,
      );

  Future<WeReadDrawerAction?> catalog({
    required int initialTab,
    required WeReadBookProgress progress,
    required bool bookmarked,
    required Future<void> Function() toggleBookmark,
    required bool Function(ReaderMarkLocation) isOnCurrentPage,
    int? Function(ReaderMark)? pageNumberForMark,
  }) {
    final stats = weReadBookStats(panelContext, chapter.aid);
    return showWeReadCatalogDrawer(
      panelContext,
      novelInfo: novelInfo,
      source: source,
      volumes: volumes,
      currentAid: chapter.aid,
      currentCid: chapter.cid,
      bookProgress: progress,
      palette: palette,
      markStore: marks.store,
      bookId: marks.book,
      isCurrentBookmarked: bookmarked,
      onToggleCurrentBookmark: toggleBookmark,
      pageNumberForMark: pageNumberForMark,
      isOnCurrentPage: isOnCurrentPage,
      initialTab: initialTab,
      readingTimeText: stats.totalSeconds >= 60 ? stats.shortDuration : null,
    );
  }

  WeReadTopBar topBar(
    BuildContext context, {
    required WeReadBookProgress Function() progress,
    required bool visible,
    required bool isBookmarked,
    required VoidCallback onToggleBookmark,
    required VoidCallback onSearch,
    required VoidCallback onStartAutoRead,
    required Future<void> Function() reloadChapter,
    required Future<void> Function() resetTypography,
    required Future<void> Function() onLayoutChanged,
  }) {
    Future<void> download() async {
      final nav = Navigator.of(panelContext);
      source_api.ExistsDownload? existing;
      try {
        existing = await source_api.existsDownload(novelId: aid);
      } catch (_) {
        // The download page also supports a first download.
      }
      if (!context.mounted || !nav.mounted) return;
      await nav.push<void>(
        MaterialPageRoute(
          builder:
              (_) => NovelDownloadingPage(
                novelId: aid,
                existsDownload: existing,
                novelInfo: novelInfo,
                volumes: volumes,
              ),
        ),
      );
    }

    void openSheet({required bool more}) {
      final bookProgress = progress();
      final items = marks.store.marks(marks.book);
      final bookmarks = items.where((item) => item.isBookmark).length;
      final time = weReadTimeText(panelContext, bookProgress.currentAid);
      final shelf = context.read<BookshelfCubit?>();
      final add =
          source != SourceId.localEpub &&
                  shelf != null &&
                  !shelf.state.isBookInBookshelf(aid)
              ? () => shelf.addToBookshelf(aid)
              : null;
      if (!more) {
        unawaited(
          showWeReadBookInfoSheet(
            panelContext,
            novelInfo: novelInfo,
            source: source,
            bookProgress: bookProgress,
            palette: palette,
            readingTimeText: time,
            noteCount: items.length - bookmarks,
            bookmarkCount: bookmarks,
            showAddToShelf: add != null,
            onAddToShelf: add,
          ),
        );
        return;
      }
      unawaited(
        showWeReadMoreSheet(
          panelContext,
          novelInfo: novelInfo,
          source: source,
          palette: palette,
          bookProgress: bookProgress,
          noteCount: items.length - bookmarks,
          bookmarkCount: bookmarks,
          showAddToShelf: add != null,
          onAddToShelf: add,
          readSettings: () => weReadSettingsOf(panelContext, listen: false),
          onUpdateSettings: display.update,
          readPreferences:
              () => settingsPreferencesOf(panelContext, listen: false),
          onUpdatePreferences:
              (change) => unawaited(
                panelContext.read<SettingsPreferencesCubit?>()?.update(change),
              ),
          readPageEffect: () => panelContext.read<ReaderCurlCubit>().state,
          onSetPageEffect:
              (effect) => unawaited(
                panelContext.read<ReaderCurlCubit>().setEffect(effect),
              ),
          onStartAutoRead: onStartAutoRead,
          onStartSpeech: ReaderSpeechScope.actionOf(context).open,
          onDownloadOrReload: switch (source) {
            SourceId.localEpub => null,
            SourceId.wenku8 => download,
            _ => reloadChapter,
          },
          onExportNotes: () => _exportAllNotes(context, marks),
          onResetTypography: resetTypography,
          onLayoutChanged: onLayoutChanged,
          readingTimeText: time,
        ),
      );
    }

    return WeReadTopBar(
      visible: visible,
      title: novelInfo.title,
      palette: palette,
      isBookmarked: isBookmarked,
      onBack: () => Navigator.pop(context),
      onTapTitle: () => openSheet(more: false),
      onToggleBookmark: onToggleBookmark,
      onSearch: onSearch,
      onMore: () => openSheet(more: true),
    );
  }
}

Future<void> resetWeReadTypography(BuildContext ctx) async {
  await Future.wait([
    ctx.read<FontSizeCubit>().updateFontSize(weReadDefaultFontSize),
    if (ctx.read<FontWeightCubit?>() case final weight?)
      weight.updateWeight(weReadDefaultFontWeight),
    ctx.read<LineHeightCubit>().updateLineHeight(weReadDefaultLineHeight),
    ctx.read<ParagraphSpacingCubit>().updateSpacing(
      weReadDefaultParagraphSpacing,
    ),
    ctx.read<LeftPaddingCubit>().updatePadding(weReadDefaultHorizontalPadding),
    ctx.read<RightPaddingCubit>().updatePadding(weReadDefaultHorizontalPadding),
    ctx.read<TopBarHeightCubit>().updateHeight(weReadDefaultTopPadding),
    ctx.read<BottomBarHeightCubit>().updateHeight(weReadDefaultBottomPadding),
  ]);
}

void showWeReadToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message, textAlign: TextAlign.center),
      behavior: SnackBarBehavior.floating,
      duration: const Duration(milliseconds: 1400),
      margin: EdgeInsets.fromLTRB(
        48,
        0,
        48,
        MediaQuery.paddingOf(context).bottom +
            WeReadBottomBar.tabBarHeight +
            16,
      ),
      shape: const StadiumBorder(),
    ),
  );
}

Future<void> _exportAllNotes(
  BuildContext context,
  ReaderMarkSelection marks,
) async {
  await marks.store.load(marks.book).catchError((Object _) {});
  final items = marks.store.marks(marks.book);
  if (!context.mounted) return;
  if (items.isEmpty) {
    showWeReadToast(context, context.ui('这本书还没有划线或书签'));
    return;
  }
  await Clipboard.setData(ClipboardData(text: formatMarksAsMarkdown(items)));
  if (context.mounted) {
    showWeReadToast(
      context,
      context.uiFormat('已复制 {0} 条笔记与书签', [items.length]),
    );
  }
}

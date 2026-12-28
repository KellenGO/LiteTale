import 'package:wild/l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:wild/comics/comics.dart';
import 'package:wild/settings/settings_widgets.dart';
import 'package:wild/theme/material_you.dart';
import 'package:wild/widgets/apple_glass_chrome.dart';
import 'package:wild/widgets/apple_reader_panel.dart';
import 'package:wild/widgets/comics/comic_reader_menus.dart';
import 'package:wild/widgets/ios_top_bar_backdrop.dart';
import 'package:wild/widgets/reader_draggable_sheet.dart';

class ComicReadingLocation {
  const ComicReadingLocation(
    this.chapterId,
    this.pageIndex, {
    this.isPageBookmark = false,
  });
  final String chapterId;
  final int pageIndex;
  final bool isPageBookmark;
}

Future<ComicReadingLocation?> showComicReadingDirectory(
  BuildContext context, {
  required List<ComicChapter> chapters,
  required List<ComicPageBookmark> bookmarks,
  required String currentChapterId,
  required int currentPageIndex,
  required bool reverseOrder,
}) async {
  if (bookmarks.isEmpty) {
    final picked = await showComicChapterPickerSheet(
      context,
      chapters: chapters,
      currentChapterId: currentChapterId,
      reverseOrder: reverseOrder,
    );
    return picked == null ? null : ComicReadingLocation(picked.id, 0);
  }
  final ordered = reverseOrder ? chapters.reversed.toList() : chapters;
  final byId = <String, ComicReadingLocation>{};
  final markRows = <Map<String, Object?>>[];
  for (var i = 0; i < bookmarks.length; i++) {
    final loc = bookmarks[i].location;
    final id = 'page-bookmark:$i';
    byId[id] = ComicReadingLocation(
      loc.chapterId,
      loc.pageIndex,
      isPageBookmark: true,
    );
    markRows.add({
      'id': id,
      'kind': 'chapter',
      'title':
          '${loc.chapterName} · ${context.uiFormat('第 {0} 页', [loc.pageIndex + 1])}',
      'value':
          currentChapterId == loc.chapterId &&
          currentPageIndex == loc.pageIndex,
    });
  }
  final chapterRows = <Map<String, Object?>>[];
  for (final chapter in ordered) {
    final id = 'chapter:${chapter.id}';
    byId[id] = ComicReadingLocation(chapter.id, 0);
    chapterRows.add({
      'id': id,
      'kind': 'chapter',
      'title': chapter.name,
      'value': chapter.id == currentChapterId,
    });
  }
  if (usesAppleGlass && await AppleReaderPanel.available) {
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) {
      return null;
    }
    final selected = await AppleReaderPanel.show(
      context,
      configuration:
          () => {
            'title': context.ui('目录与书签'),
            'directory': AppleReaderPanel.directoryControls(
              context,
              descending: reverseOrder,
            ),
            'dark': Theme.of(context).brightness == Brightness.dark,
            'accent': Theme.of(context).colorScheme.primary.toARGB32(),
            'sections': [
              {'title': context.ui('页书签'), 'rows': markRows},
              {'title': context.ui('目录'), 'rows': chapterRows},
            ],
          },
    );
    return byId[selected?['id']];
  }
  if (!context.mounted) return null;
  final animate = !MediaQuery.disableAnimationsOf(context);
  final controller = ScrollController();
  final route = PageRouteBuilder<ComicReadingLocation>(
    transitionDuration: animate ? readerPanelSlideDuration : Duration.zero,
    reverseTransitionDuration:
        animate ? readerPanelSlideDuration : Duration.zero,
    pageBuilder: (context, _, _) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      return IosTopBarScaffold(
        backgroundColor: usesMaterialYou ? colors.surfaceContainerLow : null,
        appBar: settingsAppBar(context, context.ui('目录与书签')),
        body: ComicChapterPanel(
          chapters: chapters,
          descending: reverseOrder,
          currentChapterId: currentChapterId,
          scrollController: controller,
          onSelect:
              (chapter) =>
                  Navigator.pop(context, ComicReadingLocation(chapter.id, 0)),
          bookmarkCount: markRows.length,
          bookmarkBuilder: (context, index) {
            final row = markRows[index];
            final selected = row['value'] == true;
            if (!usesMaterialYou) {
              return ListTile(
                title: Text(row['title'] as String),
                selected: selected,
                leading: const Icon(Icons.bookmark),
                onTap: () => Navigator.pop(context, byId[row['id']]),
              );
            }
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Material(
                color:
                    selected
                        ? colors.secondaryContainer
                        : materialRaisedSurface(colors),
                borderRadius: BorderRadius.circular(materialInnerRadius),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  title: Text(
                    row['title'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  selected: selected,
                  selectedColor: colors.onSecondaryContainer,
                  tileColor: Colors.transparent,
                  selectedTileColor: Colors.transparent,
                  leading: Icon(
                    Icons.bookmark_rounded,
                    color:
                        selected ? colors.onSecondaryContainer : colors.primary,
                  ),
                  trailing:
                      selected
                          ? Icon(
                            Icons.check_rounded,
                            color: colors.onSecondaryContainer,
                          )
                          : null,
                  onTap: () => Navigator.pop(context, byId[row['id']]),
                ),
              ),
            );
          },
        ),
      );
    },
    transitionsBuilder:
        (_, animation, _, child) =>
            animate
                ? SlideTransition(
                  position: animation.drive(
                    Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).chain(CurveTween(curve: readerPanelSlideCurve)),
                  ),
                  child: child,
                )
                : child,
  );
  final picked = await Navigator.of(context).push(route);
  await route.completed;
  controller.dispose();
  return picked;
}

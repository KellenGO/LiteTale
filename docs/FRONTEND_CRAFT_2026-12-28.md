# LiteTale Overnight Frontend Craft Summary (2026-12-28)

Branch: `feat/frontend-craft-20261228` (branched from `feat/v1.3.2-overnight` @ `242317d`).

## Guardrails Verified
- `ios/Runner/AppleGlassPlugin.swift`: **untouched** (`v1.2.8test2` icon baseline preserved).
- `rust/` backend & user data: **untouched**.
- `feat/v1.3.2-overnight` and `main`: **untouched**.
- `AboutPage`: **no contributors added** (stays only in GitHub `main` README per `AGENTS.md`).
- Dual-platform parity (`usesAppleGlass` iOS + `usesMaterialYou` Android), light & dark themes, reduced-motion support, `zh-Hans` / `zh-Hant` / `en` localization, and narrow-screen `320px @ 1.6x–1.8x textScale` overflow checks across new suites.

## Completed Milestones (34 Milestones)

| # | Commit | Area | Key Improvements |
|---|--------|------|------------------|
| 1 | `2f3cb9a` | Paper & Typography | 5 light + 5 dark curated reading paper presets, alpha-aware WCAG contrast ratio + quiet `<4.5:1` warning pill, live typography preview & 4 presets |
| 2 | `3558691` | Reading Statistics | Day stepper + `回到今天` pill, interactive tap-to-inspect hourly chart, DST-safe current/longest streaks, daily average, ranked top books card |
| 3 | `715f618` | Marks Studio | Rounded accent-bar highlight cards, color + notes-only filters, search (≥4 items), single-quote copy, Markdown clipboard export |
| 4 | `e40d00f` | Downloads & Fonts | Summary bar, status filters, retry-failed action, 4px progress bars, pull-to-refresh; interactive font specimen (sample texts + sizes). Fixed 12px status pill overflow at `320px @ 1.6x` |
| 5 | `1cfa5e0` | History & Search | Recency timeline buckets (`今天/昨天/本周/更早`) with relative times across novel/comic/mixed history; iOS search clear button parity, result summary & grouped recent searches |
| 6 | `428b9b5` | Offline Info, TTS & About | Responsive download detail stats + progress bar + collapsible volume cards; live 1s `MM:SS` TTS sleep countdown with tabular figures; tappable copy-version on About |
| 7 | `fd31e87` | Picker, Logs & Account | Per-volume bulk download toggle skipping saved chapters; severity-filtered logs viewer with clipboard copy; dual-platform localized account hero |
| 8 | `429f10f` | Data Snapshot | `IosTopBarScaffold`, native iOS sliding segmented control, grouped export domains, status banners & `IosAccentPillButton` |
| 9 | `55c8382` | Auth Pages | Password visibility toggle, unified error banners, iOS parity across Wenku8/Light Shelf/Comic auth pages. Fixed 59px `_buildRetryButton` overflow at `320px @ 1.6x` |
| 10 | `4cf334b` | Directory, Reviews & Category | Inline chapter search, locate-current & reverse-order controls in `ReaderChapterPanel`; `ReviewsPage` full l10n + copy-comment action; `CategoryPage` pull-to-refresh & iOS mode l10n |
| 11 | `96f3e89` | Cache Gauge & Comic Panels | Proportional storage breakdown bar (`详情/正文/图片`) + full l10n in `CacheSettingsPage` (fixed 5.6px iOS double-inset overflow); comic directory quick controls; comic comments copy & native panel l10n |
| 12 | `d6e83ad` | Rule Import, EPUB & Articlelist | Bulk select/deselect toggle + iOS parity in `RuleImportPreviewPage` (fixed 38px Android / 89px iOS overflow); 4px progress bar & l10n in `EpubImportPanel` (fixed 9.5px overflow); fixed infinite spinner bug on empty `ArticlelistPage` |
| 13 | `619adb5` | Image Viewer & Discovery | Full l10n + tap-to-dismiss feedback pill in `ReaderImageViewer`; localized iOS segments in `ComicHomePage`; `SearchOnlySourceNotice` dual-platform button & l10n |
| 14 | `1546705` | Comic Catalog & Shelf Catalog | Search by name/key, bulk select-all on filtered view, 4px import progress bar & tinted error banner in `ComicCatalogPage`; auto-pagination + empty pull-to-refresh + iOS l10n in `ShelfCatalogPage`; `ComicDetailPage` snackbar l10n |
| 15 | `df22677` | Source Pickers & Comic Settings | Instant search in `showDiscoverySourcePickerSheet` (when >6 sources) + badge l10n; header search toggle in `showSourcePicker` (keeps initial Scrollable clean); scrollable empty states; localized `ComicReaderSettingsPanel` description |
| 16 | `eff5459` | Comic Search & Recovery Card | `IosTopBarScaffold` + pull-to-refresh + `已找到 {0}(+) 部` summary in `ComicSearchPage`; `SourceAccessRecoveryCard` full l10n + `IosSolidCard` surface; localized `SourceWebsiteLink` chapter action |
| 17 | `e9cdd77` | Comic History Timeline & Novel Detail l10n | Recency timeline headers + relative timestamps in `ComicHistoryView` / `ComicHistoryEntryCard` (consistent with `HistoryPage`), deterministic `now` forwarding from `HistoryPage`, localized iOS semantics label, and `NovelInfoPage` error snackbar l10n |
| 18 | `5fdbb84` | Wenku8 Discovery Refresh & Detail Copy | Pull-to-refresh parity on `ToplistPage` & `ArticlelistPage` (both populated and empty states); `BookDetailsView` long-press title copy + iOS metadata l10n (`Anime adaptation`, `Updated ...`) + fixed double translation |
| 19 | `038e296` | TTS Voice Panel & Comic Detail Copy | Active preview spinner per voice row, tinted error banner, API key visibility toggle & full l10n in `showListeningVoicePanel` / `_QwenSettingsDialog`; `ComicDetailPage` long-press title copy + `'已锁定'` l10n |
| 20 | `4bffa0d` | Source Input, Recovery & Typography l10n | Paste/clear buttons & empty-submit guard in `showSourceInput`; `BiliRecoveryButton` l10n; `HuanmengVerificationPage` iOS parity & tinted error banner; localized `_TypographyLivePreview` specimen paragraphs |
| 21 | `e8c1d97` | Reactive Bookshelf Search & Verification Pages | `BookshelfSearchField` reactive clear button via `ValueListenableBuilder`; full l10n (21 keys) & iOS `IosAccentPillButton` CTA parity on `BiliVerificationPage` and `Wenku8VerificationPage` |
| 22 | `c345e74` | Comic Discovery Polish & Picker/Input Regression Fixes | Full l10n, `RefreshIndicator.adaptive`, `AppEmptyState`, pagination error recovery, rank auto-pagination & iOS `IosSolidCard` topics in `ComicHomePage`; localized `文库8` banner prefix in `bookshelf_classic_page.dart`; fixed `_ComicRecommendTab` / `_ComicHorizontalSection` narrow header overflow; fixed Milestone 15 (`showDiscoverySourcePickerSheet` search toggle) & Milestone 20 (`showSourceInput` confirm action) regressions caught by `test/comics/ui/` |
| 23 | `1b80e3b` | Comic Source Manager & Local EPUB Library Polish | Tinted dismissible `_ComicSourceErrorBanner`, concise `Venera · <version>` / `Pixiv` subtitles (hiding numeric timestamps), instant search (>4 sources) with resettable empty state, and dual-platform login password visibility toggle in `ComicSourceManagerPage` / `ImportedComicSourceSettingsPage`; completed `LocalEpubLibraryPage` l10n (9 new keys), enabled non-iOS clear button, and tinted Android error banner |
| 24 | `1be637c` | Theme Paper & Reading Statistics l10n Sweep | Localized remaining untranslated `SettingsEntry` title/option strings in `ThemePaperPage` (`内置纸张/自定义图片`, `选择浅色/深色背景`, `尚未选择/已保存在应用中`, `默认阅读字体`), `pickSettingsColor` dialog title in `settings_widgets.dart`, and all `_Metric` labels / `{0} 次` / `{0} 天` readouts in `ReadingStatisticsPage` |
| 25 | `7200183` | Update Prompt, About Status & Source Labels Polish | Added tabular version pill + bounded scrollable release-notes preview to `showUpdatePrompt` (Android & iOS, `320px @ 1.6x` safe); localized `AboutPage` update status messages & replaced uncaught `_launchUrl` throws with quiet snackbar feedback; localized `全部书源`, `{0}（导入）`, and `{0}（漫画）` source picker labels across `HistoryPage`, `BookshelfPage`, and `BookshelfClassicPage` (3 new keys) |
| 26 | `5bc3c41` | Theme, Accent Colors, Icons & Shared Settings l10n | Localized `SettingsSectionLabel`, `pickSettingsColor` confirm button (both iOS & Android), `ThemePaperPage` `_ThemeModeTile` & accent option readouts, `AppColorSettings` color names & `自定义颜色（已选择）`, and `LauncherIconSettings` labels/semantics (12 new keys); fixed 340px landscape overflow in `pickSettingsColor` via `portraitOnly: true` |
| 27 | `9227475` | Numeric Dialog, Reader Section iOS Chrome & Comic Library Error Guards | Localized `_NumericSettingDialog` validation error (`请输入有效数字`) and cleared error on edit; refined `AppTextField` iOS error text spacing (`bodySmall` + `top: 4`); upgraded `ReaderSettingsSectionPage` to `IosTopBarScaffold`; guarded `ComicBookshelfView.removeBookmark` & `ComicHistoryEntryCard.onDelete` with localized error snackbars (`未能删除历史记录，请重试。`) |
| 28 | `dce24c0` | Zero Raw Chinese `Text` Literals & Font Warning Banner | Localized final raw Chinese `Text(...)` literals in `lib/` (`main.dart` `分类`/`完结`, `comic_repository_scope.dart` `拷贝漫画初始化失败：{0}`/`重试`, `screen_up_on_reading_property.dart`, `screen_up_on_scroll_property.dart`; **0 remaining**) and upgraded `FontSettingsPage` `restoreWarning` to a tinted `errorContainer` banner (`font-restore-warning`) |
| 29 | `c23ba91` | Full l10n Audit & Missing `ThemePaperPage` Descriptions | Automated audit across `lib/` verified **0 missing** direct `context.ui`/`uiFormat` keys and **0 remaining** raw Chinese UI literals (`Text`, `SnackBar`, `tooltip`, `hintText`, `labelText`, `placeholder`, `semanticsLabel`); added the 6 missing indirect `ThemePaperPage` `SettingsEntry.description` keys (**1,197 unique keys** total) |
| 30 | `2012aab` | Unified Error Banners & Form Error Spacing | Upgraded the final 2 bare error labels (`LocalEpubCollectionsPage`, `RuleImportPreviewPage` with dismiss action) to tinted `errorContainer` banners and refined `AppDropdownButtonFormField` iOS error spacing (`bodySmall` + `top: 4`) to match `AppTextField` |
| 31 | `5794428` | iOS Local Shelf Polish, Page Badge l10n & Search Pull-to-Refresh | Upgraded `LocalEpubLibraryPage` `_iosShelf` error block to a tinted `errorContainer` banner and empty state to contextual `AppEmptyState` (`SliverToBoxAdapter`); localized local comic/PDF page-count badge (`{0} · {1} 页`) with tabular figures; added `RefreshIndicator.adaptive` pull-to-refresh parity and localized timeout error (`搜索超时，请检查网络后重试`) to `SearchPage` (**1,199 unique l10n keys**) |
| 32 | `33d5fc7` | ReviewsPage iOS Top Bar Backdrop Parity | Upgraded `ReviewsPage` (the last scrolled comment/list route still using bare `Scaffold`) to `IosTopBarScaffold` for frosted iOS top bar parity while preserving exact Android/iOS avatar and content geometry |
| 33 | `03e94e6` | SearchPage `initState` l10n Fix | Resolved `SearchPage` timeout l10n lazily inside `onTimeout` to avoid calling `Localizations.of` during `initState()` when `initialSearchKey` is provided (fixes 3 `bili_recovery_button_test.dart` failures caught by the final sweep) |
| 34 | `2b3cfa1` | Native Design System Cohesion Pass | Added `AppCompactSearchField`, `AppCompactIconButton`, `AppFilterPill`, and `AppStatusBanner` in `platform_controls.dart`; aligned SwiftUI `AppleReaderPanel` directory bar (capsule search + circular locate/reverse matching inset-grouped `Form`), novel/comic directory sheets, all remaining search fields, 5 ad-hoc filter pill bars, 4 raw `OutlinedButton`s in `ComicHomePage`, logs/marks/preview cards, and 10 error/status banners with authentic iOS (`usesAppleGlass`) & Android (`usesMaterialYou`) tokens. Added `test/ui_design_cohesion_test.dart` |

## Real Pre-Existing Bugs Fixed
- `NovelDownloadPage`: 12px horizontal overflow in status pill at `320px @ 1.6x`.
- `LoginPage._buildRetryButton`: 59px overflow at `320px @ 1.6x`.
- `CacheSettingsPage` (`_CacheStorageOverview`): 5.6px iOS overflow due to double horizontal inset inside `LeftAlignedScrollView`.
- `RuleImportPreviewPage`: 38px Android / 89px iOS header overflow at `320px @ 1.6x` in English.
- `EpubImportPanel`: 9.5px narrow-screen English overflow with `Details` + close actions side-by-side.
- `ArticlelistPage`: infinite spinner when `ArticlelistLoaded(novels: [], hasMore: false)`.
- `showDiscoverySourcePickerSheet`: 43px overflow on localized `'Imported source'` badge pill at `320px @ 1.6x`.
- `showSourcePicker`: 50px vertical overflow on search empty state at `320px @ 1.6x` (fixed with `SingleChildScrollView`).
- `ComicHomePage` (`_ComicRecommendTab` / `_ComicHorizontalSection`): 338px heading Row overflow at `320px @ 1.6x` (fixed with `Expanded` + ellipsis).
- `showDiscoverySourcePickerSheet`: search input pushed 7th default discovery option off-screen at `800×600` (fixed by moving search behind `discovery-source-search-toggle`).
- `showSourceInput`: disabling confirm button broke immediate submit-after-`enterText` flows in `ComicSourceManagerPage` tests (fixed by keeping confirm enabled while guarding empty/whitespace inside `_submit()`).
- `pickSettingsColor`: 340px horizontal overflow inside the 360px-maxWidth dialog on landscape screens (fixed with `portraitOnly: true` on `ColorPicker`).

## Verification
- Static analysis: `flutter analyze lib test` → **No issues found!** (4.1s).
- Localization audit (`lib/l10n/messages.dart`, UTF-8): **1,199 unique keys, 0 duplicates**; 0 missing direct keys; 0 remaining raw Chinese UI literals.
- Final full repository non-live test sweep (after Milestone 34 `2b3cfa1`, **all 232 non-live files recursively** including `test/comics/` in 4 batches):
  - Batch 1 (58 files): **+465 passed, 2 skipped, 0 failed**
  - Batch 2 (58 files): **+489 passed, 0 skipped, 0 failed**
  - Batch 3 (58 files): **+442 passed, 2 skipped, 0 failed**
  - Batch 4 (58 files): **+473 passed, 5 skipped, 0 failed**
  - Total: **1,869 passed, 9 skipped, 0 failed**
- Earlier sweep (after Milestone 33 `03e94e6`, 230 files recursively): **1,852 passed, 9 skipped, 0 failed**.
- Earlier sweep (after Milestone 28, 230 files recursively): **1,851 passed, 9 skipped, 0 failed**.
- Earlier sweep (after Milestone 23, 227 files recursively): **1,838 passed, 9 skipped, 0 failed**.
- Earlier sweep (after Milestone 17, 179 top-level files): **1,561 passed, 9 skipped, 0 failed**.
- Earlier sweep (after Milestone 13, 175 top-level files): **1,548 passed, 9 skipped, 0 failed**.
- Protected paths diff (`git diff --stat feat/v1.3.2-overnight..HEAD -- ios/Runner/AppleGlassPlugin.swift rust/`): **empty**.

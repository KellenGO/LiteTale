# iOS 微信读书风格阅读器（2026-12-29）

分支：`feat/ios-weread-reader-20261229`（基于 `feat/reading-journal-20261229` @ `2bfd6a8`）

## 目标与范围
- 仅在 iOS（`usesAppleGlass`）启用复刻微信读书阅读界面的 UI、交互与操作逻辑；**Android / 桌面端原有阅读界面分支完全保留不变**。
- **仅保留纯离线可用功能**，不含书友想法、热评、共读、书圈、赠书、购买/会员等生态功能。
- 统一适配 **本地上传书籍（`SourceId.localEpub`，含文本与 CSS 分页 EPUB）** 与 **所有在线书源（Wenku8 / Bili / LNovel / 幻梦 / 导入规则源）**，同时覆盖 **分页模式（`ReaderPage`）** 与 **连续滚动模式（`HtmlReaderPage`）**。
- **`ios/Runner/AppleGlassPlugin.swift` 保持零改动**（保留既有原生玻璃图标基准）。

## 核心架构与文件清单

### 主题、设置与原生桥接
- `lib/theme/weread_reader_theme.dart`：7 套微信读书纸张/护眼/夜间/纯黑主题（均通过 ≥ 6:1 对比度校验）、`WeReadChromePalette` 自适应配色与 3 档间距预设。
- `lib/cubits/weread_reader_settings_cubit.dart`：`litetale.weread_reader_v1` 持久化设置（亮度/跟随系统、护眼模式及强度、左侧点击翻下一页、页眉、时间电量、页脚进度格式、自动翻页间隔、常亮、下拉书签、记忆浅/深色主题、字体预设）。
- `ios/Runner/AppDelegate.swift`（仅扩展现有 `methods` 通道，+24 行）：新增 `getScreenBrightness`、`setScreenBrightness`、`getBatteryStatus`。
- `lib/services/ios_device_reader_bridge.dart`：`IosDeviceReaderBridge` 与 `WeReadBrightnessSession`（捕获进入前亮度、切后台/退出/切回系统时自动恢复，不可用时无缝降级软件调光）。

### 全书进度与纯离线搜本书
- `lib/services/weread_book_progress.dart`：多卷扁平章节进度、`bookPercentText` 与三种页脚格式。
- `lib/sources/source_api.dart`：新增 `readCachedReaderChapterText`（仅读内存缓存、本地 EPUB 或磁盘缓存，绝不发起网络请求）。
- `lib/services/weread_book_search.dart`：`searchBookOffline` 流式离线搜索（剥离 `<!--image-->` 标记并保留准确 UTF-16 原文偏移，支持取消与渐进返回）。

### 阅读画布与微信读书控件（`lib/widgets/weread/`）
- `weread_reader_header.dart` & 可选 `showPhoneHeader`（`reader_viewport_layout.dart`、`reader_paper_view.dart`）：分页模式随页翻动展示当前章节名；滚动模式顶部轻量渐变页眉，适配横屏刘海/灵动岛安全区并实时跟随左右边距与字体预设。
- `weread_reader_footer.dart`：左侧 `HH:mm` 时钟 + 自绘 iOS 风格 `WeReadBatteryGlyph`（充电绿闪电 / ≤20% 低电红色 / 无电量数据自动隐藏），右侧按所选格式展示本章/全书进度；滚动模式支持底部渐变防穿透与横屏安全区。
- `weread_eye_care_overlay.dart`：护眼暖色叠加层与无原生亮度时的软件暗化降级层。
- `weread_pull_bookmark_host.dart`：分页模式右上角下拉添加/移除书签丝带（触发阈值 `56pt` 伴随触感反馈），导出共用 `WeReadBookmarkCornerRibbon` 在分页与滚动模式沉浸阅读时展示右上角燕尾角标丝带，拉出或开启控件/选区时自动隐藏。
- `weread_chrome_controller.dart`：统一管理内联子面板与「返回上一位置」跳转锚点（`ReaderPage` 中已提升至 `_ReaderView` 之上，避免调字号/弹键盘重排丢失面板与锚点）。
- `weread_top_bar.dart`：返回、可点击书名（直达离线书籍信息弹层）、响应式「加入书架」胶囊（仅未入架的在线书源显示，加入后即时隐藏）、听书、书签切换、搜本书、更多。
- `weread_bottom_bar.dart`：5-Tab 底栏（目录 / 进度 / 主题 / 字体 / 夜间或日间）、内联子面板与「返回上一位置」悬浮条；显式 `AnimationController` 驱动首次滑入与反向收起。
- `weread_progress_panel.dart`：「本章 / 全书」双模式进度条、上一章 / 下一章、拖动实时预览高亮胶囊与释放提交。
- `weread_theme_panel.dart`：打开或切回系统时自动同步真实系统亮度、7 套纸张色卡（`SingleChildScrollView + Row` 适配大字号）、护眼开关及色温滑块（与自定义背景图同时开启时自动换行防挤压）、自定义背景图。
- `weread_font_panel.dart`：`A-` / 字号滑块 / `A+`、字体（致宋体 / 系统黑体 / 自定义导入；通过 `resolveWeReadReaderFontFamily` 显式覆盖自定义字体）、字重（细 / 标准 / 粗）、紧凑/适中/宽松/自定义间距卡片（自定义滑杆松手提交重排）、翻页方式（仿真 / 覆盖 / 平移 / 上下滚动；`forcePaged` 书籍自动禁用上下滚动并提示）；滚动模式切换字号/排版后保持当前阅读偏移锚点，章末配备微信读书风格「本章完 / 上一章 / 下一章」卡片。
- `weread_book_info_sheet.dart`：离线书籍信息弹层（封面、作者、来源、状态、阅读进度、累计本地阅读时长、划线与书签计数、标签、简介、可选加入书架按钮），可从顶栏书名、抽屉顶部书卡或「更多」弹层顶部书卡打开。
- `weread_catalog_drawer.dart`：左侧滑出抽屉（目录 / 笔记 / 书签三 Tab 含实时计数徽标、在线已缓存章圆点、章节搜索高亮、自适应高度摘录竖条、笔记关键词搜索与按时间/按章节排序、筛选与一键清除、单条复制与 Markdown 导出；书签 Tab 支持按时间/按章节排序、`当前页` 角标、左滑删除及删除后实时同步当前页按钮状态）。
- `weread_selection_menu.dart`：深色 `#222428` 悬浮划线菜单（`复制 / 划线 / 写想法 / 搜本书` + 3 种样式 + 5 色 + 想法预览）与底部本地想法编辑器；通过 `lib/widgets/reader_marks_panel.dart` 在 iOS 启用。
- `weread_search_sheet.dart`：持久化最近搜索历史（最多 8 条、去重、支持清空）、结果命中 `当前章` 标签与 200 条上限提示；`weread_more_sheet.dart`（含文库8离线下载直达 `NovelDownloadingPage` 与可点击书籍详情卡）、`weread_auto_read_bar.dart`（分页自动翻页倒计时细条 + 速度一致的 `−`/`+` 调节与暂停/退出；滚动模式联动 `AutoScrollCubit`）。

### 实时模式切换与路由集成
- `lib/pages/novel/reader_route.dart`：新增 `NovelReaderHost`，同一路由内实时切换分页 ↔ 滚动并保留当前章节与阅读偏移。
- `lib/pages/novel/reader_page.dart`、`lib/pages/novel/html_reader_page.dart`、`lib/pages/novel/reader_cubit.dart`：完整接入上述组件与生命周期恢复；所有提示统一为浮动在 5-Tab 底栏上方的短时 toast。
- iPad 宽屏（`1024×768`）底部面板与 Tab 居中限宽 `720pt`，各底部弹层与想法编辑器居中限宽 `640pt`。

## 自动化验证（Windows Host）
- `flutter analyze lib test`：**No issues found!**
- 新增测试套件：
  - `test/weread_reader_theme_and_settings_test.dart`
  - `test/weread_book_search_test.dart`
  - `test/weread_brightness_session_test.dart`
  - `test/weread_ios_reader_ui_test.dart`（含 `320×568 @ 1.4×` 全面板压力测试、横屏 `844×390` 刘海/Home 条安全区、首次展开动画中点断言）
  - `test/weread_ios_reader_integration_test.dart`（在线书源 + 本地 EPUB + `NovelReaderHost` 实时切换 + iPad `1024×768` OLED 深色双页）
- 仅更新 `test/reader_marks_test.dart` 与 `test/reader_tap_zones_test.dart` 中针对被替换旧 iOS 胶囊/原生表单 UI 的断言，所有 Android 断言原样通过。
- 全套 reader/WeRead/EPUB/settings 回归：**520/520 通过**；书架/历史/详情/玻璃/首页/漫画/搜索回归：**101/101 通过**（2 个 opt-in 实网跳过）。

## 待实体 iOS 设备验收项
- Windows 环境无法编译 Xcode / 连接真机，以下项目待 iOS 构建与实机验收：
  1. `AppDelegate.swift` 原生 `UIScreen.main.brightness` 与 `UIDevice.batteryLevel` 真实硬件读写与切后台恢复。
  2. 真实 iPhone SE / Pro / Pro Max / iPad 上的下拉书签丝带手感、触感反馈与翻页手势仲裁。
  3. 致宋体 / 系统黑体切换及本地 CSS 分页 EPUB 页眉视觉对齐。
  4. 深色 OLED 与护眼模式暖色叠层在实体屏幕上的观感。

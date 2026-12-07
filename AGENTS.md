# LiteTale 仓库规则

- 接手先看 `git status`。不要覆盖或暂存现有改动，不得批量删除文件或目录；确需删除时只处理一个明确路径，批量删除由用户处理。不要自行封装、发布、推送或合并。
- 不把 fixture、模拟器、构建产物当成真机或真实受限源的验收。汇报打包、模拟器、真机三项结果时分别给证据，包与检验要对应同一提交和运行。
- 平台范围以需求为准；改一端不要重做另一端。iOS 保留原生 UIKit 液态玻璃、原生阅读目录/设置与侧滑；不要为修复无关功能改既定图标、手势或动效。视觉、真机合成和手势需要对照，不凭 Widget 测试宣称通过。
- 读书与漫画按来源隔离。仅用当前书源，不混合账号、书架、搜索或历史。漫画已恢复；漫画页书签不等于整本收藏，必须能回到精确页。漫画预览不是完整一话。更改漫画阅读时按需查 [阅读器验收](docs/COMICS_REWORK_ACCEPTANCE_2026-12-05.md)；含漫画源 UI 或双端动效时再读 [对应交接](docs/COMIC_SOURCE_PIXIV_UI_2026-12-05.md)。
- 原站会话和书源账号应隔离；展示首页、关闭验证页或出现预览不能当作原请求恢复。不要放宽 Host 校验转发会话、绕过限流或自动重试登录写入。缓存和加载回归应覆盖失效、切源、迟到结果；不要为提速删掉 EPUB 完整性验证或改用户数据范围。
- 仅要定位构建入口时看 [Android 构建脚本](tools/build_android.ps1)、[Android APK 验证](tools/verify_android_apks.py)、[iOS 预览工作流](.github/workflows/ios-preview.yml)、[iOS 验收工作流](.github/workflows/ios-acceptance.yml)。涉及 Android 启动再看 [插件注册故障记录](docs/ANDROID_TEST4_STARTUP_FIX_2026-12-03.md)；涉及书源添加或备份则看当前实现和对应测试，不把旧 handoff 当成当前状态。
- 旧交接、版本回执和调查保留在 `docs/` 和 Git 历史；按子系统及日期查，不默认逐篇载入。旧根规则可用 `git show 235a627:AGENTS.md` 查对。

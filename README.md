# 英语阅读学习 App

[![CI](https://github.com/xwhGit/english-reading/actions/workflows/ci.yml/badge.svg)](https://github.com/xwhGit/english-reading/actions/workflows/ci.yml)

一款离线优先的英语阅读学习应用，支持文章分类浏览、沉浸式阅读、阅读进度恢复、生词收藏、正文单词高亮与数据埋点。基于 Flutter 构建，可在 iOS / Android / Web 运行。

## 演示视频

[完整演示视频（约 44 秒，iOS 模拟器录制）](https://github.com/xwhGit/english-reading/blob/main/demo/english-reading-full-demo.mp4) · [下载直链](https://raw.githubusercontent.com/xwhGit/english-reading/main/demo/english-reading-full-demo.mp4)

## 相关文档

- [产品需求文档](PRD-英语阅读学习App.md)
- [技术文档](技术文档.md)
- [评测方案](评测方案-英语阅读学习App.md)
- [评测总结](评测总结.md)
- [设计规范](design.md)
- [数据埋点方案](ANALYTICS.md)

## 技术栈

- **框架**：Flutter 3.50.1 / Dart 3.14.0
- **状态管理**：Riverpod
- **路由**：go_router
- **本地存储**：sqflite（SQLite，含 KV 配置表）
- **网络预留**：dio
- **动效**：flutter_animate + Flutter 内建动画（Hero / AnimationController）
- **测试**：flutter_test + integration_test

## 环境要求

- Flutter SDK 3.50.1 或兼容版本（含 Dart 3.14.0）
- iOS 开发：Xcode + iOS 模拟器或真机
- Android 开发：Android Studio + Android SDK + 模拟器或真机
- Web：任意现代浏览器

检查环境：

```bash
flutter doctor
```

## 启动项目

```bash
# 1. 进入项目目录
cd /Users/xwh/CodeBuddy/english-reading

# 2. 安装依赖
flutter pub get

# 3. 查看可用设备
flutter devices

# 4. 运行（在第一个可用设备上启动）
flutter run

# 指定设备运行
flutter run -d <device-id>
```

### 各平台运行

```bash
# iOS 模拟器
flutter run -d ios

# Android 模拟器 / 真机
flutter run -d android

# Web（Chrome）
flutter run -d chrome
```

### Mock 账号

登录页已预填测试账号，也可手动输入：

| 账号 | 密码 |
|------|------|
| `reader@example.com` | `123456` |
| `demo@example.com` | `123456` |

登录为本地 Mock 校验，Token 保存在 SQLite `app_config` 表，重启 App 保持登录态。也可在登录页点击「没有账号？立即注册」创建新账号，注册成功后自动登录；新账号同样保存在本地 `app_config` 表。设置页可退出登录。

## 调试

```bash
# 静态分析（当前 0 issue）
flutter analyze

# 运行组件测试（当前 66/66 通过）
flutter test

# 集成测试（真机 / 模拟器，自动重置登录态和阅读进度）
# 全量回归：只构建一次 APK（推荐，当前双端 8/8 通过）
flutter test integration_test/all_flows_test.dart
flutter test integration_test/animation_flow_test.dart

# 日常只跑改动相关的单文件
flutter test integration_test/auth_flow_test.dart
flutter test integration_test/article_list_flow_test.dart
flutter test integration_test/article_detail_flow_test.dart
flutter test integration_test/reading_progress_flow_test.dart
flutter test integration_test/vocabulary_flow_test.dart
flutter test integration_test/offline_flow_test.dart

# 埋点专项（事件模型 / 上报退避 / 调试面板 / 分析查询）
flutter test test/analytics_test.dart

# 离线链路：Android 先开启飞行模式，再跑用例；结束后关闭
adb -s emulator-5554 shell cmd connectivity airplane-mode enable
flutter test integration_test/offline_flow_test.dart -d emulator-5554
adb -s emulator-5554 shell cmd connectivity airplane-mode disable
# iOS 模拟器无 CLI 飞行模式，用例内用 HttpOverrides 拒绝所有 dart:io HTTP 请求
flutter test integration_test/offline_flow_test.dart -d <ios-device-id>

# 生词/离线集成测试会输出 SCREENSHOT_B64|<name>|<base64> 日志，宿主脚本可解码到 temp/screenshots/
# 需要截图排查 UI 时加上（输出到系统临时目录 english-reading-screenshots）
flutter test integration_test/all_flows_test.dart --dart-define=INTEGRATION_SCREENSHOTS=true

# 热重载：运行中输入 r
# 热重启：运行中输入 R

# 打开 DevTools（性能 / 网络 / Widget 树）
flutter pub global activate devtools
devtools
```

### 常用调试方式

- **UI 检查**：运行后在 DevTools 中打开 Widget Inspector；
- **动效帧率**：DevTools → Performance → 开启 `Repaint Rainbow` / `Performance Overlay`；
- **本地数据库**：`flutter run` 后使用 DevTools 或设备文件管理器定位应用沙盒中的 `english_reading.db`；
- **埋点调试**：事件落库在 `event_queue` 表，可查询待上报记录（`reported_at IS NULL`）；
- **离线验证**：Android 用 `adb -s emulator-5554 shell cmd connectivity airplane-mode enable/disable` 切换飞行模式；iOS 模拟器无 CLI 飞行模式，`integration_test/offline_flow_test.dart` 在用例入口注入 `HttpOverrides` 拒绝所有 `dart:io` HTTP 请求（生产代码无 `dio`/`http` 调用）。用例覆盖「冷启动种子缓存 → 列表筛选 → 详情正文 → 主题/字号 → 取词收藏 → 进度落库 → 幂等写入 → 重建恢复」，截图通过 `SCREENSHOT_B64` 回传解码到 `temp/screenshots/`。

### CI

`.github/workflows/ci.yml` 在 `main` 分支推送或 PR 时触发，固定 Flutter 3.50.1：

- **quality**：`flutter pub get` → `flutter analyze` → `flutter test`（66 项组件测试）；
- **build-android**：依赖 quality 通过后 `flutter build apk --release`，并把 APK 作为 Artifact 上传；
- 集成测试依赖真机/模拟器帧率与飞行模式，仍按上文在本地双端手动执行，不纳入 CI。

本地复现 CI 两条命令：

```bash
flutter analyze && flutter test
flutter build apk --release
```

## 构建发布包

```bash
# Android APK
flutter build apk --release

# Android App Bundle
flutter build appbundle --release

# iOS（需配置签名）
flutter build ios --release

# Web
flutter build web --release
```

### 打包、签名与上架思路

- **Android**：CI 已产出 `app-release.apk`。上架 Google Play 需改用 `flutter build appbundle --release`，在 `android/app/build.gradle.kts` 配置正式 `signingConfig`（当前 release 仍复用 debug 签名，仅便于本地安装），并创建 Play 开发者账号、填写商店元数据后上传 AAB；国内商店可直接上传签名 APK。
- **iOS**：需 Apple 开发者账号与 Distribution 证书/描述文件。Xcode 中确认 `DEVELOPMENT_TEAM` 与 `CODE_SIGN_STYLE`，执行 `flutter build ipa --release --export-options-plist=...` 生成 IPA，再通过 Transporter 上传 App Store Connect；TestFlight 可用于内测。
- **Web**：`flutter build web --release` 产物在 `build/web/`，可直接部署到任意静态托管（GitHub Pages / Nginx / CDN）。
- **版本管理**：`pubspec.yaml` 的 `version: 1.0.0+1` 为版本号与构建号来源，发版前递增构建号；Android `versionCode` / iOS `CFBundleVersion` 由 Flutter 自动映射。

## 项目结构

```
lib/
├── main.dart                 # 入口
├── app/                      # 应用壳与路由
├── core/                     # 常量与主题
├── data/                     # 模型 / 本地数据库 / DAO / 仓储
├── features/                 # 按功能模块组织的页面
│   ├── auth/                 # 登录
│   ├── home/                 # 首页
│   ├── article/              # 列表与详情
│   ├── vocabulary/           # 生词本
│   ├── settings/             # 设置
│   └── debug/                # 埋点调试面板（仅 Debug 构建）
├── shared/                   # 通用组件与动效辅助
└── analytics/                # 事件模型 / Tracker / 会话 / 上报器 / 分析查询

assets/data/seed_articles.json  # 首次启动种子数据
test/                           # 测试
```

详细说明见 [技术文档](技术文档.md)。

### 架构图与数据流

```mermaid
flowchart LR
  UI[features/* 页面] --> R[data/repositories 仓储]
  R --> DAO[data/local/daos DAO]
  DAO --> DB[(SQLite english_reading.db)]
  DAO --> CFG[app_config KV]
  SHARED[shared/* 组件与动效] --> UI
  CORE[core/* 主题与常量] --> UI
  APP[app/router.dart] --> UI
```

- `app/`：MaterialApp.router、主题与 go_router（含 `/home`、`/articles`、`/vocabulary`、`/settings` 四个 StatefulShell 分支）；
- `features/`：按业务模块组织页面，只依赖仓储抽象；
- `shared/`：ProgressRing、CollectButton、SkeletonLoader、AppTabBar、AppDrawer、CompletionCelebration、页面转场；
- `data/`：模型、DAO、仓储与 SQLite；所有写入本地完成，飞行模式下可用；
- `core/`：AppPalette、AppMotion、AppTheme 与全局常量。

### 本地表结构与索引

完整建表 SQL 见 `lib/data/local/schema.dart`，当前数据库版本为 2（v2 为 `event_queue` 增加 `next_retry_at` 支持退避），`onConfigure` 开启外键约束。

| 表 | 主键 | 关键字段 | 说明 |
|---|---|---|---|
| `articles` | `id` | `category`, `difficulty`, `content`, `word_count`, `published_at` | 种子文章正文与元数据 |
| `reading_progress` | `id` | `article_id`(UNIQUE), `scroll_offset`, `progress_percent`, `is_completed`, `total_read_seconds`, `updated_at` | 每篇一条，UPSERT 幂等 |
| `vocabulary` | `id` | `word`, `definition`, `article_id`, `source_offset`, `created_at` | 生词与原文字符偏移 |
| `event_queue` | `event_id` | `event_name`, `payload`, `created_at`, `retry_count`, `reported_at`, `next_retry_at` | 埋点队列，event_id 去重 + 失败退避 |
| `app_config` | `key` | `value` | Token、主题、字号等 KV |

索引：`idx_articles_category`（分类筛选）、`idx_vocabulary_word`（生词查询）、`idx_event_queue_reported`（待上报扫描）、`idx_event_queue_retry`（退避扫描）。

### 动效清单与参数

编号沿用 `temp/TODO.md` 第二节。与评测方案 3.7 的差异：本文档 ANIM-04=正文入场、05=进度、06=庆祝、07=收藏、08=Tab、09=骨架屏；评测方案 3.7 中 ANIM-04=进度、05=庆祝、06=收藏、07=Tab、08=骨架屏（无 09）。验收对照见 [评测总结](评测总结.md) 的映射表。

| 编号 | 触发点 | 时长 | 曲线 | 实现位置 | 可收敛 | Signal 用量 |
|---|---|---|---|---|---|---|
| ANIM-01 共享元素 | 卡片点击进详情 | Hero 默认约 300ms + 入场 360ms | `easeOutCubic` | `article_list_page.dart` / `article_detail_page.dart` | 是 | 0 |
| ANIM-02 手势返回 | 详情页左缘右滑 | 跟手无时长；取消回弹 220ms；完成 280ms | `easeOutCubic` / `easeInCubic` | `shared/animations/page_transitions.dart` + `app/router.dart` | 是 | 0 |
| ANIM-03 列表 stagger | 进入列表页 | 360ms，间隔 60ms | `easeOutCubic` | `article_list_page.dart` | 是 | 选中 Chip 2px 描边 |
| ANIM-04 正文入场 | 正文首次就绪 | 360ms | `easeOutCubic` | `article_detail_page.dart` | 是 | 0 |
| ANIM-05 进度动效 | 滚动推进 / 完成 | 220ms | `easeOutCubic` | `shared/widgets/progress_ring.dart` | 是 | 环形进度条 |
| ANIM-06 完成庆祝 | `isCompleted` 首次为 true | 600ms | `easeOutBack` | `shared/widgets/completion_celebration.dart` | 是 | 右上角 72×72 自绘图形，单屏 <5% |
| ANIM-07 收藏反馈 | 点击收藏 | 220ms | `easeOutBack` | `shared/widgets/collect_button.dart` | 是 | 2px 描边 + 3px 底块 |
| ANIM-08 Tab 指示器 | 主导航切换 | 220ms | `easeOutCubic` | `shared/widgets/app_tab_bar.dart` | 是 | 24×2 指示条 |
| ANIM-09 骨架屏 | 列表/正文加载态 | 1200ms（有限） | shimmer 默认 | `shared/widgets/skeleton_loader.dart` | 是 | 0 |
| HOME-01 首页入场 | 进入首页 | 360ms，间隔 70ms | `easeOutCubic` | `features/home/presentation/home_page.dart` | 是 | Hero 卡发丝线 + 推荐卡 28×2 条 |
| HOME-02 侧边栏入场 | 打开抽屉 | 220–360ms | `easeOutCubic` | `shared/widgets/app_drawer.dart` | 是 | 选中项 3×22 发丝条 |
| SETTINGS-01 设置项 stagger | 进入设置页 | 360ms，间隔 60ms | `easeOutCubic` | `features/settings/presentation/settings_page.dart` | 是 | 0 |
| VOCAB-01 生词卡渐入 | 进入生词本 | 360ms，间隔 60ms | `easeOutCubic` | `features/vocabulary/presentation/vocabulary_page.dart` | 是 | 0 |
| VOCAB-02 删除滑出 | 点击删除生词 | 220ms | `easeInCubic` | `features/vocabulary/presentation/vocabulary_page.dart` | 是 | 0 |
| WORD-03 目标词激活 | 生词本跳回原文 | 600ms | `easeOutCubic` | `features/article/presentation/article_rich_text.dart` | 是 | 背景高亮 0.60→0.30 + 加粗，随后保持可辨识 |

所有动画均为有限时长或状态驱动；组件测试用 `pumpAndSettle` 验证收敛。Signal 仅用于「正在发生」的小面积状态，未引入 Lottie、图片资源或无限循环动画。

### 动效性能与演示素材

帧时序数据与双端验证结果见 [`temp/animation_report.md`](temp/animation_report.md)。完整演示视频为 [`demo/english-reading-full-demo.mp4`](demo/english-reading-full-demo.mp4)（约 44 秒，iOS 模拟器录制，从应用首页打开画面开始，一镜到底覆盖侧边栏 stagger、分类/难度筛选、卡片 stagger、共享元素转场、单击解释与收藏、长按取词、字号/行距/主题切换、滚动进度与完成庆祝、分享反馈、跟手返回与回弹、生词本、跳回目标词高亮、设置页 stagger）。录制脚本见 `integration_test/demo_flow_test.dart`。另附双端各 10 张等价帧序列截图（位于 `temp/screenshots/`），覆盖共享元素转场、右滑返回、长按取词、收藏反馈、完成庆祝与 Tab 指示器：

- `android-gesture-back.png` / `ios-gesture-back.png`：拖动中列表页从左侧露出、详情页跟手右移；
- `android-celebration.png` / `ios-celebration.png`：完成态 Signal 小面积庆祝；
- `android-tab-indicator.png` / `ios-tab-indicator.png`：选中项切换后的指示器位置；
- `{android,ios}-motion-shared-element-{before,mid,after}.png`、`*-motion-long-press.png`、`*-motion-collect-feedback.png` 为相邻帧序列；
- `android-live-home.png`、`android-live-drawer.png`、`android-live-settings.png` 为新版首页、侧边栏与设置页实机截图。

### 埋点方案（已接入）

- 事件模型：21 个事件（20 个业务事件 + 1 个调试事件）覆盖打开 App、页面浏览、列表曝光、分类/难度切换、刷新、文章打开、本地命中、阅读时长与滚动深度、读完、单击解释/长按取词/收藏/删除/跳原文、分享、账号状态；公共参数含 `device_id`、`user_id`、`session_id`、`app_version`、`platform`、`ts`；
- 上报链路：业务调用 `AnalyticsTracker` 异步写入 `event_queue` → `AnalyticsUploader` 每批 20 条上报 → 成功写 `reported_at`、失败递增 `retry_count` 并写 `next_retry_at` 退避；冷启动与回前台自动补报，`event_id` 去重；
- 上报器为可替换的 `EventUploader`，默认 `MockEventUploader`（本地 sink + 可注入离线/失败），不产生真实网络请求；
- 会话切分 30s、阅读时长前台按秒落库每 30s 聚合上报；
- 调试入口：设置页 →「埋点调试」（Debug 构建）或路由 `/analytics-debug`，可查看队列、切换离线/失败、手动补报并查看近 7 日阅读时长与打开→读完漏斗；
- 完整事件字典、上报状态机、统计口径、SQL 与示例输出见 [ANALYTICS.md](ANALYTICS.md)。

## 种子数据

首次启动时自动将 `assets/data/seed_articles.json` 导入本地 SQLite；仅在文章表为空时导入，避免覆盖用户数据。新增文章可直接编辑该 JSON 文件（需保持 `id` 唯一）。

## 提交规范

提交信息采用 `<类型>(<范围>): <简要描述>` 格式，标题使用中文祈使句，不超过 50 字，结尾不加句号；范围可省略。

常用类型：

| 类型 | 含义 |
|------|------|
| `feat` | 新功能 |
| `fix` | 修复缺陷 |
| `docs` | 文档变更 |
| `style` | 格式调整（不影响逻辑） |
| `refactor` | 重构（不新增功能、不修复缺陷） |
| `perf` | 性能优化 |
| `test` | 测试相关 |
| `build` | 构建或依赖变更 |
| `ci` | CI 配置变更 |
| `chore` | 杂项（脚手架、配置等） |
| `revert` | 回滚提交 |

范围使用模块名，如 `阅读`、`生词本`、`数据库`、`文档`。正文与标题空行分隔，说明改动动机和要点；脚注可写关联 Issue 或破坏性变更（`BREAKING CHANGE: ...`）。

示例：

```
feat(阅读): 增加文章进度恢复能力

阅读页退出时保存位置，下次进入自动滚动到上次进度。
```

## 已知限制

- 当前业务数据为本地单数据源（SQLite + 内置种子），无在线同步：**网络恢复后业务数据上行 N/A**，也没有跨端冲突，因此无需版本号 / LWW；埋点侧另有一套 Mock 上报的退避与冷启动补报，`dio` 仅为后续真实上报预留，未接入主链路；
- 登录为本地 Mock 校验，非真实鉴权服务；
- 生词释义来自内置 Mock 词表（`lib/data/dictionary/mock_dictionary.dart`），未命中词表时使用带来源标注的语境释义占位，未接入在线词典；
- 埋点上报器为 Mock（本地 sink，可注入离线/失败），不产生真实网络请求；接后端时替换 `EventUploader` 实现即可；
- 搜索、AI 能力、多端小程序适配、提醒与后台同步等后续版本功能尚未实现；庆祝动效已按 `design.md` 自绘实现。

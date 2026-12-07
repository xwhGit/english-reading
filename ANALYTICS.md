# 数据埋点方案（Analytics Design）

> 适用版本：V1（纯本地方案） · 更新：2026-12-07
> 目标：在**无后端**前提下提供完整、可验证的埋点闭环——事件模型 → 本地队列 → 批量上报（Mock）→ 失败退避 → 冷启动补报 → 调试面板 → 分析查询。
> 实现代码：`lib/analytics/`；README 中保留速览，本文为完整规范。

---

## 1. 设计原则

1. **不阻塞 UI**：`track()` 为 fire-and-forget，所有 IO 异常在 Tracker 内吞掉，业务链路无感知。
2. **本地先落库**：事件先写 SQLite `event_queue`，上报失败不丢事件；无网络时照常记录。
3. **幂等**：`event_id` 由 UUID v4 生成并作为主键，`ConflictAlgorithm.ignore` 去重。
4. **可替换**：上报器抽象为 `EventUploader`，默认 `MockEventUploader`（本地 sink + 可注入失败/离线），后续接真实 HTTP 只需替换实现。
5. **口径可解释**：会话、阅读时长、曝光、滚动深度均在本文明确定义，调试面板可直接复核。

---

## 2. 事件模型

### 2.1 命名规范

- 全小写 `snake_case`，形如 `<对象>_<动作>`：`article_open`、`word_collect`。
- 事件名统一定义在 `lib/analytics/analytics_events.dart`，业务代码不得使用裸字符串。
- 参数名统一定义在同文件的 `AnalyticsParams`，避免拼写漂移。

### 2.2 公共参数（每条事件必带）

| 参数 | 类型 | 来源 | 说明 |
|---|---|---|---|
| `device_id` | String | `app_config.analytics_device_id`，首次生成 UUID v4 | 卸载重装视为新设备 |
| `user_id` | String? | `AuthController` 登录后写入上下文，未登录为 `anonymous` | 退出登录清空 |
| `session_id` | String | 每次会话开始生成 UUID v4 | 切后台超过 30s 后回前台生成新值 |
| `app_version` | String | `AppConstants.appVersion` | 与 pubspec version 一致 |
| `platform` | String | `defaultTargetPlatform` / `kIsWeb` | `ios` / `android` / `web` |
| `ts` | String | `DateTime.now().toIso8601String()` | 事件产生时间（非上报时间） |

### 2.3 事件字典

「必填」指该事件被触发时必须携带的参数（公共参数除外）。

| 事件名 | 触发点 | 必填参数 | 选填参数 | 幂等键 |
|---|---|---|---|---|
| `app_open` | 冷启动 / 切后台 >30s 回前台 | `reason`(`cold_start`/`resume`) | — | 每次会话一条 |
| `page_view` | 路由 push（GoRouter NavigatorObserver） | `route` | `previous_route` | 每次 push 一条 |
| `article_list_exposure` | 列表数据就绪且可见项 > 0 | `article_count` | `category`, `difficulty` | 每次筛选/加载一条 |
| `category_switch` | 点击分类 Chip | `category`（key，如 `tech`） | `previous_category` | — |
| `difficulty_switch` | 点击难度 Chip | `difficulty`（key） | `previous_difficulty` | — |
| `list_refresh` | 下拉刷新触发 | — | `article_count` | — |
| `article_open` | 从首页/列表/生词本进入详情 | `article_id`, `source`(`home`/`list`/`vocabulary`) | `category`, `difficulty` | — |
| `offline_hit` | 列表/详情读取本地 SQLite 命中 | `source`(`list`/`detail`) | `article_id` | — |
| `read_duration` | 前台阅读累计每 30s 聚合上报 | `article_id`, `seconds` | `progress_percent` | — |
| `scroll_depth` | 滚动深度每提升 10% | `article_id`, `depth_percent` | — | 同一档位仅一次 |
| `article_finish` | 首次阅读至底部（完成态从 false→true） | `article_id` | `read_seconds` | 每篇一条 |
| `word_lookup` | 长按取词浮层出现 | `word`, `article_id` | `source_offset` | — |
| `word_explain` | 单击有内置释义的词展示解释 | `word`, `article_id` | `source_offset` | 仅内置词表前 10 词 |
| `word_collect` | 生词收藏落库成功 | `word`, `article_id`, `source_offset` | `definition_source` | 同词同位置去重 |
| `word_delete` | 生词本删除成功 | `word`, `article_id` | — | — |
| `word_jump_source` | 从生词本跳回原文 | `word`, `article_id`, `source_offset` | — | — |
| `share` | 详情页点击分享（复制标题+链接） | `article_id`, `channel`(`clipboard`) | — | — |
| `login` / `register` / `logout` | 账号状态变化成功 | — | `user_id` | — |
| `analytics_debug_action` | 调试面板手动操作 | `action` | — | — |

> 说明：PDF 要求「分享」埋点，但 PRD 将社交分享列为暂不实现。本项目以**系统剪贴板复制**作为最小分享动作，覆盖埋点位置清单，不引入分享 SDK。

### 2.4 埋点位置清单 → 代码映射

| 场景 | 文件 | 位置 |
|---|---|---|
| 启动 / 会话切分 / 冷启动补报 | `lib/analytics/analytics_lifecycle.dart` | `AnalyticsLifecycle` observer |
| 路由曝光 | `lib/analytics/analytics_lifecycle.dart` | `AnalyticsRouteObserver.didPush` |
| 列表曝光 / 分类 / 难度 / 刷新 / 本地命中 | `lib/features/article/presentation/article_list_controller.dart` | `_fetch` / `setCategory` / `setDifficulty` / `refresh` |
| 首页卡片打开 | `lib/features/home/presentation/home_page.dart` | `_RecommendationCard.onTap` |
| 列表卡片打开 | `lib/features/article/presentation/article_list_page.dart` | `_ArticleCard.onTap` |
| 文章打开 / 本地命中 | `lib/features/article/presentation/article_detail_controller.dart` | `_fetch` |
| 阅读时长 / 滚动深度 / 完成 / 单击解释 / 长按取词 / 收藏 / 分享 | `lib/features/article/presentation/article_detail_page.dart`、`article_rich_text.dart` | `_flushReadingDuration` / `_onScroll` / `_observeCompletion` / `_handleWordTap` / `_handleWordLongPress` / `onCollect` / 分享按钮 |
| 生词删除 / 跳原文 | `lib/features/vocabulary/presentation/vocabulary_controller.dart`、`vocabulary_page.dart` | `remove` / `onTap` |
| 登录 / 注册 / 登出 | `lib/features/auth/presentation/auth_controller.dart` | `login` / `register` / `logout` |
| 调试面板操作 | `lib/features/debug/presentation/analytics_debug_page.dart` | 各按钮回调 |

---

## 3. 上报链路

```mermaid
flowchart LR
  UI[业务埋点] --> T[AnalyticsTracker 补全公共参数]
  T --> Q[(SQLite event_queue)]
  Q --> U[AnalyticsUploader.flush]
  U -->|批量 20 条| M[MockEventUploader]
  M -->|成功| OK[reported_at = now]
  M -->|失败/离线| FAIL[retry_count++<br>next_retry_at = now + backoff]
  FAIL --> Q
  OK --> D[调试面板 / 分析查询]
  L[冷启动 / 回前台] --> U
  P[面板手动补报] --> U
```

### 3.1 状态机

| 状态 | 条件 | 处理 |
|---|---|---|
| `pending` | `reported_at IS NULL` | 等待上报 |
| `ready` | `pending` 且 (`next_retry_at IS NULL` 或 `next_retry_at <= now`) | 可被批量取出 |
| `backoff` | `pending` 且 `next_retry_at > now` | 跳过，等待下次 flush |
| `reported` | `reported_at IS NOT NULL` | 保留至手动清理 |

### 3.2 失败退避

```
next_retry_at = now + min(backoffBase * 2^retry_count, 5min)
backoffBase 默认 5s（可通过 analyticsBackoffBaseProvider 覆盖，测试置 0）
```

- 离线由 `MockEventUploader.online` 模拟；面板切换为在线后手动 flush 即触发补报。
- 上报失败只递增 `retry_count` 并写 `next_retry_at`，不删除事件；`event_id` 不变，保证重试幂等。

### 3.3 批量与不阻塞

- 每批最多 20 条（`AnalyticsUploader.batchSize`），按 `created_at ASC`。
- `flush()` 由冷启动、回前台、调试面板触发；无常驻轮询定时器，避免影响 `pumpAndSettle` 与电量。
- 所有调用均 `unawaited(...)` 并在 Tracker 内 `catchError`，UI 不等待 IO。

### 3.4 迁移策略

- `event_queue` 新增 `next_retry_at TEXT` 支持退避；`databaseVersion` 由 1 提升为 2。
- `onUpgrade` 按版本顺序执行 `ALTER TABLE event_queue ADD COLUMN next_retry_at TEXT`，新建库走 `createStatements`。

---

## 4. 统计口径

| 指标 | 口径 |
|---|---|
| 会话 | 前台 → 后台记录时间戳；回前台间隔 **> 30s** 判定为新会话，生成新 `session_id` 并上报 `app_open(reason=resume)`。间隔 ≤30s 视为同一会话。 |
| 阅读时长 | 仅**前台可见**时计时；详情页 `Timer.periodic` 每 1s 落库 `total_read_seconds`；每累计 30s 上报一条 `read_duration(seconds=30)`；切后台立即停止并 flush 位置，剩余不足 30s 在下次前台累计。 |
| 列表曝光 | 列表 `status=ready` 且 `visibleArticles.isNotEmpty` 时上报一次；切换筛选后重新上报。本版本简化为「数据就绪 + 非空」，未做可见面积/停留时长判定，后续可按 `RenderBox` 可见比例扩展。 |
| 滚动深度 | `scrollOffset / maxScrollExtent` 每提升 10% 上报一次；同一篇文章同一档位只上报一次，程序化恢复位置不触发。 |
| 完成 | `isCompleted` 首次由 false→true 时上报 `article_finish`，已读文章重新进入不补报。 |
| 离线命中 | 纯本地方案下所有文章读取均来自 SQLite；列表加载与详情打开各记一条 `offline_hit(source)`，等价于「离线缓存命中」。 |

---

## 5. 可验证

### 5.1 调试面板

- 路由：`/analytics-debug`；入口：设置页 →「埋点调试」（仅 Debug 构建显示）。
- 能力：
  - 查看 `device_id` / `session_id` / `user_id` / `platform`；
  - 查看待上报 / 退避中 / 已上报数量与最近事件；
  - 切换「模拟离线」「注入上报失败」；
  - 手动 flush 补报、清空已上报；
  - 内嵌近 7 日阅读时长分布与文章打开→读完漏斗。

### 5.2 日志

`MockEventUploader` 每次上报输出 `ANALYTICS_UPLOAD success/failed ...` 日志：

```bash
# Android
adb logcat | grep ANALYTICS_UPLOAD
# iOS Simulator
xcrun simctl spawn booted log stream --predicate 'eventMessage CONTAINS "ANALYTICS_UPLOAD"'
# flutter run 终端直接观察 debugPrint
```

### 5.3 分析查询（SQL）

```sql
-- Q1 近 7 日阅读时长（秒），按天
SELECT substr(created_at, 1, 10) AS day,
       SUM(CAST(json_extract(payload, '$.params.seconds') AS INTEGER)) AS seconds
FROM event_queue
WHERE event_name = 'read_duration' AND created_at >= date('now', '-7 days')
GROUP BY day ORDER BY day;

-- Q2 文章打开 → 读完漏斗（按文章去重）
SELECT
  COUNT(DISTINCT CASE WHEN event_name = 'article_open'
    THEN json_extract(payload, '$.params.article_id') END) AS opens,
  COUNT(DISTINCT CASE WHEN event_name = 'article_finish'
    THEN json_extract(payload, '$.params.article_id') END) AS finishes
FROM event_queue
WHERE event_name IN ('article_open', 'article_finish');

-- Q3 待上报与失败事件
SELECT event_name, retry_count, COUNT(*) AS n
FROM event_queue
WHERE reported_at IS NULL
GROUP BY event_name, retry_count ORDER BY n DESC;
```

### 5.4 示例输出（本地实测）

> 由 `test/analytics_test.dart` 实测输出填充；示例仅说明口径，不代表真实用户数据。

```text
Q1: 2026-12-07  seconds=90
Q2: opens=2 finishes=1  (50%)
Q3: word_collect retry_count=1 n=1
```

集成测试中的真实上报日志（双端均通过）：

```text
ANALYTICS_UPLOAD success count=20 names=[app_open, page_view, login, ..., word_lookup, word_collect, article_finish]
```

---

## 6. 已知边界

- 上报器为 Mock：不产生真实网络请求，保持飞行模式全链路可用；接真实后端时替换 `EventUploader` 实现即可。
- `device_id` 持久化失败（如测试环境无 SQLite 插件）时退化为内存 UUID，不影响业务。
- 分享动作使用系统剪贴板，不接入社交平台 SDK。

# WorkAuto 详细设计文档

## 1. 系统分层架构

为了确保手机在息屏、后台杀进程、甚至刚重启未打开 App 界面的情况下仍能 100% 可靠执行，**所有核心调度、日历计算、无障碍自动化与 Server酱推送全部下沉到 Android 原生 Kotlin 层**；Flutter 层只作为配置管理、状态可视化、权限引导与诊断控制台，通过 `MethodChannel` 与原生层交互。

```
┌────────────────────────────────────────────────────────────────────┐
│                       Flutter UI Layer (Dart)                      │
│  DashboardPage | SchedulePage | HolidayPage | PermissionsPage |    │
│  LogsPage      | DryRunDialog | SettingsPage                       │
└───────────────────────────────┬────────────────────────────────────┘
                                │ MethodChannel ("com.workauto/bridge")
                                │ EventChannel  ("com.workauto/events")
┌───────────────────────────────▼────────────────────────────────────┐
│                    Android Native Core (Kotlin)                    │
│                                                                    │
│  ┌──────────────────────┐   ┌───────────────────────────────────┐  │
│  │ WorkAutoStore        │   │ ScheduleEngine & RandomTimeGen    │  │
│  │ (SharedPreferences)  │◄──┤ WorkdayCalendar (Holiday-CN +     │  │
│  │ Config / History /   │   │ Overrides / LeaveRanges / Skips)  │  │
│  │ Holidays / Logs      │   └────────────────┬──────────────────┘  │
│  └──────────────────────┘                    │                     │
│                                              ▼                     │
│  ┌──────────────────────┐   ┌───────────────────────────────────┐  │
│  │ BootReceiver         │──►│ AlarmScheduler                    │  │
│  │ (BOOT_COMPLETED /    │   │ (AlarmManager.setExactAndAllow...)│  │
│  │  TIME_SET / TZ_CHG)  │   └────────────────┬──────────────────┘  │
│  └──────────────────────┘                    │ AlarmReceiver       │
│                                              ▼                     │
│  ┌──────────────────────┐   ┌───────────────────────────────────┐  │
│  │ KeepAliveService     │◄──┤ PunchOrchestrator                 │  │
│  │ (ForegroundService)  │   │ (WakeLock + WakeUpActivity +      │  │
│  └──────────────────────┘   │  Retry Loop + Result Reporting)   │  │
│                             └────────────────┬──────────────────┘  │
│                                              ▼                     │
│  ┌──────────────────────┐   ┌───────────────────────────────────┐  │
│  │ ServerChanNotifier   │◄──┤ WeComAccessibilityService         │  │
│  │ (sctapi.ftqq.com)    │   │ (State Machine + Node Parser +    │  │
│  └──────────────────────┘   │  Safety Guards + DryRun Collector)│  │
│                             └───────────────────────────────────┘  │
└────────────────────────────────────────────────────────────────────┘
```

---

## 2. 核心数据模型设计

所有结构均以 JSON 持久化到应用私有 `SharedPreferences("workauto_prefs")`，同时作为 MethodChannel 的传输契约，保证 Flutter 与 Kotlin 结构完全一致。

### 2.1 `AppConfig`（主配置）
```json
{
  "enabled": true,
  "morning": {
    "enabled": true,
    "startMinutes": 520,
    "endMinutes": 535
  },
  "evening": {
    "enabled": true,
    "startMinutes": 1085,
    "endMinutes": 1105
  },
  "antiRepeatWindowSize": 5,
  "minDiffFromLastMinutes": 3,
  "allowUpdateEveningPunch": false,
  "keepAliveEnabled": true,
  "serverChanSendKey": "",
  "notifyOnSuccess": true,
  "notifyOnFailure": true,
  "notifyOnBoot": true,
  "wecomPackageName": "com.tencent.wework",
  "morningAutoWaitSeconds": 8,
  "locationWaitTimeoutSeconds": 15,
  "maxRetryCount": 2,
  "retryDelaySeconds": 30
}
```
> 说明：`startMinutes` / `endMinutes` 表示距当天 00:00 的分钟数，例如 `520 = 08:40`，`535 = 08:55`，`1085 = 18:05`，`1105 = 18:25`。

### 2.2 `CalendarConfig`（节假日与请假配置）
```json
{
  "useCnHolidays": true,
  "holidayCache": {
    "2026": {
      "2026-01-01": { "isOffDay": true, "name": "元旦" },
      "2026-01-04": { "isOffDay": false, "name": "元旦补班" }
    }
  },
  "manualOverrides": {
    "2026-12-05": "WORK",
    "2026-12-08": "OFF"
  },
  "leaveRanges": [
    { "id": "lv_1", "startDate": "2026-12-10", "endDate": "2026-12-12", "note": "年假" }
  ],
  "skippedSlots": [
    "2026-11-30:MORNING"
  ],
  "lastHolidaySyncAt": 1795824000000
}
```

### 2.3 `ScheduledTask`（当前已排程的下一任务）
```json
{
  "date": "2026-11-30",
  "shift": "MORNING",
  "triggerEpochMillis": 1795999714000,
  "minuteOfDay": 528,
  "secondOfMinute": 34,
  "generatedAt": 1795824000000
}
```

### 2.4 `PunchHistoryEntry`（用于防雷同的历史时间点）
```json
{
  "date": "2026-11-29",
  "shift": "MORNING",
  "minuteOfDay": 524,
  "secondOfMinute": 19,
  "status": "SUCCESS",
  "recordedAt": 1795913059000
}
```

### 2.5 `ExecutionLog`（执行与演练日志，最多保留 100 条）
```json
{
  "id": "log_1795999714000",
  "timestamp": 1795999714000,
  "shift": "MORNING",
  "mode": "SCHEDULED",
  "status": "SUCCESS",
  "summary": "上班自动打卡已确认成功（上班·正常 08:48）",
  "recognizedTexts": ["上班·正常", "08:48", "公司Wi-Fi已连接"],
  "attempts": 1,
  "durationMs": 12450,
  "steps": [
    "[08:48:34] 亮屏并拉起企业微信",
    "[08:48:42] 自动打卡等待结束，进入工作台",
    "[08:48:44] 点击打卡入口",
    "[08:48:46] 识别到上班已正常打卡，结束任务并返回桌面"
  ]
}
```
- `mode`：`SCHEDULED` | `MANUAL_RUN` | `DRY_RUN`
- `status`：`SUCCESS` | `SKIPPED_ALREADY_PUNCHED` | `ABORTED_EARLY_LEAVE` | `ABORTED_OUTSIDE_RANGE` | `FAILED_ACCESSIBILITY_OFF` | `FAILED_TIMEOUT` | `FAILED_UNKNOWN` | `DRY_RUN_DONE`

---

## 3. 核心算法与模块详细设计

### 3.1 防雷同随机时间生成器（`RandomTimeGenerator`）

输入：`startMinutes`、`endMinutes`、`recentHistoryMinutes: List<Int>`（同班次按时间倒序最近 5 条，索引 0 为最近一次）、`minDiffFromLast = 3`、`random: Random`。

执行步骤：
1. 构建全量候选分钟集合 `all = (startMinutes..endMinutes).toList()`。若 `startMinutes >= endMinutes`，直接返回 `(startMinutes, random.nextInt(60))`。
2. `lastMinute = recentHistoryMinutes.firstOrNull()`，`recentSet = recentHistoryMinutes.take(5).toSet()`。
3. **第 1 优先级候选（严格满足全部约束）**：
   `tier1 = all.filter { m -> m !in recentSet && (lastMinute == null || abs(m - lastMinute) >= minDiffFromLast) }`
4. **第 2 优先级候选（窗口较窄时放宽去重，优先保证与上次差 >= 3 分钟）**：
   `tier2 = all.filter { m -> lastMinute == null || abs(m - lastMinute) >= minDiffFromLast }`
5. **第 3 优先级候选（仅避开上一次同一分钟）**：
   `tier3 = all.filter { m -> lastMinute == null || m != lastMinute }`
6. **兜底**：`all`。
7. 从第一个非空层级中采用**轻微向窗口中段聚拢的三角形/双随机数加权**（`idx = (r1 + r2) / 2` 映射，模拟真实人类到达时间分布而非极端边界均匀分布）抽取目标分钟 `chosenMinute`，再随机抽取秒数 `chosenSecond = random.nextInt(60)`（若 `chosenMinute == endMinutes`，则 `chosenSecond = 0`，严格不越界）。

### 3.2 工作日判定引擎（`WorkdayCalendar`）

对指定日期 `date: LocalDate` 的判定优先级（从高到低）：
1. **单日手动覆写（`manualOverrides[date]`）**：`WORK` → 工作日，`OFF` → 休息日。
2. **请假区间（`leaveRanges`）**：若 `date` 落入任一请假区间 `[startDate, endDate]` → 休息日。
3. **中国法定节假日缓存（`useCnHolidays && holidayCache[year][date]`）**：
   - 命中记录时：`isOffDay == true` → 休息日；`isOffDay == false`（调休补班） → 工作日。
4. **默认星期规则**：周一至周五为工作日，周六日为休息日。

节假日同步数据源（多源容错）：
- 主源：`https://fastly.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json`
- 备源：`https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json`
- 并在包内预置一份 2026 年基础法定节假日兜底映射，确保无外网或首次安装断网时也可直接使用。

### 3.3 闹钟与排程引擎（`ScheduleEngine` + `AlarmScheduler`）

- 每次配置变更、打卡完成、开机启动、时区/系统时间变更时，调用 `ScheduleEngine.recalculateAndSchedule(now)`：
  1. 若全局总开关关闭，或上下班均关闭 → 取消现有闹钟、清空 `ScheduledTask`、更新前台通知文案。
  2. 从今天开始向后最多扫描 60 天，依次检查每一天的 `MORNING`、`EVENINIG` 两个槽位：
     - 班次开启且当天为工作日；
     - 未在 `skippedSlots` 中；
     - 若是今天，则需 `endMinutes` 对应的窗口结束时间仍晚于 `now + 10s`（若窗口已进入但尚未结束，可在 `[max(now + 15s, start), end]` 内调度；若已过窗口则跳过看下一槽位）。
  3. **稳定性防抖**：若已存在一个尚未过期的 `ScheduledTask`，且其 `date`、`shift` 与计算出的下一个槽位相同、且仍在当前配置的窗口范围内，则**保留原已生成的随机时间不重算**（防止用户打开 App 改别的参数导致已排定的时间来回跳变；提供“重新随机”按钮供用户手动刷新）。
  4. 调用 `AlarmManager.setExactAndAllowWhileIdle(RTC_WAKEUP, triggerEpochMillis, pendingIntent)`（Android 12+ 先检查 `canScheduleExactAlarms()`，不可用时回退 `setAlarmClock()` 提高触达率并引导用户授权）。
  5. 刷新 `KeepAliveService` 常驻通知栏：`下次打卡：明天 08:47:19（上班）`。

### 3.4 亮屏与唤醒链路（`AlarmReceiver` → `PunchOrchestrator` → `WakeUpActivity`）

1. `AlarmReceiver` 收到闹钟广播，立刻：
   - 申请临时 `PARTIAL_WAKE_LOCK`（防止 CPU 重新休眠）；
   - 通过 `ContextCompat.startForegroundService` 启动/通知 `KeepAliveService` 进入“正在执行打卡”状态并交给 `PunchOrchestrator`。
2. `PunchOrchestrator` 检查前置条件：
   - 无障碍服务未开启 → 记录 `FAILED_ACCESSIBILITY_OFF`，立即发送 Server酱告警，并排程下一班次，流程结束。
3. 获取 `SCREEN_BRIGHT_WAKE_LOCK | ACQUIRE_CAUSES_WAKEUP`（超时 90 秒自动释放兜底），并启动一个全透明、无历史栈的 `WakeUpActivity`（配置 `setShowWhenLocked(true)`、`setTurnScreenOn(true)` 以及 `KeyguardManager.requestDismissKeyguard()`）。
4. `WakeUpActivity` 在 `onResume` 后延迟 600ms，通过 `PackageManager.getLaunchIntentForPackage("com.tencent.wework")` 拉起企业微信（携带 `FLAG_ACTIVITY_NEW_TASK | FLAG_ACTIVITY_RESET_TASK_IF_NEEDED`），随后自身 `finish()`。

### 3.5 无障碍自动化状态机（`WeComAccessibilityService`）

状态机由后台协程/主线程 `Handler` 驱动，每 700ms 轮询一次当前 `rootInActiveWindow` 节点树，并配合 `onAccessibilityEvent` 即时感知窗口变化。

```
IDLE
  │ startSession(shift, dryRun)
  ▼
LAUNCHING_WECOM ──(等待前景包名 == com.tencent.wework，超时12s)──► [失败重试]
  │
  ├─(shift == MORNING && !dryRun)─► WAIT_AUTO_PUNCH (等待 morningAutoWaitSeconds=8s，期间允许自动关闭已知非关键弹窗)
  │                                        │
  └─(shift == EVENING || dryRun)───────────▼
                                  NAVIGATE_WORKBENCH (底部 Tab 点击“工作台”，超时10s)
                                           │
                                           ▼
                                  FIND_PUNCH_ENTRY (查找文本含“打卡”的可点击节点；若首屏无则向下滑动最多3屏)
                                           │
                                           ▼
                                  WAIT_PUNCH_PAGE_READY (等待离开“定位中/正在定位/加载中”，最多 locationWaitTimeoutSeconds=15s)
                                           │
                                           ▼
                                  ANALYZE_AND_ACT
                                    ├─ dryRun == true ──────────────────────────► DRY_RUN_DONE (采集全部可见文本与按钮节点)
                                    ├─ 检测到“外勤打卡” / “不在打卡范围内” ────────► ABORTED_OUTSIDE_RANGE (不点击!)
                                    ├─ shift==MORNING && 已显示“上班·正常/已打卡” ─► SUCCESS (自动打卡核验通过)
                                    ├─ shift==EVENING && 检测到“早退打卡” ────────► ABORTED_EARLY_LEAVE (不点击!)
                                    ├─ shift==EVENING && 检测到“更新打卡”且不允许更新 ► SKIPPED_ALREADY_PUNCHED
                                    └─ 找到目标按钮(“上班打卡”/“下班打卡”/“立即打卡”)
                                           │ 点击节点 (支持回溯查找可点击父容器或坐标手势点击)
                                           ▼
                                  VERIFY_RESULT (等待 4–8s 核验出现“打卡成功/正常/已打卡”，期间若弹出“确定早退”立即取消并报 ABORTED_EARLY_LEAVE)
                                           │
                                           ▼
                                  CLEANUP_AND_FINISH (停顿2.5s → performGlobalAction(GLOBAL_ACTION_HOME) → 释放 WakeLock → 写日志 → Server酱推送 → 排程下次)
```

#### 节点查找与点击健壮性策略
1. **文本匹配宽松化**：遍历整棵节点树，同时检查 `node.text` 与 `node.contentDescription`（企业微信部分按钮文本放在 `contentDescription` 里）。
2. **点击策略双保险**：优先向上查找 `isClickable == true` 的最近祖先执行 `ACTION_CLICK`；若节点树中标记不可点击但有有效屏幕坐标（`getBoundsInScreen` 宽高 > 0），则降级使用 `dispatchGesture` 在按钮中心带轻微随机偏移（±8px）模拟真实手指点击（时长 60–110ms）。
3. **防误触硬规则（不可绕过）**：
   - 在任何点击前，强制扫描全屏文本，若主打卡按钮文案包含 `早退` 或 `外勤`，**直接拒绝点击并触发告警**。
   - 点击后若出现含 `早退` 的弹窗，点击 `取消` 并上报 `ABORTED_EARLY_LEAVE`。
4. **重试机制**：若处于可重试失败（超时、未找到入口、企业微信卡在子页面），`PunchOrchestrator` 先按几次返回键/回到桌面并等待 `retryDelaySeconds`（默认 30s），再重跑整条链路，最多重试 `maxRetryCount`（默认 2 次）。

### 3.6 Server酱（经典版）推送模块（`ServerChanNotifier`）

- 请求地址：`https://sctapi.ftqq.com/${sendKey}.send`
- 请求方式：`POST`，`Content-Type: application/x-www-form-urlencoded; charset=UTF-8`
- 表单参数：
  - `title`：简洁标题（如 `✅ 上班打卡成功 08:48`、`⚠️ 下班打卡中止：检测到早退`、`❌ 打卡失败（已重试2次）`、`🔄 备用机已重启`）
  - `desp`：Markdown 详情（包含日期时间、班次、执行结果、页面识别到的真实文案、尝试次数、下次预计打卡时间）。
- 超时与容错：连接超时 10s、读取超时 15s，网络抖动时自动重试 1 次；推送失败不影响本地日志写入与下次闹钟排程。

### 3.7 开机自恢复（`BootReceiver`）

监听广播：
- `android.intent.action.BOOT_COMPLETED`
- `android.intent.action.LOCKED_BOOT_COMPLETED`
- `android.intent.action.TIME_SET`
- `android.intent.action.TIMEZONE_CHANGED`
- `android.intent.action.MY_PACKAGE_REPLACED`

行为：
1. 若 `keepAliveEnabled && enabled`，启动前台保活服务并调用 `ScheduleEngine.recalculateAndSchedule()` 恢复下一次闹钟。
2. 若触发源是 `BOOT_COMPLETED` 且 `notifyOnBoot == true`：检测当前无障碍服务是否已开启，并异步推送一条 Server酱提醒，告知手机已重启、下次打卡时间以及无障碍服务状态（若关闭则重点标红提醒用户重新开启）。

---

## 4. Flutter 与原生桥接协议（MethodChannel）

通道名：`com.workauto/bridge`

| 方法名 | 方向 | 参数 | 返回值 |
|---|---|---|---|
| `getDashboardState` | Dart → Kotlin | 无 | `{ config, calendar, nextTask, permissions, recentHistory, logs }` |
| `saveAppConfig` | Dart → Kotlin | `AppConfig` JSON Map | 更新后的 `nextTask` |
| `saveCalendarConfig` | Dart → Kotlin | `CalendarConfig` JSON Map | 更新后的 `nextTask` |
| `syncCnHolidays` | Dart → Kotlin | `{ year: Int }` | 更新后的 `CalendarConfig` |
| `rerollNextSchedule` | Dart → Kotlin | 无 | 重新随机后的 `nextTask` |
| `skipToday` | Dart → Kotlin | `{ shift: "MORNING" \| "EVENING" \| "ALL" }` | 更新后的 `nextTask` |
| `runDryRun` | Dart → Kotlin | `{ shift: "MORNING" \| "EVENING" }` | 启动状态 `{ started: Bool, message: String }` |
| `runManualPunch` | Dart → Kotlin | `{ shift: "MORNING" \| "EVENING" }` | 启动状态 |
| `stopCurrentRun` | Dart → Kotlin | 无 | `Boolean` |
| `sendTestServerChan` | Dart → Kotlin | `{ sendKey: String }` | `{ ok: Bool, message: String }` |
| `getPermissionsStatus` | Dart → Kotlin | 无 | `{ accessibility, overlay, exactAlarm, batteryOptimization, notification, romBrand }` |
| `openPermissionSettings` | Dart → Kotlin | `{ type: String }` | `Boolean` |
| `getExecutionLogs` | Dart → Kotlin | 无 | `List<ExecutionLog>` |
| `clearExecutionLogs` | Dart → Kotlin | 无 | `Boolean` |

`EventChannel`：`com.workauto/events` — 实时推送当前执行状态变更（如演练进度步骤、任务完成刷新首页）。

---

## 5. Flutter 页面结构设计

采用底部 4 Tab 清晰导航（Material 3 浅色/深色自适应）：
1. **首页（Dashboard）**：
   - 全局运行状态总开关 + 下一次打卡大卡片（倒计时、目标精确时间、班次、工作日状态）；
   - 快捷操作：重新随机、跳过今日上班/下班、立即演练（Dry-Run）、刷新状态；
   - 权限异常醒目提示条（任一关键权限缺失即置顶提醒并可直达权限页）；
   - 最近 5 次防雷同历史时间预览。
2. **排班与日历（Schedule）**：
   - 上班/下班独立开关与时间窗口选择器；
   - 防雷同参数（去重次数、相邻最小间隔）、下班“更新打卡”开关、超时/重试参数；
   - 中国法定节假日同步（支持选择年份刷新）、请假日期区间增删、单日强制上班/休息覆写。
3. **日志与诊断（Logs）**：
   - 上班/下班一键演练（Dry-Run）与手动立即执行入口（带二次确认）；
   - 历史执行与演练日志列表，点击展开完整步骤耗时与企业微信页面识别文本（支持一键复制诊断信息）。
4. **设置与权限（Settings）**：
   - 一站式权限体检清单（无障碍、悬浮窗、精确闹钟、忽略电池优化、通知）+ 一键跳转设置；
   - 国产 ROM（小米/华为/OPPO/vivo）保活与后台弹窗设置指引卡片；
   - Server酱（经典版）`SendKey` 配置、通知事件开关与“发送测试消息”按钮；
   - 前台保活通知栏开关与企业微信包名高级项。

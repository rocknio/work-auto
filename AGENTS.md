# AGENTS.md — WorkAuto 项目工作区指南

## 1. 项目概述与目录结构

**WorkAuto** 是面向未 Root Android 备用机（放置于公司可打卡范围内）的企业微信拟人化定时自动打卡应用，仅面向 **Android** 平台（`minSdk 26`，包名 `com.workauto.work_auto`）。

核心目录：
- `lib/`：Flutter UI 层（Dart 3.14 / Flutter 3.50）
  - `lib/main.dart`：入口与底部 4 Tab 壳层（`WorkAutoApp` / `WorkAutoShell`）
  - `lib/models/work_auto_models.dart`：与原生 JSON 契约一一对应的 Dart 数据模型
  - `lib/services/work_auto_bridge.dart`：`WorkAutoBridge` 抽象与 `NativeWorkAutoBridge`（`MethodChannel` / `EventChannel`）
  - `lib/pages/`：`dashboard_page.dart`（首页看板）、`schedule_page.dart`（排班与节假日）、`logs_page.dart`（演练与日志）、`settings_page.dart`（权限体检与 Server酱）
- `android/app/src/main/kotlin/com/workauto/work_auto/`：Android 原生 Kotlin 引擎
  - `MainActivity.kt`：`MethodChannel("com.workauto/bridge")` 与 `EventChannel("com.workauto/events")` 桥接
  - `core/Models.kt` & `core/WorkAutoStore.kt`：`SharedPreferences("workauto_prefs")` JSON 持久化
  - `core/RandomTimeGenerator.kt`：防雷同秒级随机时间生成（近 N 次分钟去重 + 相邻间隔 + 窄窗口降级）
  - `core/WorkdayCalendar.kt`：工作日/法定节假日/调休/请假区间/单日覆写判定（含 2026 内置兜底与 `holiday-cn` 同步）
  - `core/ScheduleEngine.kt` & `core/AlarmScheduler.kt`：下一次任务计算、稳定保留与精准闹钟注册
  - `core/KeepAliveService.kt`、`core/AlarmReceiver.kt`、`core/BootReceiver.kt`、`core/WakeUpActivity.kt`：保活、唤醒与重启自恢复
  - `core/PunchPageAnalyzer.kt`：企业微信打卡页纯文本语义分析与安全防呆（无 Android 依赖，可直接单测）
  - `core/WeComAccessibilityService.kt`：无障碍有限状态机、自动滚动找入口、Dry-Run 演练与回桌面收尾
  - `core/PunchOrchestrator.kt`：重试编排、`WakeLock` 生命周期、日志与历史写入、触发推送
  - `core/ServerChanNotifier.kt`：Server酱经典版（`https://sctapi.ftqq.com/{SENDKEY}.send`）推送
  - `core/PermissionHelper.kt`：5 项核心权限检测与系统/国产 ROM 设置直达
- `test/widget_test.dart`：Flutter 组件测试（通过假实现 `_FakeBridge` 脱离原生通道运行）
- `android/app/src/test/kotlin/com/workauto/work_auto/core/CoreEngineUnitTest.kt`：Kotlin 核心逻辑单元测试
- `docs/`：设计基线文档，修改核心逻辑前建议先查阅：
  - `docs/01-requirements-and-solution.md`
  - `docs/02-detailed-design.md`
  - `docs/03-development-plan.md`

## 2. 常用构建、检查与测试命令

> **环境注意（本机 Windows）**：运行 Gradle 或 `flutter build apk` 时需确保设置 `JAVA_HOME`（例如 `C:/Users/496/.jdks/corretto-26.0.2`）与 `ANDROID_HOME`（`C:/Android/Sdk`，或已写入未提交的 `android/local.properties` 的 `sdk.dir`）。同时存在两份 `adb.exe` 时，优先使用 Android SDK 自带的 `/c/Android/Sdk/platform-tools/adb.exe`。

```bash
# Flutter 静态分析与组件测试
flutter analyze
flutter test

# Android Kotlin 单元测试（纯 JVM 逻辑：随机算法、日历、排程、页面分析器）
./android/gradlew -p android testDebugUnitTest --no-daemon

# 构建 Android Debug APK（产物：build/app/outputs/flutter-apk/app-debug.apk）
flutter build apk --debug

# 安装到 USB 真机并启动（小米/HyperOS 需在开发者选项打开“USB 安装”）
adb install -r -g build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -n com.workauto.work_auto/.MainActivity
```

## 3. 架构边界与分层约束

1. **所有定时、日历、无障碍与推送逻辑必须留在 Android 原生层**：后台闹钟触发或手机重启时 Flutter 引擎并未运行，不得把核心状态或排程计算迁回 Dart 层。
2. **双端数据契约保持严格同步**：`core/Models.kt` 的 `toMap()`/`fromMap()` 字段名与类型必须与 `lib/models/work_auto_models.dart` 完全一致；增删配置项时同步更新两端模型与默认值。
3. **纯逻辑与 Android 框架解耦**：新增随机、日历、排程或企业微信页面文案判定规则时，继续放在 `RandomTimeGenerator`、`WorkdayCalendar`、`ScheduleEngine`、`PunchPageAnalyzer` 这类无 Android Context 依赖的纯 Kotlin 对象中，并在 `CoreEngineUnitTest.kt` 补充单测。
4. **Flutter 测试通过 `WorkAutoBridge` 抽象解耦**：新增页面交互测试时使用自定义 `WorkAutoBridge` 假实现，避免直接依赖真实 `MethodChannel`。

## 4. 编码规范与项目约定

- **Flutter 3.50 导入规范**：项目依赖 `material_ui: ^1.1.0`，Dart UI 文件统一导入 `package:material_ui/material_ui.dart`（不要导入已弃用的 `package:flutter/material.dart`，否则 `flutter analyze` 会报 `deprecated_member_use`）。
- **语言与界面文案**：用户可见 UI 文案、执行日志步骤、Server酱推送内容均使用简体中文。
- **单引号与 Lint**：遵守 `analysis_options.yaml`（`package:flutter_lints/flutter.yaml`），改动后必须保证 `flutter analyze` 零告警。
- **不可破坏的安全防呆硬规则（`PunchPageAnalyzer` / `WeComAccessibilityService`）**：
  - 严禁自动点击含「早退」「外勤」「不在打卡范围内」的按钮；点击后若出现早退二次确认弹窗必须点击「取消」并上报 `ABORTED_EARLY_LEAVE`。
  - `Dry-Run`（`RunMode.DRY_RUN`）演练模式**绝对禁止**点击真实打卡按钮，也不发送 Server酱通知、不写入防雷同历史。
  - 下班打卡检测到「更新打卡」时，默认视为已打卡跳过，仅当 `allowUpdateEveningPunch == true` 才执行更新。
- **Server酱接口限定**：仅对接 Server酱经典版（单 `SendKey`：`https://sctapi.ftqq.com/{SENDKEY}.send`），标题截断至 32 字符以内。

## 5. 已知踩坑点与平台注意事项

- **企业微信标题子串误判**：打卡页标题常包含「上下班打卡」，它同时包含「下班打卡」子串！在 `PunchPageAnalyzer.kt` 中做按钮文案匹配时必须排除 `"上下班打卡"`，切勿直接对拼接后的整页文本做粗糙的 `.contains("下班打卡")` 判定。
- **Android / 国产 ROM（尤其小米 HyperOS / Android 15–16）**：
  - 精确闹钟优先使用 `AlarmManager.setAlarmClock()` 以穿透 Doze 休眠；
  - 后台拉起企业微信依赖 `WakeUpActivity`（`showWhenLocked` + `turnScreenOn` + 悬浮窗权限）；
  - 侧载 APK 在 Android 13–16 开启无障碍服务时可能被“受限制的设置”拦截，需要用户在系统应用详情右上角手动放行。
- **本地私有配置不要提交**：`android/local.properties`（含本机 `flutter.sdk` / `sdk.dir`）与 `build/` 已在 `.gitignore` 中排除，切勿强制提交，也不要在代码中硬编码用户的 Server酱 `SendKey`。

# WorkAuto — 企业微信自动打卡助手（Android）

面向放置在公司可打卡范围内的未 Root Android 备用机，基于 **Flutter 3.50 + Android 原生 Kotlin（AlarmManager + 前台保活服务 + WakeLock + AccessibilityService）** 实现的拟人化企业微信定时自动打卡工具。

> 不涉及虚拟定位、Root 或修改企业微信客户端，完全依托真实位置/公司 Wi-Fi 与系统无障碍辅助点击实现。

## 核心特性

- **防雷同拟人随机调度**
  - 支持独立开关并自定义**上班**（默认 `08:40 - 08:55`）与**下班**（默认 `18:05 - 18:25`）时间窗口。
  - 每次生成精确到秒的触发时间，强制避开同班次最近 **5 次**历史分钟，且与上一次至少相差 **≥ 3 分钟**（窗口过窄时优雅降级）。
- **差异化上下班打卡流程**
  - **上班打卡**：亮屏唤醒 → 拉起企业微信等待自动/极速打卡（默认 8s）→ 进入 `工作台 → 打卡` 核验状态；若未自动打上则自动兜底点击「上班打卡」并二次确认。
  - **下班打卡**：亮屏唤醒 → 拉起企业微信 → 自动进入 `工作台 → 打卡`（首屏未找到则自动向下滚动最多 3 屏）→ 等待定位就绪后点击「下班打卡」并核验结果。
- **强安全防呆与重试**
  - **严禁误触**：识别到「早退打卡 / 确定早退」或「外勤打卡 / 不在打卡范围内」时立即中止并告警，绝不点击。
  - **防重复打卡**：下班检测到「更新打卡」默认安全跳过（可在设置中按需开启允许更新）。
  - **自动重试与自然收尾**：页面超时/节点未命中时默认间隔 30 秒重试最多 2 次；结束后停顿 2.5 秒自动返回桌面并释放 `WakeLock` 自然息屏。
- **中国法定节假日、调休与请假**
  - 内置 2026 年基础法定节假日与补班数据，并支持一键联网同步 `holiday-cn` JSON 数据本地缓存（断网可用）。
  - 支持一键**跳过今日上班/下班/全天**、添加**请假日期区间**，以及**单日强制上班/强制休息**覆写。
- **Server酱（经典版）个人微信通知**
  - 仅需配置一个经典版 `SendKey`（`https://sctapi.ftqq.com/{SENDKEY}.send`），支持打卡成功、安全跳过、防呆中止、重试耗尽失败以及手机重启后无障碍状态检测提醒，内置「发送测试消息」。
- **一站式权限体检 & 真机演练（Dry-Run）**
  - 实时检测无障碍服务、悬浮窗、精确闹钟、忽略电池优化、通知权限并一键跳转系统设置与国产 ROM 自启动页。
  - 提供**演练模式（Dry-Run）**：完整走一遍打开企业微信进打卡页并输出识别文案和按钮判定，**绝不点击打卡按钮**，1 分钟完成真机适配验收。

## 架构概览

```text
Flutter UI (lib/)                          Android Native Core (android/app/src/main/kotlin/.../core/)
├── main.dart                              ├── Models.kt / WorkAutoStore.kt       # SharedPreferences JSON 持久化
├── models/work_auto_models.dart           ├── RandomTimeGenerator.kt             # 防雷同秒级随机算法
├── services/work_auto_bridge.dart  <===>  ├── WorkdayCalendar.kt                 # 节假日/调休/请假判定
└── pages/                                 ├── ScheduleEngine.kt / AlarmScheduler.kt
    ├── dashboard_page.dart  (首页看板)     ├── KeepAliveService.kt / BootReceiver.kt
    ├── schedule_page.dart   (排班日历)     ├── WakeUpActivity.kt / AlarmReceiver.kt
    ├── logs_page.dart       (演练日志)     ├── PunchPageAnalyzer.kt               # 页面文案语义分析与安全防呆
    └── settings_page.dart   (权限设置)     ├── WeComAccessibilityService.kt       # 无障碍有限状态机
                                           ├── PunchOrchestrator.kt               # 重试、WakeLock、日志与上报编排
                                           └── ServerChanNotifier.kt              # Server酱经典版推送
```

详细文档见 `docs/` 目录：
- [需求与总体方案](docs/01-requirements-and-solution.md)
- [详细设计文档](docs/02-detailed-design.md)
- [开发计划与里程碑](docs/03-development-plan.md)

## 本地构建与测试

### 环境要求
- Flutter 3.50+（Dart 3.14+）
- JDK 17+（推荐 JDK 17 / 21 / 26，需设置 `JAVA_HOME`）
- Android SDK（`minSdk 26` / `compileSdk 36`）

### 常用命令

```bash
# 1. 拉取依赖
flutter pub get

# 2. 静态分析与 Flutter 测试
flutter analyze
flutter test

# 3. 运行 Android Kotlin 核心单元测试
./android/gradlew -p android testDebugUnitTest

# 4. 构建 Debug APK
flutter build apk --debug

# 5. 安装到 USB 连接的测试手机
adb install -r -g build/app/outputs/flutter-apk/app-debug.apk
```

## 备用机首次配置清单

1. **硬件与系统前提**：备用机放置在公司合法打卡范围内、常年接通电源、关闭锁屏密码（设为「无」或「滑动解锁」）。
2. **权限配置**（打开 App →「设置」Tab）：
   - 开启 **无障碍服务**（Android 13–16 / HyperOS 若提示“受限制的设置”，先到 `系统设置 → 应用管理 → WorkAuto 打卡助手 → 右上角更多 → 允许受限制的设置`，再回来开启）。
   - 开启 **悬浮窗 / 后台弹出界面 / 锁屏显示**、**精确闹钟**、**忽略电池优化（省电无限制）**、**通知权限**。
   - 在国产 ROM 中开启 **自启动**，并在多任务卡片上**加锁**。
3. **配置 Server酱**：填入经典版 `SendKey`，保存并点击「发送测试消息」确认微信收到通知。
4. **演练验收**：切换到「日志」Tab，点击「演练上班」或「演练下班」，确认自动进入打卡页且成功识别按钮文案后再启用定时任务。

## 免责声明

本项目仅供个人学习 Android 自动化、无障碍服务与 Flutter 原生桥接开发技术，请遵守所在企业的考勤与管理规定，合理合法使用。

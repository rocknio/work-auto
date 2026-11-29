# WorkAuto 开发计划

## 阶段划分与里程碑

### Milestone 1：工程初始化与文档基线
- [x] 输出需求与总体方案文档（`docs/01-requirements-and-solution.md`）
- [x] 输出详细设计文档（`docs/02-detailed-design.md`）
- [x] 输出开发计划（`docs/03-development-plan.md`）
- [x] 在当前目录初始化标准 Flutter Android 项目结构（应用包名 `com.workauto.work_auto`，Android minSdk 26，配置 Kotlin 与权限清单）
- [x] 配置本地 JDK/Gradle 构建环境，确认工具链可执行

### Milestone 2：Android 原生调度、日历与推送核心
- [x] 实现数据模型与 `WorkAutoStore` 本地持久化（`AppConfig`、`CalendarConfig`、`ScheduledTask`、`PunchHistoryEntry`、`ExecutionLog`）
- [x] 实现 `RandomTimeGenerator`（防雷同随机时间生成器：近 5 次分钟去重 + 相邻 >= 3 分钟 + 窄窗口优雅降级）
- [x] 实现 `WorkdayCalendar`（内置 2026 节假日兜底 + 联网同步 `holiday-cn` + 请假区间 + 单日覆写）
- [x] 实现 `ScheduleEngine` 与 `AlarmScheduler`（精确闹钟注册、防抖保留、过期推进）
- [x] 实现 `ServerChanNotifier`（Server酱经典版 `sctapi.ftqq.com` 推送与测试发送）
- [x] 编写纯 Kotlin 单元测试覆盖随机去重、窄窗口降级、节假日与调休优先级、下一班次调度计算

### Milestone 3：Android 原生保活、唤醒与企业微信无障碍自动化引擎
- [x] 实现 `KeepAliveService`（前台常驻保活服务与动态通知栏）
- [x] 实现 `AlarmReceiver` 与 `BootReceiver`（闹钟触发、开机恢复、时间/时区变更重算、重启无障碍检测提醒）
- [x] 实现 `WakeUpActivity`（亮屏唤醒、无密码锁屏解除、拉起企业微信）
- [x] 实现 `WeComAccessibilityService` 与 `PunchPageAnalyzer` / `PunchOrchestrator`：
  - 上班：拉起企业微信等待自动打卡 → 工作台 → 自动滚动找打卡 → 状态核验与兜底点击；
  - 下班：直接进工作台 → 打卡 → 等待定位就绪 → 防早退/防外勤/防重复更新 → 点击并校验；
  - Dry-Run 演练模式与节点文本采集；
  - 失败自动重试与收尾回桌面释放 `WakeLock`。
- [x] 实现 `PermissionHelper`（5 项核心权限实时检测 + 系统设置与常见国产 ROM 跳转）
- [x] 实现 `MainActivity` 中的 `MethodChannel` 与 `EventChannel` 桥接

### Milestone 4：Flutter 交互界面与联调
- [x] 构建 Dart 数据模型与 `NativeWorkAutoBridge` 服务封装
- [x] 实现 **首页（DashboardPage）**：总开关、下次打卡倒计时卡片、跳过今天、重新随机、权限告警条、近 5 次历史时间预览
- [x] 实现 **排班与日历页（SchedulePage）**：上下班时间窗口选择、防雷同与安全选项、节假日同步、请假区间和单日覆写管理
- [x] 实现 **日志与诊断页（LogsPage）**：一键演练（Dry-Run）、手动执行、实时进度展示、日志详情与诊断复制
- [x] 实现 **设置与权限页（SettingsPage）**：权限体检一键跳转、国产 ROM 保活指引、Server酱 `SendKey` 配置与测试推送
- [x] 编写 Flutter 组件/模型测试

### Milestone 5：验证与交付
- [x] 执行 `flutter analyze` 与 `flutter test`
- [x] 执行 Android Gradle 单元测试（`testDebugUnitTest`）与 Debug APK 构建（`flutter build apk --debug`），核验编译产物
- [x] 整理真机安装与首次配置清单（权限设置 + Dry-Run 验收步骤）交付用户

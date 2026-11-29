import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:work_auto/main.dart';
import 'package:work_auto/models/work_auto_models.dart';
import 'package:work_auto/services/work_auto_bridge.dart';

class _FakeBridge implements WorkAutoBridge {
  _FakeBridge({
    PermissionsStatusModel? permissions,
    List<ExecutionLogModel>? logs,
    CalendarConfigModel? calendar,
  })  : permissions = permissions ??
            const PermissionsStatusModel(
              accessibility: true,
              overlay: true,
              exactAlarm: true,
              batteryOptimization: true,
              notification: true,
              wecomInstalled: true,
              allCriticalReady: true,
              romBrand: 'Xiaomi',
              androidRelease: '15',
            ),
        logs = List<ExecutionLogModel>.from(logs ?? const []),
        calendar = calendar ?? CalendarConfigModel.defaults();

  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  AppConfigModel config = AppConfigModel.defaults();
  CalendarConfigModel calendar;
  PermissionsStatusModel permissions;
  List<ExecutionLogModel> logs;
  int rerollCalls = 0;
  int clearLogsCalls = 0;
  String? lastTestSendKey;
  String? lastOpenedPermission;
  final List<String> skipActions = [];

  @override
  Stream<Map<String, dynamic>> get events => _controller.stream;

  @override
  Future<DashboardStateModel> getDashboardState() async {
    return DashboardStateModel(
      config: config,
      calendar: calendar,
      nextTask: ScheduledTaskModel(
        date: '2026-11-30',
        shift: 'MORNING',
        triggerEpochMillis:
            DateTime.now().add(const Duration(hours: 2)).millisecondsSinceEpoch,
        minuteOfDay: 527,
        secondOfMinute: 19,
      ),
      nextTaskLabel: '明天 08:47:19（上班）',
      todayDate: '2026-11-29',
      todayIsWorkday: true,
      todayReason: '常规工作日（较长测试文案验证窄屏换行）',
      upcomingDays: const [
        DaySchedulePreviewModel(
          date: '2026-11-29',
          dayOfWeek: 7,
          isWorkday: true,
          reason: '手动设为上班',
          source: 'OVERRIDE_WORK',
        ),
        DaySchedulePreviewModel(
          date: '2026-11-30',
          dayOfWeek: 1,
          isWorkday: true,
          reason: '常规工作日',
          source: 'WEEKDAY',
        ),
        DaySchedulePreviewModel(
          date: '2026-12-01',
          dayOfWeek: 2,
          isWorkday: false,
          reason: '请假：年假',
          source: 'LEAVE',
        ),
      ],
      isRunning: false,
      permissions: permissions,
      recentHistory: const [
        PunchHistoryEntryModel(
          date: '2026-11-27',
          shift: 'MORNING',
          minuteOfDay: 523,
          secondOfMinute: 41,
          status: 'SUCCESS',
          recordedAt: 1795653821000,
        ),
      ],
      logs: List<ExecutionLogModel>.from(logs),
    );
  }

  @override
  Future<void> saveAppConfig(AppConfigModel newConfig) async {
    config = newConfig;
  }

  @override
  Future<void> saveCalendarConfig(CalendarConfigModel newCalendar) async {
    calendar = newCalendar;
  }

  @override
  Future<ActionFeedback> syncCnHolidays(int year) async =>
      ActionFeedback(ok: true, message: '已同步 $year 年节假日');

  @override
  Future<void> rerollNextSchedule() async {
    rerollCalls++;
  }

  @override
  Future<void> skipToday(String shift) async {
    skipActions.add(shift);
    final updated = Set<String>.from(calendar.skippedSlots);
    const today = '2026-11-29';
    switch (shift) {
      case 'MORNING':
        updated.add('$today:MORNING');
      case 'EVENING':
        updated.add('$today:EVENING');
      case 'UNSKIP_MORNING':
        updated.remove('$today:MORNING');
      case 'UNSKIP_EVENING':
        updated.remove('$today:EVENING');
      case 'CLEAR_TODAY':
        updated.remove('$today:MORNING');
        updated.remove('$today:EVENING');
      default:
        updated.add('$today:MORNING');
        updated.add('$today:EVENING');
    }
    calendar = calendar.copyWith(skippedSlots: updated.toList());
  }

  @override
  Future<ActionFeedback> runDryRun(String shift) async =>
      const ActionFeedback(ok: true, message: '已启动演练');

  @override
  Future<ActionFeedback> runManualPunch(String shift) async =>
      const ActionFeedback(ok: true, message: '已启动手动打卡');

  @override
  Future<bool> stopCurrentRun() async => true;

  @override
  Future<ActionFeedback> sendTestServerChan(String sendKey) async {
    lastTestSendKey = sendKey;
    return const ActionFeedback(ok: true, message: '推送成功');
  }

  @override
  Future<bool> openPermissionSettings(String type) async {
    lastOpenedPermission = type;
    return true;
  }

  @override
  Future<void> clearExecutionLogs() async {
    clearLogsCalls++;
    logs.clear();
  }
}

void main() {
  testWidgets(
      'renders dashboard, toggles single shift skip cleanly, rerolls, guards unsaved SendKey & switches theme',
      (WidgetTester tester) async {
    final fake = _FakeBridge(
      calendar: CalendarConfigModel.defaults().copyWith(
        skippedSlots: const ['2026-11-29:MORNING', '2026-11-29:EVENING'],
      ),
    );
    await tester.pumpWidget(WorkAutoApp(bridge: fake));
    await tester.pumpAndSettle();

    expect(find.text('WorkAuto 打卡助手'), findsOneWidget);
    expect(find.text('明天 08:47:19（上班）'), findsOneWidget);

    await tester.tap(find.text('重新随机时间'));
    await tester.pumpAndSettle();
    expect(fake.rerollCalls, 1);

    // 取消今日上班跳过时，只取消上班，保留下班跳过
    final morningToggle = find.byKey(const ValueKey('shift_toggle_morning'));
    await tester.scrollUntilVisible(
      morningToggle,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(morningToggle);
    await tester.pumpAndSettle();
    expect(fake.skipActions.last, 'UNSKIP_MORNING');
    expect(fake.calendar.skippedSlots, contains('2026-11-29:EVENING'));
    expect(fake.calendar.skippedSlots, isNot(contains('2026-11-29:MORNING')));

    // 切换到排班页，确认展示未来 7 天生效排班预览
    await tester.tap(find.text('排班'));
    await tester.pumpAndSettle();
    expect(find.text('未来 7 天生效排班'), findsOneWidget);

    // 切换到设置页并测试未保存拦截 + Server酱推送自动落盘
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final settingsListScrollable = find
        .descendant(
          of: find.byType(ListView).last,
          matching: find.byType(Scrollable),
        )
        .first;

    final keyField = find.widgetWithText(TextField, 'Server酱 SendKey');
    await tester.scrollUntilVisible(
      keyField,
      200,
      scrollable: settingsListScrollable,
    );
    await tester.enterText(keyField, 'SCT_TEST_KEY_123');
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);

    // 切走 Tab 时触发未保存提醒，点「留在本页」留在设置页
    await tester.tap(find.text('首页'));
    await tester.pumpAndSettle();
    expect(find.text('有尚未保存的设置修改'), findsOneWidget);
    await tester.tap(find.text('留在本页'));
    await tester.pumpAndSettle();

    final sendTestBtn = find.text('发送测试消息');
    await tester.scrollUntilVisible(
      sendTestBtn,
      200,
      scrollable: settingsListScrollable,
    );
    await tester.tap(sendTestBtn);
    await tester.pumpAndSettle();
    expect(fake.lastTestSendKey, 'SCT_TEST_KEY_123');
    expect(fake.config.serverChanSendKey, 'SCT_TEST_KEY_123');

    // 验证系统启动自启开关与「开机同时自动打开主界面」联动
    final launchOnBootTile = find.text('开机同时自动打开主界面');
    await tester.scrollUntilVisible(
      launchOnBootTile,
      200,
      scrollable: settingsListScrollable,
    );
    await tester.tap(launchOnBootTile);
    await tester.pumpAndSettle();
    expect(fake.config.launchAppOnBoot, isTrue);

    final autoStartTile = find.text('开机自动启动守护服务与排程');
    await tester.ensureVisible(autoStartTile);
    await tester.pumpAndSettle();
    await tester.tap(autoStartTile);
    await tester.pumpAndSettle();
    expect(fake.config.autoStartOnBoot, isFalse);
    expect(fake.config.launchAppOnBoot, isFalse);

    // 切换深色外观主题并落盘
    final darkSegment = find.text('深色');
    await tester.scrollUntilVisible(
      darkSegment,
      200,
      scrollable: settingsListScrollable,
    );
    await tester.tap(darkSegment);
    await tester.pumpAndSettle();
    expect(fake.config.themeMode, 'dark');
  });

  testWidgets('logs page filters records, offers recovery CTA, and confirms clear',
      (WidgetTester tester) async {
    final fake = _FakeBridge(
      logs: const [
        ExecutionLogModel(
          id: '1',
          timestamp: 1795653821000,
          shift: 'MORNING',
          mode: 'DRY_RUN',
          status: 'DRY_RUN_DONE',
          summary: '演练识别成功',
          recognizedTexts: ['上班打卡'],
          attempts: 1,
          durationMs: 3200,
          steps: ['step1'],
        ),
        ExecutionLogModel(
          id: '2',
          timestamp: 1795689821000,
          shift: 'EVENING',
          mode: 'SCHEDULED',
          status: 'FAILED_ACCESSIBILITY_OFF',
          summary: '无障碍服务未开启导致中止',
          recognizedTexts: [],
          attempts: 1,
          durationMs: 800,
          steps: ['step1'],
        ),
      ],
    );

    await tester.pumpWidget(WorkAutoApp(bridge: fake));
    await tester.pumpAndSettle();

    await tester.tap(find.text('日志'));
    await tester.pumpAndSettle();

    expect(find.text('上班 · 演练完成'), findsOneWidget);
    expect(find.text('下班 · 无障碍未开'), findsOneWidget);

    // 仅筛选异常与告警，并展开触发「去开启无障碍」一键恢复
    await tester.tap(find.text('异常与告警 (1)'));
    await tester.pumpAndSettle();
    expect(find.text('下班 · 无障碍未开'), findsOneWidget);
    expect(find.text('上班 · 演练完成'), findsNothing);

    await tester.tap(find.text('下班 · 无障碍未开'));
    await tester.pumpAndSettle();
    final fixAccessibilityBtn = find.text('去开启无障碍');
    await tester.ensureVisible(fixAccessibilityBtn);
    await tester.pumpAndSettle();
    await tester.tap(fixAccessibilityBtn);
    await tester.pumpAndSettle();
    expect(fake.lastOpenedPermission, 'accessibility');

    // 点击清空弹出二次确认，先取消不删除，再确认才删除
    final clearBtn = find.text('清空');
    await tester.ensureVisible(clearBtn);
    await tester.pumpAndSettle();
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();
    expect(find.text('清空全部执行日志？'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(fake.clearLogsCalls, 0);

    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('清空日志'));
    await tester.pumpAndSettle();
    expect(fake.clearLogsCalls, 1);
  });

  testWidgets(
      'all 4 pages render cleanly on 360dp narrow screen with 1.3x text scale and dark theme',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeBridge(
      permissions: const PermissionsStatusModel(
        accessibility: false,
        overlay: false,
        exactAlarm: true,
        batteryOptimization: true,
        notification: false,
        wecomInstalled: true,
        allCriticalReady: false,
        romBrand: 'Xiaomi',
        androidRelease: '15',
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 740),
          textScaler: TextScaler.linear(1.3),
        ),
        child: WorkAutoApp(bridge: fake, themeMode: ThemeMode.dark),
      ),
    );
    await tester.pumpAndSettle();

    // 依次访问全部 4 个 Tab，确保无任何 RenderFlex overflow 或异常
    for (final label in ['首页', '排班', '日志', '设置']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    // 确认一步式权限引导按钮可见
    expect(find.textContaining('下一步：去开启无障碍服务'), findsOneWidget);
  });

  testWidgets('switches to NavigationRail on expanded tablet width >= 600dp',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(840, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fake = _FakeBridge();
    await tester.pumpWidget(WorkAutoApp(bridge: fake));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_auto/main.dart';
import 'package:work_auto/models/work_auto_models.dart';
import 'package:work_auto/services/work_auto_bridge.dart';

class _FakeBridge implements WorkAutoBridge {
  _FakeBridge();

  final _controller = StreamController<Map<String, dynamic>>.broadcast();
  AppConfigModel config = AppConfigModel.defaults();
  CalendarConfigModel calendar = CalendarConfigModel.defaults();
  int rerollCalls = 0;
  String? lastTestSendKey;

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
      todayIsWorkday: false,
      todayReason: '周末休息',
      isRunning: false,
      permissions: const PermissionsStatusModel(
        accessibility: true,
        overlay: true,
        exactAlarm: true,
        batteryOptimization: true,
        notification: true,
        wecomInstalled: true,
        allCriticalReady: true,
        romBrand: 'Xiaomi',
        androidRelease: '14',
      ),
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
      logs: const [],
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
  Future<void> skipToday(String shift) async {}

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
  Future<bool> openPermissionSettings(String type) async => true;

  @override
  Future<void> clearExecutionLogs() async {}
}

void main() {
  testWidgets('renders dashboard, switches tabs, and triggers reroll & test push',
      (WidgetTester tester) async {
    final fake = _FakeBridge();
    await tester.pumpWidget(WorkAutoApp(bridge: fake));
    await tester.pumpAndSettle();

    expect(find.text('WorkAuto 打卡助手'), findsOneWidget);
    expect(find.text('明天 08:47:19（上班）'), findsOneWidget);

    await tester.tap(find.text('重新随机时间'));
    await tester.pumpAndSettle();
    expect(fake.rerollCalls, 1);

    // 切换到设置页并测试 Server酱推送
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    final serverChanTitle = find.text('Server酱（经典版）微信推送');
    await tester.scrollUntilVisible(
      serverChanTitle,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(serverChanTitle, findsOneWidget);

    final keyField = find.widgetWithText(TextField, 'Server酱 SendKey');
    await tester.scrollUntilVisible(
      keyField,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(keyField, 'SCT_TEST_KEY_123');
    final sendTestBtn = find.text('发送测试消息');
    await tester.scrollUntilVisible(
      sendTestBtn,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(sendTestBtn);
    await tester.pumpAndSettle();
    expect(fake.lastTestSendKey, 'SCT_TEST_KEY_123');
  });
}

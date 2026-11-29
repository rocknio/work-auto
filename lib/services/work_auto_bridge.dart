import 'package:flutter/services.dart';
import '../models/work_auto_models.dart';

class ActionFeedback {
  const ActionFeedback({required this.ok, required this.message});

  final bool ok;
  final String message;
}

abstract class WorkAutoBridge {
  Stream<Map<String, dynamic>> get events;

  Future<DashboardStateModel> getDashboardState();
  Future<void> saveAppConfig(AppConfigModel config);
  Future<void> saveCalendarConfig(CalendarConfigModel calendar);
  Future<ActionFeedback> syncCnHolidays(int year);
  Future<void> rerollNextSchedule();
  Future<void> skipToday(String shift);
  Future<ActionFeedback> runDryRun(String shift);
  Future<ActionFeedback> runManualPunch(String shift);
  Future<bool> stopCurrentRun();
  Future<ActionFeedback> sendTestServerChan(String sendKey);
  Future<bool> openPermissionSettings(String type);
  Future<void> clearExecutionLogs();
}

class NativeWorkAutoBridge implements WorkAutoBridge {
  NativeWorkAutoBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _method = methodChannel ?? const MethodChannel('com.workauto/bridge'),
        _event = eventChannel ?? const EventChannel('com.workauto/events');

  final MethodChannel _method;
  final EventChannel _event;
  Stream<Map<String, dynamic>>? _cachedStream;

  @override
  Stream<Map<String, dynamic>> get events {
    _cachedStream ??= _event.receiveBroadcastStream().map((dynamic raw) {
      if (raw is Map<dynamic, dynamic>) {
        return raw.map((k, v) => MapEntry(k.toString(), v));
      }
      return <String, dynamic>{};
    }).asBroadcastStream();
    return _cachedStream!;
  }

  @override
  Future<DashboardStateModel> getDashboardState() async {
    final result = await _method.invokeMapMethod<dynamic, dynamic>(
      'getDashboardState',
    );
    if (result == null) return DashboardStateModel.empty();
    return DashboardStateModel.fromMap(result);
  }

  @override
  Future<void> saveAppConfig(AppConfigModel config) async {
    await _method.invokeMethod('saveAppConfig', config.toMap());
  }

  @override
  Future<void> saveCalendarConfig(CalendarConfigModel calendar) async {
    await _method.invokeMethod('saveCalendarConfig', calendar.toMap());
  }

  @override
  Future<ActionFeedback> syncCnHolidays(int year) async {
    final res = await _method.invokeMapMethod<dynamic, dynamic>(
      'syncCnHolidays',
      {'year': year},
    );
    return ActionFeedback(
      ok: (res?['ok'] as bool?) ?? false,
      message: (res?['message'] as String?) ?? '同步失败',
    );
  }

  @override
  Future<void> rerollNextSchedule() async {
    await _method.invokeMethod('rerollNextSchedule');
  }

  @override
  Future<void> skipToday(String shift) async {
    await _method.invokeMethod('skipToday', {'shift': shift});
  }

  @override
  Future<ActionFeedback> runDryRun(String shift) async {
    final res = await _method.invokeMapMethod<dynamic, dynamic>(
      'runDryRun',
      {'shift': shift},
    );
    return ActionFeedback(
      ok: (res?['started'] as bool?) ?? false,
      message: (res?['message'] as String?) ?? '启动演练失败',
    );
  }

  @override
  Future<ActionFeedback> runManualPunch(String shift) async {
    final res = await _method.invokeMapMethod<dynamic, dynamic>(
      'runManualPunch',
      {'shift': shift},
    );
    return ActionFeedback(
      ok: (res?['started'] as bool?) ?? false,
      message: (res?['message'] as String?) ?? '启动打卡失败',
    );
  }

  @override
  Future<bool> stopCurrentRun() async {
    final res = await _method.invokeMethod<bool>('stopCurrentRun');
    return res ?? false;
  }

  @override
  Future<ActionFeedback> sendTestServerChan(String sendKey) async {
    final res = await _method.invokeMapMethod<dynamic, dynamic>(
      'sendTestServerChan',
      {'sendKey': sendKey},
    );
    return ActionFeedback(
      ok: (res?['ok'] as bool?) ?? false,
      message: (res?['message'] as String?) ?? '推送失败',
    );
  }

  @override
  Future<bool> openPermissionSettings(String type) async {
    final res = await _method.invokeMethod<bool>(
      'openPermissionSettings',
      {'type': type},
    );
    return res ?? false;
  }

  @override
  Future<void> clearExecutionLogs() async {
    await _method.invokeMethod('clearExecutionLogs');
  }
}

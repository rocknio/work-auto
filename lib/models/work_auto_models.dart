class ShiftWindowModel {
  const ShiftWindowModel({
    required this.enabled,
    required this.startMinutes,
    required this.endMinutes,
  });

  final bool enabled;
  final int startMinutes;
  final int endMinutes;

  String get rangeText =>
      '${formatMinutes(startMinutes)} - ${formatMinutes(endMinutes)}';

  ShiftWindowModel copyWith({
    bool? enabled,
    int? startMinutes,
    int? endMinutes,
  }) {
    return ShiftWindowModel(
      enabled: enabled ?? this.enabled,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
      };

  factory ShiftWindowModel.fromMap(
    Map<dynamic, dynamic>? map, {
    required int defaultStart,
    required int defaultEnd,
  }) {
    if (map == null) {
      return ShiftWindowModel(
        enabled: true,
        startMinutes: defaultStart,
        endMinutes: defaultEnd,
      );
    }
    return ShiftWindowModel(
      enabled: (map['enabled'] as bool?) ?? true,
      startMinutes: (map['startMinutes'] as num?)?.toInt() ?? defaultStart,
      endMinutes: (map['endMinutes'] as num?)?.toInt() ?? defaultEnd,
    );
  }

  static String formatMinutes(int minutesOfDay) {
    final safe = minutesOfDay.clamp(0, 1439);
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class AppConfigModel {
  const AppConfigModel({
    required this.enabled,
    required this.morning,
    required this.evening,
    required this.antiRepeatWindowSize,
    required this.minDiffFromLastMinutes,
    required this.allowUpdateEveningPunch,
    required this.keepAliveEnabled,
    required this.serverChanSendKey,
    required this.notifyOnSuccess,
    required this.notifyOnFailure,
    required this.notifyOnBoot,
    required this.wecomPackageName,
    required this.morningAutoWaitSeconds,
    required this.locationWaitTimeoutSeconds,
    required this.maxRetryCount,
    required this.retryDelaySeconds,
    this.themeMode = 'system',
    this.autoStartOnBoot = true,
    this.launchAppOnBoot = false,
  });

  final bool enabled;
  final ShiftWindowModel morning;
  final ShiftWindowModel evening;
  final int antiRepeatWindowSize;
  final int minDiffFromLastMinutes;
  final bool allowUpdateEveningPunch;
  final bool keepAliveEnabled;
  final String serverChanSendKey;
  final bool notifyOnSuccess;
  final bool notifyOnFailure;
  final bool notifyOnBoot;
  final String wecomPackageName;
  final int morningAutoWaitSeconds;
  final int locationWaitTimeoutSeconds;
  final int maxRetryCount;
  final int retryDelaySeconds;
  final String themeMode;
  final bool autoStartOnBoot;
  final bool launchAppOnBoot;

  factory AppConfigModel.defaults() => const AppConfigModel(
        enabled: true,
        morning: ShiftWindowModel(
          enabled: true,
          startMinutes: 8 * 60 + 40,
          endMinutes: 8 * 60 + 55,
        ),
        evening: ShiftWindowModel(
          enabled: true,
          startMinutes: 18 * 60 + 5,
          endMinutes: 18 * 60 + 25,
        ),
        antiRepeatWindowSize: 5,
        minDiffFromLastMinutes: 3,
        allowUpdateEveningPunch: false,
        keepAliveEnabled: true,
        serverChanSendKey: '',
        notifyOnSuccess: true,
        notifyOnFailure: true,
        notifyOnBoot: true,
        wecomPackageName: 'com.tencent.wework',
        morningAutoWaitSeconds: 8,
        locationWaitTimeoutSeconds: 15,
        maxRetryCount: 2,
        retryDelaySeconds: 30,
        themeMode: 'system',
        autoStartOnBoot: true,
        launchAppOnBoot: false,
      );

  AppConfigModel copyWith({
    bool? enabled,
    ShiftWindowModel? morning,
    ShiftWindowModel? evening,
    int? antiRepeatWindowSize,
    int? minDiffFromLastMinutes,
    bool? allowUpdateEveningPunch,
    bool? keepAliveEnabled,
    String? serverChanSendKey,
    bool? notifyOnSuccess,
    bool? notifyOnFailure,
    bool? notifyOnBoot,
    String? wecomPackageName,
    int? morningAutoWaitSeconds,
    int? locationWaitTimeoutSeconds,
    int? maxRetryCount,
    int? retryDelaySeconds,
    String? themeMode,
    bool? autoStartOnBoot,
    bool? launchAppOnBoot,
  }) {
    return AppConfigModel(
      enabled: enabled ?? this.enabled,
      morning: morning ?? this.morning,
      evening: evening ?? this.evening,
      antiRepeatWindowSize: antiRepeatWindowSize ?? this.antiRepeatWindowSize,
      minDiffFromLastMinutes:
          minDiffFromLastMinutes ?? this.minDiffFromLastMinutes,
      allowUpdateEveningPunch:
          allowUpdateEveningPunch ?? this.allowUpdateEveningPunch,
      keepAliveEnabled: keepAliveEnabled ?? this.keepAliveEnabled,
      serverChanSendKey: serverChanSendKey ?? this.serverChanSendKey,
      notifyOnSuccess: notifyOnSuccess ?? this.notifyOnSuccess,
      notifyOnFailure: notifyOnFailure ?? this.notifyOnFailure,
      notifyOnBoot: notifyOnBoot ?? this.notifyOnBoot,
      wecomPackageName: wecomPackageName ?? this.wecomPackageName,
      morningAutoWaitSeconds:
          morningAutoWaitSeconds ?? this.morningAutoWaitSeconds,
      locationWaitTimeoutSeconds:
          locationWaitTimeoutSeconds ?? this.locationWaitTimeoutSeconds,
      maxRetryCount: maxRetryCount ?? this.maxRetryCount,
      retryDelaySeconds: retryDelaySeconds ?? this.retryDelaySeconds,
      themeMode: themeMode ?? this.themeMode,
      autoStartOnBoot: autoStartOnBoot ?? this.autoStartOnBoot,
      launchAppOnBoot: launchAppOnBoot ?? this.launchAppOnBoot,
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'morning': morning.toMap(),
        'evening': evening.toMap(),
        'antiRepeatWindowSize': antiRepeatWindowSize,
        'minDiffFromLastMinutes': minDiffFromLastMinutes,
        'allowUpdateEveningPunch': allowUpdateEveningPunch,
        'keepAliveEnabled': keepAliveEnabled,
        'serverChanSendKey': serverChanSendKey,
        'notifyOnSuccess': notifyOnSuccess,
        'notifyOnFailure': notifyOnFailure,
        'notifyOnBoot': notifyOnBoot,
        'wecomPackageName': wecomPackageName,
        'morningAutoWaitSeconds': morningAutoWaitSeconds,
        'locationWaitTimeoutSeconds': locationWaitTimeoutSeconds,
        'maxRetryCount': maxRetryCount,
        'retryDelaySeconds': retryDelaySeconds,
        'themeMode': themeMode,
        'autoStartOnBoot': autoStartOnBoot,
        'launchAppOnBoot': launchAppOnBoot,
      };

  factory AppConfigModel.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return AppConfigModel.defaults();
    final rawTheme = (map['themeMode'] as String?)?.toLowerCase();
    final normalizedTheme =
        (rawTheme == 'light' || rawTheme == 'dark') ? rawTheme! : 'system';
    return AppConfigModel(
      enabled: (map['enabled'] as bool?) ?? true,
      morning: ShiftWindowModel.fromMap(
        map['morning'] as Map<dynamic, dynamic>?,
        defaultStart: 520,
        defaultEnd: 535,
      ),
      evening: ShiftWindowModel.fromMap(
        map['evening'] as Map<dynamic, dynamic>?,
        defaultStart: 1085,
        defaultEnd: 1105,
      ),
      antiRepeatWindowSize:
          (map['antiRepeatWindowSize'] as num?)?.toInt() ?? 5,
      minDiffFromLastMinutes:
          (map['minDiffFromLastMinutes'] as num?)?.toInt() ?? 3,
      allowUpdateEveningPunch:
          (map['allowUpdateEveningPunch'] as bool?) ?? false,
      keepAliveEnabled: (map['keepAliveEnabled'] as bool?) ?? true,
      serverChanSendKey: (map['serverChanSendKey'] as String?) ?? '',
      notifyOnSuccess: (map['notifyOnSuccess'] as bool?) ?? true,
      notifyOnFailure: (map['notifyOnFailure'] as bool?) ?? true,
      notifyOnBoot: (map['notifyOnBoot'] as bool?) ?? true,
      wecomPackageName:
          (map['wecomPackageName'] as String?) ?? 'com.tencent.wework',
      morningAutoWaitSeconds:
          (map['morningAutoWaitSeconds'] as num?)?.toInt() ?? 8,
      locationWaitTimeoutSeconds:
          (map['locationWaitTimeoutSeconds'] as num?)?.toInt() ?? 15,
      maxRetryCount: (map['maxRetryCount'] as num?)?.toInt() ?? 2,
      retryDelaySeconds: (map['retryDelaySeconds'] as num?)?.toInt() ?? 30,
      themeMode: normalizedTheme,
      autoStartOnBoot: (map['autoStartOnBoot'] as bool?) ?? true,
      launchAppOnBoot: (map['launchAppOnBoot'] as bool?) ?? false,
    );
  }
}

class HolidayDayModel {
  const HolidayDayModel({
    required this.isOffDay,
    required this.name,
  });

  final bool isOffDay;
  final String name;

  Map<String, dynamic> toMap() => {
        'isOffDay': isOffDay,
        'name': name,
      };

  factory HolidayDayModel.fromMap(Map<dynamic, dynamic> map) => HolidayDayModel(
        isOffDay: (map['isOffDay'] as bool?) ?? true,
        name: (map['name'] as String?) ?? '',
      );
}

class LeaveRangeModel {
  const LeaveRangeModel({
    required this.id,
    required this.startDate,
    required this.endDate,
    required this.note,
  });

  final String id;
  final String startDate;
  final String endDate;
  final String note;

  Map<String, dynamic> toMap() => {
        'id': id,
        'startDate': startDate,
        'endDate': endDate,
        'note': note,
      };

  factory LeaveRangeModel.fromMap(Map<dynamic, dynamic> map) => LeaveRangeModel(
        id: (map['id'] as String?) ?? '',
        startDate: (map['startDate'] as String?) ?? '',
        endDate: (map['endDate'] as String?) ?? '',
        note: (map['note'] as String?) ?? '',
      );
}

class CalendarConfigModel {
  const CalendarConfigModel({
    required this.useCnHolidays,
    required this.holidayCache,
    required this.manualOverrides,
    required this.leaveRanges,
    required this.skippedSlots,
    required this.lastHolidaySyncAt,
  });

  final bool useCnHolidays;
  final Map<String, Map<String, HolidayDayModel>> holidayCache;
  final Map<String, String> manualOverrides;
  final List<LeaveRangeModel> leaveRanges;
  final List<String> skippedSlots;
  final int lastHolidaySyncAt;

  factory CalendarConfigModel.defaults() => const CalendarConfigModel(
        useCnHolidays: true,
        holidayCache: {},
        manualOverrides: {},
        leaveRanges: [],
        skippedSlots: [],
        lastHolidaySyncAt: 0,
      );

  CalendarConfigModel copyWith({
    bool? useCnHolidays,
    Map<String, Map<String, HolidayDayModel>>? holidayCache,
    Map<String, String>? manualOverrides,
    List<LeaveRangeModel>? leaveRanges,
    List<String>? skippedSlots,
    int? lastHolidaySyncAt,
  }) {
    return CalendarConfigModel(
      useCnHolidays: useCnHolidays ?? this.useCnHolidays,
      holidayCache: holidayCache ?? this.holidayCache,
      manualOverrides: manualOverrides ?? this.manualOverrides,
      leaveRanges: leaveRanges ?? this.leaveRanges,
      skippedSlots: skippedSlots ?? this.skippedSlots,
      lastHolidaySyncAt: lastHolidaySyncAt ?? this.lastHolidaySyncAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'useCnHolidays': useCnHolidays,
        'holidayCache': holidayCache.map(
          (year, days) => MapEntry(
            year,
            days.map((date, info) => MapEntry(date, info.toMap())),
          ),
        ),
        'manualOverrides': manualOverrides,
        'leaveRanges': leaveRanges.map((e) => e.toMap()).toList(),
        'skippedSlots': skippedSlots,
        'lastHolidaySyncAt': lastHolidaySyncAt,
      };

  factory CalendarConfigModel.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return CalendarConfigModel.defaults();
    final cache = <String, Map<String, HolidayDayModel>>{};
    final rawCache = map['holidayCache'] as Map<dynamic, dynamic>?;
    rawCache?.forEach((yearKey, daysVal) {
      final daysMap = daysVal as Map<dynamic, dynamic>?;
      if (daysMap != null) {
        final parsed = <String, HolidayDayModel>{};
        daysMap.forEach((dateKey, infoVal) {
          if (infoVal is Map<dynamic, dynamic>) {
            parsed[dateKey.toString()] = HolidayDayModel.fromMap(infoVal);
          }
        });
        cache[yearKey.toString()] = parsed;
      }
    });

    final overrides = <String, String>{};
    (map['manualOverrides'] as Map<dynamic, dynamic>?)?.forEach((k, v) {
      overrides[k.toString()] = v.toString();
    });

    final leaves = (map['leaveRanges'] as List<dynamic>?)
            ?.whereType<Map<dynamic, dynamic>>()
            .map(LeaveRangeModel.fromMap)
            .toList() ??
        const <LeaveRangeModel>[];

    final skipped = (map['skippedSlots'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];

    return CalendarConfigModel(
      useCnHolidays: (map['useCnHolidays'] as bool?) ?? true,
      holidayCache: cache,
      manualOverrides: overrides,
      leaveRanges: leaves,
      skippedSlots: skipped,
      lastHolidaySyncAt: (map['lastHolidaySyncAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class ScheduledTaskModel {
  const ScheduledTaskModel({
    required this.date,
    required this.shift,
    required this.triggerEpochMillis,
    required this.minuteOfDay,
    required this.secondOfMinute,
  });

  final String date;
  final String shift;
  final int triggerEpochMillis;
  final int minuteOfDay;
  final int secondOfMinute;

  String get shiftLabel => shift == 'EVENING' ? '下班' : '上班';

  String get formattedTime {
    final h = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final m = (minuteOfDay % 60).toString().padLeft(2, '0');
    final s = secondOfMinute.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  factory ScheduledTaskModel.fromMap(Map<dynamic, dynamic> map) =>
      ScheduledTaskModel(
        date: (map['date'] as String?) ?? '',
        shift: (map['shift'] as String?) ?? 'MORNING',
        triggerEpochMillis: (map['triggerEpochMillis'] as num?)?.toInt() ?? 0,
        minuteOfDay: (map['minuteOfDay'] as num?)?.toInt() ?? 0,
        secondOfMinute: (map['secondOfMinute'] as num?)?.toInt() ?? 0,
      );
}

class PunchHistoryEntryModel {
  const PunchHistoryEntryModel({
    required this.date,
    required this.shift,
    required this.minuteOfDay,
    required this.secondOfMinute,
    required this.status,
    required this.recordedAt,
  });

  final String date;
  final String shift;
  final int minuteOfDay;
  final int secondOfMinute;
  final String status;
  final int recordedAt;

  String get shiftLabel => shift == 'EVENING' ? '下班' : '上班';

  String get formattedTime {
    final h = (minuteOfDay ~/ 60).toString().padLeft(2, '0');
    final m = (minuteOfDay % 60).toString().padLeft(2, '0');
    final s = secondOfMinute.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  factory PunchHistoryEntryModel.fromMap(Map<dynamic, dynamic> map) =>
      PunchHistoryEntryModel(
        date: (map['date'] as String?) ?? '',
        shift: (map['shift'] as String?) ?? 'MORNING',
        minuteOfDay: (map['minuteOfDay'] as num?)?.toInt() ?? 0,
        secondOfMinute: (map['secondOfMinute'] as num?)?.toInt() ?? 0,
        status: (map['status'] as String?) ?? '',
        recordedAt: (map['recordedAt'] as num?)?.toInt() ?? 0,
      );
}

class ExecutionLogModel {
  const ExecutionLogModel({
    required this.id,
    required this.timestamp,
    required this.shift,
    required this.mode,
    required this.status,
    required this.summary,
    required this.recognizedTexts,
    required this.attempts,
    required this.durationMs,
    required this.steps,
  });

  final String id;
  final int timestamp;
  final String shift;
  final String mode;
  final String status;
  final String summary;
  final List<String> recognizedTexts;
  final int attempts;
  final int durationMs;
  final List<String> steps;

  String get shiftLabel => shift == 'EVENING' ? '下班' : '上班';

  String get modeLabel => switch (mode) {
        'DRY_RUN' => '演练',
        'MANUAL_RUN' => '手动',
        _ => '定时',
      };

  String get statusLabel => switch (status) {
        'SUCCESS' => '打卡成功',
        'SKIPPED_ALREADY_PUNCHED' => '已打卡跳过',
        'ABORTED_EARLY_LEAVE' => '防早退中止',
        'ABORTED_OUTSIDE_RANGE' => '防外勤中止',
        'FAILED_ACCESSIBILITY_OFF' => '无障碍未开',
        'FAILED_WECOM_NOT_INSTALLED' => '未装企业微信',
        'FAILED_TIMEOUT' => '超时失败',
        'DRY_RUN_DONE' => '演练完成',
        _ => '执行异常',
      };

  bool get isSuccess =>
      status == 'SUCCESS' ||
      status == 'SKIPPED_ALREADY_PUNCHED' ||
      status == 'DRY_RUN_DONE';

  bool get isWarning =>
      status == 'ABORTED_EARLY_LEAVE' || status == 'ABORTED_OUTSIDE_RANGE';

  factory ExecutionLogModel.fromMap(Map<dynamic, dynamic> map) =>
      ExecutionLogModel(
        id: (map['id'] as String?) ?? '',
        timestamp: (map['timestamp'] as num?)?.toInt() ?? 0,
        shift: (map['shift'] as String?) ?? 'MORNING',
        mode: (map['mode'] as String?) ?? 'SCHEDULED',
        status: (map['status'] as String?) ?? 'FAILED_UNKNOWN',
        summary: (map['summary'] as String?) ?? '',
        recognizedTexts: (map['recognizedTexts'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        attempts: (map['attempts'] as num?)?.toInt() ?? 1,
        durationMs: (map['durationMs'] as num?)?.toInt() ?? 0,
        steps: (map['steps'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );
}

class PermissionsStatusModel {
  const PermissionsStatusModel({
    required this.accessibility,
    required this.overlay,
    required this.exactAlarm,
    required this.batteryOptimization,
    required this.notification,
    required this.wecomInstalled,
    required this.allCriticalReady,
    required this.romBrand,
    required this.androidRelease,
  });

  final bool accessibility;
  final bool overlay;
  final bool exactAlarm;
  final bool batteryOptimization;
  final bool notification;
  final bool wecomInstalled;
  final bool allCriticalReady;
  final String romBrand;
  final String androidRelease;

  factory PermissionsStatusModel.defaults() => const PermissionsStatusModel(
        accessibility: false,
        overlay: false,
        exactAlarm: false,
        batteryOptimization: false,
        notification: false,
        wecomInstalled: false,
        allCriticalReady: false,
        romBrand: 'Android',
        androidRelease: '',
      );

  factory PermissionsStatusModel.fromMap(Map<dynamic, dynamic>? map) {
    if (map == null) return PermissionsStatusModel.defaults();
    return PermissionsStatusModel(
      accessibility: (map['accessibility'] as bool?) ?? false,
      overlay: (map['overlay'] as bool?) ?? false,
      exactAlarm: (map['exactAlarm'] as bool?) ?? false,
      batteryOptimization: (map['batteryOptimization'] as bool?) ?? false,
      notification: (map['notification'] as bool?) ?? false,
      wecomInstalled: (map['wecomInstalled'] as bool?) ?? false,
      allCriticalReady: (map['allCriticalReady'] as bool?) ?? false,
      romBrand: (map['romBrand'] as String?) ?? 'Android',
      androidRelease: (map['androidRelease'] as String?) ?? '',
    );
  }
}

class DaySchedulePreviewModel {
  const DaySchedulePreviewModel({
    required this.date,
    required this.dayOfWeek,
    required this.isWorkday,
    required this.reason,
    required this.source,
  });

  final String date;
  final int dayOfWeek; // 1 (Mon) .. 7 (Sun)
  final bool isWorkday;
  final String reason;
  final String source;

  String get weekdayLabel => switch (dayOfWeek) {
        1 => '周一',
        2 => '周二',
        3 => '周三',
        4 => '周四',
        5 => '周五',
        6 => '周六',
        7 => '周日',
        _ => '',
      };

  String get shortDay {
    final parts = date.split('-');
    if (parts.length == 3) return parts[2];
    return date;
  }

  String get shortTag => switch (source) {
        'OVERRIDE_WORK' => '补班',
        'OVERRIDE_OFF' => '手休',
        'LEAVE' => '请假',
        'HOLIDAY' => '假日',
        'MAKEUP' => '调休',
        'WEEKEND' => '周末',
        _ => '上班',
      };

  factory DaySchedulePreviewModel.fromMap(Map<dynamic, dynamic> map) =>
      DaySchedulePreviewModel(
        date: (map['date'] as String?) ?? '',
        dayOfWeek: (map['dayOfWeek'] as num?)?.toInt() ?? 1,
        isWorkday: (map['isWorkday'] as bool?) ?? true,
        reason: (map['reason'] as String?) ?? '',
        source: (map['source'] as String?) ?? 'WEEKDAY',
      );
}

class DashboardStateModel {
  const DashboardStateModel({
    required this.config,
    required this.calendar,
    required this.nextTask,
    required this.nextTaskLabel,
    required this.todayDate,
    required this.todayIsWorkday,
    required this.todayReason,
    this.upcomingDays = const [],
    this.lastBootRecoveredAt = 0,
    required this.isRunning,
    required this.permissions,
    required this.recentHistory,
    required this.logs,
  });

  final AppConfigModel config;
  final CalendarConfigModel calendar;
  final ScheduledTaskModel? nextTask;
  final String nextTaskLabel;
  final String todayDate;
  final bool todayIsWorkday;
  final String todayReason;
  final List<DaySchedulePreviewModel> upcomingDays;
  final int lastBootRecoveredAt;
  final bool isRunning;
  final PermissionsStatusModel permissions;
  final List<PunchHistoryEntryModel> recentHistory;
  final List<ExecutionLogModel> logs;

  factory DashboardStateModel.empty() => DashboardStateModel(
        config: AppConfigModel.defaults(),
        calendar: CalendarConfigModel.defaults(),
        nextTask: null,
        nextTaskLabel: '暂无待执行打卡任务',
        todayDate: '',
        todayIsWorkday: true,
        todayReason: '常规工作日',
        upcomingDays: const [],
        lastBootRecoveredAt: 0,
        isRunning: false,
        permissions: PermissionsStatusModel.defaults(),
        recentHistory: const [],
        logs: const [],
      );

  factory DashboardStateModel.fromMap(Map<dynamic, dynamic> map) {
    final nextTaskRaw = map['nextTask'] as Map<dynamic, dynamic>?;
    return DashboardStateModel(
      config: AppConfigModel.fromMap(map['config'] as Map<dynamic, dynamic>?),
      calendar:
          CalendarConfigModel.fromMap(map['calendar'] as Map<dynamic, dynamic>?),
      nextTask:
          nextTaskRaw == null ? null : ScheduledTaskModel.fromMap(nextTaskRaw),
      nextTaskLabel: (map['nextTaskLabel'] as String?) ?? '暂无待执行打卡任务',
      todayDate: (map['todayDate'] as String?) ?? '',
      todayIsWorkday: (map['todayIsWorkday'] as bool?) ?? true,
      todayReason: (map['todayReason'] as String?) ?? '',
      upcomingDays: (map['upcomingDays'] as List<dynamic>?)
              ?.whereType<Map<dynamic, dynamic>>()
              .map(DaySchedulePreviewModel.fromMap)
              .toList() ??
          const [],
      lastBootRecoveredAt: (map['lastBootRecoveredAt'] as num?)?.toInt() ?? 0,
      isRunning: (map['isRunning'] as bool?) ?? false,
      permissions: PermissionsStatusModel.fromMap(
        map['permissions'] as Map<dynamic, dynamic>?,
      ),
      recentHistory: (map['recentHistory'] as List<dynamic>?)
              ?.whereType<Map<dynamic, dynamic>>()
              .map(PunchHistoryEntryModel.fromMap)
              .toList() ??
          const [],
      logs: (map['logs'] as List<dynamic>?)
              ?.whereType<Map<dynamic, dynamic>>()
              .map(ExecutionLogModel.fromMap)
              .toList() ??
          const [],
    );
  }
}

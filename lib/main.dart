import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'models/work_auto_models.dart';
import 'pages/dashboard_page.dart';
import 'pages/logs_page.dart';
import 'pages/schedule_page.dart';
import 'pages/settings_page.dart';
import 'services/work_auto_bridge.dart';
import 'theme/work_auto_theme.dart';
import 'widgets/work_auto_components.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WorkAutoApp(bridge: NativeWorkAutoBridge()));
}

class WorkAutoApp extends StatefulWidget {
  const WorkAutoApp({
    super.key,
    required this.bridge,
    this.themeMode,
  });

  final WorkAutoBridge bridge;

  /// 若外部（如测试）显式指定 themeMode，则优先使用；否则由用户保存在配置中的 themeMode 驱动。
  final ThemeMode? themeMode;

  @override
  State<WorkAutoApp> createState() => _WorkAutoAppState();
}

class _WorkAutoAppState extends State<WorkAutoApp> {
  ThemeMode _resolvedThemeMode = ThemeMode.system;

  ThemeMode _parseThemeMode(String raw) => switch (raw) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  void _handleThemeModeChanged(String raw) {
    final next = _parseThemeMode(raw);
    if (next != _resolvedThemeMode) {
      setState(() => _resolvedThemeMode = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WorkAuto 打卡助手',
      debugShowCheckedModeBanner: false,
      theme: WorkAutoTheme.light(),
      darkTheme: WorkAutoTheme.dark(),
      themeMode: widget.themeMode ?? _resolvedThemeMode,
      home: WorkAutoShell(
        bridge: widget.bridge,
        onThemeModeChanged: _handleThemeModeChanged,
      ),
    );
  }
}

class WorkAutoShell extends StatefulWidget {
  const WorkAutoShell({
    super.key,
    required this.bridge,
    this.onThemeModeChanged,
  });

  final WorkAutoBridge bridge;
  final ValueChanged<String>? onThemeModeChanged;

  @override
  State<WorkAutoShell> createState() => _WorkAutoShellState();
}

class _WorkAutoShellState extends State<WorkAutoShell>
    with WidgetsBindingObserver {
  final GlobalKey<SettingsPageState> _settingsKey =
      GlobalKey<SettingsPageState>();

  int _tabIndex = 0;
  DashboardStateModel _state = DashboardStateModel.empty();
  bool _loading = true;
  bool _syncingHolidays = false;
  bool _manualRefreshing = false;
  bool _loadInFlight = false;
  bool _pendingReload = false;
  bool _rerolling = false;
  bool _settingsDirty = false;
  String? _loadError;
  String? _liveStep;

  StreamSubscription<Map<String, dynamic>>? _eventSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();

    _eventSub = widget.bridge.events.listen((event) {
      final type = event['type'] as String?;
      final payload = event['payload'];
      if (type == 'run_step' && payload is Map) {
        if (mounted) {
          setState(() => _liveStep = payload['step']?.toString());
        }
      } else if (type == 'run_started') {
        if (mounted) {
          setState(() => _liveStep = '任务已启动，正在唤醒企业微信…');
        }
        _loadState();
      } else if (type == 'run_finished' ||
          type == 'schedule_updated' ||
          type == 'accessibility_state') {
        if (type == 'run_finished' && mounted) {
          setState(() => _liveStep = null);
        }
        _loadState();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadState();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _eventSub?.cancel();
    super.dispose();
  }

  String _friendlyError(Object error) {
    if (error is PlatformException) {
      final msg = error.message?.trim();
      if (msg != null && msg.isNotEmpty) return msg;
      return '原生服务调用异常，请稍后重试';
    }
    if (error is MissingPluginException) {
      return '未连接到 Android 原生通道';
    }
    final text = error.toString();
    if (text.length > 80) return '服务响应异常，请重试';
    return text;
  }

  Future<void> _loadState({
    bool showErrorToast = false,
    bool showSpinner = false,
  }) async {
    if (_loadInFlight) {
      _pendingReload = true;
      return;
    }
    _loadInFlight = true;
    if (showSpinner && mounted) setState(() => _manualRefreshing = true);
    try {
      final next = await widget.bridge.getDashboardState();
      if (!mounted) return;
      widget.onThemeModeChanged?.call(next.config.themeMode);
      setState(() {
        _state = next;
        _loading = false;
        _manualRefreshing = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _manualRefreshing = false;
        _loadError = '状态读取失败，请点击重试或下拉刷新';
      });
      if (showErrorToast) {
        _showFeedback('状态读取失败：${_friendlyError(e)}', isError: true);
      }
    } finally {
      _loadInFlight = false;
      if (_pendingReload && mounted) {
        _pendingReload = false;
        unawaited(_loadState());
      }
    }
  }

  void _showFeedback(
    String msg, {
    bool isError = false,
    bool isSuccess = false,
    SnackBarAction? action,
  }) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final sem = WorkAutoSemanticColors.of(context);
    final IconData icon = isError
        ? Icons.error_outline_rounded
        : (isSuccess
            ? Icons.check_circle_outline_rounded
            : Icons.info_outline_rounded);
    final Color iconColor = isError
        ? sem.danger
        : (isSuccess ? sem.success : Theme.of(context).colorScheme.primary);

    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 10),
            Expanded(child: Text(msg)),
          ],
        ),
        action: action,
      ),
    );
  }

  Future<bool> _runGuarded(
    Future<void> Function() task, {
    String? successMessage,
    SnackBarAction? undoAction,
    String errorPrefix = '操作失败',
  }) async {
    try {
      await task();
      await _loadState();
      if (successMessage != null) {
        _showFeedback(
          successMessage,
          isSuccess: true,
          action: undoAction,
        );
      }
      return true;
    } catch (e) {
      _showFeedback('$errorPrefix：${_friendlyError(e)}', isError: true);
      return false;
    }
  }

  Future<void> _saveConfig(
    AppConfigModel config, {
    String? toastMessage,
  }) async {
    widget.onThemeModeChanged?.call(config.themeMode);
    await _runGuarded(
      () => widget.bridge.saveAppConfig(config),
      successMessage: toastMessage,
      errorPrefix: '保存配置失败',
    );
  }

  Future<void> _saveCalendar(
    CalendarConfigModel calendar, {
    String? toastMessage,
    SnackBarAction? undoAction,
  }) async {
    await _runGuarded(
      () => widget.bridge.saveCalendarConfig(calendar),
      successMessage: toastMessage,
      undoAction: undoAction,
      errorPrefix: '保存日历配置失败',
    );
  }

  Future<void> _syncHolidays(int year) async {
    setState(() => _syncingHolidays = true);
    try {
      final res = await widget.bridge.syncCnHolidays(year);
      _showFeedback(res.message, isSuccess: res.ok, isError: !res.ok);
      await _loadState();
    } catch (e) {
      _showFeedback('同步节假日失败：${_friendlyError(e)}', isError: true);
    } finally {
      if (mounted) setState(() => _syncingHolidays = false);
    }
  }

  Future<void> _reroll() async {
    setState(() => _rerolling = true);
    try {
      await _runGuarded(
        () => widget.bridge.rerollNextSchedule(),
        successMessage: '已重新生成防雷同打卡时间',
        errorPrefix: '重新生成时间失败',
      );
    } finally {
      if (mounted) setState(() => _rerolling = false);
    }
  }

  Future<void> _skipToday(String shiftAction) async {
    final snapshot = _state.calendar;
    final feedback = switch (shiftAction) {
      'MORNING' => '已跳过今日上班打卡',
      'EVENING' => '已跳过今日下班打卡',
      'UNSKIP_MORNING' => '已恢复今日上班打卡',
      'UNSKIP_EVENING' => '已恢复今日下班打卡',
      'CLEAR_TODAY' => '已恢复今日全部班次',
      _ => '已跳过今日全天打卡',
    };
    await _runGuarded(
      () => widget.bridge.skipToday(shiftAction),
      successMessage: feedback,
      undoAction: SnackBarAction(
        label: '撤销',
        onPressed: () => _saveCalendar(
          snapshot,
          toastMessage: '已撤销今日跳过变更',
        ),
      ),
      errorPrefix: '更新今日跳过状态失败',
    );
  }

  Future<void> _runDryRun(String shift) async {
    try {
      final res = await widget.bridge.runDryRun(shift);
      _showFeedback(res.message, isSuccess: res.ok, isError: !res.ok);
      await _loadState();
    } catch (e) {
      _showFeedback('启动演练失败：${_friendlyError(e)}', isError: true);
    }
  }

  Future<void> _runManualPunch(String shift) async {
    try {
      final res = await widget.bridge.runManualPunch(shift);
      _showFeedback(res.message, isSuccess: res.ok, isError: !res.ok);
      await _loadState();
    } catch (e) {
      _showFeedback('启动手动打卡失败：${_friendlyError(e)}', isError: true);
    }
  }

  Future<void> _stopRun() async {
    try {
      await widget.bridge.stopCurrentRun();
      if (mounted) setState(() => _liveStep = null);
      await _loadState();
      _showFeedback('已发送紧急停止指令', isSuccess: true);
    } catch (e) {
      _showFeedback('发送停止指令失败：${_friendlyError(e)}', isError: true);
    }
  }

  Future<void> _sendTestServerChan(String sendKey) async {
    try {
      final res = await widget.bridge.sendTestServerChan(sendKey);
      _showFeedback(res.message, isSuccess: res.ok, isError: !res.ok);
    } catch (e) {
      _showFeedback('测试推送失败：${_friendlyError(e)}', isError: true);
    }
  }

  Future<void> _openPermission(String type) async {
    try {
      final opened = await widget.bridge.openPermissionSettings(type);
      if (!opened) {
        _showFeedback(
          '当前机型未匹配直达页，请前往 系统设置 → 应用管理 → WorkAuto 手动开启',
          isError: true,
        );
      }
    } catch (e) {
      _showFeedback('打开系统设置失败：${_friendlyError(e)}', isError: true);
    }
  }

  Future<void> _clearLogs() async {
    await _runGuarded(
      () => widget.bridge.clearExecutionLogs(),
      successMessage: '已清空执行与演练日志',
      errorPrefix: '清空日志失败',
    );
  }

  Future<bool> _confirmLeaveSettingsIfDirty() async {
    if (_tabIndex != 3 || !_settingsDirty) return true;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('有尚未保存的设置修改'),
        content: const Text(
          '你在设置页修改了推送密钥或目标应用包名，离开前是否保存？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'stay'),
            child: const Text('留在本页'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('放弃修改'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: const Text('保存并离开'),
          ),
        ],
      ),
    );
    if (choice == 'save') {
      final saved =
          await _settingsKey.currentState?.saveAllUnsavedChanges() ?? true;
      return saved;
    }
    if (choice == 'discard') {
      _settingsKey.currentState?.discardUnsavedChanges();
      return true;
    }
    return false;
  }

  Future<void> _selectTab(int nextIndex) async {
    if (nextIndex == _tabIndex) return;
    final canLeave = await _confirmLeaveSettingsIfDirty();
    if (!canLeave || !mounted) return;
    setState(() => _tabIndex = nextIndex);
  }

  int _missingCriticalPermissionsCount(PermissionsStatusModel p) {
    var missing = 0;
    if (!p.accessibility) missing++;
    if (!p.overlay) missing++;
    if (!p.exactAlarm) missing++;
    if (!p.batteryOptimization) missing++;
    return missing;
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['WorkAuto 打卡助手', '排班与节假日', '演练与日志', '权限与设置'];
    final missingPerms = _missingCriticalPermissionsCount(_state.permissions);
    final useRail = MediaQuery.sizeOf(context).width >= 600;

    final pages = [
      DashboardPage(
        state: _state,
        liveStep: _liveStep,
        loadError: _loadError,
        rerolling: _rerolling,
        onToggleEnabled: (enabled) => _saveConfig(
          _state.config.copyWith(enabled: enabled),
          toastMessage: enabled ? '自动打卡已恢复运行' : '自动打卡已暂停',
        ),
        onReroll: _reroll,
        onSkipToday: _skipToday,
        onStopRun: _stopRun,
        onGoPermissions: () => _selectTab(3),
        onGoLogs: () => _selectTab(2),
        onGoSchedule: () => _selectTab(1),
        onRefresh: () => _loadState(showErrorToast: true),
      ),
      SchedulePage(
        config: _state.config,
        calendar: _state.calendar,
        upcomingDays: _state.upcomingDays,
        syncingHolidays: _syncingHolidays,
        onSaveConfig: (cfg, {toastMessage}) =>
            _saveConfig(cfg, toastMessage: toastMessage),
        onSaveCalendar: (cal, {toastMessage, undoAction}) => _saveCalendar(
          cal,
          toastMessage: toastMessage,
          undoAction: undoAction,
        ),
        onSyncHolidays: _syncHolidays,
      ),
      LogsPage(
        logs: _state.logs,
        isRunning: _state.isRunning,
        liveStep: _liveStep,
        onDryRun: _runDryRun,
        onManualRun: _runManualPunch,
        onStopRun: _stopRun,
        onClearLogs: _clearLogs,
        onOpenAccessibility: () => _openPermission('accessibility'),
        onRefresh: () => _loadState(showErrorToast: true),
      ),
      SettingsPage(
        key: _settingsKey,
        config: _state.config,
        permissions: _state.permissions,
        lastBootRecoveredAt: _state.lastBootRecoveredAt,
        onSaveConfig: (cfg, {toastMessage}) =>
            _saveConfig(cfg, toastMessage: toastMessage),
        onOpenPermission: _openPermission,
        onSendTestServerChan: _sendTestServerChan,
        onRefreshPermissions: () => _loadState(showErrorToast: true),
        onDirtyChanged: (dirty) {
          if (mounted && _settingsDirty != dirty) {
            setState(() => _settingsDirty = dirty);
          }
        },
      ),
    ];

    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final bodyContent = _loading
        ? const DashboardLoadingSkeleton()
        : IndexedStack(index: _tabIndex, children: pages);

    return PopScope(
      canPop: _tabIndex == 0 && !_settingsDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (_tabIndex != 0) {
          await _selectTab(0);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(titles[_tabIndex]),
          actions: [
            IconButton(
              tooltip: '刷新状态',
              onPressed: _manualRefreshing
                  ? null
                  : () => _loadState(showErrorToast: true, showSpinner: true),
              icon: _manualRefreshing && !_loading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: cs.primary,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: useRail
            ? Row(
                children: [
                  NavigationRail(
                    selectedIndex: _tabIndex,
                    labelType: NavigationRailLabelType.all,
                    onDestinationSelected: _selectTab,
                    destinations: [
                      const NavigationRailDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        selectedIcon: Icon(Icons.dashboard_rounded),
                        label: Text('首页'),
                      ),
                      const NavigationRailDestination(
                        icon: Icon(Icons.calendar_month_outlined),
                        selectedIcon: Icon(Icons.calendar_month_rounded),
                        label: Text('排班'),
                      ),
                      NavigationRailDestination(
                        icon: Badge(
                          isLabelVisible: _state.isRunning,
                          backgroundColor: sem.success,
                          child: const Icon(Icons.receipt_long_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: _state.isRunning,
                          backgroundColor: sem.success,
                          child: const Icon(Icons.receipt_long_rounded),
                        ),
                        label: const Text('日志'),
                      ),
                      NavigationRailDestination(
                        icon: Badge(
                          isLabelVisible: missingPerms > 0,
                          backgroundColor: sem.danger,
                          textColor: sem.onDanger,
                          label: Text('$missingPerms'),
                          child: const Icon(Icons.settings_outlined),
                        ),
                        selectedIcon: Badge(
                          isLabelVisible: missingPerms > 0,
                          backgroundColor: sem.danger,
                          textColor: sem.onDanger,
                          label: Text('$missingPerms'),
                          child: const Icon(Icons.settings_rounded),
                        ),
                        label: const Text('设置'),
                      ),
                    ],
                  ),
                  VerticalDivider(width: 1, color: sem.cardBorder),
                  Expanded(child: bodyContent),
                ],
              )
            : bodyContent,
        bottomNavigationBar: useRail
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: sem.cardBorder)),
                ),
                child: NavigationBar(
                  selectedIndex: _tabIndex,
                  onDestinationSelected: _selectTab,
                  destinations: [
                    const NavigationDestination(
                      icon: Icon(Icons.dashboard_outlined),
                      selectedIcon: Icon(Icons.dashboard_rounded),
                      label: '首页',
                    ),
                    const NavigationDestination(
                      icon: Icon(Icons.calendar_month_outlined),
                      selectedIcon: Icon(Icons.calendar_month_rounded),
                      label: '排班',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: _state.isRunning,
                        backgroundColor: sem.success,
                        child: const Icon(Icons.receipt_long_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: _state.isRunning,
                        backgroundColor: sem.success,
                        child: const Icon(Icons.receipt_long_rounded),
                      ),
                      label: '日志',
                    ),
                    NavigationDestination(
                      icon: Badge(
                        isLabelVisible: missingPerms > 0,
                        backgroundColor: sem.danger,
                        textColor: sem.onDanger,
                        label: Text('$missingPerms'),
                        child: const Icon(Icons.settings_outlined),
                      ),
                      selectedIcon: Badge(
                        isLabelVisible: missingPerms > 0,
                        backgroundColor: sem.danger,
                        textColor: sem.onDanger,
                        label: Text('$missingPerms'),
                        child: const Icon(Icons.settings_rounded),
                      ),
                      label: '设置',
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

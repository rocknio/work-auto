import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'models/work_auto_models.dart';
import 'pages/dashboard_page.dart';
import 'pages/logs_page.dart';
import 'pages/schedule_page.dart';
import 'pages/settings_page.dart';
import 'services/work_auto_bridge.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WorkAutoApp(bridge: NativeWorkAutoBridge()));
}

class WorkAutoApp extends StatelessWidget {
  const WorkAutoApp({super.key, required this.bridge});

  final WorkAutoBridge bridge;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WorkAuto 打卡助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1565C0),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1565C0),
        brightness: Brightness.dark,
      ),
      home: WorkAutoShell(bridge: bridge),
    );
  }
}

class WorkAutoShell extends StatefulWidget {
  const WorkAutoShell({super.key, required this.bridge});

  final WorkAutoBridge bridge;

  @override
  State<WorkAutoShell> createState() => _WorkAutoShellState();
}

class _WorkAutoShellState extends State<WorkAutoShell>
    with WidgetsBindingObserver {
  int _tabIndex = 0;
  DashboardStateModel _state = DashboardStateModel.empty();
  bool _loading = true;
  bool _syncingHolidays = false;
  DateTime _now = DateTime.now();
  String? _liveStep;

  Timer? _clockTimer;
  StreamSubscription<Map<String, dynamic>>? _eventSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadState();

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => _now = DateTime.now());
      }
    });

    _eventSub = widget.bridge.events.listen((event) {
      final type = event['type'] as String?;
      final payload = event['payload'];
      if (type == 'run_step' && payload is Map) {
        if (mounted) {
          setState(() => _liveStep = payload['step']?.toString());
        }
      } else if (type == 'run_started') {
        if (mounted) {
          setState(() => _liveStep = '任务已启动…');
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
    _clockTimer?.cancel();
    _eventSub?.cancel();
    super.dispose();
  }

  Future<void> _loadState() async {
    try {
      final next = await widget.bridge.getDashboardState();
      if (!mounted) return;
      setState(() {
        _state = next;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _saveConfig(AppConfigModel config) async {
    await widget.bridge.saveAppConfig(config);
    await _loadState();
  }

  Future<void> _saveCalendar(CalendarConfigModel calendar) async {
    await widget.bridge.saveCalendarConfig(calendar);
    await _loadState();
  }

  Future<void> _syncHolidays(int year) async {
    setState(() => _syncingHolidays = true);
    try {
      final res = await widget.bridge.syncCnHolidays(year);
      _showMessage(res.message);
      await _loadState();
    } finally {
      if (mounted) setState(() => _syncingHolidays = false);
    }
  }

  Future<void> _reroll() async {
    await widget.bridge.rerollNextSchedule();
    await _loadState();
    _showMessage('已重新生成防雷同打卡时间');
  }

  Future<void> _skipToday(String shift) async {
    await widget.bridge.skipToday(shift);
    await _loadState();
  }

  Future<void> _runDryRun(String shift) async {
    final res = await widget.bridge.runDryRun(shift);
    _showMessage(res.message);
    if (res.ok) {
      setState(() => _tabIndex = 2);
    }
    await _loadState();
  }

  Future<void> _runManualPunch(String shift) async {
    final res = await widget.bridge.runManualPunch(shift);
    _showMessage(res.message);
    await _loadState();
  }

  Future<void> _stopRun() async {
    await widget.bridge.stopCurrentRun();
    setState(() => _liveStep = null);
    await _loadState();
    _showMessage('已发送停止指令');
  }

  Future<void> _sendTestServerChan(String sendKey) async {
    final res = await widget.bridge.sendTestServerChan(sendKey);
    _showMessage(res.ok ? '✅ ${res.message}' : '❌ ${res.message}');
  }

  Future<void> _openPermission(String type) async {
    await widget.bridge.openPermissionSettings(type);
  }

  Future<void> _clearLogs() async {
    await widget.bridge.clearExecutionLogs();
    await _loadState();
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['WorkAuto 打卡助手', '排班与节假日', '演练与日志', '设置与权限'];

    final pages = [
      DashboardPage(
        state: _state,
        now: _now,
        liveStep: _liveStep,
        onToggleEnabled: (enabled) =>
            _saveConfig(_state.config.copyWith(enabled: enabled)),
        onReroll: _reroll,
        onSkipToday: _skipToday,
        onDryRun: _runDryRun,
        onStopRun: _stopRun,
        onGoPermissions: () => setState(() => _tabIndex = 3),
        onRefresh: _loadState,
      ),
      SchedulePage(
        config: _state.config,
        calendar: _state.calendar,
        syncingHolidays: _syncingHolidays,
        onSaveConfig: _saveConfig,
        onSaveCalendar: _saveCalendar,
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
      ),
      SettingsPage(
        config: _state.config,
        permissions: _state.permissions,
        onSaveConfig: _saveConfig,
        onOpenPermission: _openPermission,
        onSendTestServerChan: _sendTestServerChan,
        onRefreshPermissions: _loadState,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_tabIndex]),
        actions: [
          IconButton(
            tooltip: '刷新状态',
            onPressed: _loadState,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(index: _tabIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: '首页',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: '排班',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: '日志',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '设置',
          ),
        ],
      ),
    );
  }
}

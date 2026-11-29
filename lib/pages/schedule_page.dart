import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({
    super.key,
    required this.config,
    required this.calendar,
    required this.syncingHolidays,
    required this.onSaveConfig,
    required this.onSaveCalendar,
    required this.onSyncHolidays,
  });

  final AppConfigModel config;
  final CalendarConfigModel calendar;
  final bool syncingHolidays;
  final ValueChanged<AppConfigModel> onSaveConfig;
  final ValueChanged<CalendarConfigModel> onSaveCalendar;
  final ValueChanged<int> onSyncHolidays;

  Future<void> _pickWindowTime(
    BuildContext context, {
    required bool isMorning,
    required bool isStart,
  }) async {
    final window = isMorning ? config.morning : config.evening;
    final currentMinutes = isStart ? window.startMinutes : window.endMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: currentMinutes ~/ 60,
        minute: currentMinutes % 60,
      ),
    );
    if (picked == null) return;
    final pickedMin = picked.hour * 60 + picked.minute;

    int newStart = isStart ? pickedMin : window.startMinutes;
    int newEnd = isStart ? window.endMinutes : pickedMin;
    if (newEnd < newStart) {
      if (isStart) {
        newEnd = (newStart + 10).clamp(0, 1439);
      } else {
        newStart = (newEnd - 10).clamp(0, 1439);
      }
    }

    final updatedWindow =
        window.copyWith(startMinutes: newStart, endMinutes: newEnd);
    onSaveConfig(
      isMorning
          ? config.copyWith(morning: updatedWindow)
          : config.copyWith(evening: updatedWindow),
    );
  }

  Future<void> _addLeaveRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDateRange: DateTimeRange(
        start: now,
        end: now.add(const Duration(days: 1)),
      ),
    );
    if (picked == null || !context.mounted) return;

    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加请假/跳过日期区间'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_fmtDate(picked.start)} 至 ${_fmtDate(picked.end)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: '备注（可选，例如：年假/出差）',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final updated = List<LeaveRangeModel>.from(calendar.leaveRanges)
      ..add(
        LeaveRangeModel(
          id: 'lv_${DateTime.now().millisecondsSinceEpoch}',
          startDate: _fmtDate(picked.start),
          endDate: _fmtDate(picked.end),
          note: noteController.text.trim(),
        ),
      );
    onSaveCalendar(calendar.copyWith(leaveRanges: updated));
  }

  Future<void> _addManualOverride(BuildContext context) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDate: now,
    );
    if (date == null || !context.mounted) return;

    final mode = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('覆写 ${_fmtDate(date)} 状态'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'WORK'),
            child: const ListTile(
              leading: Icon(Icons.work_outline),
              title: Text('强制设为上班日（即使周末/节假日也打卡）'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'OFF'),
            child: const ListTile(
              leading: Icon(Icons.beach_access_outlined),
              title: Text('强制设为休息日（当天不打卡）'),
            ),
          ),
        ],
      ),
    );
    if (mode == null) return;

    final updated = Map<String, String>.from(calendar.manualOverrides);
    updated[_fmtDate(date)] = mode;
    onSaveCalendar(calendar.copyWith(manualOverrides: updated));
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final cachedYears = calendar.holidayCache.keys.toList()..sort();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildShiftCard(
          context,
          title: '上班打卡窗口（自动打卡 + 页面核验兜底）',
          subtitle: '打开企业微信等 ${config.morningAutoWaitSeconds} 秒自动打卡，再进入工作台核验并兜底。',
          window: config.morning,
          isMorning: true,
        ),
        const SizedBox(height: 12),
        _buildShiftCard(
          context,
          title: '下班打卡窗口（工作台 → 打卡 → 点击）',
          subtitle: '自动进入打卡页等定位完成后点击，检测到早退/外勤立即中止。',
          window: config.evening,
          isMorning: false,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '防雷同与安全防呆策略',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                _buildStepperRow(
                  label: '最近去重次数（不在同一分钟）',
                  valueText: '${config.antiRepeatWindowSize} 次',
                  onMinus: config.antiRepeatWindowSize > 1
                      ? () => onSaveConfig(
                            config.copyWith(
                              antiRepeatWindowSize:
                                  config.antiRepeatWindowSize - 1,
                            ),
                          )
                      : null,
                  onPlus: config.antiRepeatWindowSize < 15
                      ? () => onSaveConfig(
                            config.copyWith(
                              antiRepeatWindowSize:
                                  config.antiRepeatWindowSize + 1,
                            ),
                          )
                      : null,
                ),
                _buildStepperRow(
                  label: '与上一次打卡最小间隔',
                  valueText: '${config.minDiffFromLastMinutes} 分钟',
                  onMinus: config.minDiffFromLastMinutes > 0
                      ? () => onSaveConfig(
                            config.copyWith(
                              minDiffFromLastMinutes:
                                  config.minDiffFromLastMinutes - 1,
                            ),
                          )
                      : null,
                  onPlus: config.minDiffFromLastMinutes < 20
                      ? () => onSaveConfig(
                            config.copyWith(
                              minDiffFromLastMinutes:
                                  config.minDiffFromLastMinutes + 1,
                            ),
                          )
                      : null,
                ),
                _buildStepperRow(
                  label: '失败自动重试次数',
                  valueText: '${config.maxRetryCount} 次（间隔 ${config.retryDelaySeconds}s）',
                  onMinus: config.maxRetryCount > 0
                      ? () => onSaveConfig(
                            config.copyWith(
                              maxRetryCount: config.maxRetryCount - 1,
                            ),
                          )
                      : null,
                  onPlus: config.maxRetryCount < 4
                      ? () => onSaveConfig(
                            config.copyWith(
                              maxRetryCount: config.maxRetryCount + 1,
                            ),
                          )
                      : null,
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('下班已打卡时允许点击“更新打卡”'),
                  subtitle: const Text('默认关闭：检测到“更新打卡”直接视为已打卡并安全跳过'),
                  value: config.allowUpdateEveningPunch,
                  onChanged: (v) => onSaveConfig(
                    config.copyWith(allowUpdateEveningPunch: v),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '中国法定节假日与调休',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('启用法定节假日跳过 & 调休补班'),
                  subtitle: Text(
                    cachedYears.isEmpty
                        ? '内置 2026 年基础数据，建议联网同步最新年份'
                        : '已缓存年份：${cachedYears.join("、")}',
                  ),
                  value: calendar.useCnHolidays,
                  onChanged: (v) =>
                      onSaveCalendar(calendar.copyWith(useCnHolidays: v)),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: syncingHolidays
                          ? null
                          : () => onSyncHolidays(currentYear),
                      icon: syncingHolidays
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.sync, size: 18),
                      label: Text('同步 $currentYear 年节假日'),
                    ),
                    OutlinedButton.icon(
                      onPressed: syncingHolidays
                          ? null
                          : () => onSyncHolidays(currentYear + 1),
                      icon: const Icon(Icons.cloud_download_outlined, size: 18),
                      label: Text('预拉取 ${currentYear + 1} 年'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '请假区间与单日覆写',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: () => _addLeaveRange(context),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('请假区间'),
                    ),
                    TextButton.icon(
                      onPressed: () => _addManualOverride(context),
                      icon: const Icon(Icons.edit_calendar, size: 18),
                      label: const Text('单日覆写'),
                    ),
                  ],
                ),
                if (calendar.leaveRanges.isEmpty &&
                    calendar.manualOverrides.isEmpty)
                  Text(
                    '暂无请假或单日覆写规则。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ...calendar.leaveRanges.map(
                  (lv) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.flight_takeoff, size: 20),
                    title: Text('${lv.startDate} ~ ${lv.endDate}'),
                    subtitle: Text(lv.note.isEmpty ? '请假跳过打卡' : lv.note),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        final updated = calendar.leaveRanges
                            .where((e) => e.id != lv.id)
                            .toList();
                        onSaveCalendar(calendar.copyWith(leaveRanges: updated));
                      },
                    ),
                  ),
                ),
                ...calendar.manualOverrides.entries.map(
                  (entry) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      entry.value == 'WORK'
                          ? Icons.work_outline
                          : Icons.beach_access_outlined,
                      size: 20,
                    ),
                    title: Text(entry.key),
                    subtitle: Text(
                      entry.value == 'WORK' ? '强制上班日' : '强制休息日',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        final updated =
                            Map<String, String>.from(calendar.manualOverrides)
                              ..remove(entry.key);
                        onSaveCalendar(
                          calendar.copyWith(manualOverrides: updated),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShiftCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required ShiftWindowModel window,
    required bool isMorning,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: window.enabled,
                  onChanged: (v) {
                    final updated = window.copyWith(enabled: v);
                    onSaveConfig(
                      isMorning
                          ? config.copyWith(morning: updated)
                          : config.copyWith(evening: updated),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: window.enabled
                        ? () => _pickWindowTime(
                              context,
                              isMorning: isMorning,
                              isStart: true,
                            )
                        : null,
                    child: Text(
                      '开始 ${ShiftWindowModel.formatMinutes(window.startMinutes)}',
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10),
                  child: Text('至'),
                ),
                Expanded(
                  child: OutlinedButton(
                    onPressed: window.enabled
                        ? () => _pickWindowTime(
                              context,
                              isMorning: isMorning,
                              isStart: false,
                            )
                        : null,
                    child: Text(
                      '结束 ${ShiftWindowModel.formatMinutes(window.endMinutes)}',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperRow({
    required String label,
    required String valueText,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          IconButton(
            onPressed: onMinus,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text(valueText, style: const TextStyle(fontWeight: FontWeight.w600)),
          IconButton(
            onPressed: onPlus,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

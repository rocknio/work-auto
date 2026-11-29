import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';
import '../theme/work_auto_theme.dart';
import '../widgets/work_auto_components.dart';

class SchedulePage extends StatelessWidget {
  const SchedulePage({
    super.key,
    required this.config,
    required this.calendar,
    required this.upcomingDays,
    required this.syncingHolidays,
    required this.onSaveConfig,
    required this.onSaveCalendar,
    required this.onSyncHolidays,
  });

  final AppConfigModel config;
  final CalendarConfigModel calendar;
  final List<DaySchedulePreviewModel> upcomingDays;
  final bool syncingHolidays;
  final Future<void> Function(AppConfigModel config, {String? toastMessage})
      onSaveConfig;
  final Future<void> Function(
    CalendarConfigModel calendar, {
    String? toastMessage,
    SnackBarAction? undoAction,
  }) onSaveCalendar;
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
    if (picked == null || !context.mounted) return;
    final pickedMin = picked.hour * 60 + picked.minute;

    int newStart = isStart ? pickedMin : window.startMinutes;
    int newEnd = isStart ? window.endMinutes : pickedMin;
    if (newEnd < newStart) {
      final adjustedStart = isStart ? newStart : (newEnd - 10).clamp(0, 1439);
      final adjustedEnd = isStart ? (newStart + 10).clamp(0, 1439) : newEnd;
      final accept = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('结束时间早于开始时间'),
          content: Text(
            '随机窗口需要满足「开始 ≤ 结束」。是否将窗口自动调整为 ${ShiftWindowModel.formatMinutes(adjustedStart)} - ${ShiftWindowModel.formatMinutes(adjustedEnd)}？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('应用调整'),
            ),
          ],
        ),
      );
      if (accept != true) return;
      newStart = adjustedStart;
      newEnd = adjustedEnd;
    }

    final updatedWindow =
        window.copyWith(startMinutes: newStart, endMinutes: newEnd);
    await onSaveConfig(
      isMorning
          ? config.copyWith(morning: updatedWindow)
          : config.copyWith(evening: updatedWindow),
      toastMessage:
          '${isMorning ? "上班" : "下班"}窗口已更新为 ${updatedWindow.rangeText}',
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
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('添加请假 / 跳过区间'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_fmtDate(picked.start)} 至 ${_fmtDate(picked.end)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontFeatures: kTabularFigures,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                decoration: const InputDecoration(
                  labelText: '备注（可选，如年假/出差）',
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
              child: const Text('保存区间'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;

      final entry = LeaveRangeModel(
        id: 'lv_${DateTime.now().millisecondsSinceEpoch}',
        startDate: _fmtDate(picked.start),
        endDate: _fmtDate(picked.end),
        note: noteController.text.trim(),
      );
      final updated = List<LeaveRangeModel>.from(calendar.leaveRanges)
        ..add(entry);
      await onSaveCalendar(
        calendar.copyWith(leaveRanges: updated),
        toastMessage: '已添加请假区间 ${entry.startDate} ~ ${entry.endDate}',
      );
    } finally {
      noteController.dispose();
    }
  }

  Future<void> _pickAndOverrideDate(BuildContext context) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDate: now,
    );
    if (date == null || !context.mounted) return;
    await _showDayOverrideSheet(context, _fmtDate(date), null);
  }

  Future<void> _showDayOverrideSheet(
    BuildContext context,
    String dateStr,
    DaySchedulePreviewModel? preview,
  ) async {
    final hasOverride = calendar.manualOverrides.containsKey(dateStr);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '调整 $dateStr 排班',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: kTabularFigures,
                    ),
              ),
              if (preview != null) ...[
                const SizedBox(height: 4),
                Text(
                  '当前生效规则：${preview.reason}（${preview.isWorkday ? "将自动打卡" : "休息不打卡"}）',
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
              const SizedBox(height: 12),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.work_outline_rounded),
                title: const Text('设为临时上班日'),
                subtitle: const Text('即使周末或法定节假日也照常打卡'),
                onTap: () => Navigator.pop(ctx, 'WORK'),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.beach_access_outlined),
                title: const Text('设为临时休息日'),
                subtitle: const Text('当天跳过全部自动打卡任务'),
                onTap: () => Navigator.pop(ctx, 'OFF'),
              ),
              if (hasOverride)
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const Icon(Icons.restore_rounded),
                  title: const Text('清除单日覆写，恢复默认规则'),
                  onTap: () => Navigator.pop(ctx, 'CLEAR'),
                ),
            ],
          ),
        ),
      ),
    );
    if (action == null) return;
    final snapshot = calendar;
    final updated = Map<String, String>.from(calendar.manualOverrides);
    if (action == 'CLEAR') {
      updated.remove(dateStr);
      await onSaveCalendar(
        calendar.copyWith(manualOverrides: updated),
        toastMessage: '已恢复 $dateStr 默认排班规则',
        undoAction: SnackBarAction(
          label: '撤销',
          onPressed: () => onSaveCalendar(snapshot, toastMessage: '已撤销恢复'),
        ),
      );
      return;
    }
    updated[dateStr] = action;
    await onSaveCalendar(
      calendar.copyWith(manualOverrides: updated),
      toastMessage: '已将 $dateStr 设为${action == "WORK" ? "临时上班日" : "临时休息日"}',
      undoAction: SnackBarAction(
        label: '撤销',
        onPressed: () => onSaveCalendar(snapshot, toastMessage: '已撤销单日调整'),
      ),
    );
  }

  String _fmtDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String _fmtSyncTime(int epochMs) {
    if (epochMs <= 0) return '使用内置 2026 节假日数据（未联网同步）';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String p2(int n) => n.toString().padLeft(2, '0');
    return '上次同步 ${dt.year}-${p2(dt.month)}-${p2(dt.day)} ${p2(dt.hour)}:${p2(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final currentYear = DateTime.now().year;
    final cachedYears = calendar.holidayCache.keys.toList()..sort();
    final sortedOverrides = calendar.manualOverrides.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final bothDisabled = !config.morning.enabled && !config.evening.enabled;
    final windowsOverlap = config.morning.enabled &&
        config.evening.enabled &&
        config.morning.endMinutes >= config.evening.startMinutes;

    return ResponsivePageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (upcomingDays.isNotEmpty) ...[
            _buildUpcomingSevenDaysCard(context, cs, sem),
            const SizedBox(height: 6),
          ],
          const SectionHeader(
            title: '上下班随机窗口',
            subtitle: '在设定区间内每日生成防雷同的秒级触发时间',
          ),
          if (bothDisabled) ...[
            TonalSurface(
              color: sem.warningContainer,
              borderColor: sem.warning.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: sem.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '上班与下班打卡窗口目前均已停用，自动打卡不会触发任何任务。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: sem.onWarningContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ] else if (windowsOverlap) ...[
            TonalSurface(
              color: sem.warningContainer,
              borderColor: sem.warning.withValues(alpha: 0.35),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: sem.warning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '上班与下班窗口存在时间重叠，请检查开始与结束时间是否配置有误。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: sem.onWarningContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          _buildShiftCard(
            context,
            title: '上班打卡窗口',
            subtitle:
                '唤醒后等待 ${config.morningAutoWaitSeconds} 秒极速打卡，再进入打卡页核验兜底。',
            window: config.morning,
            isMorning: true,
          ),
          const SizedBox(height: 12),
          _buildShiftCard(
            context,
            title: '下班打卡窗口',
            subtitle: '自动进入工作台打卡页，定位就绪后点击；遇早退或外勤立即中止。',
            window: config.evening,
            isMorning: false,
          ),
          const SectionHeader(
            title: '法定节假日与调休',
            subtitle: '自动跳过法定假期，识别调休补班工作日',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      '启用法定节假日与调休补班',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      cachedYears.isEmpty
                          ? _fmtSyncTime(calendar.lastHolidaySyncAt)
                          : '已缓存：${cachedYears.join("、")} · ${_fmtSyncTime(calendar.lastHolidaySyncAt)}',
                    ),
                    value: calendar.useCnHolidays,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      onSaveCalendar(
                        calendar.copyWith(useCnHolidays: v),
                        toastMessage: v ? '已启用法定节假日规则' : '已关闭法定节假日规则',
                      );
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: syncingHolidays
                              ? null
                              : () => onSyncHolidays(currentYear),
                          icon: syncingHolidays
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.sync_rounded, size: 18),
                          label: Text(
                            '同步 $currentYear',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: syncingHolidays
                              ? null
                              : () => onSyncHolidays(currentYear + 1),
                          icon: const Icon(
                            Icons.cloud_download_outlined,
                            size: 18,
                          ),
                          label: Text(
                            '预拉取 ${currentYear + 1}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SectionHeader(
            title: '请假区间与临时调整',
            subtitle: '处理年假、出差或临时周末补班（优先级高于节假日）',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () => _addLeaveRange(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('添加请假区间'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _pickAndOverrideDate(context),
                        icon: const Icon(Icons.edit_calendar_outlined, size: 18),
                        label: const Text('指定单日调整'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (calendar.leaveRanges.isEmpty && sortedOverrides.isEmpty)
                    TonalSurface(
                      color: cs.surfaceContainerLow,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.event_available_outlined,
                            color: cs.onSurfaceVariant,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              '当前无请假或临时调整，也可直接点击上方「未来 7 天预览」里的任意一天快速调整。',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    ...calendar.leaveRanges.map(
                      (lv) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: sem.warningContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.flight_takeoff_rounded,
                            size: 20,
                            color: sem.warning,
                          ),
                        ),
                        title: Text(
                          '${lv.startDate} ~ ${lv.endDate}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                        subtitle: Text(lv.note.isEmpty ? '请假跳过打卡' : lv.note),
                        trailing: IconButton(
                          tooltip: '删除请假区间 ${lv.startDate} ~ ${lv.endDate}',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () {
                            final snapshot = calendar;
                            final updated = calendar.leaveRanges
                                .where((e) => e.id != lv.id)
                                .toList();
                            onSaveCalendar(
                              calendar.copyWith(leaveRanges: updated),
                              toastMessage:
                                  '已删除请假区间 ${lv.startDate} ~ ${lv.endDate}',
                              undoAction: SnackBarAction(
                                label: '撤销',
                                onPressed: () => onSaveCalendar(
                                  snapshot,
                                  toastMessage: '已恢复请假区间',
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    ...sortedOverrides.map((entry) {
                      final isWork = entry.value == 'WORK';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isWork
                                ? sem.infoContainer
                                : sem.warningContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            isWork
                                ? Icons.work_outline_rounded
                                : Icons.beach_access_outlined,
                            size: 20,
                            color: isWork ? sem.info : sem.warning,
                          ),
                        ),
                        title: Text(
                          entry.key,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontFeatures: kTabularFigures,
                          ),
                        ),
                        subtitle: Text(isWork ? '临时上班日' : '临时休息日'),
                        trailing: IconButton(
                          tooltip: '删除 ${entry.key} 临时调整',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () {
                            final snapshot = calendar;
                            final updated = Map<String, String>.from(
                              calendar.manualOverrides,
                            )..remove(entry.key);
                            onSaveCalendar(
                              calendar.copyWith(manualOverrides: updated),
                              toastMessage: '已删除 ${entry.key} 临时调整',
                              undoAction: SnackBarAction(
                                label: '撤销',
                                onPressed: () => onSaveCalendar(
                                  snapshot,
                                  toastMessage: '已恢复 ${entry.key} 临时调整',
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: cs.onSecondaryContainer,
                  ),
                ),
                title: const Text(
                  '高级随机与重试策略',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '近 ${config.antiRepeatWindowSize} 次去重 · 间隔 ≥ ${config.minDiffFromLastMinutes} 分 · 重试 ${config.maxRetryCount} 次',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontFeatures: kTabularFigures,
                      ),
                ),
                children: [
                  const Divider(),
                  _buildStepperRow(
                    context,
                    label: '近 N 次不重复同分钟',
                    helper: '避免同班次连续几天踩在同一分钟',
                    valueText: '${config.antiRepeatWindowSize} 次',
                    minusTooltip: '减少不重复次数',
                    plusTooltip: '增加不重复次数',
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
                  const Divider(),
                  _buildStepperRow(
                    context,
                    label: '相邻最小间隔',
                    helper: '与上一次同班次至少错开的分钟数',
                    valueText: '${config.minDiffFromLastMinutes} 分',
                    minusTooltip: '减少相邻最小间隔',
                    plusTooltip: '增加相邻最小间隔',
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
                  const Divider(),
                  _buildStepperRow(
                    context,
                    label: '失败自动重试',
                    helper: '每次重试间隔 ${config.retryDelaySeconds} 秒',
                    valueText: '${config.maxRetryCount} 次',
                    minusTooltip: '减少失败自动重试次数',
                    plusTooltip: '增加失败自动重试次数',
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
                  _buildStepperRow(
                    context,
                    label: '上班极速打卡等待',
                    helper: '打开企业微信后等待自动打卡的秒数',
                    valueText: '${config.morningAutoWaitSeconds} 秒',
                    minusTooltip: '减少上班极速打卡等待时间',
                    plusTooltip: '增加上班极速打卡等待时间',
                    onMinus: config.morningAutoWaitSeconds > 3
                        ? () => onSaveConfig(
                              config.copyWith(
                                morningAutoWaitSeconds:
                                    config.morningAutoWaitSeconds - 1,
                              ),
                            )
                        : null,
                    onPlus: config.morningAutoWaitSeconds < 25
                        ? () => onSaveConfig(
                              config.copyWith(
                                morningAutoWaitSeconds:
                                    config.morningAutoWaitSeconds + 1,
                              ),
                            )
                        : null,
                  ),
                  const Divider(),
                  _buildStepperRow(
                    context,
                    label: '定位就绪超时',
                    helper: '旧备机定位较慢时可适当调大',
                    valueText: '${config.locationWaitTimeoutSeconds} 秒',
                    minusTooltip: '减少定位就绪超时',
                    plusTooltip: '增加定位就绪超时',
                    onMinus: config.locationWaitTimeoutSeconds > 5
                        ? () => onSaveConfig(
                              config.copyWith(
                                locationWaitTimeoutSeconds:
                                    config.locationWaitTimeoutSeconds - 5,
                              ),
                            )
                        : null,
                    onPlus: config.locationWaitTimeoutSeconds < 45
                        ? () => onSaveConfig(
                              config.copyWith(
                                locationWaitTimeoutSeconds:
                                    config.locationWaitTimeoutSeconds + 5,
                              ),
                            )
                        : null,
                  ),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('下班已打卡时允许「更新打卡」'),
                    subtitle: const Text('默认关闭：检测到更新打卡直接视为已打卡并安全跳过'),
                    value: config.allowUpdateEveningPunch,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      onSaveConfig(
                        config.copyWith(allowUpdateEveningPunch: v),
                        toastMessage:
                            v ? '已允许下班更新打卡' : '已恢复下班防重复跳过',
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingSevenDaysCard(
    BuildContext context,
    ColorScheme cs,
    WorkAutoSemanticColors sem,
  ) {
    final workdayCount = upcomingDays.where((d) => d.isWorkday).length;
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
                        '未来 7 天生效排班',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '共 $workdayCount 天自动打卡 · 点击任意一天可快捷调整',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < upcomingDays.length; index++) ...[
                    if (index > 0) const SizedBox(width: 8),
                    _buildUpcomingDayChip(
                      context,
                      cs,
                      sem,
                      day: upcomingDays[index],
                      isToday: index == 0,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUpcomingDayChip(
    BuildContext context,
    ColorScheme cs,
    WorkAutoSemanticColors sem, {
    required DaySchedulePreviewModel day,
    required bool isToday,
  }) {
    final (Color bg, Color fg, Color badgeBg, Color badgeFg) =
        switch (day.source) {
      'OVERRIDE_WORK' => (
          sem.infoContainer,
          sem.onInfoContainer,
          sem.info,
          sem.onInfo,
        ),
      'OVERRIDE_OFF' || 'LEAVE' => (
          sem.warningContainer,
          sem.onWarningContainer,
          sem.warning,
          sem.onWarning,
        ),
      'MAKEUP' => (
          cs.primaryContainer,
          cs.onPrimaryContainer,
          cs.primary,
          cs.onPrimary,
        ),
      'HOLIDAY' || 'WEEKEND' => (
          cs.surfaceContainer,
          cs.onSurfaceVariant,
          cs.surfaceContainerHigh,
          cs.onSurfaceVariant,
        ),
      _ => (
          sem.successContainer.withValues(alpha: 0.75),
          sem.onSuccessContainer,
          sem.success,
          sem.onSuccess,
        ),
    };

    return Semantics(
      button: true,
      label: '${day.date} ${day.weekdayLabel} ${day.reason}，点击调整',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _showDayOverrideSheet(context, day.date, day),
          child: Container(
            constraints: const BoxConstraints(minWidth: 68),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: isToday
                  ? Border.all(color: cs.primary, width: 1.5)
                  : Border.all(
                      color: sem.cardBorder.withValues(alpha: 0.6),
                    ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isToday ? '今天' : day.weekdayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fg,
                        fontWeight:
                            isToday ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  day.shortDay,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w800,
                        fontFeatures: kTabularFigures,
                      ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    day.shortTag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShiftCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required ShiftWindowModel window,
    required bool isMorning,
  }) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final spanMinutes = (window.endMinutes - window.startMinutes).abs() + 1;
    final isNarrow = window.enabled && spanMinutes < config.antiRepeatWindowSize;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          StatusPill(
                            label: window.enabled
                                ? '跨度 $spanMinutes 分钟'
                                : '已停用',
                            tone: window.enabled
                                ? (isNarrow
                                    ? StatusTone.warning
                                    : StatusTone.info)
                                : StatusTone.neutral,
                            tabular: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              height: 1.4,
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  label: '$title开关',
                  toggled: window.enabled,
                  child: Switch(
                    value: window.enabled,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      final updated = window.copyWith(enabled: v);
                      onSaveConfig(
                        isMorning
                            ? config.copyWith(morning: updated)
                            : config.copyWith(evening: updated),
                        toastMessage:
                            '${isMorning ? "上班" : "下班"}打卡窗口已${v ? "启用" : "停用"}',
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _buildTimeSlotButton(
                    context,
                    caption: '开始',
                    timeText:
                        ShiftWindowModel.formatMinutes(window.startMinutes),
                    enabled: window.enabled,
                    onTap: () => _pickWindowTime(
                      context,
                      isMorning: isMorning,
                      isStart: true,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                Expanded(
                  child: _buildTimeSlotButton(
                    context,
                    caption: '结束',
                    timeText: ShiftWindowModel.formatMinutes(window.endMinutes),
                    enabled: window.enabled,
                    onTap: () => _pickWindowTime(
                      context,
                      isMorning: isMorning,
                      isStart: false,
                    ),
                  ),
                ),
              ],
            ),
            if (isNarrow) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: sem.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '当前窗口仅 $spanMinutes 分钟，小于近 ${config.antiRepeatWindowSize} 次不重复要求，生成时间时将自动优先避开上一次分钟。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: sem.warning,
                            height: 1.35,
                          ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTimeSlotButton(
    BuildContext context, {
    required String caption,
    required String timeText,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    return Material(
      color: enabled ? cs.surfaceContainerLow : cs.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 62),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: enabled ? cs.primary.withValues(alpha: 0.28) : sem.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                caption,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                timeText,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: enabled ? cs.onSurface : cs.onSurfaceVariant,
                      fontFeatures: kTabularFigures,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepperRow(
    BuildContext context, {
    required String label,
    required String helper,
    required String valueText,
    required String minusTooltip,
    required String plusTooltip,
    required VoidCallback? onMinus,
    required VoidCallback? onPlus,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  helper,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: minusTooltip,
            onPressed: onMinus == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onMinus();
                  },
            icon: const Icon(Icons.remove_circle_outline_rounded),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 52),
            child: Text(
              valueText,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: kTabularFigures,
                  ),
            ),
          ),
          IconButton(
            tooltip: plusTooltip,
            onPressed: onPlus == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onPlus();
                  },
            icon: const Icon(Icons.add_circle_outline_rounded),
          ),
        ],
      ),
    );
  }
}

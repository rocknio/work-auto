import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.state,
    required this.now,
    required this.liveStep,
    required this.onToggleEnabled,
    required this.onReroll,
    required this.onSkipToday,
    required this.onDryRun,
    required this.onStopRun,
    required this.onGoPermissions,
    required this.onRefresh,
  });

  final DashboardStateModel state;
  final DateTime now;
  final String? liveStep;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onReroll;
  final ValueChanged<String> onSkipToday;
  final ValueChanged<String> onDryRun;
  final VoidCallback onStopRun;
  final VoidCallback onGoPermissions;
  final Future<void> Function() onRefresh;

  String _formatCountdown(ScheduledTaskModel? task) {
    if (task == null || task.triggerEpochMillis <= 0) return '--:--:--';
    final diff = DateTime.fromMillisecondsSinceEpoch(task.triggerEpochMillis)
        .difference(now);
    if (diff.isNegative) return '即将触发';
    final days = diff.inDays;
    final hours = (diff.inHours % 24).toString().padLeft(2, '0');
    final mins = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final secs = (diff.inSeconds % 60).toString().padLeft(2, '0');
    if (days > 0) return '$days天 $hours:$mins:$secs';
    return '$hours:$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final todayPrefix = state.todayDate;
    final morningSkipped =
        state.calendar.skippedSlots.contains('$todayPrefix:MORNING');
    final eveningSkipped =
        state.calendar.skippedSlots.contains('$todayPrefix:EVENING');

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!state.permissions.allCriticalReady)
            Card(
              color: cs.errorContainer,
              child: ListTile(
                leading: Icon(Icons.warning_amber_rounded, color: cs.error),
                title: Text(
                  '存在未就绪的关键权限',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: cs.onErrorContainer,
                  ),
                ),
                subtitle: Text(
                  '自动亮屏与打卡需要无障碍、悬浮窗、精确闹钟和电池白名单。',
                  style: TextStyle(color: cs.onErrorContainer),
                ),
                trailing: FilledButton.tonal(
                  onPressed: onGoPermissions,
                  child: const Text('去配置'),
                ),
              ),
            ),
          if (state.isRunning || liveStep != null) ...[
            const SizedBox(height: 8),
            Card(
              color: cs.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            state.isRunning ? '正在执行自动化流程…' : '最近执行步骤',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (state.isRunning)
                          TextButton(
                            onPressed: onStopRun,
                            child: const Text('紧急停止'),
                          ),
                      ],
                    ),
                    if (liveStep != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        liveStep!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            color: cs.primaryContainer.withValues(alpha: 0.45),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        state.config.enabled
                            ? Icons.schedule_rounded
                            : Icons.pause_circle_outline_rounded,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.config.enabled ? '自动打卡运行中' : '自动打卡已暂停',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Switch(
                        value: state.config.enabled,
                        onChanged: onToggleEnabled,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '下一次预计打卡',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.nextTaskLabel,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Chip(
                        avatar: const Icon(Icons.timer_outlined, size: 16),
                        label: Text('倒计时 ${_formatCountdown(state.nextTask)}'),
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        avatar: Icon(
                          state.todayIsWorkday
                              ? Icons.work_outline
                              : Icons.beach_access_outlined,
                          size: 16,
                        ),
                        label: Text(
                          state.todayReason.isEmpty
                              ? (state.todayIsWorkday ? '今日工作日' : '今日休息')
                              : state.todayReason,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: state.config.enabled ? onReroll : null,
                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                        label: const Text('重新随机时间'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onDryRun('MORNING'),
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text('演练上班'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onDryRun('EVENING'),
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text('演练下班'),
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
                  Text(
                    '今日临时跳过',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        selected: morningSkipped,
                        label: const Text('跳过今日上班'),
                        onSelected: (_) =>
                            onSkipToday(morningSkipped ? 'CLEAR_TODAY' : 'MORNING'),
                      ),
                      FilterChip(
                        selected: eveningSkipped,
                        label: const Text('跳过今日下班'),
                        onSelected: (_) =>
                            onSkipToday(eveningSkipped ? 'CLEAR_TODAY' : 'EVENING'),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.event_busy, size: 16),
                        label: const Text('跳过今日全天'),
                        onPressed: () => onSkipToday('ALL'),
                      ),
                      if (morningSkipped || eveningSkipped)
                        ActionChip(
                          avatar: const Icon(Icons.restore, size: 16),
                          label: const Text('恢复今日'),
                          onPressed: () => onSkipToday('CLEAR_TODAY'),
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
                        '防雷同打卡时间记录',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const Spacer(),
                      Text(
                        '近${state.config.antiRepeatWindowSize}次去重 · 间隔≥${state.config.minDiffFromLastMinutes}分',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (state.recentHistory.isEmpty)
                    Text(
                      '暂无已完成的打卡时间记录，系统会在每次正式打卡后自动记录并避开重复分钟。',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    )
                  else
                    ...state.recentHistory.take(8).map(
                          (item) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.shift == 'MORNING'
                                        ? cs.primaryContainer
                                        : cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    item.shiftLabel,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(item.date),
                                const Spacer(),
                                Text(
                                  item.formattedTime,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

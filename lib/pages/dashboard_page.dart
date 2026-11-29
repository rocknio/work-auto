import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';
import '../theme/work_auto_theme.dart';
import '../widgets/work_auto_components.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.state,
    required this.liveStep,
    required this.loadError,
    required this.rerolling,
    required this.onToggleEnabled,
    required this.onReroll,
    required this.onSkipToday,
    required this.onStopRun,
    required this.onGoPermissions,
    required this.onGoLogs,
    required this.onGoSchedule,
    required this.onRefresh,
  });

  final DashboardStateModel state;
  final String? liveStep;
  final String? loadError;
  final bool rerolling;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onReroll;
  final ValueChanged<String> onSkipToday;
  final VoidCallback onStopRun;
  final VoidCallback onGoPermissions;
  final VoidCallback onGoLogs;
  final VoidCallback onGoSchedule;
  final Future<void> Function() onRefresh;

  PunchHistoryEntryModel? _findTodayPunch(String shift) {
    if (state.todayDate.isEmpty) return null;
    for (final entry in state.recentHistory) {
      if (entry.date == state.todayDate && entry.shift == shift) {
        return entry;
      }
    }
    return null;
  }

  int _readyCriticalCount(PermissionsStatusModel p) {
    var ready = 0;
    if (p.accessibility) ready++;
    if (p.overlay) ready++;
    if (p.exactAlarm) ready++;
    if (p.batteryOptimization) ready++;
    return ready;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final todayPrefix = state.todayDate;
    final morningSkipped =
        state.calendar.skippedSlots.contains('$todayPrefix:MORNING');
    final eveningSkipped =
        state.calendar.skippedSlots.contains('$todayPrefix:EVENING');
    final morningDone = _findTodayPunch('MORNING');
    final eveningDone = _findTodayPunch('EVENING');
    final readyCount = _readyCriticalCount(state.permissions);

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ResponsivePageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (loadError != null) ...[
              _buildErrorBanner(context),
              const SizedBox(height: 12),
            ],
            if (state.isRunning || liveStep != null) ...[
              _buildLiveBanner(context),
              const SizedBox(height: 12),
            ],
            _buildGuardHeroCard(context, cs, sem, readyCount),
            SectionHeader(
              title: '今日双班次时间轨',
              subtitle: state.todayReason.isEmpty
                  ? (state.todayIsWorkday ? '今日按工作日排班' : '今日休息，不触发定时打卡')
                  : state.todayReason,
              trailing: TextButton(
                onPressed: onGoSchedule,
                child: const Text('调整窗口'),
              ),
            ),
            _buildTodayTimelineCard(
              context,
              morningSkipped: morningSkipped,
              eveningSkipped: eveningSkipped,
              morningDone: morningDone,
              eveningDone: eveningDone,
            ),
            SectionHeader(
              title: '防雷同分布记录',
              subtitle:
                  '近 ${state.config.antiRepeatWindowSize} 次不重复同分钟 · 相邻间隔 ≥ ${state.config.minDiffFromLastMinutes} 分',
              trailing: TextButton(
                onPressed: onGoLogs,
                child: const Text('查看日志'),
              ),
            ),
            if (state.recentHistory.isEmpty)
              EmptyStateBox(
                icon: Icons.history_toggle_off_rounded,
                title: '暂无正式打卡记录',
                description:
                    '完成首次正式打卡后，这里会展示每次秒级触发时刻及它在随机窗口内的离散分布位置。',
                action: FilledButton.tonalIcon(
                  onPressed: onGoLogs,
                  icon: const Icon(Icons.science_outlined, size: 18),
                  label: const Text('前往演练验证'),
                ),
              )
            else
              _buildHistoryCard(context, cs, sem),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context) {
    final sem = WorkAutoSemanticColors.of(context);
    return TonalSurface(
      color: sem.dangerContainer,
      borderColor: sem.danger.withValues(alpha: 0.3),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(Icons.cloud_off_rounded, color: sem.danger, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              loadError!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: sem.onDangerContainer,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => onRefresh(),
            style: FilledButton.styleFrom(
              backgroundColor: sem.danger,
              foregroundColor: sem.onDanger,
            ),
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveBanner(BuildContext context) {
    final sem = WorkAutoSemanticColors.of(context);
    return TonalSurface(
      color: sem.infoContainer,
      borderColor: sem.info.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (state.isRunning)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: sem.info,
                  ),
                )
              else
                Icon(Icons.check_circle_outline_rounded,
                    size: 20, color: sem.info),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  state.isRunning ? '正在执行自动化打卡流程…' : '最近执行步骤',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: sem.onInfoContainer,
                      ),
                ),
              ),
            ],
          ),
          if (liveStep != null) ...[
            const SizedBox(height: 8),
            Text(
              liveStep!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: sem.onInfoContainer,
                    height: 1.4,
                  ),
            ),
          ],
          if (state.isRunning) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  HapticFeedback.mediumImpact();
                  onStopRun();
                },
                style: FilledButton.styleFrom(
                  backgroundColor: sem.danger,
                  foregroundColor: sem.onDanger,
                ),
                icon: const Icon(Icons.stop_circle_outlined, size: 18),
                label: const Text('紧急停止当前任务'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGuardHeroCard(
    BuildContext context,
    ColorScheme cs,
    WorkAutoSemanticColors sem,
    int readyCount,
  ) {
    final enabled = state.config.enabled;
    final permsOk = state.permissions.allCriticalReady;
    final disableAnim = MediaQuery.disableAnimationsOf(context);

    final (
      Color surfaceBg,
      Color borderColor,
      Color accentColor,
      Color onSurfaceTone,
      StatusTone pillTone,
      String statusText,
      IconData statusIcon,
    ) = !enabled
        ? (
            cs.surfaceContainer,
            sem.cardBorder,
            cs.onSurfaceVariant,
            cs.onSurface,
            StatusTone.neutral,
            '值守已暂停',
            Icons.pause_circle_outline_rounded,
          )
        : !permsOk
            ? (
                sem.warningContainer.withValues(alpha: 0.72),
                sem.warning.withValues(alpha: 0.35),
                sem.warning,
                sem.onWarningContainer,
                StatusTone.warning,
                '权限待补齐（$readyCount/4）',
                Icons.shield_outlined,
              )
            : (
                cs.primaryContainer.withValues(alpha: 0.58),
                cs.primary.withValues(alpha: 0.22),
                cs.primary,
                cs.onPrimaryContainer,
                StatusTone.success,
                '自动值守运行中',
                Icons.verified_user_outlined,
              );

    return AnimatedContainer(
      duration: disableAnim ? Duration.zero : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: StatusPill(
                        label: statusText,
                        tone: pillTone,
                        icon: statusIcon,
                        tabular: true,
                      ),
                    ),
                    if (state.config.keepAliveEnabled && enabled) ...[
                      const SizedBox(width: 8),
                      Tooltip(
                        message: '前台保活服务已开启',
                        child: Icon(
                          Icons.bolt_rounded,
                          size: 18,
                          color: accentColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                label: enabled ? '关闭自动打卡总开关' : '开启自动打卡总开关',
                toggled: enabled,
                child: Switch(
                  value: enabled,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    onToggleEnabled(v);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          LiveCountdownText(
            task: state.nextTask,
            enabled: enabled,
            onExpired: () => onRefresh(),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: enabled ? accentColor : cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: onSurfaceTone.withValues(alpha: 0.8),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  state.nextTaskLabel,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: onSurfaceTone,
                        fontFeatures: kTabularFigures,
                      ),
                ),
              ),
            ],
          ),
          if (!permsOk) ...[
            const SizedBox(height: 14),
            Material(
              color: cs.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: onGoPermissions,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: sem.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.gpp_maybe_outlined,
                        color: sem.danger,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '还差 ${4 - readyCount} 项核心权限未开启，点此前往一键体检配置',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: cs.onSurface,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: enabled && !rerolling
                      ? () {
                          HapticFeedback.lightImpact();
                          onReroll();
                        }
                      : null,
                  icon: rerolling
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onPrimary,
                          ),
                        )
                      : const Icon(Icons.shuffle_rounded, size: 18),
                  label: const Text('重新随机时间'),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.tonalIcon(
                onPressed: onGoLogs,
                icon: const Icon(Icons.science_outlined, size: 18),
                label: const Text('安全演练'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTodayTimelineCard(
    BuildContext context, {
    required bool morningSkipped,
    required bool eveningSkipped,
    required PunchHistoryEntryModel? morningDone,
    required PunchHistoryEntryModel? eveningDone,
  }) {
    final cs = Theme.of(context).colorScheme;
    final bothSkipped = morningSkipped && eveningSkipped;
    final scheduledTodayMorning = state.nextTask != null &&
        state.nextTask!.date == state.todayDate &&
        state.nextTask!.shift == 'MORNING'
        ? state.nextTask
        : null;
    final scheduledTodayEvening = state.nextTask != null &&
        state.nextTask!.date == state.todayDate &&
        state.nextTask!.shift == 'EVENING'
        ? state.nextTask
        : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildTimelineRow(
              context,
              key: const ValueKey('shift_toggle_morning'),
              title: '上班打卡',
              windowText: state.config.morning.rangeText,
              windowEnabled: state.config.morning.enabled,
              doneEntry: morningDone,
              scheduledTask: scheduledTodayMorning,
              skipped: morningSkipped,
              isLast: false,
              onToggleSkip: () {
                HapticFeedback.selectionClick();
                onSkipToday(morningSkipped ? 'UNSKIP_MORNING' : 'MORNING');
              },
            ),
            _buildTimelineRow(
              context,
              key: const ValueKey('shift_toggle_evening'),
              title: '下班打卡',
              windowText: state.config.evening.rangeText,
              windowEnabled: state.config.evening.enabled,
              doneEntry: eveningDone,
              scheduledTask: scheduledTodayEvening,
              skipped: eveningSkipped,
              isLast: true,
              onToggleSkip: () {
                HapticFeedback.selectionClick();
                onSkipToday(eveningSkipped ? 'UNSKIP_EVENING' : 'EVENING');
              },
            ),
            if (state.todayIsWorkday || morningSkipped || eveningSkipped) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (state.todayIsWorkday && !bothSkipped)
                    OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onSkipToday('ALL');
                      },
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: const Text('跳过今日全天'),
                    ),
                  if (morningSkipped || eveningSkipped)
                    FilledButton.tonalIcon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onSkipToday('CLEAR_TODAY');
                      },
                      icon: const Icon(Icons.restore_rounded, size: 18),
                      label: const Text('恢复今日全部'),
                    ),
                ],
              ),
            ],
            if (!state.todayIsWorkday) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),
              Text(
                '当前今日为非工作日，无需跳过；如需临时补班打卡请前往「排班」页点击对应日期覆写。',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTimelineRow(
    BuildContext context, {
    required Key key,
    required String title,
    required String windowText,
    required bool windowEnabled,
    required PunchHistoryEntryModel? doneEntry,
    required ScheduledTaskModel? scheduledTask,
    required bool skipped,
    required bool isLast,
    required VoidCallback onToggleSkip,
  }) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);

    final (String badgeText, StatusTone tone, IconData icon, Color dotColor) =
        doneEntry != null
            ? (
                '已打 ${doneEntry.formattedTime}',
                StatusTone.success,
                Icons.check_circle_outline_rounded,
                sem.success,
              )
            : skipped
                ? (
                    '今日已跳过',
                    StatusTone.warning,
                    Icons.do_not_disturb_on_outlined,
                    sem.warning,
                  )
                : !windowEnabled
                    ? (
                        '窗口已停用',
                        StatusTone.neutral,
                        Icons.pause_circle_outline_rounded,
                        cs.outline,
                      )
                    : !state.todayIsWorkday
                        ? (
                            '今日休息',
                            StatusTone.neutral,
                            Icons.beach_access_outlined,
                            cs.outline,
                          )
                        : scheduledTask != null
                            ? (
                                '计划 ${scheduledTask.formattedTime}',
                                StatusTone.info,
                                Icons.schedule_rounded,
                                cs.primary,
                              )
                            : (
                                '待执行',
                                StatusTone.info,
                                Icons.schedule_rounded,
                                cs.primary,
                              );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                const SizedBox(height: 6),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: cs.surface,
                      width: 2,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: sem.cardBorder,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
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
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        decoration: skipped
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: skipped
                                            ? cs.onSurfaceVariant
                                            : cs.onSurface,
                                      ),
                                ),
                                StatusPill(
                                  label: badgeText,
                                  tone: tone,
                                  icon: icon,
                                  tabular: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '随机窗口 $windowText',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    fontFeatures: kTabularFigures,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      if (doneEntry == null &&
                          (state.todayIsWorkday || skipped)) ...[
                        const SizedBox(width: 8),
                        skipped
                            ? FilledButton.tonal(
                                key: key,
                                onPressed: onToggleSkip,
                                child: const Text('恢复本班'),
                              )
                            : OutlinedButton(
                                key: key,
                                onPressed: onToggleSkip,
                                child: const Text('跳过本班'),
                              ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryCard(
    BuildContext context,
    ColorScheme cs,
    WorkAutoSemanticColors sem,
  ) {
    final items = state.recentHistory.take(8).toList();
    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => const Divider(indent: 16, endIndent: 16),
        itemBuilder: (context, index) {
          final item = items[index];
          final isMorning = item.shift == 'MORNING';
          final window = isMorning ? state.config.morning : state.config.evening;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                StatusPill(
                  label: item.shiftLabel,
                  tone: isMorning ? StatusTone.info : StatusTone.neutral,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.date,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                              fontFeatures: kTabularFigures,
                            ),
                      ),
                      const SizedBox(height: 3),
                      WindowDistributionTrack(
                        minuteOfDay: item.minuteOfDay,
                        windowStart: window.startMinutes,
                        windowEnd: window.endMinutes,
                        color: isMorning ? sem.info : cs.primary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  item.formattedTime,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: kTabularFigures,
                      ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

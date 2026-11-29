import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';
import '../theme/work_auto_theme.dart';
import '../widgets/work_auto_components.dart';

enum _LogFilter { all, issues, formal, dryRun }

class LogsPage extends StatefulWidget {
  const LogsPage({
    super.key,
    required this.logs,
    required this.isRunning,
    required this.liveStep,
    required this.onDryRun,
    required this.onManualRun,
    required this.onStopRun,
    required this.onClearLogs,
    required this.onOpenAccessibility,
    required this.onRefresh,
  });

  final List<ExecutionLogModel> logs;
  final bool isRunning;
  final String? liveStep;
  final ValueChanged<String> onDryRun;
  final ValueChanged<String> onManualRun;
  final VoidCallback onStopRun;
  final VoidCallback onClearLogs;
  final VoidCallback onOpenAccessibility;
  final Future<void> Function() onRefresh;

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  String _selectedShift = 'MORNING';
  _LogFilter _filter = _LogFilter.all;

  String _formatTimestamp(int epochMs) {
    if (epochMs <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${p2(dt.month)}-${p2(dt.day)} ${p2(dt.hour)}:${p2(dt.minute)}:${p2(dt.second)}';
  }

  List<ExecutionLogModel> get _filteredLogs {
    return widget.logs.where((log) {
      return switch (_filter) {
        _LogFilter.all => true,
        _LogFilter.issues => !log.isSuccess,
        _LogFilter.formal => log.mode != 'DRY_RUN',
        _LogFilter.dryRun => log.mode == 'DRY_RUN',
      };
    }).toList();
  }

  Future<void> _confirmManualRun(BuildContext context) async {
    final label = _selectedShift == 'EVENING' ? '下班' : '上班';
    final sem = WorkAutoSemanticColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('确认立即执行真实$label打卡？'),
        content: const Text(
          '这会立即拉起企业微信并执行真实打卡操作（仍保留防早退 / 防外勤安全保护）。若只想检查页面识别，请使用「安全演练（不点击）」。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: sem.warning,
              foregroundColor: sem.onWarning,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('执行真实$label打卡'),
          ),
        ],
      ),
    );
    if (ok == true) {
      HapticFeedback.mediumImpact();
      widget.onManualRun(_selectedShift);
    }
  }

  Future<void> _confirmClearLogs(BuildContext context) async {
    final sem = WorkAutoSemanticColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空全部执行日志？'),
        content: Text(
          '即将删除全部 ${widget.logs.length} 条演练与执行诊断记录，此操作不可恢复（不会影响首页防雷同打卡时间记录）。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: sem.danger,
              foregroundColor: sem.onDanger,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空日志'),
          ),
        ],
      ),
    );
    if (ok == true) {
      HapticFeedback.mediumImpact();
      widget.onClearLogs();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final filtered = _filteredLogs;
    final issueCount = widget.logs.where((e) => !e.isSuccess).length;

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ResponsivePageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _buildDryRunPanel(context, cs, sem),
            SectionHeader(
              title: '执行与演练日志（${widget.logs.length}）',
              trailing: widget.logs.isNotEmpty
                  ? TextButton.icon(
                      onPressed: () => _confirmClearLogs(context),
                      style: TextButton.styleFrom(foregroundColor: sem.danger),
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text('清空'),
                    )
                  : null,
            ),
            if (widget.logs.isNotEmpty) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: Text('全部 (${widget.logs.length})'),
                    selected: _filter == _LogFilter.all,
                    onSelected: (_) => setState(() => _filter = _LogFilter.all),
                  ),
                  ChoiceChip(
                    label: Text('异常与告警 ($issueCount)'),
                    selected: _filter == _LogFilter.issues,
                    onSelected: (_) =>
                        setState(() => _filter = _LogFilter.issues),
                  ),
                  ChoiceChip(
                    label: const Text('正式打卡'),
                    selected: _filter == _LogFilter.formal,
                    onSelected: (_) =>
                        setState(() => _filter = _LogFilter.formal),
                  ),
                  ChoiceChip(
                    label: const Text('仅演练'),
                    selected: _filter == _LogFilter.dryRun,
                    onSelected: (_) =>
                        setState(() => _filter = _LogFilter.dryRun),
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (widget.logs.isEmpty)
              const EmptyStateBox(
                icon: Icons.receipt_long_outlined,
                title: '暂无执行或演练日志',
                description:
                    '点击上方「安全演练」即可在真机上验证企业微信打开、页面文案识别与按钮判定。',
              )
            else if (filtered.isEmpty)
              EmptyStateBox(
                icon: Icons.filter_alt_off_outlined,
                title: '当前筛选条件下暂无记录',
                description: '切换筛选标签或查看全部记录。',
                action: FilledButton.tonal(
                  onPressed: () => setState(() => _filter = _LogFilter.all),
                  child: const Text('显示全部日志'),
                ),
              )
            else
              ...filtered.map((log) => _buildLogCard(context, log, cs, sem)),
          ],
        ),
      ),
    );
  }

  Widget _buildDryRunPanel(
    BuildContext context,
    ColorScheme cs,
    WorkAutoSemanticColors sem,
  ) {
    final shiftLabel = _selectedShift == 'EVENING' ? '下班' : '上班';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '真机安全演练',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const StatusPill(
                  label: '绝不误点真实按钮',
                  tone: StatusTone.success,
                  icon: Icons.verified_user_outlined,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '演练会完整拉起企业微信并进入打卡页，记录识别文案与判定结果后安全退出，不发通知、不写历史。',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment<String>(
                    value: 'MORNING',
                    icon: Icon(Icons.wb_sunny_outlined, size: 18),
                    label: Text('上班班次'),
                  ),
                  ButtonSegment<String>(
                    value: 'EVENING',
                    icon: Icon(Icons.nights_stay_outlined, size: 18),
                    label: Text('下班班次'),
                  ),
                ],
                selected: {_selectedShift},
                onSelectionChanged: widget.isRunning
                    ? null
                    : (set) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedShift = set.first);
                      },
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.isRunning
                    ? null
                    : () {
                        HapticFeedback.lightImpact();
                        widget.onDryRun(_selectedShift);
                      },
                icon: const Icon(Icons.science_outlined, size: 20),
                label: Text('开始安全演练（$shiftLabel · 不点击）'),
              ),
            ),
            if (widget.isRunning) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: sem.danger,
                    foregroundColor: sem.onDanger,
                  ),
                  onPressed: () {
                    HapticFeedback.mediumImpact();
                    widget.onStopRun();
                  },
                  icon: const Icon(Icons.stop_circle_outlined, size: 20),
                  label: const Text('紧急停止当前任务'),
                ),
              ),
            ],
            if (widget.liveStep != null) ...[
              const SizedBox(height: 12),
              TonalSurface(
                color: sem.infoContainer,
                borderColor: sem.info.withValues(alpha: 0.3),
                padding: const EdgeInsets.all(12),
                radius: 12,
                child: Row(
                  children: [
                    if (widget.isRunning)
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: sem.info,
                        ),
                      )
                    else
                      Icon(Icons.info_outline_rounded,
                          size: 18, color: sem.info),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '最新进度：${widget.liveStep}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: sem.onInfoContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 8),
            // 物理隔离真实打卡入口，降低与安全演练误触风险
            Row(
              children: [
                Expanded(
                  child: Text(
                    '需要手动补打？真实打卡会直接执行点击',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: widget.isRunning
                      ? null
                      : () => _confirmManualRun(context),
                  style: TextButton.styleFrom(foregroundColor: sem.warning),
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('立即真实打卡'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogCard(
    BuildContext context,
    ExecutionLogModel log,
    ColorScheme cs,
    WorkAutoSemanticColors sem,
  ) {
    final StatusTone tone = log.isSuccess
        ? StatusTone.success
        : (log.isWarning ? StatusTone.warning : StatusTone.danger);
    final IconData statusIcon = log.isSuccess
        ? Icons.check_circle_outline_rounded
        : (log.isWarning
            ? Icons.warning_amber_rounded
            : Icons.error_outline_rounded);
    final (iconBg, _, iconColor) = resolveToneColors(context, tone);
    final needAccessibilityFix = log.status == 'FAILED_ACCESSIBILITY_OFF';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ExcludeSemantics(
                child: Icon(statusIcon, color: iconColor, size: 20),
              ),
            ),
            title: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${log.shiftLabel} · ${log.statusLabel}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                StatusPill(label: log.modeLabel, tone: tone),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (log.summary.isNotEmpty)
                    Text(
                      log.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurface,
                            height: 1.4,
                          ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${_formatTimestamp(log.timestamp)} · ${(log.durationMs / 1000).toStringAsFixed(1)}s · 尝试 ${log.attempts} 次',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontFeatures: kTabularFigures,
                        ),
                  ),
                ],
              ),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              const Divider(),
              const SizedBox(height: 12),
              if (log.recognizedTexts.isNotEmpty) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '识别到的页面文案',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: log.recognizedTexts
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              t,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '步骤轨迹',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: sem.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: log.steps
                      .map(
                        (s) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Text(
                            s,
                            style: const TextStyle(
                              fontSize: 12,
                              fontFamily: 'monospace',
                              height: 1.45,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (needAccessibilityFix)
                    FilledButton.tonalIcon(
                      onPressed: widget.onOpenAccessibility,
                      icon: const Icon(Icons.accessibility_new_rounded,
                          size: 18),
                      label: const Text('去开启无障碍'),
                    ),
                  if (!log.isSuccess)
                    OutlinedButton.icon(
                      onPressed: widget.isRunning
                          ? null
                          : () => widget.onDryRun(log.shift),
                      icon: const Icon(Icons.science_outlined, size: 18),
                      label: Text('演练复测${log.shiftLabel}'),
                    ),
                  TextButton.icon(
                    onPressed: () {
                      final dump = [
                        '时间：${_formatTimestamp(log.timestamp)}',
                        '摘要：${log.summary}',
                        '状态：${log.status} (${log.mode})',
                        '页面文案：${log.recognizedTexts.join(" | ")}',
                        '步骤：',
                        ...log.steps,
                      ].join('\n');
                      Clipboard.setData(ClipboardData(text: dump));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('已复制诊断日志到剪贴板')),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('复制诊断日志'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

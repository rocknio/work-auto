import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../models/work_auto_models.dart';

class LogsPage extends StatelessWidget {
  const LogsPage({
    super.key,
    required this.logs,
    required this.isRunning,
    required this.liveStep,
    required this.onDryRun,
    required this.onManualRun,
    required this.onStopRun,
    required this.onClearLogs,
  });

  final List<ExecutionLogModel> logs;
  final bool isRunning;
  final String? liveStep;
  final ValueChanged<String> onDryRun;
  final ValueChanged<String> onManualRun;
  final VoidCallback onStopRun;
  final VoidCallback onClearLogs;

  String _formatTimestamp(int epochMs) {
    if (epochMs <= 0) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String p2(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${p2(dt.month)}-${p2(dt.day)} ${p2(dt.hour)}:${p2(dt.minute)}:${p2(dt.second)}';
  }

  Future<void> _confirmManualRun(BuildContext context, String shift) async {
    final label = shift == 'EVENING' ? '下班' : '上班';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('确认立即执行真实$label打卡？'),
        content: const Text(
          '这会立即拉起企业微信并执行真实打卡操作（仍保留防早退/防外勤保护）。如仅测试节点适配，请使用「演练（不点击）」。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('立即执行'),
          ),
        ],
      ),
    );
    if (ok == true) onManualRun(shift);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '真机演练与节点诊断（Dry-Run）',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '演练模式会自动打开企业微信 → 进入工作台 → 打开打卡页并输出识别到的所有文案和按钮判定，但绝不会真的点击打卡按钮。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: isRunning ? null : () => onDryRun('MORNING'),
                      icon: const Icon(Icons.science_outlined, size: 18),
                      label: const Text('演练上班'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: isRunning ? null : () => onDryRun('EVENING'),
                      icon: const Icon(Icons.science_outlined, size: 18),
                      label: const Text('演练下班'),
                    ),
                    OutlinedButton.icon(
                      onPressed: isRunning
                          ? null
                          : () => _confirmManualRun(context, 'MORNING'),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('真实上班打卡'),
                    ),
                    OutlinedButton.icon(
                      onPressed: isRunning
                          ? null
                          : () => _confirmManualRun(context, 'EVENING'),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('真实下班打卡'),
                    ),
                    if (isRunning)
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          backgroundColor: cs.errorContainer,
                        ),
                        onPressed: onStopRun,
                        icon: const Icon(Icons.stop_circle_outlined, size: 18),
                        label: const Text('停止当前运行'),
                      ),
                  ],
                ),
                if (liveStep != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '最新进度：$liveStep',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              '执行与演练日志（${logs.length}）',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const Spacer(),
            if (logs.isNotEmpty)
              TextButton.icon(
                onPressed: onClearLogs,
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('清空'),
              ),
          ],
        ),
        if (logs.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  '暂无执行日志。可点击上方「演练上班/演练下班」在真机上立刻验证企业微信节点适配。',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ),
          )
        else
          ...logs.map((log) {
            final statusColor = log.isSuccess
                ? Colors.green.shade700
                : (log.isWarning ? Colors.orange.shade800 : cs.error);
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ExpansionTile(
                leading: Icon(
                  log.isSuccess
                      ? Icons.check_circle_outline
                      : (log.isWarning
                          ? Icons.warning_amber_rounded
                          : Icons.error_outline),
                  color: statusColor,
                ),
                title: Text(
                  '${log.shiftLabel} · ${log.statusLabel}（${log.modeLabel}）',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${_formatTimestamp(log.timestamp)} · 尝试 ${log.attempts} 次 · ${(log.durationMs / 1000).toStringAsFixed(1)}s\n${log.summary}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                children: [
                  if (log.recognizedTexts.isNotEmpty) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '识别到的页面文案：',
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: log.recognizedTexts
                          .map(
                            (t) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: cs.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(t, style: const TextStyle(fontSize: 12)),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '步骤轨迹：',
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...log.steps.map(
                    (s) => Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          s,
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        final dump = [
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
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('复制诊断日志'),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }
}

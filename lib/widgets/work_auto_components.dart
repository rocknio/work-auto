import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';
import '../theme/work_auto_theme.dart';

enum StatusTone { neutral, info, success, warning, danger }

/// 柔和 Material You 语义色调解析辅助。
(Color bg, Color fg, Color accent) resolveToneColors(
  BuildContext context,
  StatusTone tone,
) {
  final cs = Theme.of(context).colorScheme;
  final sem = WorkAutoSemanticColors.of(context);
  return switch (tone) {
    StatusTone.success => (
        sem.successContainer,
        sem.onSuccessContainer,
        sem.success,
      ),
    StatusTone.warning => (
        sem.warningContainer,
        sem.onWarningContainer,
        sem.warning,
      ),
    StatusTone.danger => (
        sem.dangerContainer,
        sem.onDangerContainer,
        sem.danger,
      ),
    StatusTone.info => (
        sem.infoContainer,
        sem.onInfoContainer,
        sem.info,
      ),
    StatusTone.neutral => (
        cs.surfaceContainer,
        cs.onSurfaceVariant,
        cs.onSurfaceVariant,
      ),
  };
}

/// 响应式页面内容约束容器：手机端占满宽度，平板/折叠屏/横屏下居中并限制可读行宽。
class ResponsivePageBody extends StatelessWidget {
  const ResponsivePageBody({
    super.key,
    required this.child,
    this.maxWidth = 680,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// 统一语义状态胶囊：图标 + 文字双重表达，不单靠颜色传递含义。
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.tabular = false,
  });

  final String label;
  final StatusTone tone;
  final IconData? icon;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, iconColor) = resolveToneColors(context, tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: 14, color: iconColor),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: fg,
                    fontFeatures: tabular ? kTabularFigures : null,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 柔和色调容器卡片（Material You Tonal Surface，不使用生硬重阴影或单边彩条）。
class TonalSurface extends StatelessWidget {
  const TonalSurface({
    super.key,
    required this.child,
    this.color,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.radius = 16,
  });

  final Widget child;
  final Color? color;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? cs.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? sem.cardBorder),
      ),
      child: child,
    );
  }
}

/// 统一分区标题：留白上大下小（22 / 10），建立清晰的视觉节奏。
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                        letterSpacing: -0.15,
                      ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.35,
                        ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// 独立每秒刷新倒计时组件：将 1s Timer 隔离在最小叶子子树中，并在归零后自动触发一次外部状态刷新。
class LiveCountdownText extends StatefulWidget {
  const LiveCountdownText({
    super.key,
    required this.task,
    required this.enabled,
    this.style,
    this.onExpired,
  });

  final ScheduledTaskModel? task;
  final bool enabled;
  final TextStyle? style;
  final VoidCallback? onExpired;

  @override
  State<LiveCountdownText> createState() => _LiveCountdownTextState();
}

class _LiveCountdownTextState extends State<LiveCountdownText> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  bool _expiredNotified = false;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant LiveCountdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled ||
        oldWidget.task?.triggerEpochMillis != widget.task?.triggerEpochMillis) {
      _now = DateTime.now();
      _expiredNotified = false;
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.enabled ||
        widget.task == null ||
        widget.task!.triggerEpochMillis <= 0) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      final target = DateTime.fromMillisecondsSinceEpoch(
        widget.task!.triggerEpochMillis,
      );
      setState(() => _now = now);
      if (target.difference(now).isNegative && !_expiredNotified) {
        _expiredNotified = true;
        _timer?.cancel();
        _timer = null;
        if (widget.onExpired != null) {
          Timer(const Duration(seconds: 3), () {
            if (mounted) widget.onExpired?.call();
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _formatCountdown() {
    if (!widget.enabled) return '已暂停';
    final task = widget.task;
    if (task == null || task.triggerEpochMillis <= 0) return '--:--:--';
    final diff = DateTime.fromMillisecondsSinceEpoch(task.triggerEpochMillis)
        .difference(_now);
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
    final text = _formatCountdown();
    return Semantics(
      label: '距离下次打卡倒计时 $text',
      child: Text(
        text,
        style: (widget.style ?? Theme.of(context).textTheme.displaySmall)
            ?.copyWith(fontFeatures: kTabularFigures),
      ),
    );
  }
}

/// 窗口内随机时间分布刻度轨：将单次打卡时间在窗口内的相对位置可视化为极简刻度点。
class WindowDistributionTrack extends StatelessWidget {
  const WindowDistributionTrack({
    super.key,
    required this.minuteOfDay,
    required this.windowStart,
    required this.windowEnd,
    required this.color,
  });

  final int minuteOfDay;
  final int windowStart;
  final int windowEnd;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final span = (windowEnd - windowStart).clamp(1, 1440);
    final ratio = ((minuteOfDay - windowStart) / span).clamp(0.0, 1.0);
    return Semantics(
      excludeSemantics: true,
      child: SizedBox(
        width: 72,
        height: 16,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackWidth = constraints.maxWidth;
            const dotSize = 8.0;
            final left = (trackWidth - dotSize) * ratio;
            return Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 4,
                  width: trackWidth,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Positioned(
                  left: left,
                  child: Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 统一空状态容器：告诉用户为什么为空以及下一步怎么操作。
class EmptyStateBox extends StatelessWidget {
  const EmptyStateBox({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TonalSurface(
      color: cs.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ExcludeSemantics(
              child: Icon(icon, color: cs.onPrimaryContainer, size: 24),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  height: 1.45,
                ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            action!,
          ],
        ],
      ),
    );
  }
}

/// 骨架加载态：替代冷启动裸菊花，减少首屏跳变。
class DashboardLoadingSkeleton extends StatelessWidget {
  const DashboardLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget block(double height, {double? width, double radius = 14}) {
      return Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return ResponsivePageBody(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          TonalSurface(
            color: cs.surfaceContainerLow,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                block(24, width: 110, radius: 999),
                const SizedBox(height: 18),
                block(36, width: 180),
                const SizedBox(height: 10),
                block(20, width: 220),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(child: block(48)),
                    const SizedBox(width: 10),
                    Expanded(child: block(48)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          block(20, width: 140),
          const SizedBox(height: 10),
          block(132),
          const SizedBox(height: 22),
          block(20, width: 140),
          const SizedBox(height: 10),
          block(110),
        ],
      ),
    );
  }
}

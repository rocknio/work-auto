import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';
import '../theme/work_auto_theme.dart';
import '../widgets/work_auto_components.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.config,
    required this.permissions,
    this.lastBootRecoveredAt = 0,
    required this.onSaveConfig,
    required this.onOpenPermission,
    required this.onSendTestServerChan,
    required this.onRefreshPermissions,
    required this.onDirtyChanged,
  });

  final AppConfigModel config;
  final PermissionsStatusModel permissions;
  final int lastBootRecoveredAt;
  final Future<void> Function(AppConfigModel config, {String? toastMessage})
      onSaveConfig;
  final ValueChanged<String> onOpenPermission;
  final Future<void> Function(String sendKey) onSendTestServerChan;
  final Future<void> Function() onRefreshPermissions;
  final ValueChanged<bool> onDirtyChanged;

  @override
  State<SettingsPage> createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _sendKeyController;
  late final TextEditingController _pkgController;
  bool _sendingTest = false;
  bool _obscureKey = true;
  bool _lastReportedDirty = false;

  @override
  void initState() {
    super.initState();
    _sendKeyController =
        TextEditingController(text: widget.config.serverChanSendKey);
    _pkgController = TextEditingController(text: widget.config.wecomPackageName);
    _sendKeyController.addListener(_onInputChanged);
    _pkgController.addListener(_onInputChanged);
  }

  void _onInputChanged() {
    if (!mounted) return;
    final dirty = hasUnsavedChanges;
    if (dirty != _lastReportedDirty) {
      _lastReportedDirty = dirty;
      widget.onDirtyChanged(dirty);
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.serverChanSendKey != widget.config.serverChanSendKey &&
        _sendKeyController.text != widget.config.serverChanSendKey) {
      _sendKeyController.text = widget.config.serverChanSendKey;
    }
    if (oldWidget.config.wecomPackageName != widget.config.wecomPackageName &&
        _pkgController.text != widget.config.wecomPackageName) {
      _pkgController.text = widget.config.wecomPackageName;
    }
    final dirty = hasUnsavedChanges;
    if (dirty != _lastReportedDirty) {
      _lastReportedDirty = dirty;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDirtyChanged(dirty);
      });
    }
  }

  @override
  void dispose() {
    _sendKeyController.removeListener(_onInputChanged);
    _pkgController.removeListener(_onInputChanged);
    _sendKeyController.dispose();
    _pkgController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedSendKey =>
      _sendKeyController.text.trim() != widget.config.serverChanSendKey.trim();

  bool get _hasUnsavedPkg =>
      _pkgController.text.trim() != widget.config.wecomPackageName.trim();

  bool get hasUnsavedChanges => _hasUnsavedSendKey || _hasUnsavedPkg;

  /// 供外层 Shell 在未保存拦截弹窗中选择「放弃更改」时调用。
  void discardUnsavedChanges() {
    _sendKeyController.text = widget.config.serverChanSendKey;
    _pkgController.text = widget.config.wecomPackageName;
  }

  /// 供外层 Shell 在未保存拦截弹窗中选择「保存并离开」时调用。
  Future<bool> saveAllUnsavedChanges() async {
    final key = _sendKeyController.text.trim();
    final pkg = _pkgController.text.trim();
    if (pkg.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('目标应用包名不能为空')),
      );
      return false;
    }
    await widget.onSaveConfig(
      widget.config.copyWith(
        serverChanSendKey: key,
        wecomPackageName: pkg,
      ),
      toastMessage: '已保存设置变更',
    );
    return true;
  }

  String? get _sendKeyFormatHint {
    final trimmed = _sendKeyController.text.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.toUpperCase().startsWith('SCT')) {
      return '提示：Server酱经典版 SendKey 通常以 SCT 开头，请核对是否复制完整';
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

  (String type, String label)? _nextMissingPermission(
    PermissionsStatusModel p,
  ) {
    if (!p.accessibility) return ('accessibility', '去开启无障碍服务');
    if (!p.overlay) return ('overlay', '去开启悬浮窗权限');
    if (!p.exactAlarm) return ('exactAlarm', '去开启精确闹钟');
    if (!p.batteryOptimization) return ('batteryOptimization', '去忽略电池优化');
    return null;
  }

  String _fmtBootTime(int epochMs) {
    if (epochMs <= 0) return '尚未触发开机自启恢复';
    final dt = DateTime.fromMillisecondsSinceEpoch(epochMs);
    String p2(int n) => n.toString().padLeft(2, '0');
    return '最近自启恢复：${dt.year}-${p2(dt.month)}-${p2(dt.day)} ${p2(dt.hour)}:${p2(dt.minute)}:${p2(dt.second)}';
  }

  Future<void> _saveAndTestSendKey() async {
    final key = _sendKeyController.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先填入 Server酱 SendKey')),
      );
      return;
    }
    setState(() => _sendingTest = true);
    try {
      // 发送测试前若有未保存改动，自动落盘避免用户误以为测试通过即已保存
      if (_hasUnsavedSendKey) {
        await widget.onSaveConfig(
          widget.config.copyWith(serverChanSendKey: key),
        );
      }
      await widget.onSendTestServerChan(key);
    } finally {
      if (mounted) setState(() => _sendingTest = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sem = WorkAutoSemanticColors.of(context);
    final p = widget.permissions;
    final readyCount = _readyCriticalCount(p);
    final progress = readyCount / 4.0;
    final nextMissing = _nextMissingPermission(p);

    return RefreshIndicator(
      onRefresh: widget.onRefreshPermissions,
      child: ResponsivePageBody(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '权限体检（${p.romBrand} Android ${p.androidRelease}）',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        StatusPill(
                          label: readyCount == 4
                              ? '核心权限 4/4 已就绪'
                              : '核心权限 $readyCount/4 待补齐',
                          tone: readyCount == 4
                              ? StatusTone.success
                              : StatusTone.danger,
                          icon: readyCount == 4
                              ? Icons.verified_user_outlined
                              : Icons.warning_amber_rounded,
                          tabular: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: cs.surfaceContainerHigh,
                        color: readyCount == 4 ? sem.success : sem.warning,
                      ),
                    ),
                    if (nextMissing != null) ...[
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            widget.onOpenPermission(nextMissing.$1);
                          },
                          icon: const Icon(Icons.arrow_forward_rounded,
                              size: 18),
                          label: Text(
                            '下一步：${nextMissing.$2}（剩余 ${4 - readyCount} 项）',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _permTile(
                      context,
                      title: '无障碍服务',
                      requiredTag: true,
                      subtitle: '自动进入工作台、核验打卡状态并执行兜底点击',
                      ok: p.accessibility,
                      onTap: () => widget.onOpenPermission('accessibility'),
                    ),
                    const Divider(),
                    _permTile(
                      context,
                      title: '悬浮窗 / 后台弹出界面',
                      requiredTag: true,
                      subtitle: '允许 Android 10+ 后台定时唤醒并拉起企业微信',
                      ok: p.overlay,
                      onTap: () => widget.onOpenPermission('overlay'),
                    ),
                    const Divider(),
                    _permTile(
                      context,
                      title: '精确闹钟权限',
                      requiredTag: true,
                      subtitle: '保障秒级随机时间在深度休眠下准时触发',
                      ok: p.exactAlarm,
                      onTap: () => widget.onOpenPermission('exactAlarm'),
                    ),
                    const Divider(),
                    _permTile(
                      context,
                      title: '忽略电池优化',
                      requiredTag: true,
                      subtitle: '避免后台保活服务与闹钟被省电策略冻结',
                      ok: p.batteryOptimization,
                      onTap: () =>
                          widget.onOpenPermission('batteryOptimization'),
                    ),
                    const Divider(),
                    _permTile(
                      context,
                      title: '通知权限',
                      requiredTag: false,
                      subtitle: '在通知栏常驻展示下次打卡时间',
                      ok: p.notification,
                      onTap: () => widget.onOpenPermission('notification'),
                    ),
                    const Divider(),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(vertical: 4),
                      leading: Icon(
                        p.wecomInstalled
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        color: p.wecomInstalled ? sem.success : sem.danger,
                      ),
                      title: const Text(
                        '企业微信客户端检测',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        p.wecomInstalled
                            ? '已检测到 ${widget.config.wecomPackageName}'
                            : '未检测到 ${widget.config.wecomPackageName}，请确认已安装',
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => widget.onOpenPermission('autostart'),
                        icon:
                            const Icon(Icons.rocket_launch_outlined, size: 18),
                        label: const Text('打开国产 ROM 自启动 / 后台弹窗设置'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 6),
                        leading: Icon(
                          Icons.help_outline_rounded,
                          size: 20,
                          color: cs.primary,
                        ),
                        title: Text(
                          'Android 13–16 无障碍“受限制的设置”与备机清单',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                        ),
                        children: [
                          TonalSurface(
                            color: cs.surfaceContainerLow,
                            padding: const EdgeInsets.all(14),
                            radius: 12,
                            child: Text(
                              '1. 若无障碍开关提示“受限制的设置”：先进入 系统设置 → 应用管理 → WorkAuto 打卡助手 → 右上角更多 → 点击「允许受限制的设置」，再回来开启无障碍。\n'
                              '2. 备机建议关闭锁屏密码（设为无或滑动解锁），并保持常年接通电源。\n'
                              '3. 小米 / OPPO / vivo / 华为请在应用详情开启「自启动」与「后台弹出界面」，并在多任务卡片锁定本 App。',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.onSurfaceVariant,
                                    height: 1.5,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(
              title: 'Server酱（经典版）微信推送',
              subtitle: '推送打卡成功、防呆中止、失败告警与重启提醒到个人微信',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '推送密钥配置',
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const Spacer(),
                        if (_hasUnsavedSendKey)
                          const StatusPill(
                            label: '未保存',
                            tone: StatusTone.warning,
                            icon: Icons.edit_note_rounded,
                          )
                        else if (widget.config.serverChanSendKey.isNotEmpty)
                          const StatusPill(
                            label: '已配置',
                            tone: StatusTone.success,
                            icon: Icons.check_circle_outline_rounded,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _sendKeyController,
                      obscureText: _obscureKey,
                      decoration: InputDecoration(
                        labelText: 'Server酱 SendKey',
                        hintText: '例如：SCT123456Txxxxxxxxx',
                        helperText: _sendKeyFormatHint ??
                            '接口地址：sctapi.ftqq.com/{SendKey}.send',
                        helperMaxLines: 2,
                        helperStyle: _sendKeyFormatHint != null
                            ? TextStyle(color: sem.warning)
                            : null,
                        suffixIcon: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_sendKeyController.text.isNotEmpty)
                              IconButton(
                                tooltip: '清空 SendKey',
                                icon:
                                    const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () => _sendKeyController.clear(),
                              ),
                            IconButton(
                              tooltip:
                                  _obscureKey ? '显示 SendKey' : '隐藏 SendKey',
                              icon: Icon(
                                _obscureKey
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscureKey = !_obscureKey),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: _hasUnsavedSendKey
                              ? () {
                                  final key = _sendKeyController.text.trim();
                                  widget.onSaveConfig(
                                    widget.config
                                        .copyWith(serverChanSendKey: key),
                                    toastMessage: '已保存 SendKey',
                                  );
                                }
                              : null,
                          icon: const Icon(Icons.save_outlined, size: 18),
                          label: const Text('保存 SendKey'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _sendingTest ? null : _saveAndTestSendKey,
                          icon: _sendingTest
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.send_outlined, size: 18),
                          label: const Text('发送测试消息'),
                        ),
                        if (_hasUnsavedSendKey)
                          TextButton(
                            onPressed: () {
                              _sendKeyController.text =
                                  widget.config.serverChanSendKey;
                            },
                            child: const Text('放弃修改'),
                          ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('打卡成功 / 已打卡跳过时推送'),
                      value: widget.config.notifyOnSuccess,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        widget.onSaveConfig(
                          widget.config.copyWith(notifyOnSuccess: v),
                        );
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('打卡失败 / 防早退防外勤中止时推送'),
                      value: widget.config.notifyOnFailure,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        widget.onSaveConfig(
                          widget.config.copyWith(notifyOnFailure: v),
                        );
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('备用机重启后自动检测无障碍并推送提醒'),
                      value: widget.config.notifyOnBoot,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        widget.onSaveConfig(
                          widget.config.copyWith(notifyOnBoot: v),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(
              title: '系统启动自启',
              subtitle: '备用机断电重启或系统更新重启后自动恢复打卡守护',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _fmtBootTime(widget.lastBootRecoveredAt),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontFeatures: kTabularFigures,
                                    ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          label: widget.config.autoStartOnBoot ? '自启已开' : '自启已关',
                          tone: widget.config.autoStartOnBoot
                              ? StatusTone.success
                              : StatusTone.neutral,
                          icon: widget.config.autoStartOnBoot
                              ? Icons.power_settings_new_rounded
                              : Icons.pause_circle_outline_rounded,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        '开机自动启动守护服务与排程',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        '系统启动完成后自动重新注册精准闹钟并拉起前台保活服务',
                      ),
                      value: widget.config.autoStartOnBoot,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        widget.onSaveConfig(
                          widget.config.copyWith(
                            autoStartOnBoot: v,
                            launchAppOnBoot:
                                v ? widget.config.launchAppOnBoot : false,
                          ),
                          toastMessage: v ? '已开启系统启动自启' : '已关闭系统启动自启',
                        );
                      },
                    ),
                    const Divider(),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('开机同时自动打开主界面'),
                      subtitle: Text(
                        p.overlay
                            ? '重启解锁后自动拉起 WorkAuto 界面，方便直观确认值守状态'
                            : '需先开启「悬浮窗 / 后台弹出界面」权限，否则系统会拦截后台拉起界面',
                      ),
                      value: widget.config.autoStartOnBoot &&
                          widget.config.launchAppOnBoot,
                      onChanged: widget.config.autoStartOnBoot
                          ? (v) {
                              HapticFeedback.selectionClick();
                              widget.onSaveConfig(
                                widget.config.copyWith(launchAppOnBoot: v),
                                toastMessage:
                                    v ? '已开启开机自动打开主界面' : '已关闭开机自动打开主界面',
                              );
                            }
                          : null,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        onPressed: () => widget.onOpenPermission('autostart'),
                        icon:
                            const Icon(Icons.rocket_launch_outlined, size: 18),
                        label: Text(
                          '在 ${p.romBrand} 系统设置中放行「自启动」',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SectionHeader(
              title: '外观、保活与高级选项',
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '界面外观主题',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '工位常驻备用机可按环境光切换浅色、深色或跟随系统',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<String>(
                            value: 'system',
                            icon: Icon(Icons.brightness_auto_outlined,
                                size: 18),
                            label: Text(
                              '系统',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<String>(
                            value: 'light',
                            icon: Icon(Icons.light_mode_outlined, size: 18),
                            label: Text(
                              '浅色',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment<String>(
                            value: 'dark',
                            icon: Icon(Icons.dark_mode_outlined, size: 18),
                            label: Text(
                              '深色',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {widget.config.themeMode},
                        onSelectionChanged: (selected) {
                          HapticFeedback.selectionClick();
                          final mode = selected.first;
                          final label = switch (mode) {
                            'light' => '浅色模式',
                            'dark' => '深色模式',
                            _ => '跟随系统外观',
                          };
                          widget.onSaveConfig(
                            widget.config.copyWith(themeMode: mode),
                            toastMessage: '已切换为$label',
                          );
                        },
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      child: Divider(),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('常驻通知栏保活服务'),
                      subtitle: const Text('强烈建议保持开启，显著降低国产 ROM 杀后台概率'),
                      value: widget.config.keepAliveEnabled,
                      onChanged: (v) {
                        HapticFeedback.selectionClick();
                        widget.onSaveConfig(
                          widget.config.copyWith(keepAliveEnabled: v),
                          toastMessage: v ? '已开启前台保活服务' : '已关闭前台保活服务',
                        );
                      },
                    ),
                    const Divider(),
                    Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding:
                            const EdgeInsets.only(top: 10, bottom: 4),
                        title: Text(
                          '高级选项（目标应用包名）',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        subtitle: Text(
                          '当前：${widget.config.wecomPackageName}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                        ),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _pkgController,
                                  decoration: const InputDecoration(
                                    labelText: '企业微信包名',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              OutlinedButton(
                                onPressed: _hasUnsavedPkg
                                    ? () {
                                        final pkg = _pkgController.text.trim();
                                        if (pkg.isEmpty) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text('应用包名不能为空'),
                                            ),
                                          );
                                          return;
                                        }
                                        widget.onSaveConfig(
                                          widget.config
                                              .copyWith(wecomPackageName: pkg),
                                          toastMessage: '已更新目标应用包名',
                                        );
                                      }
                                    : null,
                                child: const Text('保存'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _permTile(
    BuildContext context, {
    required String title,
    required bool requiredTag,
    required String subtitle,
    required bool ok,
    required VoidCallback onTap,
  }) {
    final sem = WorkAutoSemanticColors.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: Icon(
        ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
        color: ok ? sem.success : (requiredTag ? sem.danger : sem.warning),
      ),
      title: Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          if (requiredTag && !ok)
            const StatusPill(label: '必需', tone: StatusTone.danger),
        ],
      ),
      subtitle: Text(subtitle),
      trailing: ok
          ? TextButton(
              onPressed: onTap,
              child: const Text('查看'),
            )
          : FilledButton.tonal(
              onPressed: onTap,
              child: const Text('去开启'),
            ),
    );
  }
}

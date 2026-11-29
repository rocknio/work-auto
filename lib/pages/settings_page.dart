import 'package:material_ui/material_ui.dart';
import '../models/work_auto_models.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.config,
    required this.permissions,
    required this.onSaveConfig,
    required this.onOpenPermission,
    required this.onSendTestServerChan,
    required this.onRefreshPermissions,
  });

  final AppConfigModel config;
  final PermissionsStatusModel permissions;
  final ValueChanged<AppConfigModel> onSaveConfig;
  final ValueChanged<String> onOpenPermission;
  final Future<void> Function(String sendKey) onSendTestServerChan;
  final Future<void> Function() onRefreshPermissions;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _sendKeyController;
  late final TextEditingController _pkgController;
  bool _sendingTest = false;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    _sendKeyController =
        TextEditingController(text: widget.config.serverChanSendKey);
    _pkgController = TextEditingController(text: widget.config.wecomPackageName);
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.config.serverChanSendKey != widget.config.serverChanSendKey &&
        _sendKeyController.text != widget.config.serverChanSendKey) {
      _sendKeyController.text = widget.config.serverChanSendKey;
    }
  }

  @override
  void dispose() {
    _sendKeyController.dispose();
    _pkgController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.permissions;
    return RefreshIndicator(
      onRefresh: widget.onRefreshPermissions,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '权限体检（${p.romBrand} Android ${p.androidRelease}）',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: '重新检测权限',
                        onPressed: widget.onRefreshPermissions,
                        icon: const Icon(Icons.refresh, size: 20),
                      ),
                    ],
                  ),
                  _permTile(
                    title: '无障碍服务（必需）',
                    subtitle: '用于自动进入工作台、识别状态与点击打卡按钮',
                    ok: p.accessibility,
                    onTap: () => widget.onOpenPermission('accessibility'),
                  ),
                  _permTile(
                    title: '悬浮窗 / 后台弹出界面（必需）',
                    subtitle: '允许 Android 10+ 后台定时唤醒并拉起企业微信',
                    ok: p.overlay,
                    onTap: () => widget.onOpenPermission('overlay'),
                  ),
                  _permTile(
                    title: '精确闹钟权限（必需）',
                    subtitle: '保障秒级随机时间在深度休眠下准时触发',
                    ok: p.exactAlarm,
                    onTap: () => widget.onOpenPermission('exactAlarm'),
                  ),
                  _permTile(
                    title: '忽略电池优化（必需）',
                    subtitle: '避免后台保活与闹钟被省电策略冻结',
                    ok: p.batteryOptimization,
                    onTap: () => widget.onOpenPermission('batteryOptimization'),
                  ),
                  _permTile(
                    title: '通知权限',
                    subtitle: '用于在通知栏常驻显示下次打卡时间',
                    ok: p.notification,
                    onTap: () => widget.onOpenPermission('notification'),
                  ),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      p.wecomInstalled
                          ? Icons.check_circle
                          : Icons.error_outline,
                      color: p.wecomInstalled ? Colors.green : Colors.red,
                    ),
                    title: const Text('企业微信客户端检测'),
                    subtitle: Text(
                      p.wecomInstalled
                          ? '已检测到 ${widget.config.wecomPackageName}'
                          : '未检测到 ${widget.config.wecomPackageName}',
                    ),
                  ),
                  const Divider(),
                  OutlinedButton.icon(
                    onPressed: () => widget.onOpenPermission('autostart'),
                    icon: const Icon(Icons.rocket_launch_outlined, size: 18),
                    label: const Text('打开国产 ROM 自启动 / 后台弹窗设置'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '备机建议：① 关闭锁屏密码（设为无或滑动解锁）；② 小米/OPPO/vivo/华为请在应用详情中开启「自启动」与「后台弹出界面」；③ 多任务卡片锁定本 App。',
                    style: Theme.of(context).textTheme.bodySmall,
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
                    'Server酱（经典版）微信推送',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '只需填入 Server酱 Turbo 的 SendKey（接口 sctapi.ftqq.com/{SendKey}.send），打卡成功、防呆中止、失败告警和重启恢复都会推到个人微信。',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _sendKeyController,
                    obscureText: _obscureKey,
                    decoration: InputDecoration(
                      labelText: 'Server酱 SendKey',
                      hintText: '例如：SCT123456Txxxxxxxxx',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey ? Icons.visibility : Icons.visibility_off,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          final key = _sendKeyController.text.trim();
                          widget.onSaveConfig(
                            widget.config.copyWith(serverChanSendKey: key),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已保存 SendKey')),
                          );
                        },
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('保存 SendKey'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _sendingTest
                            ? null
                            : () async {
                                final key = _sendKeyController.text.trim();
                                setState(() => _sendingTest = true);
                                try {
                                  await widget.onSendTestServerChan(key);
                                } finally {
                                  if (mounted) {
                                    setState(() => _sendingTest = false);
                                  }
                                }
                              },
                        icon: _sendingTest
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_outlined, size: 18),
                        label: const Text('发送测试消息'),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('打卡成功 / 已打卡跳过时推送'),
                    value: widget.config.notifyOnSuccess,
                    onChanged: (v) => widget.onSaveConfig(
                      widget.config.copyWith(notifyOnSuccess: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('打卡失败 / 防早退防外勤中止时推送'),
                    value: widget.config.notifyOnFailure,
                    onChanged: (v) => widget.onSaveConfig(
                      widget.config.copyWith(notifyOnFailure: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('备用机重启后自动检测无障碍并推送提醒'),
                    value: widget.config.notifyOnBoot,
                    onChanged: (v) => widget.onSaveConfig(
                      widget.config.copyWith(notifyOnBoot: v),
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
                    '后台保活与高级项',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('常驻通知栏保活服务'),
                    subtitle: const Text('强烈建议保持开启，显著降低国产 ROM 杀后台概率'),
                    value: widget.config.keepAliveEnabled,
                    onChanged: (v) => widget.onSaveConfig(
                      widget.config.copyWith(keepAliveEnabled: v),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pkgController,
                          decoration: const InputDecoration(
                            labelText: '企业微信包名',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          final pkg = _pkgController.text.trim();
                          if (pkg.isEmpty) return;
                          widget.onSaveConfig(
                            widget.config.copyWith(wecomPackageName: pkg),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已更新包名配置')),
                          );
                        },
                        child: const Text('保存'),
                      ),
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

  Widget _permTile({
    required String title,
    required String subtitle,
    required bool ok,
    required VoidCallback onTap,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        ok ? Icons.check_circle : Icons.radio_button_unchecked,
        color: ok ? Colors.green : Colors.orange,
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: TextButton(
        onPressed: onTap,
        child: Text(ok ? '查看' : '去开启'),
      ),
    );
  }
}

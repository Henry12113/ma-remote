import 'package:flutter/material.dart';
import 'package:ma_remote/core/connection_controller.dart';
import 'package:ma_remote/theme/app_theme.dart';
import 'package:ma_remote/widgets/skeu_button.dart';
import 'package:provider/provider.dart';

/// 连接设置页：协议选择 + IP/端口输入 + 连接状态
class ConnectionPage extends StatelessWidget {
  const ConnectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ConnectionController>();
    final ipCtrl = TextEditingController(text: c.host);
    final portCtrl = TextEditingController(text: '${c.protocol == Protocol.ma3Osc ? c.remotePort : c.telnetPort}');
    final userCtrl = TextEditingController(text: c.telnetUser);
    final pwdCtrl = TextEditingController(text: c.telnetPassword);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'MA REMOTE',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 4, color: AppTheme.accent),
                ),
                const SizedBox(height: 4),
                const Text(
                  '平板无线扩展控制台 · V1',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.textDim, fontSize: 13),
                ),
                const SizedBox(height: 32),

                // 协议选择
                const Text('控台协议', style: TextStyle(color: AppTheme.textDim, fontSize: 12)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _ProtocolChip(
                        title: 'grandMA3',
                        subtitle: 'OSC / UDP',
                        selected: c.protocol == Protocol.ma3Osc,
                        onTap: () => context.read<ConnectionController>()
                          ..protocol = Protocol.ma3Osc
                          ..notifyListeners(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _ProtocolChip(
                        title: 'grandMA2',
                        subtitle: 'Telnet / TCP',
                        selected: c.protocol == Protocol.ma2Telnet,
                        onTap: () => context.read<ConnectionController>()
                          ..protocol = Protocol.ma2Telnet
                          ..notifyListeners(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // IP + 端口
                _field('控台 IP 地址', ipCtrl, '例如 192.168.1.100'),
                const SizedBox(height: 14),
                _field('端口', portCtrl, c.protocol == Protocol.ma3Osc ? 'OSC 默认 8000' : 'Telnet 默认 30000', isNumber: true),
                if (c.protocol == Protocol.ma2Telnet) ...[
                  const SizedBox(height: 14),
                  _field('Telnet 用户名', userCtrl, '默认 administrator'),
                  const SizedBox(height: 14),
                  _field('Telnet 密码', pwdCtrl, '默认 admin'),
                ],
                const SizedBox(height: 24),

                SizedBox(
                  height: 52,
                  child: SkeuButton(
                    label: _buttonLabel(c.state),
                    color: c.state == LinkState.alarm ? AppTheme.danger : AppTheme.accent,
                    onTap: () async {
                      c.host = ipCtrl.text.trim();
                      final p = int.tryParse(portCtrl.text.trim());
                      if (c.protocol == Protocol.ma3Osc) {
                        c.remotePort = p ?? 8000;
                      } else {
                        c.telnetPort = p ?? 30000;
                        c.telnetUser = userCtrl.text.trim().isEmpty ? 'administrator' : userCtrl.text.trim();
                        c.telnetPassword = pwdCtrl.text;
                      }
                      await c.connect();
                      if (c.isOnline && context.mounted) {
                        Navigator.pushReplacementNamed(context, '/command');
                      }
                    },
                  ),
                ),
                const SizedBox(height: 16),
                _statusLine(c),
                if (c.isOnline) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    height: 52,
                    child: SkeuButton(
                      label: '进入 Command Wing →',
                      color: AppTheme.ok,
                      onTap: () => Navigator.pushReplacementNamed(context, '/command'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _buttonLabel(LinkState s) => switch (s) {
        LinkState.offline => '连接控台',
        LinkState.connecting => '连接中…',
        LinkState.online => '重新连接',
        LinkState.alarm => '连接失败 · 重试',
      };

  Widget _field(String label, TextEditingController ctrl, String hint, {bool isNumber = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppTheme.textDim, fontSize: 12)),
        const SizedBox(height: 8),
        TextField(
          controller: ctrl,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          style: const TextStyle(color: AppTheme.text),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: AppTheme.panel,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: AppTheme.metalHi),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statusLine(ConnectionController c) {
    final (color, text) = switch (c.state) {
      LinkState.offline => (AppTheme.textDim, '未连接'),
      LinkState.connecting => (AppTheme.accentWarn, '正在连接 ${c.host} …'),
      LinkState.online => (AppTheme.ok, '已连接 ${c.host} · 心跳正常'),
      LinkState.alarm => (AppTheme.danger, c.lastError.isNotEmpty ? c.lastError : '连接中断 · 3 秒后自动重连'),
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(text, style: TextStyle(color: color, fontSize: 12)),
      ],
    );
  }
}

class _ProtocolChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _ProtocolChip({required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: AppTheme.metal,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? AppTheme.accent : Colors.white24, width: selected ? 2 : 1),
        ),
        child: Column(
          children: [
            Text(title, style: TextStyle(color: selected ? AppTheme.accent : AppTheme.text, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: AppTheme.textDim, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}

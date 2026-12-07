import 'dart:io';

/// grandMA2 驱动：Telnet over TCP 端口 30000（依据 MA 官方手册）
/// - 连接后必须先发 Login "用户" "密码"，否则命令被拒绝（Please login !）
/// - 维持 TCP 长连接，按 \r\n 或 \n 切行解决粘包
/// - 断线自动重连（由 ConnectionController 调度）
class TelnetDriver {
  Socket? _socket;
  final StringBuffer _buffer = StringBuffer();

  String? _address;
  String get host => _address ?? '未连接';
  bool get isConnected => _socket != null;
  bool loggedIn = false;

  void Function(String line)? onLine;
  void Function()? onDisconnected;

  Future<void> connect({
    required String host,
    int port = 30000,
    String user = 'administrator',
    String password = 'admin',
  }) async {
    disconnect();
    _address = host;
    _socket = await Socket.connect(host, port, timeout: const Duration(seconds: 4));
    _socket!.listen(
      (data) {
        _buffer.write(String.fromCharCodes(data));
        _drainLines();
      },
      onError: (_) => _drop(),
      onDone: _drop,
      cancelOnError: true,
    );

    // 官方强制流程：连接后登录（默认 administrator / admin）
    loggedIn = false;
    sendCommand('Login "$user" "$password"');
    // 给控台时间处理登录（回显由 onLine 解析确认）
    await Future<void>.delayed(const Duration(milliseconds: 350));
  }

  /// 按行拆包，解决 TCP 粘包/半包；同时识别登录结果
  void _drainLines() {
    String text = _buffer.toString();
    while (text.contains('\n')) {
      final idx = text.indexOf('\n');
      final line = text.substring(0, idx).replaceAll('\r', '').trim();
      text = text.substring(idx + 1);
      if (line.isEmpty) continue;
      final lower = line.toLowerCase();
      if (lower.contains('logged in as')) {
        loggedIn = true;
      } else if (lower.contains('please login') || lower.contains('incorrect password') || lower.contains('login failed')) {
        loggedIn = false;
      }
      onLine?.call(line);
    }
    _buffer
      ..clear()
      ..write(text);
  }

  /// MA2 命令行：如 "FaderMaster 1.201 At 50"、"Go+ Sequence 1"
  void sendCommand(String command) {
    if (_socket == null) return;
    _socket!.write('$command\r\n');
  }

  void _drop() {
    _socket?.destroy();
    _socket = null;
    loggedIn = false;
    _buffer.clear();
    onDisconnected?.call();
  }

  void disconnect() {
    final s = _socket;
    _socket = null;
    loggedIn = false;
    s?.destroy();
    _buffer.clear();
  }
}

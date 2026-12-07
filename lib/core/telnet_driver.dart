import 'dart:io';

/// grandMA2 驱动：Telnet over TCP 端口 30000
/// - 维持 TCP 长连接
/// - 处理粘包（按 \r\n 或 \n 切行）
/// - 断线自动重连（由 ConnectionController 调度）
class TelnetDriver {
  Socket? _socket;
  final StringBuffer _buffer = StringBuffer();

  String get host => _address ?? '未连接';
  String? _address;
  bool get isConnected => _socket != null;

  void Function(String line)? onLine;
  void Function()? onDisconnected;

  Future<void> connect({required String host, int port = 30000}) async {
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
  }

  /// 按行拆包，解决 TCP 粘包/半包
  void _drainLines() {
    String text = _buffer.toString();
    while (text.contains('\n')) {
      final idx = text.indexOf('\n');
      final line = text.substring(0, idx).replaceAll('\r', '').trim();
      text = text.substring(idx + 1);
      if (line.isNotEmpty) onLine?.call(line);
    }
    _buffer
      ..clear()
      ..write(text);
  }

  /// MA2 命令行：如 "executor 3 at 50"、"go+ sequence 1"
  void sendCommand(String command) {
    if (_socket == null) return;
    _socket!.write('$command\r\n');
  }

  void _drop() {
    _socket?.destroy();
    _socket = null;
    _buffer.clear();
    onDisconnected?.call();
  }

  void disconnect() {
    final s = _socket;
    _socket = null;
    s?.destroy();
    _buffer.clear();
  }
}

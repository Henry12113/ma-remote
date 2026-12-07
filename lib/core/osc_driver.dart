import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// OSC 消息
class OscMessage {
  final String address;
  final String tags; // 类型标签，如 "sif"（官方 Feedback 用）
  final List<Object> args;
  OscMessage(this.address, this.args, [this.tags = '']);
}

/// grandMA3 驱动：OSC over UDP（自实现编解码，零第三方依赖）
///
/// 发送示例：
///   sendFader(1, 201, 100)  -> /Page1/Fader201 ,i 100
///   sendKey(1, 201, 1)      -> /Page1/Key201 ,i 1
///   sendCommand('Go+ Exec 402') -> /cmd ,s "Go+ Exec 402"
class OscDriver {
  RawDatagramSocket? _socket;
  InternetAddress? _remote;
  int _remotePort = 8000;

  String get host => _remote?.address ?? '未连接';
  bool get isConnected => _socket != null;

  /// 收到 MA3 回传的 OSC 状态（用于推子/按键双向同步）
  void Function(OscMessage msg)? onMessage;

  Future<void> connect({
    required String host,
    int remotePort = 8000,
    int listenPort = 9000,
  }) async {
    disconnect();
    _socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, listenPort);
    _remote = InternetAddress(host);
    _remotePort = remotePort;
    _socket!.listen(
      (event) {
        if (event == RawSocketEvent.read) {
          final dg = _socket?.receive();
          if (dg != null && dg.data.isNotEmpty) {
            final msg = decode(dg.data);
            if (msg != null) onMessage?.call(msg);
          }
        }
      },
      onError: (_) => disconnect(),
    );
  }

  void sendFader(int page, int fader, int value) =>
      send('/Page$page/Fader$fader', [value]);

  void sendKey(int page, int key, int value) =>
      send('/Page$page/Key$key', [value]);

  /// 官方地址：/PageY/EncoderX，X 为执行器编号（201+），取值 -100..100
  void sendEncoder(int page, int executor, int value) =>
      send('/Page$page/Encoder$executor', [value]);

  void sendCommand(String command) => send('/cmd', [command]);

  void send(String address, List<Object> args) {
    if (_socket == null || _remote == null) return;
    final data = encode(OscMessage(address, args));
    _socket!.send(data, _remote!, _remotePort);
  }

  void disconnect() {
    _socket?.close();
    _socket = null;
    _remote = null;
  }

  // ---------- OSC 编解码 ----------
  static Uint8List encode(OscMessage msg) {
    final write = BytesBuilder(copy: false);

    void writeStr(String s) {
      write.add(utf8.encode(s));
      write.add([0]);
      while (write.length % 4 != 0) write.add([0]);
    }

    writeStr(msg.address);
    final tags = StringBuffer(',');
    for (final a in msg.args) {
      if (a is int) tags.write('i');
      else if (a is double) tags.write('f');
      else if (a is String) tags.write('s');
    }
    writeStr(tags.toString());

    for (final a in msg.args) {
      final bd = ByteData(4);
      if (a is int) {
        bd.setInt32(0, a);
        write.add(bd.buffer.asUint8List());
      } else if (a is double) {
        bd.setFloat32(0, a);
        write.add(bd.buffer.asUint8List());
      } else if (a is String) {
        writeStr(a);
      }
    }
    return write.takeBytes();
  }

  static OscMessage? decode(Uint8List data) {
    try {
      int offset = 0;
      String readStr() {
        final start = offset;
        while (offset < data.length && data[offset] != 0) offset++;
        final s = utf8.decode(data.sublist(start, offset));
        offset++; // skip null
        while (offset % 4 != 0) offset++;
        return s;
      }

      final address = readStr();
      final tags = readStr();
      final args = <Object>[];
      for (int i = 1; i < tags.length; i++) {
        switch (tags[i]) {
          case 'i':
            args.add(ByteData.sublistView(data, offset, offset + 4).getInt32(0));
            offset += 4;
          case 'f':
            args.add(ByteData.sublistView(data, offset, offset + 4).getFloat32(0));
            offset += 4;
          case 's':
            args.add(readStr());
        }
      }
      return OscMessage(address, args, tags);
    } catch (_) {
      return null;
    }
  }
}

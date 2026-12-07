import 'dart:async';
import 'package:flutter/foundation.dart';
import 'osc_driver.dart';
import 'telnet_driver.dart';

enum Protocol { ma3Osc, ma2Telnet }
enum LinkState { offline, connecting, online, alarm }

/// 全局连接与状态控制器（V1：连接管理 + 心跳 + 断线重连 + 推子发送）
class ConnectionController extends ChangeNotifier {
  final OscDriver _osc = OscDriver();
  final TelnetDriver _telnet = TelnetDriver();

  Protocol protocol = Protocol.ma3Osc;
  LinkState state = LinkState.offline;
  String host = '192.168.1.100';
  int remotePort = 8000; // MA3 OSC 目标端口
  int listenPort = 9000; // 本机监听回传
  int telnetPort = 30000;

  // 15 个推子 + 1 个 Grand Master
  final List<int> faders = List.filled(15, 0);
  final List<String> executorNames = List.generate(15, (i) => 'Exec ${i + 1}');
  int grandMaster = 100;
  int page = 1;

  // 5 个编码器旋钮（仿真 MA 硬件 Encoder）
  final List<int> encoders = List.filled(5, 0);
  void setEncoder(int index, int value) {
    if (index < 0 || index >= encoders.length) return;
    encoders[index] = value;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendEncoder(index, value);
    } else {
      _telnet.sendCommand('encoder ${index + 1} at $value');
    }
    _pushLog('Encoder ${index + 1}  →  $value', tag: 'E$index');
    notifyListeners();
  }

  // 发送日志（左上角 Command History 面板显示，最新在前）
  final List<String> commandLog = [];
  void _pushLog(String text, {String? tag}) {
    // 同类操作（如连续拖动同一推子）只更新最后一条，避免刷屏
    if (tag != null && commandLog.isNotEmpty && commandLog.first.startsWith('[$tag]')) {
      commandLog.first = '[$tag] $text';
    } else {
      commandLog.insert(0, tag != null ? '[$tag] $text' : text);
      if (commandLog.length > 30) commandLog.removeLast();
    }
  }

  Timer? _heartbeat;
  Timer? _reconnect;
  bool _reconnecting = false;

  ConnectionController() {
    _osc.onMessage = _onOscMessage;
    _telnet.onLine = _onTelnetLine;
    _telnet.onDisconnected = () => _drop('MA2 连接断开');
  }

  bool get isOnline => state == LinkState.online;

  Future<void> connect() async {
    _stopTimers();
    state = LinkState.connecting;
    notifyListeners();
    try {
      if (protocol == Protocol.ma3Osc) {
        await _osc.connect(host: host, remotePort: remotePort, listenPort: listenPort);
      } else {
        await _telnet.connect(host: host, port: telnetPort);
      }
      state = LinkState.online;
      _startHeartbeat();
    } catch (e) {
      state = LinkState.alarm;
      _scheduleReconnect();
    }
    notifyListeners();
  }

  void _startHeartbeat() {
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 5), (_) {
      if (protocol == Protocol.ma3Osc) {
        _osc.send('/ping', []);
      } else {
        _telnet.sendCommand('status');
      }
    });
  }

  void _drop(String _) {
    if (state == LinkState.offline) return;
    state = LinkState.alarm;
    _stopTimers();
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnecting) return;
    _reconnecting = true;
    _reconnect = Timer(const Duration(seconds: 3), () {
      _reconnecting = false;
      if (state != LinkState.online) connect();
    });
  }

  void _stopTimers() {
    _heartbeat?.cancel();
    _heartbeat = null;
    _reconnect?.cancel();
    _reconnect = null;
  }

  void disconnect() {
    _stopTimers();
    _osc.disconnect();
    _telnet.disconnect();
    state = LinkState.offline;
    notifyListeners();
  }

  // ---------- 业务指令 ----------
  void setFader(int index, int value) {
    if (index < 0 || index >= faders.length) return;
    faders[index] = value;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendFader(page, 201 + index, value);
    } else {
      _telnet.sendCommand('executor ${index + 1} at $value');
    }
    _pushLog('Fader ${201 + index}  →  $value', tag: 'F$index');
    notifyListeners();
  }

  void setGrandMaster(int value) {
    grandMaster = value;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendFader(page, 300, value); // GM 使用 300 号地址，可按控台配置调整
    } else {
      _telnet.sendCommand('master at $value');
    }
    _pushLog('Grand Master  →  $value', tag: 'GM');
    notifyListeners();
  }

  void triggerKey(String key) {
    if (protocol == Protocol.ma3Osc) {
      _osc.sendCommand(key);
    } else {
      _telnet.sendCommand(key);
    }
    _pushLog('CMD  $key');
  }

  void flipPage(int delta) {
    page = (page + delta).clamp(1, 8);
    _pushLog('Page  →  $page');
    notifyListeners();
  }

  // ---------- 回传 Feedback ----------
  void _onOscMessage(OscMessage msg) {
    final m = RegExp(r'^/Page(\d+)/Fader(\d+)$').firstMatch(msg.address);
    if (m != null && msg.args.isNotEmpty) {
      final idx = int.parse(m.group(2)!) - 201;
      final v = msg.args.first;
      if (idx >= 0 && idx < faders.length && v is num) {
        faders[idx] = v.round();
        notifyListeners();
      }
    }
  }

  void _onTelnetLine(String line) {
    debugPrint('MA2 <- $line');
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}

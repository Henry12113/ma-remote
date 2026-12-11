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
  int remotePort = 8000; // MA3 OSC 目标端口（官方默认 8000）
  int listenPort = 9000; // 本机监听回传
  int telnetPort = 30000; // MA2 Telnet 端口（官方）
  String telnetUser = 'administrator'; // MA2 Telnet 登录（官方默认）
  String telnetPassword = 'admin';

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
      // 官方：/Page1/Encoder201（执行器编号 201+），值 -100..100
      _osc.sendEncoder(page, 201 + index, value);
    } else {
      _telnet.sendCommand('Encoder ${201 + index} At $value');
    }
    _pushLog('Encoder ${201 + index}  →  $value', tag: 'E$index');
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
        await _telnet.connect(
          host: host,
          port: telnetPort,
          user: telnetUser,
          password: telnetPassword,
        );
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
      // 官方 MA2 语法：FaderMaster Page 1.201 At 50
      _telnet.sendCommand('FaderMaster $page.${201 + index} At $value');
    }
    _pushLog('Fader ${201 + index}  →  $value', tag: 'F$index');
    notifyListeners();
  }

  void setGrandMaster(int value) {
    grandMaster = value;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendFader(page, 300, value); // GM 使用 300 号地址，可按控台配置调整
    } else {
      _telnet.sendCommand('Master 1 At $value');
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

  /// Command Wing 命令行缓冲区（数字键盘/功能键拼接，点 Please 执行）
  String commandBuffer = '';
  void appendCommandToken(String token) {
    commandBuffer = commandBuffer.isEmpty ? token : '$commandBuffer $token';
    notifyListeners();
  }

  void backspaceCommand() {
    if (commandBuffer.isEmpty) return;
    final parts = commandBuffer.split(' ');
    parts.removeLast();
    commandBuffer = parts.join(' ');
    notifyListeners();
  }

  void clearCommand() {
    commandBuffer = '';
    notifyListeners();
  }

  /// 执行命令行缓冲（MA3 走 /cmd，MA2 走 Telnet 原样命令）
  void executeCommand({String? override}) {
    final cmd = (override ?? commandBuffer).trim();
    if (cmd.isEmpty) return;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendCommand(cmd);
    } else {
      _telnet.sendCommand(cmd);
    }
    _pushLog('CMD  $cmd');
    commandBuffer = '';
    notifyListeners();
  }

  /// 通用按键：一键发指令（Highlight/On/Group/Preset 等面板键）
  void pressKey(String label, {String? ma2}) {
    final cmd = ma2 ?? label;
    if (protocol == Protocol.ma3Osc) {
      _osc.sendCommand(cmd);
    } else {
      _telnet.sendCommand(cmd);
    }
    _pushLog('KEY  $label');
    notifyListeners();
  }

  /// X-Key（X1..X16）触发
  void pressXKey(int n) => pressKey('Xkey $n', ma2: 'Macro $n');

  // ---------- 回传 Feedback ----------
  void _onOscMessage(OscMessage msg) {
    // 格式 A（官方 Object Playback Feedback）：/13.13.1.6.X  tags=sif/sii
    //   args = [功能名, 触发类型, 0-100 数值]  -> 取最后一个数值
    //   执行器映射：X=201..215 对应 15 个推子
    if (msg.tags == 'sif' || msg.tags == 'sii') {
      final em = RegExp(r'/(\d+)$').firstMatch(msg.address);
      final v = msg.args.last;
      if (em != null && v is num) {
        final exec = int.parse(em.group(1)!);
        final idx = exec - 201;
        if (idx >= 0 && idx < faders.length) {
          faders[idx] = v.round().clamp(0, 100);
          _pushLog('FB Fader ${exec}  ←  $v', tag: 'FB$idx');
          notifyListeners();
        }
      }
      return;
    }
    // 格式 B（简化回传，虚拟控台用）：/PageN/FaderM  + int
    final m = RegExp(r'^/Page(\d+)/Fader(\d+)$').firstMatch(msg.address);
    if (m != null && msg.args.isNotEmpty) {
      final idx = int.parse(m.group(2)!) - 201;
      final v = msg.args.first;
      if (idx >= 0 && idx < faders.length && v is num) {
        faders[idx] = v.round().clamp(0, 100);
        notifyListeners();
      }
    }
  }

  void _onTelnetLine(String line) {
    debugPrint('MA2 <- $line');
    final lower = line.toLowerCase();
    if (lower.contains('please login') || lower.contains('incorrect password') || lower.contains('login failed')) {
      // 登录失败：报警并停止重连循环（凭据错误重试无意义）
      state = LinkState.alarm;
      _stopTimers();
      _lastError = 'MA2 登录失败，请检查用户名密码';
      notifyListeners();
    }
  }

  String _lastError = '';
  String get lastError => _lastError;

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}

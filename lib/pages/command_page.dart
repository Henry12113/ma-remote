import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ma_remote/core/connection_controller.dart';
import 'package:ma_remote/theme/app_theme.dart';
import 'package:ma_remote/widgets/skeu_encoder.dart';
import 'package:provider/provider.dart';

/// grandMA3 Command Wing 整屏界面（参照 Virtual Wing V171 / Command 布局）
/// 布局按参考图纵向分层：旋钮区 → 中空圆钮排 → X键区 → 键盘区，层间留白，按钮放大。
class CommandPage extends StatefulWidget {
  const CommandPage({super.key});

  @override
  State<CommandPage> createState() => _CommandPageState();
}

class _CommandPageState extends State<CommandPage> {
  final TextEditingController _cmdCtrl = TextEditingController();
  int _activeTab = 4;
  String _zoomLabel = '75 %';

  static const List<String> _tabs = [
    'FULL WING', 'Encoder 1', 'Encoder 2', 'FADERS', 'Command Keys',
    'Web Remote', 'Web Remote 2', 'Layout', 'Fixture', 'Settings',
  ];
  static const List<String> _attrs = [
    'Sync', 'Dimmer', 'Position', 'Gobo', 'Color', 'Beam', 'Focus',
    'Control', 'Shapers', 'SFX', 'Selection', 'Phaser', 'Matrix', 'Prog Time', 'Exec Time',
  ];
  static const List<String> _subAttrs = [
    'Single Step', 'Pages', 'Link Values', 'Values and Timings', 'Phaser Overall',
    'Phaser Steps', 'Absolute', 'Relative', 'Fade', 'Delay',
  ];

  void _append(String token) {
    _cmdCtrl.text = _cmdCtrl.text.isEmpty ? token : '${_cmdCtrl.text} $token';
    _cmdCtrl.selection = TextSelection.fromPosition(TextPosition(offset: _cmdCtrl.text.length));
  }

  void _execute(ConnectionController c) {
    final text = _cmdCtrl.text.trim();
    if (text.isEmpty) return;
    c.executeCommand(override: text);
    _cmdCtrl.clear();
  }

  void _onTabTap(int i) {
    setState(() => _activeTab = i);
    if (i == 9) {
      Navigator.pushNamed(context, '/settings');
    } else if (i != 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${_tabs[i]} 将在后续版本开放'), duration: const Duration(seconds: 1)),
      );
      setState(() => _activeTab = 4);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ConnectionController>();
    final enabled = c.isOnline;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topTabs(),
            _connectBar(c),
            _attrBar(_attrs, c),
            _attrBar(_subAttrs, c),
            const SizedBox(height: 4),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: MediaQuery.of(context).size.width * 0.27, child: _displayPanel(c)),
                  const VerticalDivider(width: 1, color: Colors.white12),
                  Expanded(child: _consoleZone(c, enabled)),
                ],
              ),
            ),
            _commandBar(c),
          ],
        ),
      ),
    );
  }

  // ---------- 顶部 ----------
  Widget _topTabs() {
    return SizedBox(
      height: 40,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AppTheme.metalLo,
          border: Border(bottom: BorderSide(color: Colors.white12)),
        ),
        child: Row(
          children: [
            Expanded(
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _tabs.length,
                itemBuilder: (_, i) {
                  final sel = i == _activeTab;
                  return GestureDetector(
                    onTap: () => _onTabTap(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: sel ? AppTheme.accent.withOpacity(0.22) : Colors.transparent,
                        border: Border(bottom: BorderSide(color: sel ? AppTheme.accent : Colors.transparent, width: 2)),
                      ),
                      child: Text(
                        _tabs[i],
                        style: TextStyle(fontSize: 12, color: sel ? AppTheme.accent : AppTheme.textDim),
                      ),
                    ),
                  );
                },
              ),
            ),
            _miniBtn('Backup', () => context.read<ConnectionController>().pressKey('Backup')),
          ],
        ),
      ),
    );
  }

  Widget _connectBar(ConnectionController c) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: const BoxDecoration(color: AppTheme.panel, border: Border(bottom: BorderSide(color: Colors.white10))),
      child: Row(
        children: [
          SizedBox(
            width: 124,
            child: TextField(
              controller: TextEditingController(text: c.host),
              onSubmitted: (v) => c.host = v.trim(),
              style: const TextStyle(fontSize: 12, color: AppTheme.text),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                border: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
              ),
            ),
          ),
          const SizedBox(width: 7),
          SizedBox(height: 30, child: _miniBtn('Connect', () => c.connect(), color: AppTheme.ok)),
          const SizedBox(width: 10),
          ...['1:1', '50 %', '75 %', 'Fit', '200 %'].map((z) => Padding(
                padding: const EdgeInsets.only(right: 4),
                child: SizedBox(height: 28, child: _miniBtn(z, () {
                  setState(() => _zoomLabel = z);
                }, color: _zoomLabel == z ? AppTheme.accent : AppTheme.textDim)),
              )),
          SizedBox(height: 28, child: _miniBtn('Capture', () => c.pressKey('Capture'))),
          const SizedBox(width: 4),
          SizedBox(height: 28, child: _miniBtn('Full Screen', () => SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky))),
          const Spacer(),
          Text(
            c.isOnline ? '已连接 ${c.host}' : 'Enter the grandMA3 station IP address',
            style: TextStyle(fontSize: 11, color: c.isOnline ? AppTheme.ok : AppTheme.textDim),
          ),
        ],
      ),
    );
  }

  Widget _attrBar(List<String> items, ConnectionController c) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(color: Color(0xFF12151A), border: Border(bottom: BorderSide(color: Colors.white10))),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: SizedBox(height: 24, child: _miniBtn(items[i], () => c.pressKey(items[i]), color: AppTheme.textDim)),
        ),
      ),
    );
  }

  // ---------- 左侧显示区：大黑屏 + 2 个推子 ----------
  Widget _displayPanel(ConnectionController c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 6, 3, 6),
      decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white12)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
                  child: Row(
                    children: [
                      const Text('WEB REMOTE', style: TextStyle(fontSize: 11, color: AppTheme.textDim, letterSpacing: 1)),
                      const Spacer(),
                      Text(c.isOnline ? 'ONLINE' : 'OFFLINE', style: TextStyle(fontSize: 11, color: c.isOnline ? AppTheme.ok : AppTheme.danger)),
                    ],
                  ),
                ),
                Expanded(
                  child: Container(
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.grid_view, size: 44, color: Colors.white12),
                        const SizedBox(height: 8),
                        const Text('Screen 1 · Live View', style: TextStyle(fontSize: 12, color: Colors.white24)),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white12))),
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('COMMAND HISTORY', style: TextStyle(fontSize: 10, color: AppTheme.textDim, letterSpacing: 1)),
                        const SizedBox(height: 5),
                        ...c.commandLog.take(6).map((l) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text(l, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 10, color: AppTheme.ok, fontFamily: 'monospace')),
                            )),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    alignment: Alignment.center,
                    child: const Text('Screen 2 · Blinder', style: TextStyle(fontSize: 12, color: Colors.white24)),
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, color: Colors.white12),
          SizedBox(
            width: 78,
            child: Column(
              children: [
                Expanded(child: _miniFader(c, -1)), // GM
                Expanded(child: _miniFader(c, 0)),  // F1
                SizedBox(
                  height: 78,
                  child: Column(children: [
                    Expanded(child: _miniKey('Pause', () => c.pressKey('Pause'))),
                    Expanded(child: _miniKey('Go-', () => c.pressKey('Go-'))),
                    Expanded(child: _miniKey('Go+', () => c.pressKey('Go+'))),
                  ]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniFader(ConnectionController c, int index) {
    final isGm = index < 0;
    return LayoutBuilder(
      builder: (context, cons) {
        final h = cons.maxHeight - 18;
        final v = isGm ? c.grandMaster : c.faders[index];
        return SizedBox(
          height: cons.maxHeight,
          child: Column(
            children: [
              Text(isGm ? 'GM' : 'F${index + 1}', style: const TextStyle(fontSize: 10, color: AppTheme.textDim)),
              GestureDetector(
                onVerticalDragUpdate: (d) {
                  final delta = -d.delta.dy / h * 100;
                  if (isGm) {
                    c.setGrandMaster((c.grandMaster + delta).round().clamp(0, 100).toInt());
                  } else {
                    c.setFader(index, (c.faders[index] + delta).round().clamp(0, 100).toInt());
                  }
                },
                child: Container(
                  width: 54,
                  height: h,
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(color: const Color(0xFF101216), borderRadius: BorderRadius.circular(5)),
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Container(
                        width: 6,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          color: (isGm ? AppTheme.accentWarn : AppTheme.encoderColors[index % 5]).withOpacity(0.55),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Positioned(
                        top: (h - 14) * (1 - v / 100),
                        child: Container(
                          width: 32,
                          height: 14,
                          decoration: BoxDecoration(
                            gradient: AppTheme.metal,
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: Colors.white54),
                          ),
                          child: Center(child: Text('$v', style: const TextStyle(fontSize: 8, color: AppTheme.text))),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ---------- 右侧控制台：纵向分层 ----------
  Widget _consoleZone(ConnectionController c, bool enabled) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(flex: 27, child: _encoderZone(c, enabled)),
        const SizedBox(height: 5),
        Flexible(flex: 10, child: _roundZone(c)),
        const SizedBox(height: 5),
        Flexible(flex: 19, child: _xkeyZone(c)),
        const SizedBox(height: 5),
        Flexible(flex: 44, child: _keyboardZone(c)),
      ],
    );
  }

  Widget _encoderZone(ConnectionController c, bool enabled) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 6, 8, 0),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Column(
              children: [
                Expanded(child: Row(children: [
                  _miniKey('Prev', () => c.pressKey('Prev')), _miniKey('Next', () => c.pressKey('Next')),
                ])),
                Expanded(child: Row(children: [
                  _miniKey('Set', () => c.pressKey('Set')), _miniKey('Up', () => c.pressKey('Up')),
                ])),
                Expanded(child: Row(children: [
                  _miniKey('Selfix', () => c.pressKey('Selfix')), _miniKey('Down', () => c.pressKey('Down')),
                ])),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, cons) {
                // 旋钮按可用宽度自适应，避免窄屏溢出；参考图为大尺寸圆圈
                final size = (cons.maxWidth / 5 - 14).clamp(66.0, 108.0).toDouble();
                return Stack(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(5, (i) => SkeuEncoder(
                            label: 'ENC ${i + 1}',
                            value: c.encoders[i],
                            accent: AppTheme.encoderColors[i],
                            enabled: enabled,
                            size: size,
                            onChanged: (v) => c.setEncoder(i, v),
                          )),
                    ),
                    const Positioned(
                      right: 2,
                      top: 0,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('Screen Y', style: TextStyle(fontSize: 9, color: AppTheme.textDim)),
                          Text('Screen X', style: TextStyle(fontSize: 9, color: AppTheme.textDim)),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 参考图旋钮下方的一排中空圆钮
  Widget _roundZone(ConnectionController c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 0, 8, 0),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
      decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(6, (i) => _roundKey('${i + 1}', () => c.pressKey('${i + 1}'))),
      ),
    );
  }

  Widget _roundKey(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppTheme.metal,
          border: Border.all(color: AppTheme.accentWarn.withOpacity(0.55), width: 1.2),
          boxShadow: const [BoxShadow(color: Colors.black54, offset: Offset(1, 2), blurRadius: 4)],
        ),
        child: Text(label, style: const TextStyle(fontSize: 10, color: AppTheme.textDim)),
      ),
    );
  }

  Widget _xkeyZone(ConnectionController c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 0, 8, 0),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Column(
        children: [
          Expanded(child: Row(children: [
            _miniKey('X1\nCLONE', () => c.pressXKey(1)),
            _miniKey('X2', () => c.pressXKey(2)),
            _miniKey('X3\nGRID', () => c.pressXKey(3)),
            _miniKey('X4\nLAYOUT', () => c.pressXKey(4)),
            _miniKey('X5\nSTEP', () => c.pressXKey(5)),
            _miniKey('X6\nVIEW', () => c.pressXKey(6)),
            _miniKey('X7\nDISM', () => c.pressXKey(7)),
            _miniKey('X8\nDMX', () => c.pressXKey(8)),
            _miniKey('Xkeys', () => c.pressKey('Xkeys')),
            _miniKey('Menu', () => c.pressKey('Menu')),
          ])),
          Expanded(child: Row(children: [
            _miniKey('X9', () => c.pressXKey(9)),
            _miniKey('X10', () => c.pressXKey(10)),
            _miniKey('X11', () => c.pressXKey(11)),
            _miniKey('X12', () => c.pressXKey(12)),
            _miniKey('X13\nPHASER', () => c.pressXKey(13)),
            _miniKey('X14\nMACRO', () => c.pressXKey(14)),
            _miniKey('X15\nPAGE', () => c.pressXKey(15)),
            _miniKey('X16\nEXEC', () => c.pressXKey(16)),
            _miniKey('List', () => c.pressKey('List')),
          ])),
          Expanded(child: Row(children: [
            _miniKey('Phase Fix', () => c.pressKey('Phase Fix')),
            _miniKey('Go- Temp', () => c.pressKey('Go- Temp')),
            _miniKey('Go+ Temp', () => c.pressKey('Go+ Temp')),
            _miniKey('MA', () => c.pressKey('MA')),
            _miniKey('Learn Ref!', () => c.pressKey('Learn')),
            _miniKey('<<<', () => c.pressKey('<<<')),
            _miniKey('>>>', () => c.pressKey('>>>')),
          ])),
        ],
      ),
    );
  }

  Widget _keyboardZone(ConnectionController c) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 0, 8, 6),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: AppTheme.panel, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(flex: 2, child: _functionGrid(c)),
          const SizedBox(width: 5),
          Flexible(flex: 3, child: _uKeyGroup(c)),
          const SizedBox(width: 5),
          Flexible(flex: 3, child: _numPad(c)),
          const SizedBox(width: 5),
          SizedBox(
            width: 48,
            child: Column(children: [
              Expanded(child: _miniKey('Ops', () => c.pressKey('Menu'))),
              Expanded(child: _miniKey('Esc', () => c.clearCommand())),
              Expanded(child: _miniKey('Clear', () => c.clearCommand())),
              Expanded(child: _miniKey('Full', () => c.pressKey('Full'), color: AppTheme.accentWarn)),
            ]),
          ),
        ],
      ),
    );
  }

  static const List<List<String>> _funcMatrix = [
    ['Highlight', 'On', 'Off'],
    ['Solo', 'Move', 'Copy'],
    ['Freeze', 'Delete', 'Align'],
    ['Prev', 'Stomp', 'Help'],
    ['Blind', 'Select', 'Goto'],
  ];

  Widget _functionGrid(ConnectionController c) {
    return Column(
      children: _funcMatrix.map((row) => Expanded(
            child: Row(children: row.map((k) => _miniKey(k, () => c.pressKey(k))).toList()),
          )).toList(),
    );
  }

  Widget _uKeyGroup(ConnectionController c) {
    return Column(
      children: [
        Expanded(child: Row(children: [
          _miniKey('U1', () => c.pressKey('U1')), _miniKey('Fixture', () => c.pressKey('Fixture')),
          _miniKey('Channel', () => c.pressKey('Channel')), _miniKey('Group', () => c.pressKey('Group')),
        ])),
        Expanded(child: Row(children: [
          _miniKey('U2', () => c.pressKey('U2')), _miniKey('Preset', () => c.pressKey('Preset')),
          _miniKey('Sequ', () => c.pressKey('Sequence')), _miniKey('Cue', () => c.pressKey('Cue')),
        ])),
        Expanded(child: Row(children: [
          _miniKey('Page+', () => c.pressKey('Page+')), _miniKey('Edit', () => c.pressKey('Edit')),
          _miniKey('Assign', () => c.pressKey('Assign')), _miniKey('Time', () => c.pressKey('Time')),
        ])),
        Expanded(child: Row(children: [
          _miniKey('Page-', () => c.pressKey('Page-')), _miniKey('Update', () => c.pressKey('Update')),
          _miniKey('Blind', () => c.pressKey('Blind')), _miniKey('Store', () => c.pressKey('Store')),
        ])),
      ],
    );
  }

  Widget _numPad(ConnectionController c) {
    return Column(
      children: [
        Expanded(child: Row(children: [
          _numKey('7', c), _numKey('8', c), _numKey('9', c), _miniKey('+', () => _append('+')),
        ])),
        Expanded(child: Row(children: [
          _numKey('4', c), _numKey('5', c), _numKey('6', c), _miniKey('Thru', () => _append('Thru')),
        ])),
        Expanded(child: Row(children: [
          _numKey('1', c), _numKey('2', c), _numKey('3', c), _miniKey('-', () => _append('-')),
        ])),
        Expanded(child: Row(children: [
          _numKey('0', c), _numKey('.', c), _miniKey('If', () => _append('If')), _miniKey('At', () => _append('At')),
        ])),
        Expanded(child: Row(children: [
          _miniKey('MA', () => _append('MA')), _miniKey('/', () => _append('/')),
          _miniKey('Please', () => _execute(c), color: AppTheme.ok),
        ])),
      ],
    );
  }

  Widget _numKey(String s, ConnectionController c) => _miniKey(s, () => _append(s), color: AppTheme.text);

  // ---------- 底部命令行 ----------
  Widget _commandBar(ConnectionController c) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: const BoxDecoration(color: AppTheme.panel, border: Border(top: BorderSide(color: Colors.white12))),
      child: Row(
        children: [
          SizedBox(height: 32, child: _miniBtn('At', () => _append('At'), color: AppTheme.accent)),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _cmdCtrl,
              style: const TextStyle(fontSize: 14, color: AppTheme.ok, fontFamily: 'monospace'),
              decoration: const InputDecoration(
                hintText: '输入 MA 命令，例如  Go+ Exec 201',
                hintStyle: TextStyle(color: Colors.white24, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
              ),
              onSubmitted: (_) => _execute(c),
            ),
          ),
          SizedBox(height: 32, child: _miniBtn('Please', () => _execute(c), color: AppTheme.ok)),
          const SizedBox(width: 10),
          const Text('Virtual Wing · Command', style: TextStyle(fontSize: 11, color: AppTheme.textDim)),
        ],
      ),
    );
  }

  // ---------- 通用小按钮 ----------
  Widget _miniBtn(String label, VoidCallback onTap, {Color color = AppTheme.textDim}) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: AppTheme.metal,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: color.withOpacity(0.4), width: 0.8),
        ),
        child: Text(label, style: TextStyle(fontSize: 11, color: color), textAlign: TextAlign.center),
      ),
    );
  }

  Widget _miniKey(String label, VoidCallback onTap, {Color color = AppTheme.text}) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          margin: const EdgeInsets.all(2.2),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: AppTheme.metal,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: color.withOpacity(0.3), width: 0.8),
            boxShadow: const [BoxShadow(color: Colors.black45, offset: Offset(1, 2), blurRadius: 3)],
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: label.contains('\n') || label.length > 6 ? 9 : 11, color: color, height: 1.05),
          ),
        ),
      ),
    );
  }
}

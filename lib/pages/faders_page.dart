import 'package:flutter/material.dart';
import 'package:ma_remote/core/connection_controller.dart';
import 'package:ma_remote/theme/app_theme.dart';
import 'package:ma_remote/widgets/skeu_button.dart';
import 'package:ma_remote/widgets/skeu_fader.dart';
import 'package:provider/provider.dart';

/// Faders 页：15 个推子 + 右侧 Grand Master + 底部三键 + 翻页 + 断线报警
class FadersPage extends StatefulWidget {
  const FadersPage({super.key});

  @override
  State<FadersPage> createState() => _FadersPageState();
}

class _FadersPageState extends State<FadersPage> with SingleTickerProviderStateMixin {
  late final AnimationController _alarm = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _alarm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ConnectionController>();
    final alarm = c.state != LinkState.online;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.panel,
        title: const Text('FADERS', style: TextStyle(letterSpacing: 3, fontSize: 16)),
        actions: [
          // 状态指示灯（断线闪烁报警）
          AnimatedBuilder(
            animation: _alarm,
            builder: (_, __) => Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: alarm
                          ? AppTheme.danger.withOpacity(_alarm.value)
                          : AppTheme.ok,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    alarm ? '离线' : '在线 · Page ${c.page}',
                    style: TextStyle(color: alarm ? AppTheme.danger : AppTheme.ok, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 翻页条
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  SizedBox(
                    width: 70,
                    child: SkeuButton(label: '◀ PAGE', color: AppTheme.accentWarn, enabled: c.page > 1, onTap: () => c.flipPage(-1)),
                  ),
                  Expanded(
                    child: Center(
                      child: Text('Page ${c.page} / 8', style: const TextStyle(color: AppTheme.textDim, fontSize: 13)),
                    ),
                  ),
                  SizedBox(
                    width: 70,
                    child: SkeuButton(label: 'PAGE ▶', color: AppTheme.accentWarn, enabled: c.page < 8, onTap: () => c.flipPage(1)),
                  ),
                ],
              ),
            ),
            // 主体：15 推子 + GM
            Expanded(
              child: LayoutBuilder(builder: (context, constraints) {
                final gmWidth = (constraints.maxWidth * 0.08).clamp(70.0, 130.0);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Row(
                        children: List.generate(15, (i) => Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: _FaderColumn(index: i, enabled: !alarm),
                          ),
                        )),
                      ),
                    ),
                    // Grand Master 常驻
                    Container(
                      width: gmWidth,
                      margin: const EdgeInsets.only(left: 6),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppTheme.panel,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.accentWarn.withOpacity(0.5)),
                      ),
                      child: SkeuFader(
                        label: 'GRAND MASTER',
                        value: c.grandMaster,
                        accent: AppTheme.accentWarn,
                        enabled: !alarm,
                        onChanged: c.setGrandMaster,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// 单个推子列：推子 + 底部 Go-/Go+/Pause 三键
class _FaderColumn extends StatelessWidget {
  final int index;
  final bool enabled;
  const _FaderColumn({required this.index, required this.enabled});

  @override
  Widget build(BuildContext context) {
    final c = context.read<ConnectionController>();
    return Column(
      children: [
        Expanded(
          child: SkeuFader(
            label: c.executorNames[index],
            value: c.faders[index],
            accent: index.isEven ? AppTheme.accent : AppTheme.accentWarn,
            enabled: enabled,
            onChanged: (v) => c.setFader(index, v),
          ),
        ),
        const SizedBox(height: 4),
        SkeuButton(
          label: 'GO−',
          enabled: enabled,
          color: AppTheme.accentWarn,
          onTap: () => c.triggerKey('Go- Exec ${index + 201}'),
        ),
        const SizedBox(height: 3),
        SkeuButton(
          label: 'GO+',
          enabled: enabled,
          color: AppTheme.ok,
          onTap: () => c.triggerKey('Go+ Exec ${index + 201}'),
        ),
        const SizedBox(height: 3),
        SkeuButton(
          label: 'PAUSE',
          enabled: enabled,
          color: AppTheme.textDim,
          onTap: () => c.triggerKey('Pause Exec ${index + 201}'),
        ),
      ],
    );
  }
}

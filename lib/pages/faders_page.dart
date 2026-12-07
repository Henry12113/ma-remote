import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:ma_remote/core/connection_controller.dart';
import 'package:ma_remote/theme/app_theme.dart';
import 'package:ma_remote/widgets/skeu_button.dart';
import 'package:ma_remote/widgets/skeu_encoder.dart';
import 'package:ma_remote/widgets/skeu_fader.dart';
import 'package:provider/provider.dart';

/// Faders 页：顶部 5 发光旋钮 + 15 彩色推子 + GM + 开机波浪动画 + 断线报警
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

  // 开机波浪动画：进入页面播放一次
  late final AnimationController _boot = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    _boot.forward();
  }

  @override
  void dispose() {
    _alarm.dispose();
    _boot.dispose();
    super.dispose();
  }

  /// 波浪脉冲：value 落在 [start,end] 时返回 0→1→0 的闪亮度
  static double _pulse(double value, double start, double end) {
    if (value <= start || value >= end) return 0;
    final t = (value - start) / (end - start);
    return math.sin(t * math.pi);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<ConnectionController>();
    final alarm = c.state != LinkState.online;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppTheme.panel,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.tune, size: 16, color: AppTheme.accent),
            SizedBox(width: 10),
            Text('MA REMOTE', style: TextStyle(letterSpacing: 4, fontSize: 15, fontWeight: FontWeight.w700)),
          ],
        ),
        actions: [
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
                      color: alarm ? AppTheme.danger.withOpacity(_alarm.value) : AppTheme.ok,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: alarm ? AppTheme.danger : AppTheme.ok, blurRadius: 8)],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    alarm ? 'OFFLINE' : 'ONLINE · PAGE ${c.page}',
                    style: TextStyle(color: alarm ? AppTheme.danger : AppTheme.ok, fontSize: 12, letterSpacing: 1),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Container(
          // 科技感底色：顶部微光的深色渐变
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF141922), AppTheme.bg],
            ),
          ),
          child: Column(
            children: [
              // 顶部：左上日志面板 + 右侧 5 个彩色发光编码旋钮
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 左上角：发送日志列表（Command History）
                    SizedBox(width: 220, child: _CommandHistory(log: c.commandLog)),
                    const SizedBox(width: 10),
                    // 5 个发光编码旋钮
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: AppTheme.panel.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: List.generate(5, (i) => AnimatedBuilder(
                            animation: _boot,
                            builder: (_, __) {
                              final g = _pulse(_boot.value, i * 0.06, i * 0.06 + 0.35);
                              return Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: g > 0
                                      ? [BoxShadow(color: AppTheme.encoderColors[i].withOpacity(g), blurRadius: 26, spreadRadius: 4)]
                                      : null,
                                ),
                                child: SkeuEncoder(
                                  label: 'ENC ${i + 1}',
                                  value: c.encoders[i],
                                  accent: AppTheme.encoderColors[i],
                                  enabled: !alarm,
                                  size: 88,
                                  onChanged: (v) => c.setEncoder(i, v),
                                ),
                              );
                            },
                          )),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // 翻页条
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 78,
                      child: SkeuButton(label: '◀ PAGE', color: AppTheme.accentWarn, enabled: c.page > 1, onTap: () => c.flipPage(-1)),
                    ),
                    Expanded(
                      child: Center(
                        child: Text('PAGE ${c.page} / 8', style: const TextStyle(color: AppTheme.textDim, fontSize: 13, letterSpacing: 2)),
                      ),
                    ),
                    SizedBox(
                      width: 78,
                      child: SkeuButton(label: 'PAGE ▶', color: AppTheme.accentWarn, enabled: c.page < 8, onTap: () => c.flipPage(1)),
                    ),
                  ],
                ),
              ),
              // 主体：15 彩色推子 + GM（波浪动画覆盖）
              Expanded(
                child: AnimatedBuilder(
                  animation: _boot,
                  builder: (context, _) {
                    return LayoutBuilder(builder: (context, constraints) {
                      final gmWidth = (constraints.maxWidth * 0.08).clamp(70.0, 130.0);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Row(
                              children: List.generate(15, (i) {
                                final g = _pulse(_boot.value, 0.05 + i * 0.045, 0.05 + i * 0.045 + 0.32);
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                    child: _FaderColumn(index: i, enabled: !alarm, glow: g),
                                  ),
                                );
                              }),
                            ),
                          ),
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
                    });
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 左上角发送日志面板（Command History）：最新在上，青绿色终端风格
class _CommandHistory extends StatelessWidget {
  final List<String> log;
  const _CommandHistory({required this.log});

  @override
  Widget build(BuildContext context) {
    final lines = log.isEmpty ? const <String>[] : log.take(6).toList();
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.45),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.accent.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.terminal, size: 12, color: AppTheme.accent),
              const SizedBox(width: 6),
              const Text(
                'COMMAND HISTORY',
                style: TextStyle(fontSize: 10, color: AppTheme.textDim, letterSpacing: 1.5),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (lines.isEmpty)
            const Text('等待操作…', style: TextStyle(fontSize: 11, color: Colors.white30)),
          ...lines.map((line) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Text(
                  '› $line',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: AppTheme.ok, fontFamily: 'monospace'),
                ),
              )),
        ],
      ),
    );
  }
}

/// 单个推子列：彩色推子 + 底部 Go-/Go+/Pause 三键，glow 为开机波浪高亮
class _FaderColumn extends StatelessWidget {
  final int index;
  final bool enabled;
  final double glow;
  const _FaderColumn({required this.index, required this.enabled, this.glow = 0});

  @override
  Widget build(BuildContext context) {
    final c = context.read<ConnectionController>();
    final accent = AppTheme.encoderColors[index % AppTheme.encoderColors.length];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: accent.withOpacity(glow * 0.18),
        boxShadow: glow > 0 ? [BoxShadow(color: accent.withOpacity(glow * 0.5), blurRadius: 20)] : null,
      ),
      child: Column(
        children: [
          Expanded(
            child: SkeuFader(
              label: c.executorNames[index],
              value: c.faders[index],
              accent: accent,
              enabled: enabled,
              onChanged: (v) => c.setFader(index, v),
            ),
          ),
          const SizedBox(height: 4),
          SkeuButton(label: 'GO−', enabled: enabled, color: accent, onTap: () => c.triggerKey('Go- Exec ${index + 201}')),
          const SizedBox(height: 3),
          SkeuButton(label: 'GO+', enabled: enabled, color: AppTheme.ok, onTap: () => c.triggerKey('Go+ Exec ${index + 201}')),
          const SizedBox(height: 3),
          SkeuButton(label: 'PAUSE', enabled: enabled, color: AppTheme.textDim, onTap: () => c.triggerKey('Pause Exec ${index + 201}')),
        ],
      ),
    );
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ma_remote/theme/app_theme.dart';

/// 拟物发光编码旋钮（仿真 grandMA 硬件 Encoder）
/// - 手指在圆盘上画圈：顺时针加值、逆时针减值
/// - 顶部指示点跟随数值旋转（270° 行程，有实体限位感）
/// - 彩色光晕 + 金属拉丝质感，Haptic 反馈
class SkeuEncoder extends StatefulWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final Color accent;
  final bool enabled;
  final double size;

  const SkeuEncoder({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.accent = AppTheme.accent,
    this.enabled = true,
    this.size = 96,
  });

  @override
  State<SkeuEncoder> createState() => _SkeuEncoderState();
}

class _SkeuEncoderState extends State<SkeuEncoder> {
  double? _lastAngle; // 上一次触点相对圆心的角度
  int _acc = 0; // 累积的微小角度变化，凑够一格再更新

  static const double _sweep = 270.0; // 有效行程角度

  /// 计算触点相对圆心角度（弧度，0 在右、顺时针为正）
  double _angleOf(Offset global, RenderBox box) {
    final local = box.globalToLocal(global);
    final center = Offset(box.size.width / 2, box.size.height / 2);
    return math.atan2(local.dy - center.dy, local.dx - center.dx);
  }

  void _onPanStart(DragStartDetails d) {
    if (!widget.enabled) return;
    final box = context.findRenderObject() as RenderBox;
    _lastAngle = _angleOf(d.globalPosition, box);
    _acc = 0;
    HapticFeedback.mediumImpact();
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (!widget.enabled) return;
    final box = context.findRenderObject() as RenderBox;
    final angle = _angleOf(d.globalPosition, box);
    if (_lastAngle == null) {
      _lastAngle = angle;
      return;
    }
    var delta = angle - _lastAngle!;
    // 处理跨 ±π 边界的跳变
    if (delta > math.pi) delta -= 2 * math.pi;
    if (delta < -math.pi) delta += 2 * math.pi;
    _lastAngle = angle;

    // 屏幕坐标 y 向下，delta>0 即顺时针 -> 加值
    final degrees = delta * 180 / math.pi;
    _acc += degrees.round();
    // 每 9° 走一格（270° 全行程 ≈ 30 格）
    if (_acc.abs() >= 9) {
      final steps = _acc ~/ 9;
      _acc -= steps * 9;
      final next = (widget.value + steps).clamp(0, 100);
      if (next != widget.value) {
        HapticFeedback.selectionClick();
        widget.onChanged(next);
      }
    }
  }

  void _onPanEnd(_) {
    _lastAngle = null;
    _acc = 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    // 指示点旋转角：-135° 起点，到 +135°（共 270°）
    final indicatorAngle = (-135 + widget.value / 100 * _sweep) * math.pi / 180;
    final glow = widget.enabled ? widget.accent : AppTheme.metalHi;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          child: SizedBox(
            width: s,
            height: s,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 外圈光晕
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: glow.withOpacity(0.45), blurRadius: 18, spreadRadius: 2),
                    ],
                  ),
                ),
                // 金属底盘
                Container(
                  width: s * 0.92,
                  height: s * 0.92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppTheme.metalHi, AppTheme.metalLo],
                    ),
                    boxShadow: const [
                      BoxShadow(color: Colors.black87, offset: Offset(3, 5), blurRadius: 9),
                    ],
                  ),
                ),
                // 彩色发光环（转到的部分高亮）
                SizedBox(
                  width: s * 0.92,
                  height: s * 0.92,
                  child: CustomPaint(painter: _EncoderRingPainter(accent: glow, value: widget.value)),
                ),
                // 旋钮帽（带指示点，随数值旋转）
                Transform.rotate(
                  angle: indicatorAngle,
                  child: Container(
                    width: s * 0.62,
                    height: s * 0.62,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF313743), Color(0xFF181B21)],
                      ),
                      border: Border.all(color: glow.withOpacity(0.6), width: 1.5),
                      boxShadow: const [
                        BoxShadow(color: Colors.black54, offset: Offset(2, 3), blurRadius: 5),
                      ],
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        margin: const EdgeInsets.only(top: 5),
                        width: 4,
                        height: 12,
                        decoration: BoxDecoration(
                          color: glow,
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [BoxShadow(color: glow, blurRadius: 6)],
                        ),
                      ),
                    ),
                  ),
                ),
                // 中心数值
                IgnorePointer(
                  child: Text(
                    '${widget.value}',
                    style: TextStyle(
                      fontSize: s * 0.17,
                      color: AppTheme.text,
                      fontWeight: FontWeight.w700,
                      shadows: [Shadow(color: glow.withOpacity(0.5), blurRadius: 8)],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          widget.label,
          style: const TextStyle(fontSize: 10, color: AppTheme.textDim, letterSpacing: 1),
        ),
      ],
    );
  }
}

/// 绘制发光刻度环：底环 + 已转过的亮弧 + 刻度点
class _EncoderRingPainter extends CustomPainter {
  final Color accent;
  final int value;

  _EncoderRingPainter({required this.accent, required this.value});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    final rect = Rect.fromCircle(center: center, radius: r);
    const start = -135.0;
    const sweep = 270.0;

    // 底环
    canvas.drawArc(
      rect,
      start * math.pi / 180,
      sweep * math.pi / 180,
      false,
      Paint()
        ..color = Colors.white12
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    // 已转亮弧
    if (value > 0) {
      canvas.drawArc(
        rect,
        start * math.pi / 180,
        (value / 100 * sweep) * math.pi / 180,
        false,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    // 刻度点（每 30° 一个）
    for (int i = 0; i <= 9; i++) {
      final a = (start + sweep * i / 9) * math.pi / 180;
      final p1 = center + Offset(math.cos(a), math.sin(a)) * (r + 4);
      final p2 = center + Offset(math.cos(a), math.sin(a)) * (r + 8);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = i / 9 <= value / 100 ? accent.withOpacity(0.9) : Colors.white24
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EncoderRingPainter old) =>
      old.value != value || old.accent != accent;
}

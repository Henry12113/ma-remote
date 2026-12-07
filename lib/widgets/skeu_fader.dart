import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ma_remote/theme/app_theme.dart';

/// 拟物化垂直推子
/// 防误触：只有按在"推子帽"上才响应拖动，点轨道不生效
class SkeuFader extends StatefulWidget {
  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final Color accent;
  final bool enabled;

  const SkeuFader({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.accent = AppTheme.accent,
    this.enabled = true,
  });

  @override
  State<SkeuFader> createState() => _SkeuFaderState();
}

class _SkeuFaderState extends State<SkeuFader> {
  final GlobalKey _trackKey = GlobalKey();
  bool _dragging = false;

  void _updateFromGlobal(Offset global) {
    final box = _trackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(global);
    final h = box.size.height;
    final v = ((1 - local.dy / h) * 100).round().clamp(0, 100);
    if (v != widget.value) {
      HapticFeedback.selectionClick();
      widget.onChanged(v);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value.clamp(0, 100).toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 执行器名称条
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            color: AppTheme.panel,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: AppTheme.metalHi),
          ),
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: AppTheme.text),
          ),
        ),
        const SizedBox(height: 6),
        // 轨道 + 推子帽
        Expanded(
          child: LayoutBuilder(builder: (context, constraints) {
            final trackH = constraints.maxHeight;
            const thumbH = 34.0;
            final top = (1 - v / 100) * (trackH - thumbH);
            return Stack(
              key: _trackKey,
              alignment: Alignment.topCenter,
              children: [
                // 凹槽
                Container(
                  width: 12,
                  height: trackH,
                  decoration: BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [
                      BoxShadow(color: Colors.black87, offset: Offset(2, 3), blurRadius: 6, inset: true),
                    ],
                  ),
                ),
                // 已推起的部分
                Positioned(
                  bottom: 0,
                  child: Container(
                    width: 12,
                    height: trackH * (v / 100),
                    decoration: BoxDecoration(
                      color: widget.accent.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
                // 刻度
                Positioned.fill(
                  child: IgnorePointer(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(
                        6,
                        (i) => Container(width: 22, height: 1, color: Colors.white12),
                      ),
                    ),
                  ),
                ),
                // 推子帽（唯一可拖动区域）
                Positioned(
                  top: top,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanStart: widget.enabled
                        ? (d) {
                            setState(() => _dragging = true);
                            HapticFeedback.mediumImpact();
                            _updateFromGlobal(d.globalPosition);
                          }
                        : null,
                    onPanUpdate: widget.enabled
                        ? (d) => _updateFromGlobal(d.globalPosition)
                        : null,
                    onPanEnd: widget.enabled
                        ? (_) => setState(() => _dragging = false)
                        : null,
                    child: Container(
                      width: 46,
                      height: thumbH,
                      decoration: BoxDecoration(
                        gradient: AppTheme.metal,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: _dragging ? widget.accent : Colors.white24,
                          width: _dragging ? 2 : 1,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Colors.black54, offset: Offset(2, 4), blurRadius: 6),
                        ],
                      ),
                      child: Center(
                        child: Container(width: 26, height: 3, color: widget.accent),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
        const SizedBox(height: 4),
        Text(
          '${widget.value}',
          style: const TextStyle(fontSize: 11, color: AppTheme.textDim),
        ),
      ],
    );
  }
}

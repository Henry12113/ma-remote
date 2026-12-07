import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ma_remote/theme/app_theme.dart';

/// 拟物化金属按键：渐变 + 内阴影，按下改变高光 + 轻震动
class SkeuButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final Color color;
  final bool enabled;

  const SkeuButton({
    super.key,
    required this.label,
    required this.onTap,
    this.color = AppTheme.accent,
    this.enabled = true,
  });

  @override
  State<SkeuButton> createState() => _SkeuButtonState();
}

class _SkeuButtonState extends State<SkeuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.enabled
          ? (_) {
              setState(() => _pressed = false);
              HapticFeedback.lightImpact();
              widget.onTap();
            }
          : null,
      onTapCancel: widget.enabled ? () => setState(() => _pressed = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          gradient: AppTheme.metal,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: _pressed ? widget.color : Colors.white24,
            width: _pressed ? 2 : 1,
          ),
          boxShadow: _pressed
              ? const [
                  BoxShadow(color: Colors.black87, offset: Offset(2, 3), blurRadius: 6, inset: true),
                ]
              : const [BoxShadow(color: Colors.black54, offset: Offset(1, 3), blurRadius: 5)],
        ),
        child: Center(
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              color: widget.enabled ? AppTheme.text : AppTheme.textDim,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

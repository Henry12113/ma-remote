import 'package:flutter/material.dart';

/// 暗黑工业拟物风格主题（自有配色：电光蓝 + 琥珀警示）
class AppTheme {
  static const Color bg = Color(0xFF0E1014);
  static const Color panel = Color(0xFF16191F);
  static const Color metalHi = Color(0xFF3A3F49);
  static const Color metalLo = Color(0xFF1B1E24);
  static const Color accent = Color(0xFF3D7EFF);
  static const Color accentWarn = Color(0xFFFFA726);
  static const Color ok = Color(0xFF35D07F);
  static const Color danger = Color(0xFFFF5252);
  static const Color text = Color(0xFFE6E9EF);
  static const Color textDim = Color(0xFF8A93A3);

  // 5 个编码器圆圈配色（红/青绿/黄/紫/蓝），同时用于推子轨道循环
  static const Color encRed = Color(0xFFFF4D6A);
  static const Color encMint = Color(0xFF2FD9A8);
  static const Color encYellow = Color(0xFFFFC93D);
  static const Color encPurple = Color(0xFFB06BFF);
  static const Color encBlue = Color(0xFF3D9BFF);
  static const List<Color> encoderColors = [encRed, encMint, encYellow, encPurple, encBlue];

  /// 淡淡的科技感网格底色（用于页面背景）
  static const Color gridLine = Color(0xFF1C2129);

  /// 金属渐变（按键/推子帽通用）
  static LinearGradient get metal => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [metalHi, metalLo],
      );

  /// 凹陷阴影（用深色外阴影模拟内凹，兼容所有 Flutter 版本）
  static BoxShadow get inset => const BoxShadow(
        color: Colors.black87,
        offset: Offset(2, 3),
        blurRadius: 6,
      );

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: accent),
        useMaterial3: true,
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: text, fontSize: 14),
          labelLarge: TextStyle(color: text, fontSize: 13, fontWeight: FontWeight.w600),
        ),
      );
}

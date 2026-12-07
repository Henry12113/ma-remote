import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ma_remote/app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 平板横屏优先（需求：横屏响应式布局）
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  // 隐藏系统状态栏，沉浸式（可选，还原实体控台观感）
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  runApp(const MaRemoteApp());
}

import 'package:flutter/material.dart';
import 'package:ma_remote/theme/app_theme.dart';
import 'package:ma_remote/core/connection_controller.dart';
import 'package:ma_remote/pages/connection_page.dart';
import 'package:ma_remote/pages/faders_page.dart';
import 'package:ma_remote/pages/command_page.dart';
import 'package:provider/provider.dart';

class MaRemoteApp extends StatelessWidget {
  const MaRemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ConnectionController(),
      child: MaterialApp(
        title: 'MA Remote',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: const ConnectionPage(),
        routes: {
          '/faders': (_) => const FadersPage(),
          '/command': (_) => const CommandPage(),
          '/settings': (_) => const ConnectionPage(),
        },
      ),
    );
  }
}

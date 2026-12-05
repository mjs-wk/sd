import 'package:flutter/material.dart';

import '../core/services/app_state.dart';
import '../features/home/presentation/home_shell_page.dart';
import 'theme/app_theme.dart';

class ScooterDispatchApp extends StatefulWidget {
  const ScooterDispatchApp({super.key});

  @override
  State<ScooterDispatchApp> createState() => _ScooterDispatchAppState();
}

class _ScooterDispatchAppState extends State<ScooterDispatchApp> {
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    _appState = AppState();
  }

  @override
  void dispose() {
    _appState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      state: _appState,
      child: MaterialApp(
        title: '機車調度管理',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const HomeShellPage(),
      ),
    );
  }
}

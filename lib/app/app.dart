import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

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
        locale: const Locale('zh', 'TW'),
        supportedLocales: const [
          Locale('zh', 'TW'),
          Locale('zh', 'CN'),
          Locale('en'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light,
        home: const HomeShellPage(),
      ),
    );
  }
}

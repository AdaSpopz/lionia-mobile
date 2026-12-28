import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lionia_mobile/screens/auth_screen.dart';
import 'package:lionia_mobile/screens/home_shell.dart';
import 'package:lionia_mobile/services/notification_service.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  final state = LioniaState();
  await state.init();
  runApp(LioniaMobileApp(state: state));
}

class LioniaMobileApp extends StatefulWidget {
  final LioniaState state;
  const LioniaMobileApp({super.key, required this.state});

  @override
  State<LioniaMobileApp> createState() => _LioniaMobileAppState();
}

class _LioniaMobileAppState extends State<LioniaMobileApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycleState) {
    if (lifecycleState == AppLifecycleState.resumed) {
      unawaited(widget.state.syncOnResume());
    } else if (lifecycleState == AppLifecycleState.paused ||
        lifecycleState == AppLifecycleState.detached) {
      unawaited(widget.state.syncOnPause());
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return MaterialApp(
          title: 'Lionia',
          debugShowCheckedModeBanner: false,
          theme: buildLioniaTheme(widget.state.settings.theme),
          home: widget.state.isLoggedIn
              ? HomeShell(state: widget.state)
              : AuthScreen(state: widget.state),
        );
      },
    );
  }
}

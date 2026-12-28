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
  await state.loadLocal();
  runApp(LioniaMobileApp(state: state));
}

class LioniaMobileApp extends StatelessWidget {
  final LioniaState state;
  const LioniaMobileApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: 'Lionia',
          debugShowCheckedModeBanner: false,
          theme: buildLioniaTheme(state.settings.theme),
          home: state.isLoggedIn
              ? HomeShell(state: state)
              : AuthScreen(state: state),
        );
      },
    );
  }
}

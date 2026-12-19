import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miles_to_immortality/core/constants/app_theme.dart';
import 'package:miles_to_immortality/core/constants/game_messages.dart';
import 'package:miles_to_immortality/presentation/screens/splash_permission_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MilesToImmortalityApp()));
}

/// Root Riverpod application shell styled with the Thủy Mặc Cổ Phong theme.
class MilesToImmortalityApp extends StatelessWidget {
  const MilesToImmortalityApp({super.key, this.home});

  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: GameMessages.appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: home ?? const SplashPermissionScreen(),
    );
  }
}

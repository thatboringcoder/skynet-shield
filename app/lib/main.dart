import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'app_shell.dart';
import 'core/engine/adaptive_controller.dart';
import 'core/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SkynetShieldApp());
}

class SkynetShieldApp extends StatefulWidget {
  const SkynetShieldApp({super.key});

  @override
  State<SkynetShieldApp> createState() => _SkynetShieldAppState();
}

class _SkynetShieldAppState extends State<SkynetShieldApp> {
  late final AdaptiveController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AdaptiveController()..initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AdaptiveController>.value(
      value: _controller,
      child: Consumer<AdaptiveController>(
        builder: (context, ctrl, _) {
          return MaterialApp(
            title: 'Skynet Shield',
            debugShowCheckedModeBanner: false,
            theme: SkynetTheme.darkTheme(ctrl.settings.themePreset),
            home: const SkynetAppShell(),
          );
        },
      ),
    );
  }
}

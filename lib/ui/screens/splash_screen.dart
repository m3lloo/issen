import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../game/stage/stage_scene.dart';
import '../theme.dart';
import '../widgets/scene_backdrop.dart';
import 'main_menu_screen.dart';

/// Shown on launch; fades the title in and out, then opens the main menu.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// Total time on the splash before moving on.
  static const Duration duration = Duration(milliseconds: 2800);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: SplashScreen.duration,
  );
  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 30),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: 45),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 25),
  ]).animate(_fade);

  @override
  void initState() {
    super.initState();
    _fade.forward().whenComplete(_openMenu);
  }

  void _openMenu() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, _, _) => const MainMenuScreen(),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UI.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SceneBackdrop(theme: StageTheme.shrine, dim: 0.35),
          Center(
            child: FadeTransition(
              opacity: _opacity,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '一閃',
                    style: TextStyle(
                      color: Palette.crimson[3],
                      fontSize: 32,
                      letterSpacing: 8,
                    ),
                  ),
                  const SizedBox(height: UI.s1),
                  Text(
                    'ISSEN',
                    style: UI.style(UI.tDisplay + 16, UI.text, spacing: 6),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

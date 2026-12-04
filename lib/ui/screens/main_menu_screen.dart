import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/music_manager.dart';
import '../../game/stage/stage_scene.dart';
import '../theme.dart';
import '../widgets/pixel_button.dart';
import '../widgets/scene_backdrop.dart';
import 'fighter_select_screen.dart';

/// Main screen: shrine backdrop, title, one clear START action.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  @override
  void initState() {
    super.initState();
    MusicManager.instance.play(MusicTrack.menu);
  }

  void _start() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FighterSelectScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: UI.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SceneBackdrop(theme: StageTheme.shrine, dim: 0.25),
          SafeArea(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(UI.s2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '一閃',
                        style: TextStyle(
                          color: Palette.crimson[3],
                          fontSize: 32,
                          letterSpacing: 8,
                          shadows: const [
                            Shadow(color: Colors.black, offset: Offset(3, 3)),
                          ],
                        ),
                      ),
                      const SizedBox(height: UI.s1),
                      Text(
                        'ISSEN',
                        style: UI
                            .style(UI.tDisplay + 16, UI.text, spacing: 6)
                            .copyWith(
                              shadows: [
                                Shadow(
                                  color: Palette.crimson[2],
                                  offset: const Offset(4, 4),
                                ),
                              ],
                            ),
                      ),
                      const SizedBox(height: UI.s1),
                      Text(
                        'ONE STRIKE. ONE WINNER.',
                        style: UI.style(UI.tCaption, UI.accent, spacing: 3),
                      ),
                      const SizedBox(height: UI.s4),
                      PixelButton(
                        label: 'START',
                        primary: true,
                        minWidth: 220,
                        onPressed: _start,
                      ),
                      const SizedBox(height: UI.s3),
                      Text(
                        'WAIT FOR THE CUE  -  SWIPE FIRST',
                        style: UI.style(UI.tCaption, UI.textDim, spacing: 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

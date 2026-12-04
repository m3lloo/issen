import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/music_manager.dart';
import '../../game/ai_profile.dart';
import '../theme.dart';
import '../widgets/fighter_preview.dart';
import '../widgets/pixel_button.dart';
import '../widgets/pixel_frame.dart';
import '../widgets/scene_backdrop.dart';
import 'duel_screen.dart';

/// Pick who you fight as. The other four become your ladder, easiest first.
class FighterSelectScreen extends StatefulWidget {
  const FighterSelectScreen({super.key});

  @override
  State<FighterSelectScreen> createState() => _FighterSelectScreenState();
}

class _FighterSelectScreenState extends State<FighterSelectScreen> {
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    MusicManager.instance.play(MusicTrack.menu);
  }

  void _fight() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DuelScreen(playerIndex: _selected),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roster = AiProfile.roster;
    final f = roster[_selected];
    return Scaffold(
      backgroundColor: UI.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(UI.s2),
          child: Row(
            children: [
              // Hero showcase: the fighter in their home stage.
              Expanded(
                flex: 5,
                child: PixelFrame(
                  padding: const EdgeInsets.all(4),
                  border: UI.accent,
                  shadow: Palette.gold[1],
                  color: UI.panel,
                  child: ClipRect(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        SceneBackdrop(theme: f.theme),
                        Positioned.fill(
                          child: FighterPreview(
                            key: ValueKey(_selected),
                            look: f.look,
                            active: true,
                          ),
                        ),
                        Positioned(
                          left: UI.s1,
                          top: UI.s1,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: UI.s1,
                              vertical: 4,
                            ),
                            color: const Color(0xAA000000),
                            child: Text(
                              f.stage.toUpperCase(),
                              style: UI.style(UI.tCaption, UI.textDim),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: UI.s2),
              // Info + picker + actions.
              Expanded(
                flex: 6,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: 400,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CHOOSE YOUR FIGHTER',
                          style: UI.style(UI.tCaption, UI.accent, spacing: 2),
                        ),
                        const SizedBox(height: UI.s1),
                        Text(
                          f.name.toUpperCase(),
                          style: UI.style(UI.tDisplay, UI.text),
                        ),
                        Text(
                          f.title.toUpperCase(),
                          style: UI.style(UI.tBody, UI.textDim),
                        ),
                        const SizedBox(height: UI.s1),
                        Text(
                          f.blurb,
                          style: UI.style(
                            UI.tCaption,
                            UI.textFaint,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: UI.s2),
                        _StatBar(
                          label: 'REFLEX',
                          value: ((400 - f.baseMs) / 170).clamp(0.1, 1.0),
                          color: Palette.gold[3],
                        ),
                        const SizedBox(height: UI.s1),
                        _StatBar(
                          label: 'FEINTS',
                          value: (f.maxFeints / 2).clamp(0.0, 1.0),
                          color: Palette.crimson[3],
                          empty: f.maxFeints == 0,
                        ),
                        const SizedBox(height: UI.s2),
                        Row(
                          children: [
                            for (var i = 0; i < roster.length; i++) ...[
                              if (i > 0) const SizedBox(width: UI.s1),
                              Expanded(
                                child: _Tile(
                                  fighter: roster[i],
                                  index: i,
                                  selected: i == _selected,
                                  onTap: () => setState(() => _selected = i),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: UI.s2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            PixelButton(
                              label: 'BACK',
                              minWidth: 120,
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            PixelButton(
                              label: 'FIGHT!',
                              primary: true,
                              minWidth: 200,
                              onPressed: _fight,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({
    required this.label,
    required this.value,
    required this.color,
    this.empty = false,
  });
  final String label;
  final double value;
  final Color color;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    const segs = 8;
    final lit = (value * segs).round();
    return Row(
      children: [
        SizedBox(
          width: 88,
          child: Text(label, style: UI.style(UI.tCaption, UI.textDim)),
        ),
        for (var i = 0; i < segs; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Container(
            width: 24,
            height: 10,
            color: !empty && i < lit ? color : const Color(0xFF2A2538),
          ),
        ],
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.fighter,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  final AiProfile fighter;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: 64,
        decoration: BoxDecoration(
          color: selected ? Palette.gold[1] : UI.panel,
          border: Border.all(
            color: selected ? UI.accent : const Color(0xFF3A3450),
            width: selected ? 3 : 2,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ClipRect(
                child: FighterPreview(look: fighter.look, phase: index * 1.3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                fighter.name.substring(0, 3).toUpperCase(),
                style: UI.style(
                  UI.tCaption,
                  selected ? Palette.gold[5] : UI.textDim,
                  height: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../core/music_manager.dart';
import '../../core/pixel_scale.dart';
import '../../game/ai_profile.dart';
import '../../game/issen_game.dart';
import '../../game/match_state.dart';
import '../widgets/match_result_dialog.dart';

/// Hosts the integer-scaled game canvas, the raw pointer Listener, and the
/// end-of-match dialog.
class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key, required this.playerIndex});

  /// Index into [AiProfile.roster] of the fighter you chose.
  final int playerIndex;

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  late final IssenGame _game = IssenGame(
    player: AiProfile.roster[widget.playerIndex],
    opponents: AiProfile.ladderFor(widget.playerIndex),
  );

  /// Primary pointer only: other fingers are ignored.
  int? _activePointer;

  PixelLayout? _layout;

  @override
  void initState() {
    super.initState();
    MusicManager.instance.play(MusicTrack.battle, volume: 0.55, fadeMs: 600);
  }

  @override
  void dispose() {
    // Whichever screen we return to is a menu.
    MusicManager.instance.play(MusicTrack.menu);
    super.dispose();
  }

  /// Screen position (logical px) -> virtual canvas pixels, for the swipe trail.
  void _trail(Offset local) {
    final rect = _layout?.rect;
    if (rect == null) return;
    final s = rect.width / virtualWidth;
    _game.addTrailPoint((local.dx - rect.left) / s, (local.dy - rect.top) / s);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final layout = _layout = computePixelLayout(mq.size, mq.devicePixelRatio);

    return Scaffold(
      backgroundColor: Palette.inkBlack,
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                final t =
                    _game.duel.nowUs; // FIRST LINE: stamp before anything else
                if (_activePointer != null) return;
                _activePointer = e.pointer;
                _game.onPlayerPointerDown(t);
                _trail(e.localPosition);
              },
              onPointerMove: (e) {
                if (e.pointer == _activePointer) _trail(e.localPosition);
              },
              onPointerUp: (e) {
                if (e.pointer == _activePointer) _activePointer = null;
              },
              onPointerCancel: (e) {
                if (e.pointer == _activePointer) _activePointer = null;
              },
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: layout.rect,
                    child: GameWidget(game: _game),
                  ),
                ],
              ),
            ),
          ),
          // The dialog sits outside the Listener, so tapping its buttons can
          // never be stamped as a duel strike.
          ValueListenableBuilder<MatchSummary?>(
            valueListenable: _game.summary,
            builder: (context, s, _) {
              if (s == null) return const SizedBox.shrink();
              return MatchResultDialog(
                summary: s,
                onPlayAgain: _game.playAgain,
                onNext: _game.nextOpponent,
                onMenu: () => Navigator.of(context).popUntil((r) => r.isFirst),
              );
            },
          ),
        ],
      ),
    );
  }
}

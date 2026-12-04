import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../game/match_state.dart';
import '../theme.dart';
import 'pixel_button.dart';
import 'pixel_frame.dart';

/// End-of-match dialog: PLAY AGAIN / (NEXT OPPONENT) / BACK TO MENU.
class MatchResultDialog extends StatelessWidget {
  const MatchResultDialog({
    super.key,
    required this.summary,
    required this.onPlayAgain,
    required this.onNext,
    required this.onMenu,
  });

  final MatchSummary summary;
  final VoidCallback onPlayAgain;
  final VoidCallback onNext;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final won = summary.won;
    final color = won ? Palette.gold[3] : Palette.crimson[3];
    final title = summary.champion
        ? 'CHAMPION'
        : won
        ? 'VICTORY'
        : 'DEFEAT';

    return Stack(
      children: [
        // Dim backdrop that also swallows touches.
        Positioned.fill(
          child: ModalBarrier(
            color: Colors.black.withValues(alpha: 0.62),
            dismissible: false,
          ),
        ),
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            builder: (context, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: 0.88 + 0.12 * t, child: child),
            ),
            // Scales down on short landscape screens so it never overflows.
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: 440,
                  child: PixelFrame(
                    color: UI.panel,
                    border: color,
                    shadow: color.withValues(alpha: 0.35),
                    padding: const EdgeInsets.fromLTRB(
                      UI.s3,
                      UI.s3,
                      UI.s3,
                      UI.s3,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: UI.style(UI.tDisplay, color, spacing: 4),
                        ),
                        const SizedBox(height: UI.s1),
                        Text(
                          'VS ${summary.opponent.name.toUpperCase()}  -  ${summary.opponent.title.toUpperCase()}',
                          textAlign: TextAlign.center,
                          style: UI.style(UI.tCaption, UI.textDim),
                        ),
                        const SizedBox(height: UI.s2),
                        Text(
                          '${summary.playerWins} - ${summary.aiWins}',
                          style: UI.style(UI.tDisplay, UI.text, spacing: 2),
                        ),
                        const SizedBox(height: UI.s2),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _Stat('FASTEST', summary.bestMs),
                            const SizedBox(width: UI.s4),
                            _Stat('AVERAGE', summary.averageMs),
                          ],
                        ),
                        const SizedBox(height: UI.s3),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: UI.s2,
                          runSpacing: UI.s2,
                          children: [
                            if (summary.hasNext)
                              PixelButton(
                                label: 'NEXT FOE',
                                primary: true,
                                onPressed: onNext,
                              ),
                            PixelButton(
                              label: 'PLAY AGAIN',
                              primary: !summary.hasNext,
                              onPressed: onPlayAgain,
                            ),
                            PixelButton(
                              label: 'BACK TO MENU',
                              onPressed: onMenu,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.ms);
  final String label;
  final int? ms;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: UI.style(UI.tCaption, UI.textFaint)),
        const SizedBox(height: UI.s1),
        Text(
          ms == null ? '--' : '$ms ms',
          style: UI.style(UI.tTitle, Palette.gold[4]),
        ),
      ],
    );
  }
}

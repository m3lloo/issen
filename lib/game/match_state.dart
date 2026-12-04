import '../core/duel_constants.dart';
import 'ai_profile.dart';

/// Best-of-3 score keeping. Plain Dart.
class MatchState {
  int playerWins = 0;
  int aiWins = 0;

  /// 1-based number of the round being played / just played.
  int round = 0;

  /// Reaction times (ms) of the player's winning touches this match.
  final List<int> winTimesMs = [];

  bool get isOver => playerWins >= roundsToWin || aiWins >= roundsToWin;
  bool get playerWonMatch => playerWins >= roundsToWin;

  void startNextRound() => round++;

  void record(bool playerWon, {int reactionMs = 0}) {
    if (playerWon) {
      playerWins++;
      if (reactionMs > 0) winTimesMs.add(reactionMs);
    } else {
      aiWins++;
    }
  }

  void reset() {
    playerWins = 0;
    aiWins = 0;
    round = 0;
    winTimesMs.clear();
  }

  int? get bestMs =>
      winTimesMs.isEmpty ? null : winTimesMs.reduce((a, b) => a < b ? a : b);

  int? get averageMs => winTimesMs.isEmpty
      ? null
      : (winTimesMs.reduce((a, b) => a + b) / winTimesMs.length).round();
}

/// What the end-of-match dialog shows.
class MatchSummary {
  const MatchSummary({
    required this.won,
    required this.opponent,
    required this.playerWins,
    required this.aiWins,
    required this.bestMs,
    required this.averageMs,
    required this.hasNext,
    required this.champion,
  });

  final bool won;
  final AiProfile opponent;
  final int playerWins;
  final int aiWins;
  final int? bestMs;
  final int? averageMs;

  /// There is another opponent after this one.
  final bool hasNext;

  /// Won against the last opponent on the ladder.
  final bool champion;
}

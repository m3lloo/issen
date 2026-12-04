import 'dart:math';

import '../core/duel_constants.dart';

enum DuelState { idle, intro, standoff, feint, cue, clash, resolve }

enum SwipeDir { left, right, up, down }

/// Wall-clock duel state machine. No Flutter/Flame imports.
///
/// Drive it by calling [tick] every frame and [onPlayerStrike] from the
/// pointer-down handler. It never uses `dt`, frame counts or `DateTime`.
class DuelController {
  /// [clockUs] is injectable for tests; by default a monotonic [Stopwatch].
  DuelController({Random? rng, int Function()? clockUs})
    : _rng = rng ?? Random(),
      _clockUs = clockUs ?? _stopwatchClock();

  static int Function() _stopwatchClock() {
    final sw = Stopwatch()..start();
    return () => sw.elapsedMicroseconds;
  }

  final Random _rng;
  final int Function() _clockUs;

  bool clashEnabled = false; // post-MVP
  int latencyOffsetMs = defaultLatencyOffsetMs;

  DuelState state = DuelState.idle;
  int aiReactionMs = 300;

  int _feintsLeft = 0;
  int _stateEndMs = 0;
  int _cueUs = 0;
  bool _cueArmed = false;
  SwipeDir _clashDir = SwipeDir.right;
  int _clashStartUs = 0;

  // ---- Callbacks (presenters hook these) ----
  void Function(DuelState)? onStateChanged;
  void Function()? onFeint;

  /// Show glint + play "shing"; the game must then call [cueFramePresented].
  void Function()? onCue;
  void Function(SwipeDir)? onClash;
  void Function(bool playerWon, int reactionMs, String reason)? onRoundEnded;
  void Function()? onResolveFinished;

  int get nowUs => _clockUs();
  int get _nowMs => _clockUs() ~/ 1000;

  void startRound({
    required int baseReactionMs,
    required int varianceMs,
    required int feints,
  }) {
    final jitter = varianceMs == 0
        ? 0
        : _rng.nextInt(varianceMs * 2 + 1) - varianceMs;
    aiReactionMs = baseReactionMs + jitter;
    _feintsLeft = feints;
    _cueArmed = false;
    _enter(DuelState.intro, introMs);
  }

  /// Call when the app is paused mid-round.
  void abort() {
    _cueArmed = false;
    _enter(DuelState.idle, 0);
  }

  void _enter(DuelState next, int durationMs) {
    state = next;
    _stateEndMs = _nowMs + durationMs;
    onStateChanged?.call(next);
  }

  int _between(int min, int max) => min + _rng.nextInt(max - min + 1);

  /// Call once per frame. Wall-clock only.
  void tick() {
    final now = _nowMs;
    switch (state) {
      case DuelState.intro:
        if (now >= _stateEndMs) {
          _enter(DuelState.standoff, _between(standoffMinMs, standoffMaxMs));
        }
      case DuelState.standoff:
        if (now >= _stateEndMs) {
          if (_feintsLeft > 0) {
            _feintsLeft--;
            _enter(DuelState.feint, feintMs);
            onFeint?.call();
          } else {
            _beginCue();
          }
        }
      case DuelState.feint:
        if (now >= _stateEndMs) {
          _enter(DuelState.standoff, _between(postFeintMinMs, postFeintMaxMs));
        }
      case DuelState.cue:
        if (_cueArmed && now >= _stateEndMs) {
          _endRound(false, aiReactionMs, 'Too slow!');
        }
      case DuelState.clash:
        if (now >= _stateEndMs) _endRound(false, aiReactionMs, 'Clash lost!');
      case DuelState.resolve:
        if (now >= _stateEndMs) {
          _enter(DuelState.idle, 0);
          onResolveFinished?.call();
        }
      case DuelState.idle:
        break;
    }
  }

  void _beginCue() {
    _cueArmed = false;
    _enter(DuelState.cue, cueUnarmedMs);
    onCue?.call();
  }

  /// Call from a post-frame callback after [onCue].
  void cueFramePresented() {
    if (state != DuelState.cue) return; // a false start already ended the round
    _cueUs = _clockUs();
    _stateEndMs = (_cueUs ~/ 1000) + aiReactionMs;
    _cueArmed = true;
  }

  /// Call with the time stamped as the FIRST statement of onPointerDown.
  void onPlayerStrike(int tUs) {
    switch (state) {
      case DuelState.standoff:
      case DuelState.feint:
        _endRound(false, 0, 'False start! You swung before the cue.');
      case DuelState.cue:
        if (!_cueArmed) {
          _endRound(false, 0, 'False start!');
          return;
        }
        final playerMs = ((tUs - _cueUs) ~/ 1000) - latencyOffsetMs;
        if (playerMs < minValidReactionMs) {
          _endRound(false, playerMs, 'Too early. You guessed!');
          return;
        }
        final margin = aiReactionMs - playerMs;
        if (margin > clashWindowMs) {
          _endRound(true, playerMs, 'Clean cut!');
        } else if (clashEnabled && margin >= -clashWindowMs) {
          _startClash(tUs);
        } else if (margin > 0) {
          _endRound(true, playerMs, 'Clean cut!');
        } else {
          _endRound(false, playerMs, 'Too slow!');
        }
      default:
        break; // intro, idle, resolve, clash: ignore
    }
  }

  void _startClash(int tUs) {
    _clashDir = SwipeDir.values[_rng.nextInt(SwipeDir.values.length)];
    _clashStartUs = tUs;
    _enter(DuelState.clash, clashPromptMs);
    onClash?.call(_clashDir);
  }

  /// Post-MVP.
  void onSwipe(SwipeDir dir, int pressedAtUs) {
    if (state == DuelState.clash &&
        pressedAtUs > _clashStartUs &&
        dir == _clashDir) {
      _endRound(true, 0, 'Clash won!');
    }
  }

  void _endRound(bool playerWon, int reactionMs, String reason) {
    _cueArmed = false;
    _enter(DuelState.resolve, resolveMs);
    onRoundEnded?.call(playerWon, reactionMs, reason);
  }
}

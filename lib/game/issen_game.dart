import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier, kDebugMode;
import 'package:flutter/painting.dart' show TextStyle;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show HapticFeedback;

import '../core/audio_manager.dart';
import '../core/constants.dart';
import '../core/music_manager.dart';
import 'ai_profile.dart';
import 'components/samurai_component.dart';
import 'components/stage_background.dart';
import 'components/swipe_trail.dart';
import 'components/vfx_component.dart';
import 'duel_controller.dart';
import 'match_state.dart';
import 'rig/fighter_rig.dart';
import 'rig/rig_pose.dart';

/// The duel scene: rigged fighters, game-feel effects, audio and music mix.
///
/// Duel *logic* runs on the wall clock inside [DuelController]. Everything
/// here that scales with time (hit-stop, animation) only affects visuals.
class IssenGame extends FlameGame {
  /// [player] is the fighter you chose; [opponents] is your ladder in order.
  IssenGame({
    required this.player,
    required List<AiProfile> opponents,
    Random? rng,
  }) : assert(opponents.isNotEmpty),
       opponents = List.unmodifiable(opponents),
       _rng = rng ?? Random(),
       super(
         camera: CameraComponent.withFixedResolution(
           width: virtualWidth,
           height: virtualHeight,
         ),
       );

  final AiProfile player;
  final List<AiProfile> opponents;
  final Random _rng;

  late final DuelController duel = DuelController(rng: _rng);
  final MatchState match = MatchState();
  final AudioManager audio = AudioManager();
  final MusicManager _music = MusicManager.instance;

  /// Non-null once a match is over; the UI shows the result dialog from it.
  final ValueNotifier<MatchSummary?> summary = ValueNotifier(null);

  int _oppIndex = 0;
  AiProfile get opponent => opponents[_oppIndex];

  // ---- Game-feel tunables (PLAN.md section 6) ----
  static const double _hitStopSeconds = 0.12;
  static const double _hitStopScale = 0.05;
  static const double _flashSeconds = 0.10; // ~6 frames
  static const double _shakeSeconds = 0.20;
  static const double _shakePixels = 3;
  static const int _tensionFullMs = 5000;
  static const int _mixIntervalUs = 100 * 1000;
  static const double _musicLoud = 0.55;

  // ---- Layout (world origin = centre of the 480x270 view) ----
  static const double _groundY = 82;
  static const double _mark = 78; // each fighter's distance from centre
  static const double _walkInFrom = 176;

  // ---- State ----
  bool _cueOn = false;
  bool _restartOnResume = false;
  int _lastReactionMs = 0;

  double _timeScale = 1.0;
  double _hitStopLeft = 0; // real seconds
  double _flashLeft = 0; // real seconds
  Color _flashColor = Palette.boneWhite;
  double _shakeLeft = 0; // real seconds

  int _standoffStartUs = 0;
  bool _standoffClockSet = false;
  int _lastMixUs = 0;

  final List<TimerComponent> _timers = [];

  late final StageBackground _stage;
  late final SamuraiComponent _player;
  late final SamuraiComponent _foe;
  late final SwipeTrail _trail;
  late final TextComponent _banner;
  late final TextComponent _sub;
  late final TextComponent _score;
  late final TextComponent _debug;

  @override
  Color backgroundColor() {
    if (_flashLeft > 0) return _flashColor;
    if (_cueOn) return Palette.gold[1];
    return Palette.inkBlack;
  }

  TextComponent _text(
    Vector2 pos,
    double size,
    Color color, {
    Anchor anchor = Anchor.center,
  }) {
    return TextComponent(
      text: '',
      position: pos,
      anchor: anchor,
      priority: 30,
      textRenderer: TextPaint(
        style: TextStyle(
          fontFamily: 'PressStart2P',
          fontSize: size,
          color: color,
        ),
      ),
    );
  }

  @override
  Future<void> onLoad() async {
    // Audio loads in the background: a slow or stuck audio backend must never
    // keep the game from appearing. Cues stay silent until it is ready.
    unawaited(
      audio
          .load()
          .timeout(const Duration(seconds: 8), onTimeout: () {})
          .then((_) => audio.startAmbience()),
    );

    _stage = StageBackground(theme: opponent.theme);
    _player = SamuraiComponent(
      look: player.look,
      position: Vector2(-_mark, _groundY),
      phase: 0.0,
    );
    _foe = SamuraiComponent(
      look: opponent.look,
      position: Vector2(_mark, _groundY),
      flipX: true,
      phase: 2.1,
    );
    _trail = SwipeTrail();

    _banner = _text(Vector2(0, -98), 24, Palette.boneWhite);
    _sub = _text(Vector2(0, -74), 8, Palette.steel[3]);
    _score = _text(Vector2(0, -124), 8, Palette.gold[3]);
    _debug = _text(
      Vector2(-236, 108),
      8,
      Palette.steel[2],
      anchor: Anchor.topLeft,
    );

    world.addAll([
      _stage,
      _player,
      _foe,
      _trail,
      _banner,
      _sub,
      _score,
      _debug,
    ]);

    duel.onStateChanged = _onStateChanged;
    duel.onFeint = _onFeint;
    duel.onCue = _onCue;
    duel.onRoundEnded = _onRoundEnded;
    duel.onResolveFinished = _onResolveFinished;

    _startMatch();
  }

  @override
  void onRemove() {
    audio.dispose();
    super.onRemove();
  }

  // ---- Match flow ----

  void _startMatch() {
    summary.value = null;
    match.reset();
    _foe.rig.look = opponent.look;
    _stage.theme = opponent.theme;
    _startRound();
  }

  /// Dialog: rematch the same opponent.
  void playAgain() => _startMatch();

  /// Dialog: face the next fighter on the ladder (only after a win).
  void nextOpponent() {
    if (_oppIndex < opponents.length - 1) _oppIndex++;
    _startMatch();
  }

  void _startRound() {
    match.startNextRound();
    final feints =
        opponent.minFeints +
        _rng.nextInt(opponent.maxFeints - opponent.minFeints + 1);
    duel.startRound(
      baseReactionMs: opponent.baseMs,
      varianceMs: opponent.varianceMs,
      feints: feints,
    );
  }

  // ---- Input ----

  /// [tUs] must be `duel.nowUs` stamped as the first line of the pointer-down.
  void onPlayerPointerDown(int tUs) {
    switch (duel.state) {
      case DuelState.standoff:
      case DuelState.feint:
      case DuelState.cue:
        duel.onPlayerStrike(tUs);
      default:
        break;
    }
  }

  /// Finger position in virtual canvas pixels (0..480, 0..270).
  void addTrailPoint(double vx, double vy) {
    _trail.addPoint(vx - virtualWidth / 2, vy - virtualHeight / 2);
  }

  // ---- Scene helpers ----

  void _clearTimers() {
    for (final t in _timers) {
      t.removeFromParent();
    }
    _timers.clear();
  }

  /// Run [fn] after [seconds] of *visual* time (hit-stop slows it, on purpose).
  void _after(double seconds, void Function() fn) {
    late final TimerComponent timer;
    timer = TimerComponent(
      period: seconds,
      removeOnFinish: true,
      onTick: () {
        _timers.remove(timer);
        fn();
      },
    );
    _timers.add(timer);
    world.add(timer);
  }

  void _resetScene() {
    _clearTimers();
    for (final f in [_player, _foe]) {
      f.silhouette = false;
      f.rig.trailOn = false;
      f.rig.snap(Poses.idle);
    }
    _stage.groundVisible = true;
    _cueOn = false;
    _flashLeft = 0;
    _hitStopLeft = 0;
    _timeScale = 1.0;
    _shakeLeft = 0;
    camera.viewfinder.position.setValues(0, 0);
  }

  // ---- Duel callbacks ----

  void _onStateChanged(DuelState s) {
    switch (s) {
      case DuelState.intro:
        _resetScene();
        _standoffClockSet = false;
        _banner.text = 'ROUND ${match.round}';
        _sub.text = '${opponent.name.toUpperCase()}  -  ${opponent.title}';
        audio.relax();
        _music.fadeTo(_musicLoud, 500);
        // Both warriors walk in and take their marks.
        _player.position.x = -_walkInFrom;
        _foe.position.x = _walkInFrom;
        _player.walkTo(-_mark, 1.0);
        _foe.walkTo(_mark, 1.0);
      case DuelState.standoff:
        _banner.text = '';
        _sub.text = '';
        for (final f in [_player, _foe]) {
          if (!f.isMoving) f.rig.play(Poses.idle, seconds: 0.2);
        }
        if (!_standoffClockSet) {
          _standoffClockSet = true;
          _standoffStartUs = duel.nowUs;
          // Music drains away: silence before the cue is what makes it hit.
          _music.fadeTo(0, 1000);
        }
      default:
        break;
    }
    _updateScore();
    _refreshDebug();
  }

  void _onFeint() {
    _foe.rig.play(Poses.feint, seconds: 0.07);
    audio.playFeint();
    HapticFeedback.lightImpact();
  }

  void _onCue() {
    _cueOn = true;
    _player.rig.play(Poses.ready, seconds: 0.08);
    _foe.rig.play(Poses.ready, seconds: 0.08);
    _music.fadeTo(0, 30);
    audio.silence();
    audio.playCue();
    world.add(
      VfxComponent.cueGlint(Vector2(_foe.position.x - 12, _groundY - 62)),
    );
    // Stamp the cue time once this frame has been built.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => duel.cueFramePresented(),
    );
  }

  void _onRoundEnded(bool playerWon, int ms, String reason) {
    _cueOn = false;
    _lastReactionMs = ms;
    match.record(playerWon, reactionMs: playerWon ? ms : 0);
    audio.silence();

    _banner.text = playerWon ? '$ms ms' : 'ROUND LOST';
    _sub.text = reason;

    _lethalCut(playerWon);
    _updateScore();
    _refreshDebug();
  }

  /// The kill: strike animation, hit-stop, flash, shake, haptic, slash sound.
  void _lethalCut(bool playerWon) {
    final winner = playerWon ? _player : _foe;
    final loser = playerWon ? _foe : _player;
    final dir = playerWon ? 1.0 : -1.0; // screen direction the winner faces

    winner.rig.trailOn = true;
    winner.rig.playSequence([
      RigStep(Poses.strike, 0.07, 0.05),
      RigStep(Poses.follow, 0.16, 0.12),
      RigStep(Poses.flick, 0.18, 0.30),
      RigStep(Poses.sheathe, 0.40),
    ]);
    loser.rig.playSequence([
      RigStep(Poses.hurt, 0.06, 0.06),
      RigStep(Poses.stagger, 0.30, 0.10),
      RigStep(Poses.death, 0.45),
    ]);

    // Effects land on the loser's body.
    final hit = Vector2(loser.position.x, _groundY - 40);
    world.add(VfxComponent.cutLine(hit, -0.55 * dir));
    world.add(VfxComponent.hitBurst(hit));
    world.add(SparkBurst(position: hit.clone(), rng: _rng));

    audio.playSlash();
    HapticFeedback.heavyImpact();
    _hitStop();
    _flash(playerWon ? Palette.boneWhite : Palette.crimson[3]);
    _shakeLeft = _shakeSeconds;

    _after(0.45, () => winner.rig.trailOn = false);
  }

  void _hitStop() {
    _timeScale = _hitStopScale;
    _hitStopLeft = _hitStopSeconds;
  }

  void _flash(Color color) {
    _flashColor = color;
    _flashLeft = _flashSeconds;
    _player.silhouette = true;
    _foe.silhouette = true;
    _stage.groundVisible = false;
  }

  void _onResolveFinished() {
    if (!match.isOver) {
      _startRound();
      return;
    }
    _clearTimers();
    final won = match.playerWonMatch;
    final winner = won ? _player : _foe;
    winner.rig.playSequence([
      RigStep(Poses.victoryLow, 0.25, 0.1),
      RigStep(Poses.victory, 0.35),
    ]);
    _banner.text = won ? 'VICTORY' : 'DEFEAT';
    _sub.text = '';
    _music.fadeTo(0.2, 700);
    audio.playJingle(won: won);

    final last = _oppIndex >= opponents.length - 1;
    summary.value = MatchSummary(
      won: won,
      opponent: opponent,
      playerWins: match.playerWins,
      aiWins: match.aiWins,
      bestMs: match.bestMs,
      averageMs: match.averageMs,
      hasNext: won && !last,
      champion: won && last,
    );
    _refreshDebug();
  }

  void _updateScore() {
    _score.text =
        '${player.name.toUpperCase()} ${match.playerWins} - ${match.aiWins} ${opponent.name.toUpperCase()}';
  }

  void _refreshDebug() {
    if (!kDebugMode) return;
    _debug.text =
        'state: ${duel.state.name}\n'
        'last reaction: $_lastReactionMs ms\n'
        'ai deadline: ${duel.aiReactionMs} ms';
  }

  // ---- Lifecycle ----

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        audio.pauseAmbience();
        if (duel.state != DuelState.idle && !match.isOver) {
          // Never let the clock run through a pause: drop the round.
          duel.abort();
          _resetScene();
          match.round--; // the aborted round is replayed
          _restartOnResume = true;
        }
      case AppLifecycleState.resumed:
        audio.resumeAmbience();
        if (_restartOnResume) {
          _restartOnResume = false;
          _startRound();
        }
      case AppLifecycleState.inactive:
        break;
    }
  }

  // ---- Frame loop ----

  @override
  void update(double dt) {
    duel.tick(); // wall-clock logic, never scaled

    // Real-time effect timers (unscaled dt so hit-stop can't stretch them).
    if (_hitStopLeft > 0) {
      _hitStopLeft -= dt;
      if (_hitStopLeft <= 0) _timeScale = 1.0;
    }
    if (_flashLeft > 0) {
      _flashLeft -= dt;
      if (_flashLeft <= 0) {
        _player.silhouette = false;
        _foe.silhouette = false;
        _stage.groundVisible = true;
      }
    }
    _updateShake(dt);
    _updateMix();
    _stage.backdrop = backgroundColor();

    super.update(dt * _timeScale); // visuals only
  }

  void _updateShake(double dt) {
    if (_shakeLeft <= 0) return;
    _shakeLeft -= dt;
    if (_shakeLeft <= 0) {
      camera.viewfinder.position.setValues(0, 0);
      return;
    }
    final amp = _shakePixels * (_shakeLeft / _shakeSeconds);
    // Whole pixels only (PLAN.md guardrail 6).
    camera.viewfinder.position.setValues(
      ((_rng.nextDouble() * 2 - 1) * amp).roundToDouble(),
      ((_rng.nextDouble() * 2 - 1) * amp).roundToDouble(),
    );
  }

  /// Quiet-before-the-cue: the longer the standoff, the quieter the wind and
  /// the louder the heartbeat. Throttled to 10 Hz.
  void _updateMix() {
    if (duel.state != DuelState.standoff && duel.state != DuelState.feint) {
      return;
    }
    final now = duel.nowUs;
    if (now - _lastMixUs < _mixIntervalUs) return;
    _lastMixUs = now;
    final elapsedMs = (now - _standoffStartUs) ~/ 1000;
    audio.setTension(elapsedMs / _tensionFullMs);
  }
}

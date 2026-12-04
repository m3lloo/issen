import 'dart:math' as math;

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

/// Pre-loaded low-latency pools for one-shots plus two silent-at-rest loops
/// (wind, heartbeat) for the quiet-before-the-cue mix.
///
/// Every call is safe to make when audio is unavailable (tests, desktop
/// without a backend): failures are logged once and swallowed.
class AudioManager {
  /// Tests switch this off so no platform audio is touched.
  static bool enabled = true;

  AudioPool? _cue;
  AudioPool? _slash;
  AudioPool? _feint;
  AudioPlayer? _wind;
  AudioPlayer? _heart;

  bool _loaded = false;
  bool _loopsRunning = false;

  static const double _windMax = 0.45;
  static const double _heartMax = 0.7;

  /// Decode and pool everything up front (never inside update()).
  Future<void> load() async {
    if (_loaded || !enabled) return;
    try {
      await FlameAudio.audioCache.loadAll(const [
        'draw_shing.wav',
        'feint_cloth.wav',
        'slash_heavy.wav',
        'wind_loop.wav',
        'heartbeat_tense.wav',
        'jingle_victory.wav',
        'jingle_defeat.wav',
      ]);
      _cue = await FlameAudio.createPool(
        'draw_shing.wav',
        minPlayers: 2,
        maxPlayers: 4,
      );
      _slash = await FlameAudio.createPool(
        'slash_heavy.wav',
        minPlayers: 2,
        maxPlayers: 4,
      );
      _feint = await FlameAudio.createPool(
        'feint_cloth.wav',
        minPlayers: 2,
        maxPlayers: 3,
      );
      _loaded = true;
    } catch (e) {
      debugPrint('AudioManager.load failed: $e');
    }
  }

  void playCue() => _safe(() => _cue?.start());
  void playSlash() => _safe(() => _slash?.start());
  void playFeint() => _safe(() => _feint?.start(volume: 0.7));

  /// Match-end sting. Plays once, over the (ducked) music.
  void playJingle({required bool won}) => _safe(
    () => !enabled
        ? null
        : FlameAudio.play(
            won ? 'jingle_victory.wav' : 'jingle_defeat.wav',
            volume: 0.9,
          ),
  );

  /// Start both loops at volume 0 so changing the mix later has no start-up
  /// latency. Safe to call repeatedly.
  Future<void> startAmbience() async {
    if (!_loaded || _loopsRunning) return;
    _loopsRunning = true;
    try {
      _wind = await FlameAudio.loop('wind_loop.wav', volume: 0);
      _heart = await FlameAudio.loop('heartbeat_tense.wav', volume: 0);
    } catch (e) {
      debugPrint('AudioManager.startAmbience failed: $e');
      _loopsRunning = false;
    }
  }

  /// [tension] 0..1 over the standoff: the longer the wait, the quieter the
  /// wind and the louder the heartbeat.
  void setTension(double tension) {
    final t = tension.clamp(0.0, 1.0);
    final wind = _windMax * (1 - 0.9 * t);
    final heart = _heartMax * math.pow(t, 1.5);
    _safe(() => _wind?.setVolume(wind));
    _safe(() => _heart?.setVolume(heart.toDouble()));
  }

  /// Total silence: the beat right before the cue lands.
  void silence() {
    _safe(() => _wind?.setVolume(0));
    _safe(() => _heart?.setVolume(0));
  }

  /// Wind comes back gently between rounds.
  void relax() {
    _safe(() => _wind?.setVolume(_windMax * 0.6));
    _safe(() => _heart?.setVolume(0));
  }

  Future<void> pauseAmbience() async {
    silence();
    _safe(() => _wind?.pause());
    _safe(() => _heart?.pause());
  }

  Future<void> resumeAmbience() async {
    _safe(() => _wind?.resume());
    _safe(() => _heart?.resume());
  }

  Future<void> dispose() async {
    _loopsRunning = false;
    _safe(() => _wind?.dispose());
    _safe(() => _heart?.dispose());
    _safe(() => _cue?.dispose());
    _safe(() => _slash?.dispose());
    _safe(() => _feint?.dispose());
    _wind = _heart = null;
    _cue = _slash = _feint = null;
  }

  void _safe(Object? Function() f) {
    try {
      final r = f();
      if (r is Future) {
        r.catchError((Object e) {
          debugPrint('audio error: $e');
          return null;
        });
      }
    } catch (e) {
      debugPrint('audio error: $e');
    }
  }
}

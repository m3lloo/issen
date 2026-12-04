import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/widgets.dart';

enum MusicTrack {
  menu('menu_theme.wav'),
  battle('battle_theme.wav');

  const MusicTrack(this.file);
  final String file;
}

/// One looping music track at a time, with smooth fades. Survives screen
/// changes (it is a singleton), pauses when the app is backgrounded, and
/// swallows audio errors so a missing backend never breaks the game.
class MusicManager with WidgetsBindingObserver {
  MusicManager._();
  static final MusicManager instance = MusicManager._();

  /// Tests switch this off so no platform audio is touched.
  static bool enabled = true;

  AudioPlayer? _player;
  MusicTrack? _track;
  double _vol = 0;
  double _target = 0;
  Timer? _timer;
  int _gen = 0;
  bool _observing = false;
  bool _backgrounded = false;

  MusicTrack? get track => _track;

  /// Start [track] (fading in). If it is already playing, just fade to [volume].
  Future<void> play(
    MusicTrack track, {
    double volume = 0.6,
    int fadeMs = 800,
  }) async {
    if (!enabled) return;
    if (_track == track && _player != null) {
      fadeTo(volume, fadeMs);
      return;
    }
    final gen = ++_gen;
    _track = track;
    _timer?.cancel();
    final old = _player;
    _player = null;
    try {
      await old?.stop();
      await old?.dispose();
      final p = await FlameAudio.loopLongAudio(track.file, volume: 0);
      if (gen != _gen) {
        await p.dispose();
        return;
      }
      _player = p;
      _vol = 0;
      _observe();
      if (_backgrounded) await p.pause();
      fadeTo(volume, fadeMs);
    } catch (e) {
      debugPrint('MusicManager.play failed: $e');
    }
  }

  /// Linear fade of the current track's volume.
  void fadeTo(double target, int ms) {
    _target = target.clamp(0.0, 1.0);
    _timer?.cancel();
    final p = _player;
    if (p == null) return;
    if (ms <= 0) {
      _vol = _target;
      _set(p);
      return;
    }
    const tick = 40;
    final step = (_target - _vol) / (ms / tick);
    if (step == 0) return;
    _timer = Timer.periodic(const Duration(milliseconds: tick), (t) {
      _vol += step;
      final done = step > 0 ? _vol >= _target : _vol <= _target;
      if (done) {
        _vol = _target;
        t.cancel();
      }
      _set(p);
    });
  }

  void _set(AudioPlayer p) {
    try {
      p.setVolume(_vol.clamp(0.0, 1.0)).catchError((Object e) {
        debugPrint('music volume error: $e');
      });
    } catch (e) {
      debugPrint('music volume error: $e');
    }
  }

  Future<void> stop({int fadeMs = 400}) async {
    fadeTo(0, fadeMs);
    final gen = ++_gen;
    await Future<void>.delayed(Duration(milliseconds: fadeMs + 50));
    if (gen != _gen) return;
    try {
      await _player?.stop();
    } catch (_) {}
    _track = null;
  }

  void _observe() {
    if (_observing) return;
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    try {
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        _backgrounded = true;
        _player?.pause();
      } else if (state == AppLifecycleState.resumed) {
        _backgrounded = false;
        _player?.resume();
      }
    } catch (e) {
      debugPrint('music lifecycle error: $e');
    }
  }
}

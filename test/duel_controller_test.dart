import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:issen/core/duel_constants.dart';
import 'package:issen/game/duel_controller.dart';

class _Fake {
  int us = 0;
  late final DuelController duel;
  bool? won;
  int? ms;
  String? reason;
  int rounds = 0;

  _Fake({int seed = 1}) {
    duel = DuelController(rng: Random(seed), clockUs: () => us);
    duel.onRoundEnded = (w, m, r) {
      won = w;
      ms = m;
      reason = r;
      rounds++;
    };
  }

  void advanceMs(int ms) {
    for (var i = 0; i < ms; i++) {
      us += 1000;
      duel.tick();
    }
  }

  /// Tick 1 ms at a time until [target] state (max 30 s).
  void advanceTo(DuelState target) {
    for (var i = 0; i < 30000 && duel.state != target; i++) {
      advanceMs(1);
    }
    expect(duel.state, target);
  }

  /// Run to an armed cue (as the game's post-frame callback would).
  void toArmedCue() {
    advanceTo(DuelState.cue);
    duel.cueFramePresented();
  }

  void start({int base = 300, int variance = 0, int feints = 0}) => duel
      .startRound(baseReactionMs: base, varianceMs: variance, feints: feints);
}

void main() {
  test('touch during intro is ignored', () {
    final f = _Fake()..start();
    f.advanceMs(300);
    expect(f.duel.state, DuelState.intro);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.duel.state, DuelState.intro);
    expect(f.rounds, 0);
  });

  test('false start in standoff loses', () {
    final f = _Fake()..start();
    f.advanceTo(DuelState.standoff);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, false);
    expect(f.ms, 0);
    expect(f.duel.state, DuelState.resolve);
  });

  test('false start in feint loses', () {
    final f = _Fake()..start(feints: 1);
    f.advanceTo(DuelState.feint);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, false);
    expect(f.reason, contains('False start'));
  });

  test('touch on the cue frame before it is presented is a false start', () {
    final f = _Fake()..start();
    f.advanceTo(DuelState.cue);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, false);
    expect(f.reason, contains('False start'));
  });

  test('too early (< 100 ms after cue) loses', () {
    final f = _Fake()..start();
    f.toArmedCue();
    f.advanceMs(minValidReactionMs - 1);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, false);
    expect(f.reason, contains('Too early'));
  });

  test('exactly 100 ms after cue is valid and wins', () {
    final f = _Fake()..start(base: 300);
    f.toArmedCue();
    f.advanceMs(minValidReactionMs);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, true);
    expect(f.ms, minValidReactionMs);
  });

  test('win: 200 ms vs AI 300 ms', () {
    final f = _Fake()..start(base: 300);
    f.toArmedCue();
    f.advanceMs(200);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.won, true);
    expect(f.ms, 200);
  });

  test('latency offset is subtracted from the player time', () {
    final f = _Fake()..start(base: 300);
    f.duel.latencyOffsetMs = 50;
    f.toArmedCue();
    f.advanceMs(200);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.ms, 150);
  });

  test('strike at or after the AI deadline loses', () {
    final f = _Fake()..start(base: 300);
    f.toArmedCue();
    f.advanceMs(299);
    // Strike stamped exactly at the deadline, before tick would end the round.
    f.duel.onPlayerStrike(f.duel.nowUs + 1000);
    expect(f.won, false);
    expect(f.reason, contains('Too slow'));
  });

  test('no touch: too slow after aiReactionMs', () {
    final f = _Fake()..start(base: 300);
    f.toArmedCue();
    f.advanceMs(299);
    expect(f.rounds, 0);
    f.advanceMs(2);
    expect(f.won, false);
    expect(f.reason, contains('Too slow'));
  });

  test('touches during resolve are ignored', () {
    final f = _Fake()..start();
    f.advanceTo(DuelState.standoff);
    f.duel.onPlayerStrike(f.duel.nowUs);
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.rounds, 1);
  });

  test('resolve ends and fires onResolveFinished', () {
    final f = _Fake()..start();
    var finished = false;
    f.duel.onResolveFinished = () => finished = true;
    f.advanceTo(DuelState.standoff);
    f.duel.onPlayerStrike(f.duel.nowUs);
    f.advanceMs(resolveMs + 5);
    expect(finished, true);
    expect(f.duel.state, DuelState.idle);
  });

  test('feints happen before the cue', () {
    final f = _Fake()..start(feints: 2);
    var feints = 0;
    f.duel.onFeint = () => feints++;
    f.advanceTo(DuelState.cue);
    expect(feints, 2);
  });

  test('abort returns to idle and ignores later touches', () {
    final f = _Fake()..start();
    f.advanceTo(DuelState.standoff);
    f.duel.abort();
    f.duel.onPlayerStrike(f.duel.nowUs);
    expect(f.duel.state, DuelState.idle);
    expect(f.rounds, 0);
  });

  test('AI jitter stays within base +/- variance', () {
    final f = _Fake(seed: 7);
    var sawLow = false, sawHigh = false;
    for (var i = 0; i < 500; i++) {
      f.start(base: 340, variance: 15);
      final v = f.duel.aiReactionMs;
      expect(v, inInclusiveRange(325, 355));
      if (v == 325) sawLow = true;
      if (v == 355) sawHigh = true;
    }
    expect(sawLow && sawHigh, true);
  });

  test('standoff length is within 1.5-4.5 s', () {
    for (var seed = 0; seed < 20; seed++) {
      final f = _Fake(seed: seed)..start();
      f.advanceTo(DuelState.standoff);
      final startMs = f.us ~/ 1000;
      f.advanceTo(DuelState.cue);
      final len = f.us ~/ 1000 - startMs;
      expect(len, inInclusiveRange(standoffMinMs, standoffMaxMs + 1));
    }
  });
}

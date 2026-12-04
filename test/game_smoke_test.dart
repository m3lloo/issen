import 'dart:math';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:issen/core/audio_manager.dart';
import 'package:issen/core/music_manager.dart';
import 'package:issen/game/ai_profile.dart';
import 'package:issen/game/duel_controller.dart';
import 'package:issen/game/issen_game.dart';
import 'package:issen/ui/screens/fighter_select_screen.dart';

Future<IssenGame> boot(
  WidgetTester tester, {
  int player = 0,
  int seed = 3,
}) async {
  final game = IssenGame(
    player: AiProfile.roster[player],
    opponents: AiProfile.ladderFor(player),
    rng: Random(seed),
  );
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(width: 960, height: 540, child: GameWidget(game: game)),
    ),
  );
  for (var i = 0; i < 100 && !game.isLoaded; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 40));
    await tester.pump();
  }
  expect(game.isLoaded, true);
  return game;
}

Future<void> until(WidgetTester tester, IssenGame g, DuelState s) async {
  for (var i = 0; i < 1500 && g.duel.state != s; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
  }
  expect(g.duel.state, s);
}

Future<void> untilRound(
  WidgetTester tester,
  IssenGame g,
  int round,
  DuelState s,
) async {
  for (var i = 0; i < 2500; i++) {
    if (g.match.round == round && g.duel.state == s) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await tester.pump(const Duration(milliseconds: 10));
  }
  fail(
    'never reached round $round / $s (at round ${g.match.round}, ${g.duel.state})',
  );
}

void main() {
  setUpAll(() {
    AudioManager.enabled = false;
    MusicManager.enabled = false;
  });

  test('roster has five fighters and a four-foe ladder in order', () {
    expect(AiProfile.roster.length, 5);
    final names = AiProfile.roster.map((f) => f.name).toSet();
    expect(names.length, 5);
    for (var i = 0; i < 5; i++) {
      final ladder = AiProfile.ladderFor(i);
      expect(ladder.length, 4);
      expect(ladder.contains(AiProfile.roster[i]), false);
      // easiest (slowest AI) first
      for (var k = 1; k < ladder.length; k++) {
        expect(ladder[k].baseMs, lessThan(ladder[k - 1].baseMs));
      }
    }
  });

  testWidgets('a lost match shows the summary; PLAY AGAIN clears it', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final g = await boot(tester);
      // Lose two rounds by false-starting in the standoff.
      for (var r = 1; r <= 2; r++) {
        await untilRound(tester, g, r, DuelState.standoff);
        g.onPlayerPointerDown(g.duel.nowUs);
        expect(g.match.aiWins, r);
      }
      for (var i = 0; i < 400 && g.summary.value == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 10));
      }
      final s = g.summary.value!;
      expect(s.won, false);
      expect(s.aiWins, 2);
      expect(s.hasNext, false);
      expect(s.opponent.name, AiProfile.ladderFor(0).first.name);

      g.playAgain();
      expect(g.summary.value, isNull);
      expect(g.match.playerWins + g.match.aiWins, 0);
      expect(g.duel.state, DuelState.intro);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('winning twice offers NEXT FOE and advances the ladder', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final g = await boot(tester, seed: 9);
      final first = g.opponent.name;
      for (var r = 0; r < 2; r++) {
        await untilRound(tester, g, r + 1, DuelState.cue);
        g.duel.cueFramePresented(); // what the post-frame callback does
        await Future<void>.delayed(const Duration(milliseconds: 150));
        g.onPlayerPointerDown(g.duel.nowUs);
        expect(
          g.match.playerWins,
          r + 1,
          reason: 'round ${r + 1} should be a win',
        );
      }
      for (var i = 0; i < 300 && g.summary.value == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 10));
      }
      final s = g.summary.value!;
      expect(s.won, true);
      expect(s.hasNext, true);
      expect(s.bestMs, isNotNull);
      expect(s.averageMs, isNotNull);

      g.nextOpponent();
      expect(g.opponent.name, isNot(first));
      expect(g.summary.value, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('select screen shows all five fighters and starts a duel', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 720);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: FighterSelectScreen()));
    await tester.pump(const Duration(milliseconds: 200));
    final names = AiProfile.roster.map((f) => f.name.toUpperCase()).toList();
    expect(find.text(names.first), findsOneWidget); // hero shows the selection
    // One tile per fighter, labelled by initial; tapping swaps the hero.
    await tester.tap(find.text(names[2].substring(0, 3)).first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(names[2]), findsOneWidget);
    expect(find.text('FIGHT!'), findsOneWidget);
    expect(find.text('BACK'), findsOneWidget);
  });
}

# ISSEN — Final Design & Build Doc (Flutter + Dart + Flame)

> Working title. Rename freely.
> This file is the single source of truth. Claude Code: read all of it before writing any code.

---

## 0. Instructions for Claude Code (read first)

1. **Build one milestone at a time** (Section 11). After each milestone, STOP, summarize what you built, and tell me exactly how to run and test it (commands + what I should see). Do not start the next milestone until I say so.
2. **Do not add scope.** Anything in "Post-MVP" (Section 1) is off-limits until I ask for it.
3. **Do not pin package versions from memory.** Run `flutter pub add flame flame_audio shared_preferences` so the latest compatible versions resolve, then read the changelog if an API doesn't match this doc. If a Flame API differs from the snippets here, follow the installed version and tell me.
4. **Timing fairness is the whole game.** Follow Sections 4, 5 and 12 exactly. If you think a rule is wrong, tell me before changing it.
5. **Art:** all VFX come from the `pixelfx` skill (Section 8). Characters are placeholders/silhouettes until I supply art. Never block gameplay work on art.
6. Ask me before installing anything outside `pubspec.yaml`.

---

## 1. Vision & Scope

**Core hook:** Two warriors face off in silence. Wind. A twitch might be a feint, or the real draw. One touch at the right moment decides life or death.

* **Genre:** High-tension reaction / micro-duel arcade game
* **Platform:** Android first (iOS later). Landscape locked.
* **Stack:** Flutter 3.x, Dart 3.x, Flame
* **Look:** 16-bit pixel art, high contrast, 480×270 virtual canvas, `FilterQuality.none`

### MVP (what we build first)
- One duel loop: intro → standoff → (feints) → cue → result
- Best-of-3 match against **3 opponents** (a short ladder)
- False starts, feints, millisecond readout, best time saved locally
- Hit-stop, screen shake, flash, sound, haptics
- Pixel VFX from pixelfx, silhouette-style characters, 1–3 stages

### Post-MVP (do NOT build until asked)
Sword clash (Tsuba-zeriai) · remaining 4 bosses · 100-Man Kumite · Training Dojo · 2-player split screen · Armory/blade trails · counter-direction grace bonus · latency calibration screen · accessibility mode · iOS release

---

## 2. Decisions Locked (fixes from the first draft)

These replace the original plan wherever they conflict.

| # | Problem in first draft | Final decision |
|---|---|---|
| 1 | `telegraph` was a "no-swipe" state but also showed the cue → players reacting to the cue would be punished as false starts | **No separate telegraph/drawWindow.** One `cue` state. Cue shown (glint + shing) → timer starts → swipe after it is valid. Swiping **before** the cue = false start. |
| 2 | "Window" logic was confusing | The AI "strikes" `aiReactionMs` after the cue. **Player wins if `playerMs` < `aiReactionMs`.** If the player hasn't touched by then, the AI wins. |
| 3 | Clash margin was 25 ms in the doc, 20 ms in code; `clash` state had no exit | One constant: `clashWindowMs = 25`. `clash` has a 450 ms timeout that ends the round (lose on timeout). Clash is Post-MVP; until then a narrow win/loss is decided by `playerMs < aiReactionMs`. |
| 4 | Reaction was measured when the swipe passed a distance threshold (adds ~30–60 ms of unfair lag) | Reaction time is stamped at **pointer-down** (first touch). The swipe is only for direction (clash, counters later). A tap counts as a strike in the MVP. |
| 5 | Boss reaction times of 145–190 ms are beyond human touch reaction | Retuned to 380 → 215 ms (Section 7). Average touch reaction is roughly 250–300 ms; 200 ms or less is elite. |
| 6 | Hit-stop via `timeScale` would also slow the state-machine timers | The duel state machine runs on a **wall-clock `Stopwatch`**, never on `dt`. Hit-stop only scales **visual** `dt`. |
| 7 | Guessing early (< human minimum) was rewarded | Touches less than **100 ms after the cue** count as a false start ("anticipated"). Tunable constant. |
| 8 | Scope: 7 bosses, 4 modes, 2P, armory = months of work | MVP first (above). |
| 9 | `google_fonts` needs network at runtime | Bundle one pixel font as an asset (e.g., Press Start 2P or Silkscreen, both open font licenses). |
| 10 | Cue timestamp ignored when the cue frame actually reached the screen | Cue time is stamped in a **post-frame callback** after the cue frame is built, plus a tunable `latencyOffsetMs` (Section 5). |

---

## 3. Project Setup

* Flutter + Dart 3. Install the Flutter SDK per docs.flutter.dev (Windows install guide) and Android Studio for the Android SDK. Run `flutter doctor` until it's clean.
* **Test on a real Android phone** (USB debugging) for any timing work. Emulators add input and display lag and make reaction numbers meaningless.
* `flutter create issen`, then `flutter pub add flame flame_audio shared_preferences`.
* `main.dart`: lock landscape (`SystemChrome.setPreferredOrientations([landscapeLeft, landscapeRight])`) and `SystemUiMode.immersiveSticky`.

### Pixel-perfect rendering
* Virtual canvas **480×270** via `CameraComponent.withFixedResolution(width: 480, height: 270)`.
* **Integer scaling:** wrap `GameWidget` in a centered `SizedBox` whose size is `480*k × 270*k` physical pixels, where `k = max(1, floor(min(screenPxW/480, screenPxH/270)))` and logical size = physical / `devicePixelRatio`. Fill the leftover bars with the ink-black background color.
* Every `Sprite`/`SpriteAnimation` paint uses `filterQuality = FilterQuality.none` and `isAntiAlias = false`.
* Camera shake offsets must be whole pixels (round them).

---

## 4. Duel Rules & State Machine

`DuelController` is a **plain Dart class** (no Flame dependency), driven by a wall-clock `Stopwatch`. It is ticked once per frame by the game but never uses `dt`.

```
idle → intro → standoff ⇄ feint → cue → resolve → idle
                                   ↘ clash (post-MVP) ↗
```

| State | Duration | What happens |
|---|---|---|
| `intro` | 1.2 s | Warriors take their marks, banner "ROUND n". **Touches ignored.** |
| `standoff` | random 1.5–4.5 s | Silence, wind, bells. Touch = **false start** (instant loss). |
| `feint` | 0.35 s | Opponent twitches (hilt, foot, eyes) with a muted decoy sound (cloth rustle; never the true "shing"). Touch = **false start**. After a feint, return to `standoff` for 0.9–2.2 s. |
| `cue` | until `aiReactionMs` after the cue is on screen | Glint + "shing" at the same instant. Timer starts when the cue frame has been presented. Touch before the cue is armed or <100 ms after → false start. Otherwise compare with `aiReactionMs`. |
| `resolve` | 1.8 s | Hit-stop, slash, result banner ("178 ms"), pips update, then next round or match end. |

**Outcome table (at the moment of a valid touch, `playerMs` = ms after cue minus `latencyOffsetMs`):**

| Condition | Result |
|---|---|
| Touch during `standoff`/`feint` | False start → lose |
| `playerMs` < 100 | "Too early" → lose |
| `100 ≤ playerMs < aiReactionMs` | **Win** ("Clean Cut") |
| No touch by `aiReactionMs` | Lose ("Too slow") |

**Per-round AI jitter:** `aiReactionMs = base + random(−variance..+variance)` so the AI never strikes at the exact same millisecond.

**Match:** best of 3 (first to 2). A false start loses the round.

---

## 5. Timing & Input Spec (critical)

1. **One clock:** a single `Stopwatch` (monotonic). Never `DateTime.now()`. Never frame counts. Never `dt` for logic.
2. **Input stamp:** use a Flutter `Listener` around `GameWidget`. In `onPointerDown`, the **first line** reads `final t = duel.nowUs;`, then passes it on. Do not stamp inside Flame's higher-level tap callbacks (they add delay).
3. **Cue stamp:** when the controller enters `cue` it calls `onCue` (presenter shows glint, plays shing). The game schedules `WidgetsBinding.instance.addPostFrameCallback((_) => duel.cueFramePresented())`. That callback sets the cue time and the AI deadline. Touches that arrive before that callback are false starts.
4. **`latencyOffsetMs`:** a tunable constant (default 0) subtracted from `playerMs` to compensate display + input latency. A calibration screen ("tap when the flash appears" ×10, take the median) is Post-MVP; leave the hook in.
5. **Primary pointer only:** track the first pointer id; ignore other fingers.
6. **No input buffering:** only `onPointerDown` events that occur during `standoff`/`feint`/`cue` count. A finger still held from the intro generates no new down event, so it can't cause a false start.
7. **Swipe direction:** on pointer-up, `delta = up − down`; if `|delta| ≥ 28 dp`, direction = dominant axis (left/right/up/down). Used for the swipe trail now, clash/counters later.
8. **Refresh rates:** all logic is wall-clock, so 60 Hz and 120 Hz behave identically. Only visual animation uses `dt`.
9. **App lifecycle:** if the app is paused/backgrounded during a round, abort the round and restart it (never let the clock run through a pause).
10. **Debug overlay (dev builds):** show the last `reactionMs`, state, and `aiReactionMs` on screen so timing can be verified on a real phone.

---

## 6. Game Feel (Juice) Spec

* **Hit-stop:** on the lethal cut, set a **visual** time scale of 0.05 for 0.12 s real time, then back to 1.0. The `DuelController` is unaffected (wall-clock). Implement in `IssenGame.update(dt)`: `super.update(dt * _timeScale)`.
* **Silhouette flash:** 6 frames (≈0.1 s): stark white/crimson background, black character silhouettes.
* **Slash arc** and **hit flash** from pixelfx (Section 8).
* **Camera shake:** 2–3 px, whole pixels, decays in ~0.2 s.
* **Haptics:** `HapticFeedback.lightImpact()` on a feint, `HapticFeedback.heavyImpact()` on the lethal cut.
* **Swipe trail:** a short tapering ink/steel ribbon (~150 ms) following the finger.
* **Anticipation (cheap and powerful):** the longer the standoff, the quieter the mix; a heartbeat fades in. Silence before the cue is what makes the cue hit.

---

## 7. Opponents (base AI strike time after the cue)

Stored as data in `ai_profile.dart` so they can be tuned without touching logic. **Playtest and adjust.** Show the player's own average on the result screen to help tune.

| # | Opponent | Stage | `base ms` | Variance | Feints | Tell |
|---|---|---|---|---|---|---|
| 1 | Kenji, Bamboo Initiate | Misty Bamboo Grove | 380 | ±15 | 0 | Wide, obvious shoulder drop |
| 2 | Hana, Shrine Dancer | Sakura Courtyard | 340 | ±15 | 0–1 | Petals swirl faster before the draw |
| 3 | Goro, Iron Monk | Rainy Stone Bridge | 305 | ±15 | 1 | Heavy foot-stomp feint with a camera nudge |
| 4 | Kage, Viper Twin *(post-MVP)* | Moonlit Rooftops | 275 | ±12 | 1–2 | Fast double-twitch feint |
| 5 | Lady Yuki *(post-MVP)* | Blizzard Pass | 250 | ±12 | 1 | Snow obscures motion; audio + eye glint |
| 6 | General Takeda *(post-MVP)* | Burning Keep | 230 | ±10 | 2 | Embers rise on feints, flames flare on the true draw |
| 7 | Blind Master Mushin *(post-MVP)* | Eclipse Void | 215 | ±10 | 0–2 | No body tell; only a tiny glint and a chime |

**MVP ladder = opponents 1–3.**

---

## 8. Pixel Art Pipeline (pixelfx skill)

**What pixelfx is:** an open-source (MIT) library of 244 pixel-art effects, each a small piece of code, plus a Claude Code skill that makes new ones the way a pixel artist works: draft, render, look, refine. It exports transparent **sprite sheets (PNG) + an Aseprite-style JSON** (frame rects, durations, and `meta.pixelfx` with fps, loop, columns, pivot) for any engine. Repo: https://github.com/patch-gg/pixelfx

**What pixelfx does NOT do:** it does not generate custom character art. It makes **effects** (slashes, impacts, sparks, weather, UI, transitions). It also contains a stock grey "dummy" character used to act out moves. See "Characters" below.

### 8.1 One-time setup (outside the Flutter project)
```
winget install OpenJS.NodeJS.LTS
winget install Git.Git
git clone https://github.com/patch-gg/pixelfx art-tools/pixelfx
cd art-tools/pixelfx
npm install
```
Then, inside Claude Code, install the skill:
```
/plugin marketplace add patch-gg/pixelfx
/plugin install pixelfx@pixelfx
```
If the skill can't find the tools, run commands from the cloned `art-tools/pixelfx` folder. Keep this folder **out of** `issen/` so it doesn't bloat the app.

### 8.2 Commands (from the pixelfx README)
```
node tools/render.mjs <category>/<name> --sheet     # transparent sprite sheet PNG + JSON
node tools/render.mjs <category>/<name>             # contact sheet to look at (records/<id>/contact.png)
node tools/render.mjs <category>/<name> --gif       # view motion
node tools/new.mjs   <category>/<name>              # scaffold a NEW custom effect
node tools/check.mjs <category>/<name>              # spills, seams, unseeded randomness, slow frames
node tools/act.mjs   <category>/<name> --sheet      # bake a move incl. the dummy character + target
node tools/sheets.mjs                               # export the whole library to sheets/
```
Palette recolor without touching code:
```
node tools/render.mjs fire/campfire --sheet --opts '{"palette": ["#1a0508","#5c0f18","#a3182a","#e63946","#ff9aa2","#fff1f2"]}'
```
**Workflow for every effect:** render → LOOK at the contact sheet PNG → fix the single worst thing → re-render. Don't ship an effect you haven't looked at. Verify exact effect IDs in `docs/CATALOG.md`; do not guess names.

### 8.3 Game palette (use for all VFX recolors)
* Ink black `#0B0B10`, bone white `#F4EBD9`
* Crimson ramp (dark→bright): `#1a0508 #5c0f18 #a3182a #e63946 #ff9aa2 #fff1f2`
* Gold ramp: `#1a1004 #5a3a08 #b8741a #f2b134 #ffe08a #fffbe6`
* Steel/white ramp: `#10131c #2c3550 #5f6f99 #a9b7d9 #e6ecf8 #ffffff`

### 8.4 Effect plan

| Game need | pixelfx source | Notes |
|---|---|---|
| **Cue glint** (4-point star on the hilt/eyes, ~0.1 s) | **Custom:** `node tools/new.mjs impacts/cue-glint` | Not in the library. White/gold ramp, one-shot, very readable at 480×270. This is the most important effect in the game. |
| Winning slash arc | `melee/` e.g. double slash, heavy cleave, sword slash | Pick the clearest silhouette; recolor steel/white |
| Lethal hit flash | `impacts/` hit flash, critical hit | Crimson/white |
| Clash sparks *(post-MVP)* | `impacts/` (recolor) or custom `impacts/clash-sparks` | |
| Stage 1 atmosphere | `weather/` falling leaves | Bamboo grove |
| Stage 2 atmosphere | `weather/` cherry blossoms | Petals speed up before Hana draws (code-driven) |
| Stage 3 atmosphere | `water/` rain splash + rain | Stone bridge |
| Embers / fire *(post-MVP)* | `fire/` brazier, campfire | Burning Keep |
| Snow *(post-MVP)* | `weather/` blizzard | Blizzard Pass |
| Round transitions | `transitions/` iris, diamond wipe, burn away | Pick one, reuse |
| Countdown / streak UI | `ui/` countdown, combo counter | Optional |

### 8.5 Importing into Flutter/Flame
* Export sheets to `art-tools/` then **copy** the PNG + JSON into `assets/images/vfx/<category>/`. Register the folder in `pubspec.yaml`.
* Write one small loader, `lib/game/vfx_sheet.dart`: read the JSON (frame rects + durations, `meta.pixelfx` fps/loop/pivot), cut sprites with `Sprite(image, srcPosition, srcSize)`, build a `SpriteAnimation` (e.g., `SpriteAnimation.variableSpriteList` with per-frame step times), and set `filterQuality = FilterQuality.none`. Do not rely on a third-party Aseprite package; the loader is ~40 lines and avoids compatibility surprises.
* A `VfxComponent` plays once at a position (honoring the pivot and flip), then removes itself. Pre-load every sheet in `onLoad()`.
* Effects face right; mirror with `flipX`/negative scale for the opponent on the right.

### 8.6 Characters (honest scope)
* **Phase A (prototype):** colored rectangles.
* **Phase B (looks real, cheap):** **silhouette style**: flat black figures against a bright backdrop with a few poses each: `idle`, `feint` (hilt twitch), `cue` (crouch), `slash`, `fall`. Frame size 64×64. Silhouettes hide weak art and suit the genre. Claude may draw these as simple code-generated pixel shapes using the same render → look → refine loop, but expect to iterate; or I will supply art drawn in Piskel/Aseprite or a license-checked pack.
* **Optional placeholder:** `node tools/act.mjs melee/<id> --sheet` bakes a full attack (wind-up, hit freeze, recovery) with pixelfx's grey dummy character. It's a 24×38 px figure, much smaller than 64×64, so use it only as a stand-in.
* **Status (code-drawn characters):** the supplied sprite sheet was replaced by a procedural skeletal rig (`lib/game/rig/`): one skeleton with IK, tapered/shaded limbs, flowing cloth and a blade trail, drawn crisp with anti-aliasing off. Five fighters (Kenji, Hana, Goro, Kage, Yuki) are just different `FighterLook`s in `lib/game/ai_profile.dart`. Effects (cue glint, hit burst, cut line, sparks) are code-drawn in `vfx_component.dart`. The pixelfx install in 8.1 is now only needed for stages/weather/transitions.
* **Status (audio):** all SFX and music are synthesized by `tools/build_audio.py` and `tools/build_music.py` (no third-party samples); see `assets/audio/LICENSES.md`.
* **License:** pixelfx code and effects are MIT. Keep the license/NOTICE. Do **not** use the "Patch Pixel" font from its gallery (not covered by MIT).

---

## 9. Audio

* Preload everything in `onLoad()`; use `flame_audio` with **low-latency pooled playback** (`FlameAudio.createPool`) for the cue, slash, and feint sounds. Never decode audio inside `update`.
* Android audio output latency is real (often 30–100 ms). The visual cue and the shing are triggered together; use `latencyOffsetMs` (and the later calibration screen) to compensate rather than assuming sync.
* **Files** (short `.wav` for SFX, `.ogg` for loops): `wind_loop`, `heartbeat_tense`, `feint_cloth`, `draw_shing` (piercing, high-frequency: the true cue), `slash_heavy`, `sheath_click`, later `clash_sparks`.
* Use free/CC0 sounds or jsfxr-made effects; note each file's license in `assets/audio/LICENSES.md`.

---

## 10. Project Structure

```
lib/
├── main.dart                  # landscape lock, immersive mode, integer-scale wrapper, Listener
├── core/
│   ├── constants.dart         # 480x270, palette, timings, minValidReactionMs, clashWindowMs
│   ├── audio_manager.dart     # preloaded pools
│   └── storage_service.dart   # shared_preferences: best ms, streak, ladder progress
├── game/
│   ├── issen_game.dart       # FlameGame: camera, visual timeScale (hit-stop), shake, overlays
│   ├── duel_controller.dart   # plain Dart wall-clock state machine (Section 13)
│   ├── ai_profile.dart        # opponent data table
│   ├── vfx_sheet.dart         # pixelfx PNG+JSON loader
│   └── components/
│       ├── samurai_component.dart
│       ├── stage_background.dart
│       ├── vfx_component.dart
│       ├── weather_particles.dart
│       └── swipe_trail.dart
├── models/match_result.dart
└── ui/
    ├── overlays/ (hud, round_result, pause)
    └── screens/ (main_menu, ladder_select)
assets/
├── images/ (characters/, stages/, vfx/)
├── audio/
└── fonts/
```

---

## 11. Milestones (stop after each)

### M0 — Setup (½ day)
Project runs on a real phone, landscape + immersive, 480×270 integer-scaled blank canvas, `flutter doctor` clean.
**Done when:** a colored rectangle appears crisp and centered on my phone.

### M1 — White-box duel (core loop)
`DuelController` + input `Listener` + placeholder rectangles + on-screen state and millisecond readout. Best-of-3 vs one AI, feints, false starts.
**Done when:**
- Touching in `standoff` or `feint` loses the round.
- Touching 100 ms or more after the cue and before the AI deadline wins, and the ms readout is shown.
- Not touching loses ("Too slow").
- Results are the same on 60 Hz and 120 Hz (wall-clock logic).
- Holding a finger through the intro does not cause a false start.

### M2 — Game feel
Hit-stop (visual only), silhouette flash, shake, haptics, audio pools (cue + slash + feint decoy), swipe trail, quiet-before-the-cue mix.
**Done when:** a win feels punchy and the cue is unmistakable even with the screen half-ignored.

### M3 — Pixel art pass
Install pixelfx (8.1). Make the custom **cue glint**, pick slash/hit effects, one stage with weather, silhouette characters, `vfx_sheet.dart` loader. Look at each contact sheet before importing.
**Done when:** one full duel looks like a real game and all VFX use `FilterQuality.none`.

### M4 — Mini ladder + persistence + release build
Opponents 1–3, main menu, ladder select, best reaction time and ladder progress saved, result screen with player average, app icon, Android release build (`flutter build appbundle`).
**Done when:** I can install it on my phone and play 3 opponents end to end.

### Post-MVP (only on request)
Clash · bosses 4–7 · Kumite · Training Dojo · 2P · Armory · counter-direction grace (+20 ms) · calibration screen · accessibility glint shapes · iOS.

---

## 12. Engineering Guardrails

1. Never `DateTime.now()`; never `dt` or frame counts for duel logic. One monotonic `Stopwatch`.
2. Stamp input at `onPointerDown` (first statement). Stamp the cue in a post-frame callback.
3. Pre-load/pre-warm all images, sprite sheets, audio pools, `Paint` objects in `onLoad()`. No allocation, decoding, or file I/O in `update()` during `standoff`/`cue`.
4. Hit-stop scales visuals only.
5. Real-device testing for every timing change; log `reactionMs` to the debug overlay.
6. Integer scaling and whole-pixel shake only.
7. One constant per rule (`minValidReactionMs`, `clashWindowMs`, …) in `constants.dart`; no magic numbers in logic.
8. Abort and restart the round on app pause.
9. Keep `DuelController` free of Flutter/Flame imports so it can be unit-tested. Write unit tests for: false start in standoff, false start in feint, too-early (<100 ms), win, too-slow, and jitter bounds.

---

## 13. Starter Core: `duel_controller.dart`

Plain Dart 3. Drive it by calling `tick()` every frame from the game and `onPlayerStrike(t)` from the pointer-down handler.

```dart
import 'dart:math';

enum DuelState { idle, intro, standoff, feint, cue, clash, resolve }
enum SwipeDir { left, right, up, down }

class DuelController {
  DuelController({Random? rng}) : _rng = rng ?? Random();

  // ---- Tunables (move to constants.dart) ----
  static const int minValidReactionMs = 100;
  static const int clashWindowMs = 25;
  static const int clashPromptMs = 450;
  static const int feintMs = 350;

  final Random _rng;
  final Stopwatch _clock = Stopwatch()..start(); // monotonic; the ONLY time source

  bool clashEnabled = false;   // post-MVP
  int latencyOffsetMs = 0;     // display + input latency compensation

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
  void Function()? onFeint;   // play decoy animation + muted cloth sound
  void Function()? onCue;     // show glint + play "shing"; game must then call cueFramePresented()
  void Function(SwipeDir)? onClash;
  void Function(bool playerWon, int reactionMs, String reason)? onRoundEnded;
  void Function()? onResolveFinished;

  int get nowUs => _clock.elapsedMicroseconds;
  int get _nowMs => _clock.elapsedMilliseconds;

  void startRound({
    required int baseReactionMs,
    required int varianceMs,
    required int feints,
  }) {
    final jitter = varianceMs == 0 ? 0 : _rng.nextInt(varianceMs * 2 + 1) - varianceMs;
    aiReactionMs = baseReactionMs + jitter;
    _feintsLeft = feints;
    _cueArmed = false;
    _enter(DuelState.intro, 1200);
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

  /// Call once per frame. Uses wall-clock time only; ignores dt on purpose.
  void tick() {
    final now = _nowMs;
    switch (state) {
      case DuelState.intro:
        if (now >= _stateEndMs) _enter(DuelState.standoff, 1500 + _rng.nextInt(3001));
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
        if (now >= _stateEndMs) _enter(DuelState.standoff, 900 + _rng.nextInt(1301));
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
    _enter(DuelState.cue, 10000); // placeholder; real deadline is set in cueFramePresented()
    onCue?.call();
  }

  /// Call from WidgetsBinding.instance.addPostFrameCallback after onCue.
  void cueFramePresented() {
    if (state != DuelState.cue) return; // a false start already ended the round
    _cueUs = _clock.elapsedMicroseconds;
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

  /// Post-MVP. `pressedAtUs` = nowUs stamped at that swipe's pointer-down.
  /// Ignores the swipe from the press that caused the clash.
  void onSwipe(SwipeDir dir, int pressedAtUs) {
    if (state == DuelState.clash && pressedAtUs > _clashStartUs && dir == _clashDir) {
      _endRound(true, 0, 'Clash won!');
    }
  }

  void _endRound(bool playerWon, int reactionMs, String reason) {
    _cueArmed = false;
    _enter(DuelState.resolve, 1800);
    onRoundEnded?.call(playerWon, reactionMs, reason);
  }
}
```

### Wiring snippets

```dart
// main.dart (concept): stamp first, then act
Listener(
  onPointerDown: (e) {
    final t = game.duel.nowUs;                 // FIRST LINE
    if (_activePointer != null) return;        // primary pointer only
    _activePointer = e.pointer;
    _downPos = e.localPosition;
    _downUs = t;
    game.duel.onPlayerStrike(t);
  },
  onPointerUp: (e) {
    if (e.pointer != _activePointer) return;
    _activePointer = null;
    final d = e.localPosition - _downPos;
    if (d.distance >= 28) {
      final dir = d.dx.abs() > d.dy.abs()
          ? (d.dx > 0 ? SwipeDir.right : SwipeDir.left)
          : (d.dy > 0 ? SwipeDir.down : SwipeDir.up);
      game.duel.onSwipe(dir, _downUs);
    }
  },
  child: GameWidget(game: game),
)
```

```dart
// issen_game.dart (concept)
class IssenGame extends FlameGame {
  final duel = DuelController();
  double _timeScale = 1.0;
  double _hitStopLeft = 0; // real seconds

  @override
  Future<void> onLoad() async {
    duel.onCue = () {
      // show glint, play shing now...
      WidgetsBinding.instance.addPostFrameCallback((_) => duel.cueFramePresented());
    };
    // preload images, sprite sheets, audio pools here
  }

  void hitStop({double seconds = 0.12, double scale = 0.05}) {
    _timeScale = scale;
    _hitStopLeft = seconds;
  }

  @override
  void update(double dt) {
    duel.tick();                       // wall-clock logic, never scaled
    if (_hitStopLeft > 0) {
      _hitStopLeft -= dt;              // real dt
      if (_hitStopLeft <= 0) _timeScale = 1.0;
    }
    super.update(dt * _timeScale);     // visuals only
  }
}
```

---

## 14. First Prompt to Paste into Claude Code

```
Read PLAN.md completely. We are building Issen with Flutter + Dart + Flame.

Start with M0 only: create the Flutter project, add the packages with `flutter pub add` (do not pin versions from memory), lock landscape + immersive mode, build the 480x270 integer-scaled Flame canvas with FilterQuality.none, and show one crisp colored rectangle. Then STOP and tell me exactly how to run it on my Android phone and what I should see.

Do not start M1 until I say so. When we reach M1, use the DuelController in Section 13 as the starting point, and tell me if any Flame API in the snippets doesn't match the installed version.
```
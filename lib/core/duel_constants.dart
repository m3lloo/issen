// Pure Dart (no Flutter/Flame imports) so DuelController stays unit-testable.
// One constant per rule (PLAN.md section 12.7).

/// Touches closer than this to the cue count as a guess ("anticipated").
const int minValidReactionMs = 100;

/// Post-MVP clash window.
const int clashWindowMs = 25;
const int clashPromptMs = 450;

const int introMs = 1200;
const int standoffMinMs = 1500;
const int standoffMaxMs = 4500;
const int feintMs = 350;
const int postFeintMinMs = 900;
const int postFeintMaxMs = 2200;
const int resolveMs = 1800;

/// Placeholder cue deadline used until the cue frame has been presented.
const int cueUnarmedMs = 10000;

/// Display + input latency compensation, subtracted from the player's time.
const int defaultLatencyOffsetMs = 0;

/// Best of 3: first to this many round wins takes the match.
const int roundsToWin = 2;

/// Swipe distance (dp) for a direction to register (used from M2 on).
const double swipeMinDp = 28;

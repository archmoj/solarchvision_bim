// "Music from weather" sonification - turns the ensemble/climate
// statistics engine this app already computes (normal.pde,
// averagedScenarioValues.pde, findScenarioCloseToDailyStatistic.pde)
// into MIDI pitches, one interval (column) at a time - exported as
// Standard MIDI Files (exportSonificationMidi.pde, for playback) and
// as MusicXML scores (exportSonificationMusicXML.pde, for real
// engraved sheet music in notation software), both built from this
// exact same pitch data so they're always two renderings of the same
// music, never two independently-computed ones. Seven modes, chosen per
// export, decide which of the 5 reference stats sound and how they're
// placed in time and pitch:
//
//   Absolute: a single-voice melody sweeping Min up to Max and back
//   down (all 5 reference stats, SONIFICATION_MELODY_LANE_ORDER below)
//   mapped onto one continuous scale, no lanes - every stat's real
//   value lands on the same fixed register using whichever LAYER is
//   currently selected's own chart-axis bounds (drawTimeGrid()'s own
//   low/high, viewport2D.pde - LAYER.verticalUnitScale/
//   verticalUnitOffset/verticalNegativePadding - see
//   sonificationLayerRange() below), so an interval where the normals
//   genuinely cluster together sounds like a cluster of close pitches,
//   not five notes forced into five separate registers regardless of
//   how close they really are.
//
//   Normalized: the same single-voice melody shape as Absolute, but
//   each of the 5 reference stats instead gets its own fixed octave
//   lane (SONIFICATION_STAT_ORDER below), placed within its own lane by
//   how it sits between THIS INTERVAL'S OWN min/max - so Min always
//   lands on its lane's own floor, and Max always lands exactly one
//   octave above its own lane's floor (the same pitch class, by
//   construction, since Max's actual value IS that interval's max).
//
//   Overlaid: Absolute and Normalized's own melodies, both at once -
//   the same 8-step Min-to-Max-and-back sweep as those two
//   (SONIFICATION_MELODY_LANE_ORDER below), but every step sounds BOTH
//   pitch-mapping options for that step's own lane/value together
//   (Option B/Absolute's shared scale and Option A/Normalized's own
//   lane, sonifyPitchOptionB()/A() below) rather than choosing one,
//   staying on the exact same per-step timing either option alone
//   already uses (sonificationVoicesPerStep() below is what lets the
//   export loop and the piano-roll panel both stack 2 simultaneous
//   notes per step without otherwise touching that timing). Lets a
//   cluster that reads as "huddled" under Absolute and "spread across
//   its own lanes" under Normalized be heard as both readings
//   simultaneously, rather than having to re-export/re-watch the panel
//   twice to compare them.
//
//   Overlapped: Overlaid's own two-readings-at-once idea, but swept
//   across a shorter, Min/Max-free shape instead of the full 8-step
//   sweep - just the 3 "middle" lanes (Leaning Low, Well-tempered,
//   Leaning High - the same lanes Chord mode (below) uses, SONIFICATION_
//   CHORD_LANE_ORDER below), visited Leaning Low -> Well-tempered ->
//   Leaning High -> Well-tempered (SONIFICATION_OVERLAPPED_LANE_ORDER
//   below) - 4 steps, not symmetric: unlike every other sweep here it
//   does NOT return all the way back down to where it started, ending
//   on Well-tempered instead of Leaning Low. Min/Max are left out for
//   the same reason Chord leaves them out (comment below). Every step
//   still sounds both Option B/Absolute's and Option A/Normalized's
//   own pitch together, exactly like Overlaid (sonificationVoicesPerStep()
//   below returns 2 for this mode too) - the difference from Overlaid
//   is purely which/how-many lanes are swept, not how a step itself
//   sounds. 4 steps per column also means this mode's own MusicXML
//   notation (exportSonificationMusicXML.pde) writes one quarter note
//   per step rather than an eighth note - 4 quarter notes fill a 4/4
//   measure exactly, the same "notes-per-step divide the measure
//   evenly" rule Absolute/Normalized/Overlaid's own 8 eighth notes
//   already follow, just at half the step count.
//
//   Chord: the 3 "middle" reference stats only (Leaning Low,
//   Well-tempered, Leaning High - SONIFICATION_CHORD_LANE_ORDER below;
//   Min/Max are left out, since Normalized's own per-lane placement
//   already pins those two to a fixed floor/floor+12 wherever the data
//   moves, so a chord built from them would add nothing Normalized's
//   own melody doesn't already show), sounded together as one
//   simultaneous block chord spanning the whole interval rather than
//   swept sequentially - same per-lane octave placement as Normalized
//   (sonifyPitchOptionA() below), just no melody and no per-step delay.
//
//   Chord3: Chord's own "3 middle lanes, sounded together rather than
//   swept" idea, but placed with Option B/Absolute's shared-scale pitch
//   mapping instead of Option A/Normalized's per-lane one - a
//   combination this feature deliberately left out when it only had the
//   3 middle lanes to offer (Chord was always built on Option A, since
//   Option B's whole point is a shared scale across ALL 5 stats, and 3
//   of them placed on that shared scale without Min/Max alongside them
//   to anchor the ends would read as an arbitrary slice of it rather
//   than a deliberate chord). Same lanes, same simultaneous whole-note
//   chord as Chord (SONIFICATION_CHORD_LANE_ORDER above, one voice,
//   <chord/>-marked notes after the first) - the only difference from
//   Chord is which pitch-mapping option places them.
//
//   Chord5: Chord3's own "Option B instead of Option A" idea, but all 5
//   reference stats at once (SONIFICATION_CHORD5_LANE_ORDER below, Min
//   through Max in ascending order) rather than just the 3 middle ones -
//   the combination Chord/Chord3 both leave out Min/Max for. Where
//   Chord leaves Min/Max out because Option A's own per-lane placement
//   already pins them to a fixed floor/floor+octave regardless of the
//   data (comment on Chord above), that reasoning doesn't carry over to
//   Option B: on its one shared scale, Min and Max land wherever the
//   data actually puts them, same as every other note, so leaving them
//   out here would lose real information rather than skip a redundant
//   one. Still one simultaneous whole-note chord, same as Chord/Chord3 -
//   just 5 notes instead of 3.
//
// Both melodic options share the same underlying keyboard: C0 (MIDI 12) to C8 (MIDI
// 108), 8 octaves. C2-C7 (the middle 5 octaves) is the "normal" window
// both options are built around; C1-C2/C0-C1 below and C7-C8 above are
// overflow margin for values outside what's normally expected, reached
// by continuing the exact same linear slope rather than a separate
// rule - clamped at C0/C8 once even that runs out. The margin is
// deliberately asymmetric (2 extra octaves below, 1 above): C8 is the
// genuine physical ceiling of a real piano, so there's no reason to
// reach further up; there's no equivalent hard floor once the true A0
// (only 3 semitones below C1 - not even a clean octave) was dropped as
// not worth drawing, so the low side was free to pick a round, clean
// stopping point instead.
//
// Every function here is pure (no reading of live STUDY/LAYER/
// currentLayerId globals) so this is fully unit-testable without a
// live graphics context - the same split this codebase already uses
// elsewhere (e.g. scenarioTickLabelStride() vs.
// scenarioTickLabelStrideForDraw(), uiCaseBar.pde) for exactly this
// reason. Wiring these to the live, currently-selected data is the
// next step (the actual MIDI export), not this file's job.

int SONIFICATION_C0_MIDI = 12;
int SONIFICATION_C1_MIDI = 24;
int SONIFICATION_C2_MIDI = 36;
int SONIFICATION_C7_MIDI = 96;
int SONIFICATION_C8_MIDI = 108;

// One quarter-note's worth of melody per interval (hourly for
// forecast/typical-day data; one per STUDY.dayIncrement-spaced/
// daysMergedCount-pooled division - 12/year by default - for
// climate-archive/typical-year, reusing those fields as-is rather than
// inventing a separate cadence). Each quarter note is itself divided
// into SONIFICATION_MELODY_SUBDIVISIONS single notes (below), so the
// audible note rate is 8x this BPM figure - brought down in two steps
// from an earlier 120 (MIDI's own implicit default tempo when no tempo
// meta-event is written at all) to 72 and then to 60, because that
// per-note density already makes the melody feel considerably faster
// than the BPM number alone would suggest. A plain constant for now -
// flagged here in case it's ever worth exposing as its own
// value-modifier spinner later, the same way every other tunable in
// this app already is.
int SONIFICATION_TEMPO_BPM = 60;

// The five reference stats this feature sonifies, in ascending lane
// order - NOT all nine STAT_N_* stats (globalVariables.pde)
// normal.pde/averagedScenarioValues.pde compute: M25/M50/M75/Ave are
// left out, matching the 5-note design this whole feature is built
// around.
int[] SONIFICATION_STAT_ORDER = {STAT_N_Min, STAT_N_MidLow, STAT_N_Middle, STAT_N_MidHigh, STAT_N_Max};

// Each interval's own quarter note is divided into this many equal
// melody steps (Absolute/Normalized modes only - Chord mode has no
// subdivisions of its own, see SONIFICATION_CHORD_LANE_ORDER below), a
// single voice sweeping between the 5 reference stats instead of a
// dense 5-note cluster. SONIFICATION_MELODY_LANE_ORDER below gives
// which lane (SONIFICATION_STAT_ORDER's own index, 0-4) plays on each
// of the 8 steps; its own length must match this constant.
int SONIFICATION_MELODY_SUBDIVISIONS = 8;

// The melody's own shape for one interval: up from Min to Max and back
// down to (but not including a repeat of) Min, one lane index
// (SONIFICATION_STAT_ORDER's own index: 0=Min, 1=Leaning Low,
// 2=Well-tempered, 3=Leaning High, 4=Max) per step, 8 steps total -
// Min and Max each visited once, at the bottom and top of the sweep,
// the three lanes in between each visited twice (once rising, once
// falling). The same lane always maps to the same pitch wherever it
// appears in the sweep (sonificationColumnPitches() below looks it up
// once per occurrence, not once per lane), so, e.g., both of a
// interval's two Leaning-High notes (steps 3 and 5) land on the exact
// same pitch.
int[] SONIFICATION_MELODY_LANE_ORDER = {0, 1, 2, 3, 4, 3, 2, 1};

// An alternate shape for that same 8-step melody - up from Min to Max,
// same as SONIFICATION_MELODY_LANE_ORDER above, but instead of mirroring
// straight back down to Min, it dips only to Middle (lane 2) and climbs
// back up through MidHigh to Max a second time, ending ON Max rather
// than back at MidLow. User-requested second shape: {Min, MidLow,
// Middle, MidHigh, Max, Middle, MidHigh, Max} instead of this feature's
// original {Min, MidLow, Middle, MidHigh, Max, MidHigh, Middle, MidLow}.
// Selected per sonificationLaneOrderForMode()'s own melodyShape
// parameter below - SONIFICATION_MELODY_SHAPE_ASCENT picks this array,
// SONIFICATION_MELODY_SHAPE_MIRROR (the default, and this feature's
// original/only behavior before this option existed) keeps picking
// SONIFICATION_MELODY_LANE_ORDER above instead. Same length (8) as the
// array it replaces, so every caller that already assumes "the melody-
// shaped modes' own lane order has length 8" (ticksPerQuarterNote
// divisibility, sonificationMelodyStepTicks() callers, etc.) keeps
// working unchanged regardless of which shape is actually selected.
int[] SONIFICATION_MELODY_LANE_ORDER_ASCENT = {0, 1, 2, 3, 4, 2, 3, 4};

// Which of the two melody shapes above (SONIFICATION_MELODY_LANE_ORDER's
// own mirrored up-and-back-down sweep, or SONIFICATION_MELODY_LANE_ORDER_
// ASCENT's own up-dip-up-again sweep) Absolute/Normalized/Overlaid sound -
// an independent, orthogonal choice from sonificationMode itself. Unlike
// Chord3/Chord5 (folded INTO the mode enum below, because they're a
// genuinely different combination of lanes+pitch-option+voice-count),
// this is the exact same mode, same lanes, same pitch-mapping option,
// same voice count either way - just a different order to sweep those
// same 5 lanes in - so it's kept as its own field (STUDY.
// sonificationMelodyShape, viewport2D.pde) rather than tripling the mode
// count with 3 near-duplicate entries that would differ from their
// Mirror-shaped counterpart in nothing but this one array.
// sonificationModeUsesMelodyShape() below is the one place "which modes
// does this actually affect" lives, so every caller that cares asks it
// rather than re-deriving the same 3-mode list separately.
int SONIFICATION_MELODY_SHAPE_MIRROR = 0;
int SONIFICATION_MELODY_SHAPE_ASCENT = 1;
int SONIFICATION_MELODY_SHAPE_COUNT = 2;

// True for the 3 modes whose own shape is actually one of the two
// SONIFICATION_MELODY_LANE_ORDER*/melodyShape arrays above - Absolute,
// Normalized, Overlaid (sonification.pde's own header comment on each
// explains why those three, specifically, share one continuous 8-step
// sweep). Overlapped shares their "swept, not simultaneous" timing but
// sweeps a different, shorter shape of its own
// (SONIFICATION_OVERLAPPED_LANE_ORDER) that melodyShape has no say over;
// Chord/Chord3/Chord5 aren't swept at all. sonificationLaneOrderForMode()
// below, and every exporter/UI caller that needs to know whether
// toggling melodyShape would change anything for the CURRENT mode (so it
// knows whether to bother exporting/offering a second, Ascent-shaped
// variant), goes through this one predicate rather than each
// re-listing the same 3 modes separately.
boolean sonificationModeUsesMelodyShape (int mode) {
  return mode == SONIFICATION_MODE_ABSOLUTE || mode == SONIFICATION_MODE_NORMALIZED || mode == SONIFICATION_MODE_OVERLAID;
}

// The 3 "middle" lanes (SONIFICATION_STAT_ORDER's own indices 1-3:
// Leaning Low, Well-tempered, Leaning High) Chord mode sounds together,
// in ascending lane order - Min/Max (lanes 0/4) are left out; unlike
// SONIFICATION_MELODY_LANE_ORDER above, this is never swept, just read
// as one unordered set of simultaneous notes (sonificationColumnPitches()
// below/the export loop's own CHORD-mode branch, exportSonificationMidi.
// pde), so ascending order here is purely for readability, not for any
// sweep direction.
int[] SONIFICATION_CHORD_LANE_ORDER = {1, 2, 3};

// Overlapped's own 4-step shape - the same 3 "middle" lanes
// SONIFICATION_CHORD_LANE_ORDER above uses (Leaning Low, Well-tempered,
// Leaning High; Min/Max left out), but swept rather than sounded
// together: up from Leaning Low to Leaning High and back down to
// Well-tempered - deliberately NOT a full round trip back to Leaning
// Low (unlike SONIFICATION_MELODY_LANE_ORDER's own sweep, which always
// returns to its own starting lane).
int[] SONIFICATION_OVERLAPPED_LANE_ORDER = {1, 2, 3, 2};

// Chord5's own simultaneous set - all 5 reference stats
// (SONIFICATION_STAT_ORDER's own indices 0-4: Min, Leaning Low,
// Well-tempered, Leaning High, Max), in ascending lane order, read the
// same unswept way SONIFICATION_CHORD_LANE_ORDER's own 3 lanes are for
// Chord/Chord3 - ascending order here is likewise purely for
// readability, not a sweep direction.
int[] SONIFICATION_CHORD5_LANE_ORDER = {0, 1, 2, 3, 4};

// One sonification "mode" bundles a few independent choices together -
// which lanes sound (all 5 swept, just the middle 3 swept, just the
// middle 3 together, or all 5 together), which pitch-mapping option
// places them (Option A/per-lane-per-interval vs. Option B/one shared
// scale, or both at once), and how many simultaneous notes each step
// carries (sonificationVoicesPerStep() below). A Chord/Option-B
// combination was left out of the original 5 modes for exactly 3
// lanes - the same stat landing on whichever shared pitch the data
// happens to put it at, overlapping unpredictably with its neighbors,
// is the opposite of what a deliberate 3-note chord is for without
// Min/Max alongside it to anchor the ends. Chord3/Chord5 below are that
// combination, deliberately reconsidered rather than ruled out for
// good: Chord3 keeps Chord's own exact 3 lanes for a direct side-by-side
// comparison of the two pitch-mapping options on the same notes, and
// Chord5 sidesteps the original objection entirely by bringing Min/Max
// back in, where Option B's shared scale gives them real, non-redundant
// positions instead of Option A's fixed floor/floor+octave. STUDY.
// sonificationMode (viewport2D.pde) and exportSonificationMidi()'s own
// mode parameter are both one of these seven ints, replacing the plain
// useOptionA boolean this feature started with (now that there are 7
// modes, not 2).
int SONIFICATION_MODE_ABSOLUTE = 0;
int SONIFICATION_MODE_NORMALIZED = 1;
int SONIFICATION_MODE_OVERLAID = 2;
int SONIFICATION_MODE_OVERLAPPED = 3;
int SONIFICATION_MODE_CHORD = 4;
int SONIFICATION_MODE_CHORD3 = 5;
int SONIFICATION_MODE_CHORD5 = 6;
int SONIFICATION_MODE_COUNT = 7;

// Which lane order (and therefore how many notes, and in what shape) a
// given mode sounds - SONIFICATION_MELODY_LANE_ORDER's own 8-step
// up-and-back-down sweep for Absolute/Normalized/Overlaid,
// SONIFICATION_OVERLAPPED_LANE_ORDER's own 4-step sweep for Overlapped,
// SONIFICATION_CHORD_LANE_ORDER's own 3 simultaneous lanes for
// Chord/Chord3 (same lanes, differing only in which pitch-mapping option
// sonificationColumnPitches() below places them with), or
// SONIFICATION_CHORD5_LANE_ORDER's own 5 simultaneous lanes for Chord5.
// Every caller that needs to know a mode's own lane shape
// (sonificationColumnPitches() below and plotMusicSheet()'s own piano-
// roll, viewport2D.pde) goes through this single function, so they all
// stay in sync automatically rather than each hardcoding its own
// mode-to-lane-order mapping.
int[] sonificationLaneOrderForMode (int mode, int melodyShape) {
  if (mode == SONIFICATION_MODE_CHORD || mode == SONIFICATION_MODE_CHORD3) return SONIFICATION_CHORD_LANE_ORDER;
  if (mode == SONIFICATION_MODE_CHORD5) return SONIFICATION_CHORD5_LANE_ORDER;
  if (mode == SONIFICATION_MODE_OVERLAPPED) return SONIFICATION_OVERLAPPED_LANE_ORDER;
  if (sonificationModeUsesMelodyShape(mode) && melodyShape == SONIFICATION_MELODY_SHAPE_ASCENT) return SONIFICATION_MELODY_LANE_ORDER_ASCENT;
  return SONIFICATION_MELODY_LANE_ORDER;
}

// Old, single-argument signature kept as a plain delegate to the
// 2-argument version above with melodyShape fixed at SONIFICATION_
// MELODY_SHAPE_MIRROR (this feature's original, only-ever-had-one-shape
// behavior) - any existing caller/test built against the original
// signature keeps compiling and keeps seeing exactly the shape it always
// saw, unchanged by this option's addition.
int[] sonificationLaneOrderForMode (int mode) {
  return sonificationLaneOrderForMode(mode, SONIFICATION_MELODY_SHAPE_MIRROR);
}

// True for every mode whose own lanes sound together as one simultaneous
// chord rather than being swept one step at a time - Chord, Chord3, and
// Chord5 (sonification.pde's own header comment on each explains what
// tells them apart: which lanes, and which pitch-mapping option places
// them). Every place that used to single out Chord mode alone for its
// "simultaneous, not swept" timing/notation now goes through this one
// predicate instead (exportSonificationMidi.pde's own sonificationNote
// OnTick()/sonificationNoteOffTick(), exportSonificationMusicXML.pde's
// own sonificationMusicXMLNoteDuration()/sonificationMusicXMLNoteType()/
// sonificationMusicXMLMeasure(), and plotMusicSheet()'s own piano-roll
// x-position, viewport2D.pde) - adding a future chord-like mode only
// means adding it here, not re-finding and updating every one of those
// call sites by hand again.
boolean sonificationModeIsChordLike (int mode) {
  return mode == SONIFICATION_MODE_CHORD || mode == SONIFICATION_MODE_CHORD3 || mode == SONIFICATION_MODE_CHORD5;
}

// How many simultaneous notes each of a mode's own steps carries - 1
// for every mode but Overlaid/Overlapped (one note per step, same as
// this feature has always had: Absolute/Normalized each sweep one note
// per step, Chord/Chord3/Chord5 sound their own lanes together but still
// one note per "step" in sonificationColumnPitches()'s own flat pitches
// array), 2 for Overlaid/Overlapped (Option B's note and Option A's note
// for that exact same step's lane/value, stacked rather than swept
// separately - the two modes differ only in which/how-many lanes are
// swept, sonificationLaneOrderForMode() above, not in this).
// sonificationColumnPitches() below multiplies its own pitches array
// length by this, and the export loop/piano-roll panel
// (exportSonificationMidi.pde/viewport2D.pde) both divide back by it to
// recover the true step count before computing timing/x-position, so
// neither needs its own special case for either mode beyond that one
// division.
int sonificationVoicesPerStep (int mode) {
  return (mode == SONIFICATION_MODE_OVERLAID || mode == SONIFICATION_MODE_OVERLAPPED) ? 2 : 1;
}

// A mode's own filename-safe lowercase name - exportSonificationMidi.pde
// uses this to tag each mode's own MIDI file, and uiMenuBar.pde/
// actions.pde's status line (if either ever needs to print the current
// mode back to the user) can reuse the exact same strings rather than
// each spelling them out separately.
String sonificationModeName (int mode) {
  if (mode == SONIFICATION_MODE_NORMALIZED) return "normalized";
  if (mode == SONIFICATION_MODE_OVERLAPPED) return "overlapped";
  if (mode == SONIFICATION_MODE_CHORD) return "chord";
  if (mode == SONIFICATION_MODE_OVERLAID) return "overlaid";
  if (mode == SONIFICATION_MODE_CHORD3) return "chord3";
  if (mode == SONIFICATION_MODE_CHORD5) return "chord5";
  return "absolute";
}

// A melody shape's own filename-safe lowercase tag - "" for Mirror (this
// feature's original/only shape before this option existed, so every
// filename this app has ever written stays exactly as it was) or
// "_ascent" for Ascent - but only for the 3 modes
// sonificationModeUsesMelodyShape() above says the shape actually
// changes anything for; every other mode's own export stays untagged
// regardless of melodyShape, since the shape has no effect on what they
// actually sound. Folded into sonificationExportFilenameStem()
// (exportSonificationMidi.pde) immediately after sonificationModeName()
// above, so e.g. Absolute/Ascent's own files read
// "..._sonification_absolute_ascent_...".
String sonificationMelodyShapeFilenameTag (int mode, int melodyShape) {
  if (!sonificationModeUsesMelodyShape(mode) || melodyShape != SONIFICATION_MELODY_SHAPE_ASCENT) return "";
  return "_ascent";
}

// Option A: laneIndex's own (SONIFICATION_STAT_ORDER's own index, 0-4)
// lane floor, as a MIDI note - C2 (36) plus one octave per lane.
int sonificationLaneBase (int laneIndex) {
  return SONIFICATION_C2_MIDI + 12 * laneIndex;
}

// Option A: value's own position within laneIndex's octave, scaled
// against THIS INTERVAL'S OWN min/max (not a fixed/global range) - 0 at
// intervalMin, 12 at intervalMax (one full octave higher - the same
// pitch class, one octave up). Always within [0, 12] by construction,
// since every one of the 5 stats sonified is itself always between the
// interval's own min and max; the explicit constrain() is defensive
// insurance against floating-point rounding noise landing one unit
// outside that range, not an expected/normal path. Returns laneBase
// unchanged (no division by zero) on a degenerate/no-spread interval.
int sonifyPitchOptionA (int laneIndex, float value, float intervalMin, float intervalMax) {
  int laneBase = sonificationLaneBase(laneIndex);
  if (intervalMax <= intervalMin) return laneBase;
  int offset = round(12.0 * (value - intervalMin) / (intervalMax - intervalMin));
  return laneBase + constrain(offset, 0, 12);
}

// Option B: value mapped onto the single C0-C8 keyboard, with
// [rangeLow, rangeHigh] (the currently selected layer's own chart-axis
// bounds - sonificationLayerRange() below) anchored to the middle 5
// octaves (C2-C7, 60 semitones) rather than the whole keyboard, so a
// value inside the normal range never even reaches the overflow
// margin. A value outside [rangeLow, rangeHigh] keeps following the
// exact same per-unit slope into the C1-C2/C0-C1 or C7-C8 margin, then
// clamps at C0/C8 - no separate out-of-range rule, just the same line
// continued until there's no more keyboard left. Returns C2 (no
// division by zero) on a degenerate/zero-width range.
int sonifyPitchOptionB (float value, float rangeLow, float rangeHigh) {
  if (rangeHigh <= rangeLow) return SONIFICATION_C2_MIDI;
  float semitonesPerUnit = (SONIFICATION_C7_MIDI - SONIFICATION_C2_MIDI) / (rangeHigh - rangeLow);
  int pitch = SONIFICATION_C2_MIDI + round(semitonesPerUnit * (value - rangeLow));
  return constrain(pitch, SONIFICATION_C0_MIDI, SONIFICATION_C8_MIDI);
}

// The currently selected layer's own chart-axis low/high bound - the
// exact same figures drawTimeGrid() (viewport2D.pde) derives for its
// own gridlines (its own "i from 100 down to Shift_DOWN, step -25"
// loop reduces to exactly this), just computed here for
// sonifyPitchOptionB() to use as its [rangeLow, rangeHigh] instead of
// a fixed per-variable constant. Pure arithmetic over the three fields
// every LAYER already carries (layer.pde) - no reading of
// currentLayerId/STUDY's own live fields, so a caller can ask this for
// any LAYER, not just whichever one happens to be currently selected.
// Returns {rangeLow, rangeHigh}.
float[] sonificationLayerRange (float verticalUnitScale, float verticalUnitOffset, float verticalNegativePadding) {
  float shiftDown = (verticalNegativePadding != 0) ? -75 : 0;
  float rangeLow = -verticalUnitOffset + shiftDown / verticalUnitScale;
  float rangeHigh = -verticalUnitOffset + 100.0 / verticalUnitScale;
  return new float[]{rangeLow, rangeHigh};
}

// The letter each sonificationPitchSpelling() stepIndex (0-6) stands
// for, in the exact same fixed order that function returns -
// exportSonificationMusicXML.pde reads through this rather than
// hardcoding its own copy of the index-to-letter mapping.
String[] SONIFICATION_STEP_LETTERS = {"C", "D", "E", "F", "G", "A", "B"};

// A fixed, key-independent spelling for any chromatic MIDI pitch -
// stepIndex (0=C through 6=B, SONIFICATION_STEP_LETTERS above), alter
// (0 natural, -1 flat) and octave in scientific pitch notation (MIDI
// 60 is "the" middle-C piano keyboards print as C4, so
// SONIFICATION_C0_MIDI=12 is C0 and SONIFICATION_C8_MIDI=108 is C8 -
// sonification.pde's own keyboard span above is already built on this
// same convention). exportSonificationMusicXML.pde (unlike
// exportSonificationMidi.pde, which only ever needs the raw MIDI
// number) writes every one of its exports in plain C major with no key
// signature - no per-export key detection, sonification.pde's own
// header comment explains why - so every one of the 5 black keys
// always spells as a flat on the white key above it (Db/Eb/Gb/Ab/Bb),
// never as a sharp on the white key below it, regardless of mode or
// what the data happens to produce: one fixed 12-entry table, not a
// runtime decision. Pure - a lookup on pitchClass alone, same
// "unit-testable the same way" split this feature's other pitch math
// already uses.
int[] sonificationPitchSpelling (int midiPitch) {
  int pitchClass = midiPitch % 12;
  int octave = midiPitch / 12 - 1;
  int[] stepIndexByPitchClass = {0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6};
  int[] alterByPitchClass =     {0, -1, 0, -1, 0, 0, -1, 0, -1, 0, -1, 0};
  return new int[]{stepIndexByPitchClass[pitchClass], alterByPitchClass[pitchClass], octave};
}

// "Music from weather" sonification - turns the ensemble/climate
// statistics engine this app already computes (normal.pde,
// averagedScenarioValues.pde, findScenarioCloseToDailyStatistic.pde)
// into MIDI pitches, played as one single-voice melody per interval
// (Min up to Max and back down, SONIFICATION_MELODY_LANE_ORDER below)
// rather than a 5-note chord. Two independent pitch-mapping modes,
// chosen per export, decide where each of those 5 reference stats
// actually lands:
//
//   Option A ("day-relative"): 5 fixed octave lanes, one per reference
//   stat (Min/Leaning Low/Well-tempered/Leaning High/Max -
//   SONIFICATION_STAT_ORDER below), each stat's own note placed within
//   its own lane by how it sits between THIS INTERVAL'S OWN min/max -
//   so Min always lands on its lane's own floor, and Max always lands
//   exactly one octave above its own lane's floor (the same pitch
//   class, by construction, since Max's actual value IS that
//   interval's max).
//
//   Option B ("absolute"): one continuous scale, no lanes - every
//   stat's real value mapped onto the same fixed register using
//   whichever LAYER is currently selected's own chart-axis bounds
//   (drawTimeGrid()'s own low/high, viewport2D.pde -
//   LAYER.verticalUnitScale/verticalUnitOffset/verticalNegativePadding -
//   see sonificationLayerRange() below), so a day where the normals
//   genuinely cluster together sounds like a cluster of close pitches,
//   not five notes forced into five separate registers regardless of
//   how close they really are.
//
// Both share the same underlying keyboard: C0 (MIDI 12) to C8 (MIDI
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
// melody steps, rather than sounding all 5 reference stats as one
// simultaneous chord - a single voice sweeping between them instead of
// a dense 5-note cluster. SONIFICATION_MELODY_LANE_ORDER below gives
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
// appears in the sweep (sonificationMelodyPitches() below looks it up
// once per occurrence, not once per lane), so, e.g., both of a
// interval's two Leaning-High notes (steps 3 and 5) land on the exact
// same pitch.
int[] SONIFICATION_MELODY_LANE_ORDER = {0, 1, 2, 3, 4, 3, 2, 1};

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

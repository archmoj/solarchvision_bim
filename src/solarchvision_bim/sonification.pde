// "Music from weather" sonification - turns the ensemble/climate
// statistics engine (normal.pde, averagedScenarioValues.pde,
// findScenarioCloseToDailyStatistic.pde) into MIDI pitches, one
// interval (column) at a time - exported as Standard MIDI Files
// (exportSonificationMidi.pde) and MusicXML scores
// (exportSonificationMusicXML.pde), both built from this same pitch
// data. Seven modes decide which of the 5 reference stats (Min,
// Leaning Low, Well-tempered, Leaning High, Max) sound, and how:
//
//   Absolute: one melody voice sweeping Min->Max->Min, all 5 stats
//   mapped onto one shared scale (Option B, sonifyPitchOptionB())
//   spanning the currently selected layer's own chart-axis bounds, so
//   stats that cluster in the data sound like a cluster of pitches.
//   Normalized: same melody shape, but each stat gets its own fixed
//   octave lane (Option A, sonifyPitchOptionA()), placed by where it
//   falls between THIS INTERVAL'S OWN min/max - Min always lands on
//   its lane floor, Max always one octave above it.
//   Overlaid: Absolute and Normalized played at once (2 notes/step).
//   Overlapped: Overlaid's 2-notes-per-step idea, swept across just
//   the 3 middle lanes in 4 steps (Low->High->Well-tempered, not a
//   full round trip back to Low).
//   Chord: the 3 middle lanes only, sounded together as one block
//   chord (Option A) rather than swept - Min/Max left out since
//   Option A already pins them to a fixed floor regardless of data.
//   Chord3: same 3 lanes as Chord, with Option B's shared-scale
//   mapping instead - the two options compared on the same notes.
//   Chord5: Chord3's idea with all 5 stats (Option B), since Option B
//   gives Min/Max real, non-redundant positions.
//
// Both pitch options share one keyboard: C0 (MIDI 12) to C8 (MIDI
// 108). C2-C7 is the "normal" window both are built around; values
// outside it continue the same linear slope into the C0-C2/C7-C8
// overflow margin, clamped at the ends - asymmetric (2 octaves of
// margin below, 1 above) since C8 is a real piano's physical ceiling
// but there's no equivalent floor to match.
//
// Every function here is pure (no reading of live STUDY/LAYER/
// currentLayerId globals), so it's unit-testable without a live
// graphics context.

int SONIFICATION_C0_MIDI = 12;
int SONIFICATION_C1_MIDI = 24;
int SONIFICATION_C2_MIDI = 36;
int SONIFICATION_C7_MIDI = 96;
int SONIFICATION_C8_MIDI = 108;

// One quarter note per interval; each quarter note is itself divided
// into SONIFICATION_MELODY_SUBDIVISIONS single notes, so the audible
// note rate is 8x this BPM figure.
int SONIFICATION_TEMPO_BPM = 60;

// The five reference stats this feature sonifies, in ascending lane
// order - NOT all nine STAT_N_* stats (globalVariables.pde): M25/M50/
// M75/Ave are left out, matching this feature's 5-note design.
int[] SONIFICATION_STAT_ORDER = {STAT_N_Min, STAT_N_MidLow, STAT_N_Middle, STAT_N_MidHigh, STAT_N_Max};

// Each interval's quarter note divided into this many equal melody
// steps (Absolute/Normalized/Overlaid only).
int SONIFICATION_MELODY_SUBDIVISIONS = 8;

// The melody shape for one interval: lane index (SONIFICATION_STAT_
// ORDER's own index: 0=Min, 1=Leaning Low, 2=Well-tempered, 3=Leaning
// High, 4=Max) per step, 8 steps - up from Min to Max and back down,
// Min/Max each visited once, the 3 middle lanes each visited twice.
int[] SONIFICATION_MELODY_LANE_ORDER = {0, 1, 2, 3, 4, 3, 2, 1};

// The 3 middle lanes (indices 1-3) Chord/Chord3 sound together -
// unswept, so ascending order here is purely for readability.
int[] SONIFICATION_CHORD_LANE_ORDER = {1, 2, 3};

// Overlapped's own 4-step sweep over the same 3 middle lanes: Leaning
// Low -> Leaning High -> Well-tempered (not a full round trip).
int[] SONIFICATION_OVERLAPPED_LANE_ORDER = {1, 2, 3, 2};

// Chord5's simultaneous set - all 5 lanes (indices 0-4), unswept.
int[] SONIFICATION_CHORD5_LANE_ORDER = {0, 1, 2, 3, 4};

// STUDY.sonificationMode (viewport2D.pde) and exportSonificationMidi()'s
// own mode parameter are one of these seven ints (replacing the plain
// useOptionA boolean this feature started with) - see the file header
// comment above for what each mode sounds and how.
int SONIFICATION_MODE_ABSOLUTE = 0;
int SONIFICATION_MODE_NORMALIZED = 1;
int SONIFICATION_MODE_OVERLAID = 2;
int SONIFICATION_MODE_OVERLAPPED = 3;
int SONIFICATION_MODE_CHORD = 4;
int SONIFICATION_MODE_CHORD3 = 5;
int SONIFICATION_MODE_CHORD5 = 6;
int SONIFICATION_MODE_COUNT = 7;

// Which lane order a given mode sounds - every caller that needs a
// mode's own lane shape (sonificationColumnPitches() below,
// plotMusicSheet()'s piano-roll in viewport2D.pde) goes through this
// one function rather than each hardcoding its own mapping.
int[] sonificationLaneOrderForMode (int mode) {
  if (mode == SONIFICATION_MODE_CHORD || mode == SONIFICATION_MODE_CHORD3) return SONIFICATION_CHORD_LANE_ORDER;
  if (mode == SONIFICATION_MODE_CHORD5) return SONIFICATION_CHORD5_LANE_ORDER;
  if (mode == SONIFICATION_MODE_OVERLAPPED) return SONIFICATION_OVERLAPPED_LANE_ORDER;
  return SONIFICATION_MELODY_LANE_ORDER;
}

// True for every mode whose lanes sound together as one simultaneous
// chord rather than being swept one step at a time.
boolean sonificationModeIsChordLike (int mode) {
  return mode == SONIFICATION_MODE_CHORD || mode == SONIFICATION_MODE_CHORD3 || mode == SONIFICATION_MODE_CHORD5;
}

// How many simultaneous notes each of a mode's own steps carries - 2
// for Overlaid/Overlapped (Option B's note and Option A's note for
// that same step's lane/value, stacked), 1 for every other mode.
// sonificationColumnPitches() below multiplies its own pitches array
// length by this; the export loop/piano-roll panel
// (exportSonificationMidi.pde/viewport2D.pde) divide back by it to
// recover the true step count.
int sonificationVoicesPerStep (int mode) {
  return (mode == SONIFICATION_MODE_OVERLAID || mode == SONIFICATION_MODE_OVERLAPPED) ? 2 : 1;
}

String sonificationModeName (int mode) {
  if (mode == SONIFICATION_MODE_NORMALIZED) return "normalized";
  if (mode == SONIFICATION_MODE_OVERLAPPED) return "overlapped";
  if (mode == SONIFICATION_MODE_CHORD) return "chord";
  if (mode == SONIFICATION_MODE_OVERLAID) return "overlaid";
  if (mode == SONIFICATION_MODE_CHORD3) return "chord3";
  if (mode == SONIFICATION_MODE_CHORD5) return "chord5";
  return "absolute";
}

// Option A: laneIndex's own lane floor, as a MIDI note - C2 (36) plus
// one octave per lane.
int sonificationLaneBase (int laneIndex) {
  return SONIFICATION_C2_MIDI + 12 * laneIndex;
}

// Option A: value's position within laneIndex's octave, scaled against
// THIS INTERVAL'S OWN min/max (not a fixed/global range) - 0 at
// intervalMin, 12 at intervalMax. Returns laneBase unchanged (no
// division by zero) on a degenerate/no-spread interval.
int sonifyPitchOptionA (int laneIndex, float value, float intervalMin, float intervalMax) {
  int laneBase = sonificationLaneBase(laneIndex);
  if (intervalMax <= intervalMin) return laneBase;
  int offset = round(12.0 * (value - intervalMin) / (intervalMax - intervalMin));
  return laneBase + constrain(offset, 0, 12);
}

// Option B: value mapped onto the single C0-C8 keyboard, with
// [rangeLow, rangeHigh] (the currently selected layer's own chart-axis
// bounds - sonificationLayerRange() below) anchored to the middle 5
// octaves (C2-C7). A value outside [rangeLow, rangeHigh] keeps
// following the same per-unit slope into the overflow margin, then
// clamps at C0/C8. Returns C2 (no division by zero) on a degenerate/
// zero-width range.
int sonifyPitchOptionB (float value, float rangeLow, float rangeHigh) {
  if (rangeHigh <= rangeLow) return SONIFICATION_C2_MIDI;
  float semitonesPerUnit = (SONIFICATION_C7_MIDI - SONIFICATION_C2_MIDI) / (rangeHigh - rangeLow);
  int pitch = SONIFICATION_C2_MIDI + round(semitonesPerUnit * (value - rangeLow));
  return constrain(pitch, SONIFICATION_C0_MIDI, SONIFICATION_C8_MIDI);
}

// The currently selected layer's own chart-axis low/high bound - the
// same figures drawTimeGrid() (viewport2D.pde) derives for its own
// gridlines, computed here instead over a LAYER's three raw fields
// (layer.pde) so it works for any LAYER, not just the live one.
// Returns {rangeLow, rangeHigh}.
float[] sonificationLayerRange (float verticalUnitScale, float verticalUnitOffset, float verticalNegativePadding) {
  float shiftDown = (verticalNegativePadding != 0) ? -75 : 0;
  float rangeLow = -verticalUnitOffset + shiftDown / verticalUnitScale;
  float rangeHigh = -verticalUnitOffset + 100.0 / verticalUnitScale;
  return new float[]{rangeLow, rangeHigh};
}

// The letter each sonificationPitchSpelling() stepIndex (0-6) stands
// for, in the same fixed order that function returns.
String[] SONIFICATION_STEP_LETTERS = {"C", "D", "E", "F", "G", "A", "B"};

// A fixed, key-independent spelling for any chromatic MIDI pitch -
// stepIndex (0=C through 6=B), alter (0 natural, -1 flat) and octave in
// scientific pitch notation (MIDI 60 is middle-C/"C4", so
// SONIFICATION_C0_MIDI=12 is C0). exportSonificationMusicXML.pde writes
// every export in plain C major with no key signature, so each of the
// 5 black keys always spells as a flat on the white key above it
// (Db/Eb/Gb/Ab/Bb), never a sharp on the white key below - one fixed
// 12-entry table, not a runtime decision.
int[] sonificationPitchSpelling (int midiPitch) {
  int pitchClass = midiPitch % 12;
  int octave = midiPitch / 12 - 1;
  int[] stepIndexByPitchClass = {0, 1, 1, 2, 2, 3, 4, 4, 5, 5, 6, 6};
  int[] alterByPitchClass =     {0, -1, 0, -1, 0, 0, -1, 0, -1, 0, -1, 0};
  return new int[]{stepIndexByPitchClass[pitchClass], alterByPitchClass[pitchClass], octave};
}

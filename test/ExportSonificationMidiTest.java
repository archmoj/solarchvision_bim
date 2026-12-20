import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeAll;
import static org.junit.jupiter.api.Assertions.*;

class ExportSonificationMidiTest {

  private static solarchvision_bim app;

  @BeforeAll
  static void setUp () {
    app = new solarchvision_bim();
  }

  // A synthetic day: Min=-10, Leaning Low=-5, Well-tempered=0, Leaning
  // High=5, Max=10 - evenly spaced, so each stat's own position within
  // the [-10, 10] interval is a clean fraction (0, 0.25, 0.5, 0.75, 1).
  private float[] syntheticNormals () {
    float[] normals = new float[9];
    normals[app.STAT_N_Min] = -10;
    normals[app.STAT_N_MidLow] = -5;
    normals[app.STAT_N_Middle] = 0;
    normals[app.STAT_N_MidHigh] = 5;
    normals[app.STAT_N_Max] = 10;
    return normals;
  }

  @Test
  void columnPitches_normalized_sweepsUpFromMinToMaxAndBackDown () {
    int[] pitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_NORMALIZED, -30, 40);
    // Lane pitches (same as the lane-by-lane figures sonifyPitchOptionA()
    // gives directly): Min=36, Leaning Low=51, Well-tempered=66, Leaning
    // High=81, Max=96 - SONIFICATION_MELODY_LANE_ORDER's own
    // {0,1,2,3,4,3,2,1} shape then just walks up that list and back down,
    // landing on the exact same pitch both times a lane repeats.
    assertArrayEquals(new int[]{36, 51, 66, 81, 96, 81, 66, 51}, pitches);
  }

  @Test
  void columnPitches_absolute_usesTheSharedScale_notLanes () {
    // Absolute mode over a [-30, 40] range (drybulb-like):
    // sonifyPitchOptionB() directly on each step's own lane value, in
    // SONIFICATION_MELODY_LANE_ORDER's own up-and-back-down order.
    float[] normals = syntheticNormals();
    int[] pitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_ABSOLUTE, -30, 40);
    for (int step = 0; step < app.SONIFICATION_MELODY_LANE_ORDER.length; step++) {
      int lane = app.SONIFICATION_MELODY_LANE_ORDER[step];
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), pitches[step]);
    }
  }

  @Test
  void columnPitches_chord_isJustTheThreeMiddleLanesFromTheNormalizedSweep () {
    int[] normalizedPitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_NORMALIZED, -30, 40);
    int[] chordPitches = app.sonificationColumnPitches(syntheticNormals(), app.SONIFICATION_MODE_CHORD, -30, 40);
    // SONIFICATION_CHORD_LANE_ORDER is {1, 2, 3} - exactly the Normalized
    // sweep's own steps 1-3 (Leaning Low, Well-tempered, Leaning High),
    // same Option A pitch math, just 3 notes instead of 8 and no sweep.
    assertArrayEquals(new int[]{51, 66, 81}, chordPitches);
    assertArrayEquals(new int[]{normalizedPitches[1], normalizedPitches[2], normalizedPitches[3]}, chordPitches);
  }

  @Test
  void columnPitches_chord3_sameThreeMiddleLanesAsChord_butOptionBNotOptionA () {
    // Same SONIFICATION_CHORD_LANE_ORDER {1,2,3} lanes Chord mode uses,
    // but placed with Option B/Absolute's shared scale instead of Option
    // A/Normalized's per-lane one - so Chord3's own pitches equal the
    // Absolute melody sweep's own steps 1-3, not Chord's own pitches.
    float[] normals = syntheticNormals();
    int[] absolutePitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_ABSOLUTE, -30, 40);
    int[] chord3Pitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_CHORD3, -30, 40);
    int[] chordPitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_CHORD, -30, 40);

    for (int lane = 1; lane <= 3; lane++) {
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), chord3Pitches[lane - 1], "lane " + lane);
    }
    assertArrayEquals(new int[]{absolutePitches[1], absolutePitches[2], absolutePitches[3]}, chord3Pitches);
    assertFalse(java.util.Arrays.equals(chordPitches, chord3Pitches), "Chord3 must use Option B, not reproduce Chord's own Option A pitches");
  }

  @Test
  void columnPitches_chord5_allFiveLanesAscending_usingOptionB () {
    // All 5 reference stats, ascending lane order (SONIFICATION_CHORD5_
    // LANE_ORDER == {0,1,2,3,4}), each placed with Option B - unlike
    // Chord/Chord3, Min and Max are included here since Option B's
    // shared scale gives them real, non-redundant positions.
    float[] normals = syntheticNormals();
    int[] chord5Pitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_CHORD5, -30, 40);
    assertEquals(5, chord5Pitches.length);
    for (int lane = 0; lane <= 4; lane++) {
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), chord5Pitches[lane], "lane " + lane);
    }
  }

  @Test
  void columnPitches_overlaid_isTwiceAsLong_pairingOptionBThenOptionAPerStep () {
    // Overlaid is sonificationVoicesPerStep()==2, so its own pitches
    // array is laneOrder.length*2 long - one pair per melody step, each
    // pair being [Option B/Absolute's own pitch, Option A/Normalized's
    // own pitch] for that exact same step's lane/value, not two
    // independently-swept arrays end to end.
    float[] normals = syntheticNormals();
    int[] overlaidPitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_OVERLAID, -30, 40);
    assertEquals(app.SONIFICATION_MELODY_LANE_ORDER.length * 2, overlaidPitches.length);

    float intervalMin = normals[app.STAT_N_Min];
    float intervalMax = normals[app.STAT_N_Max];
    for (int step = 0; step < app.SONIFICATION_MELODY_LANE_ORDER.length; step++) {
      int lane = app.SONIFICATION_MELODY_LANE_ORDER[step];
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), overlaidPitches[step * 2], "voice 0 (Absolute's own reading) at step " + step);
      assertEquals(app.sonifyPitchOptionA(lane, value, intervalMin, intervalMax), overlaidPitches[step * 2 + 1], "voice 1 (Normalized's own reading) at step " + step);
    }
  }

  @Test
  void columnPitches_overlapped_isTwiceAsLong_pairingOptionBThenOptionAPerStep () {
    // Same pairing idea as Overlaid's own test above, but over
    // SONIFICATION_OVERLAPPED_LANE_ORDER's own 4-step {1,2,3,2} shape
    // instead of the full 8-step melody sweep.
    float[] normals = syntheticNormals();
    int[] overlappedPitches = app.sonificationColumnPitches(normals, app.SONIFICATION_MODE_OVERLAPPED, -30, 40);
    assertEquals(app.SONIFICATION_OVERLAPPED_LANE_ORDER.length * 2, overlappedPitches.length);

    float intervalMin = normals[app.STAT_N_Min];
    float intervalMax = normals[app.STAT_N_Max];
    for (int step = 0; step < app.SONIFICATION_OVERLAPPED_LANE_ORDER.length; step++) {
      int lane = app.SONIFICATION_OVERLAPPED_LANE_ORDER[step];
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), overlappedPitches[step * 2], "voice 0 (Absolute's own reading) at step " + step);
      assertEquals(app.sonifyPitchOptionA(lane, value, intervalMin, intervalMax), overlappedPitches[step * 2 + 1], "voice 1 (Normalized's own reading) at step " + step);
    }
  }

  @Test
  void columnStartTick_backToBackOneQuarterNoteApart () {
    assertEquals(0, app.sonificationColumnStartTick(0, 96));
    assertEquals(96, app.sonificationColumnStartTick(1, 96));
    assertEquals(480, app.sonificationColumnStartTick(5, 96));
  }

  @Test
  void melodyStepTicks_evenlyDividesAColumnByItsOwnStepCount () {
    // 8 steps (Absolute/Normalized/Overlaid's own melody sweep) and 4
    // steps (Overlapped's own shorter sweep) both divide a 96-tick
    // quarter note evenly, each mode's own steps still filling the
    // exact same one-quarter-note column either way.
    assertEquals(12, app.sonificationMelodyStepTicks(96, 8));
    assertEquals(60, app.sonificationMelodyStepTicks(480, 8));
    assertEquals(24, app.sonificationMelodyStepTicks(96, 4));
  }

  @Test
  void noteOnTick_absoluteAndNormalized_staggerOneStepApart () {
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_ABSOLUTE, 0, 100, 12));
    assertEquals(112, app.sonificationNoteOnTick(app.SONIFICATION_MODE_ABSOLUTE, 1, 100, 12));
    assertEquals(136, app.sonificationNoteOnTick(app.SONIFICATION_MODE_NORMALIZED, 3, 100, 12));
  }

  @Test
  void noteOnTick_chord_alwaysStartsAtTheColumnsOwnStartTick () {
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_CHORD, 0, 100, 12));
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_CHORD, 1, 100, 12));
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_CHORD, 2, 100, 12));
  }

  @Test
  void noteOnTick_chord3AndChord5_alsoAlwaysStartAtTheColumnsOwnStartTick () {
    // Same "no subdivisions of its own" timing as Chord - chord-like
    // modes differ only in which lanes sound and which pitch-mapping
    // option places them, never in timing (sonificationModeIsChordLike()).
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_CHORD3, 2, 100, 12));
    assertEquals(100, app.sonificationNoteOnTick(app.SONIFICATION_MODE_CHORD5, 4, 100, 12));
  }

  @Test
  void noteOffTick_absoluteAndNormalized_lastsExactlyOneStep () {
    assertEquals(112, app.sonificationNoteOffTick(app.SONIFICATION_MODE_ABSOLUTE, 100, 12, 96));
    assertEquals(112, app.sonificationNoteOffTick(app.SONIFICATION_MODE_NORMALIZED, 100, 12, 96));
  }

  @Test
  void noteOffTick_chord_lastsTheFullQuarterNote () {
    assertEquals(196, app.sonificationNoteOffTick(app.SONIFICATION_MODE_CHORD, 100, 12, 96));
  }

  @Test
  void noteOffTick_chord3AndChord5_alsoLastTheFullQuarterNote () {
    assertEquals(196, app.sonificationNoteOffTick(app.SONIFICATION_MODE_CHORD3, 100, 12, 96));
    assertEquals(196, app.sonificationNoteOffTick(app.SONIFICATION_MODE_CHORD5, 100, 12, 96));
  }

  @Test
  void firstDayStamp_climateSources_carryNoYear () {
    // Index 286 is TIME's own January-1 anchor (createCalendar()'s own
    // comment, time.pde) - comparing against TIME.getDayText() directly
    // rather than hardcoding "January 1" keeps this test agnostic to
    // that table's own exact wording/language.
    float index = 286;
    String dayText = app.TIME.getDayText(index);
    assertEquals(dayText, app.sonificationFirstDayStamp(index, app.dataID_climateEngineering, 2026));
    assertEquals(dayText, app.sonificationFirstDayStamp(index, app.dataID_climateArchive, 2026));
    assertEquals(dayText, app.sonificationFirstDayStamp(index, app.dataID_climateTypicalYear, 2026));
  }

  @Test
  void firstDayStamp_forecastAndObservationSources_appendTheYear () {
    float index = 286;
    String dayText = app.TIME.getDayText(index);
    assertEquals(dayText + " 2026", app.sonificationFirstDayStamp(index, app.dataID_ensembleForecast, 2026));
    assertEquals(dayText + " 2027", app.sonificationFirstDayStamp(index, app.dataID_ensembleObservation, 2027));
  }
}

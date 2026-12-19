import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeAll;
import static org.junit.jupiter.api.Assertions.*;

class SonificationTest {

  private static solarchvision_bim app;

  @BeforeAll
  static void setUp () {
    app = new solarchvision_bim();
  }

  @Test
  void statOrder_isMinLeaningLowWellTemperedLeaningHighMax () {
    int[] expected = {app.STAT_N_Min, app.STAT_N_MidLow, app.STAT_N_Middle, app.STAT_N_MidHigh, app.STAT_N_Max};
    assertArrayEquals(expected, app.SONIFICATION_STAT_ORDER);
  }

  @Test
  void laneBase_oneOctavePerLane_startingAtC2 () {
    assertEquals(36, app.sonificationLaneBase(0)); // C2
    assertEquals(48, app.sonificationLaneBase(1)); // C3
    assertEquals(60, app.sonificationLaneBase(2)); // C4
    assertEquals(72, app.sonificationLaneBase(3)); // C5
    assertEquals(84, app.sonificationLaneBase(4)); // C6
  }

  @Test
  void optionA_minLaneAtIntervalMin_landsOnTheLaneFloor () {
    assertEquals(36, app.sonifyPitchOptionA(0, -30, -30, 40)); // C2
  }

  @Test
  void optionA_maxLaneAtIntervalMax_landsOneOctaveAboveItsOwnFloor () {
    // Lane 4's own floor is C6 (84); the interval's own max always maps
    // to +12 - exactly C7 (96), the same pitch class as lane 0's own
    // floor (C2), one octave up.
    assertEquals(96, app.sonifyPitchOptionA(4, 40, -30, 40));
  }

  @Test
  void optionA_midLaneHalfway_landsSixSemitonesIntoItsOwnOctave () {
    // Lane 2's own floor is C4 (60); a value exactly halfway between
    // the interval's own min/max lands 6 semitones in.
    assertEquals(66, app.sonifyPitchOptionA(2, 5, -30, 40));
  }

  @Test
  void optionA_degenerateInterval_returnsTheLaneFloorUnchanged () {
    assertEquals(60, app.sonifyPitchOptionA(2, 5, 10, 10));
  }

  @Test
  void optionB_atRangeLow_landsOnC2 () {
    assertEquals(36, app.sonifyPitchOptionB(-30, -30, 40));
  }

  @Test
  void optionB_atRangeHigh_landsOnC7 () {
    assertEquals(96, app.sonifyPitchOptionB(40, -30, 40));
  }

  @Test
  void optionB_belowRangeLow_extendsIntoTheOverflowMarginRatherThanClampingImmediately () {
    // 10 units below rangeLow (-30), with 60 semitones spread across a
    // 70-unit range (-30 to 40): 60/70 * 10 =~ 8.57 semitones below C2
    // (36), rounding to 9 - still inside the C1-C2 margin (24-36), not
    // yet clamped at C0/C1.
    int pitch = app.sonifyPitchOptionB(-40, -30, 40);
    assertEquals(27, pitch);
    assertTrue(pitch > app.SONIFICATION_C1_MIDI);
  }

  @Test
  void optionB_farBelowRange_clampsAtC0 () {
    assertEquals(app.SONIFICATION_C0_MIDI, app.sonifyPitchOptionB(-1000, -30, 40));
  }

  @Test
  void optionB_farAboveRange_clampsAtC8 () {
    assertEquals(app.SONIFICATION_C8_MIDI, app.sonifyPitchOptionB(1000, -30, 40));
  }

  @Test
  void optionB_degenerateRange_returnsC2 () {
    assertEquals(app.SONIFICATION_C2_MIDI, app.sonifyPitchOptionB(5, 10, 10));
  }

  @Test
  void layerRange_negativePadding_spansBelowAndAboveZero () {
    // drybulb's own LAYER values (layers.pde): verticalUnitScale=2.5,
    // verticalUnitOffset=0, verticalNegativePadding=1.
    float[] range = app.sonificationLayerRange(2.5f, 0, 1);
    assertEquals(-30.0f, range[0], 0.001f);
    assertEquals(40.0f, range[1], 0.001f);
  }

  @Test
  void layerRange_zeroPadding_staysAtOrAboveZero () {
    // cloudcover's own LAYER values (layers.pde): verticalUnitScale=10.0,
    // verticalUnitOffset=0, verticalNegativePadding=0.
    float[] range = app.sonificationLayerRange(10.0f, 0, 0);
    assertEquals(0.0f, range[0], 0.001f);
    assertEquals(10.0f, range[1], 0.001f);
  }

  @Test
  void melodySubdivisions_matchesTheLaneOrderArrayLength () {
    assertEquals(app.SONIFICATION_MELODY_SUBDIVISIONS, app.SONIFICATION_MELODY_LANE_ORDER.length);
  }

  @Test
  void melodyLaneOrder_sweepsUpFromMinToMaxAndBackDown () {
    int[] expected = {0, 1, 2, 3, 4, 3, 2, 1};
    assertArrayEquals(expected, app.SONIFICATION_MELODY_LANE_ORDER);
  }

  @Test
  void melodyLaneOrder_visitsMinAndMaxOnceEachAndTheRestTwice () {
    int[] occurrences = new int[5];
    for (int lane : app.SONIFICATION_MELODY_LANE_ORDER) {
      occurrences[lane]++;
    }
    assertEquals(1, occurrences[0], "Min (lane 0) should be visited once, at the bottom of the sweep");
    assertEquals(2, occurrences[1], "Leaning Low (lane 1) should be visited twice - rising and falling");
    assertEquals(2, occurrences[2], "Well-tempered (lane 2) should be visited twice - rising and falling");
    assertEquals(2, occurrences[3], "Leaning High (lane 3) should be visited twice - rising and falling");
    assertEquals(1, occurrences[4], "Max (lane 4) should be visited once, at the top of the sweep");
  }

  @Test
  void chordLaneOrder_isTheThreeMiddleLanesOnly () {
    // Leaning Low, Well-tempered, Leaning High - Min (0) and Max (4) are
    // left out, matching sonification.pde's own header comment.
    assertArrayEquals(new int[]{1, 2, 3}, app.SONIFICATION_CHORD_LANE_ORDER);
  }

  @Test
  void modeConstants_areFourDistinctValuesZeroToThree () {
    assertEquals(4, app.SONIFICATION_MODE_COUNT);
    int[] modes = {app.SONIFICATION_MODE_ABSOLUTE, app.SONIFICATION_MODE_NORMALIZED, app.SONIFICATION_MODE_CHORD, app.SONIFICATION_MODE_OVERLAID};
    assertArrayEquals(new int[]{0, 1, 2, 3}, modes);
  }

  @Test
  void laneOrderForMode_absoluteAndNormalizedAndOverlaid_allUseTheMelodySweep () {
    assertSame(app.SONIFICATION_MELODY_LANE_ORDER, app.sonificationLaneOrderForMode(app.SONIFICATION_MODE_ABSOLUTE));
    assertSame(app.SONIFICATION_MELODY_LANE_ORDER, app.sonificationLaneOrderForMode(app.SONIFICATION_MODE_NORMALIZED));
    assertSame(app.SONIFICATION_MELODY_LANE_ORDER, app.sonificationLaneOrderForMode(app.SONIFICATION_MODE_OVERLAID));
  }

  @Test
  void laneOrderForMode_chord_usesTheChordLaneOrder () {
    assertSame(app.SONIFICATION_CHORD_LANE_ORDER, app.sonificationLaneOrderForMode(app.SONIFICATION_MODE_CHORD));
  }

  @Test
  void modeName_matchesEachMidiFilenameTag () {
    assertEquals("absolute", app.sonificationModeName(app.SONIFICATION_MODE_ABSOLUTE));
    assertEquals("normalized", app.sonificationModeName(app.SONIFICATION_MODE_NORMALIZED));
    assertEquals("chord", app.sonificationModeName(app.SONIFICATION_MODE_CHORD));
    assertEquals("overlaid", app.sonificationModeName(app.SONIFICATION_MODE_OVERLAID));
  }

  @Test
  void voicesPerStep_isOneForEveryModeButOverlaid () {
    assertEquals(1, app.sonificationVoicesPerStep(app.SONIFICATION_MODE_ABSOLUTE));
    assertEquals(1, app.sonificationVoicesPerStep(app.SONIFICATION_MODE_NORMALIZED));
    assertEquals(1, app.sonificationVoicesPerStep(app.SONIFICATION_MODE_CHORD));
    assertEquals(2, app.sonificationVoicesPerStep(app.SONIFICATION_MODE_OVERLAID));
  }
}

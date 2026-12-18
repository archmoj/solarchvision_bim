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
  void chordPitches_optionA_fivePitchesInAscendingLaneOrder () {
    int[] pitches = app.sonificationChordPitches(syntheticNormals(), true, -30, 40);
    // Min lane (C2=36) at its own floor; Max lane (C6=84) one octave up
    // (C7=96); the three in between sit at 1/4, 1/2 and 3/4 of the way
    // into their own octave (3, 6 and 9 semitones), since the synthetic
    // values are evenly spaced across the interval.
    assertArrayEquals(new int[]{36, 51, 66, 81, 96}, pitches);
  }

  @Test
  void chordPitches_optionB_usesTheSharedAbsoluteScale_notLanes () {
    // Absolute mode over a [-30, 40] range (drybulb-like):
    // sonifyPitchOptionB() directly on each of the same 5 values.
    float[] normals = syntheticNormals();
    int[] pitches = app.sonificationChordPitches(normals, false, -30, 40);
    for (int lane = 0; lane < app.SONIFICATION_STAT_ORDER.length; lane++) {
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), pitches[lane]);
    }
  }

  @Test
  void chordStartTick_backToBackOneQuarterNoteApart () {
    assertEquals(0, app.sonificationChordStartTick(0, 96));
    assertEquals(96, app.sonificationChordStartTick(1, 96));
    assertEquals(480, app.sonificationChordStartTick(5, 96));
  }

  @Test
  void noteLeadTicks_oneSixteenthOfAQuarterNote () {
    assertEquals(6, app.sonificationNoteLeadTicks(96));
    assertEquals(30, app.sonificationNoteLeadTicks(480));
  }
}

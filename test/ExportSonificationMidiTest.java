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
  void melodyPitches_optionA_sweepsUpFromMinToMaxAndBackDown () {
    int[] pitches = app.sonificationMelodyPitches(syntheticNormals(), true, -30, 40);
    // Lane pitches (same as the lane-by-lane figures sonifyPitchOptionA()
    // gives directly): Min=36, Leaning Low=51, Well-tempered=66, Leaning
    // High=81, Max=96 - SONIFICATION_MELODY_LANE_ORDER's own
    // {0,1,2,3,4,3,2,1} shape then just walks up that list and back down,
    // landing on the exact same pitch both times a lane repeats.
    assertArrayEquals(new int[]{36, 51, 66, 81, 96, 81, 66, 51}, pitches);
  }

  @Test
  void melodyPitches_optionB_usesTheSharedAbsoluteScale_notLanes () {
    // Absolute mode over a [-30, 40] range (drybulb-like):
    // sonifyPitchOptionB() directly on each step's own lane value, in
    // SONIFICATION_MELODY_LANE_ORDER's own up-and-back-down order.
    float[] normals = syntheticNormals();
    int[] pitches = app.sonificationMelodyPitches(normals, false, -30, 40);
    for (int step = 0; step < app.SONIFICATION_MELODY_LANE_ORDER.length; step++) {
      int lane = app.SONIFICATION_MELODY_LANE_ORDER[step];
      float value = normals[app.SONIFICATION_STAT_ORDER[lane]];
      assertEquals(app.sonifyPitchOptionB(value, -30, 40), pitches[step]);
    }
  }

  @Test
  void columnStartTick_backToBackOneQuarterNoteApart () {
    assertEquals(0, app.sonificationColumnStartTick(0, 96));
    assertEquals(96, app.sonificationColumnStartTick(1, 96));
    assertEquals(480, app.sonificationColumnStartTick(5, 96));
  }

  @Test
  void melodyStepTicks_evenlyDividesAColumnIntoEightSteps () {
    assertEquals(12, app.sonificationMelodyStepTicks(96));
    assertEquals(60, app.sonificationMelodyStepTicks(480));
  }
}

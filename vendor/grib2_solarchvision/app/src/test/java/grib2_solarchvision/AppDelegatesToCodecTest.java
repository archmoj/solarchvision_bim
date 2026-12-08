package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/**
 * App.java's U_NUMx2/S_NUMx2/U_NUMx4/S_NUMx4/U_NUMx8/U_NUMxI/S_NUMxI/
 * getNthBit/IntToBinary32/IEEE32/wantsRing1/wantsRing2/ringPointCount are
 * now thin wrappers delegating to Grib2NumericCodec/Grib2RingSelection
 * (see App.java's own "NUMERIC DECODE - see Grib2NumericCodec" comment
 * and the comment just above wantsRing1 there). NumericDecodeHelpersTest
 * and RingSelectionTest test the real logic directly against those two
 * classes (and can run fully offline - see
 * test/run_pure_tests_offline.sh); this file is the separate, narrow
 * guard that App's wrappers haven't drifted from what they delegate to -
 * e.g. someone editing one copy of a formula without the other. Needs a
 * real App instance (GribTestSupport), so unlike the two tests above,
 * this one is Gradle-only, not part of the offline fallback.
 */
class AppDelegatesToCodecTest {

  @Test
  void numericHelpers_delegateToGrib2NumericCodec () {
    App app = GribTestSupport.newApp();

    assertEquals(Grib2NumericCodec.U_NUMx2(1, 44), app.U_NUMx2(1, 44));
    assertEquals(Grib2NumericCodec.S_NUMx2(129, 44), app.S_NUMx2(129, 44));
    assertEquals(Grib2NumericCodec.U_NUMx4(0, 1, 0, 0), app.U_NUMx4(0, 1, 0, 0));
    assertEquals(Grib2NumericCodec.S_NUMx4(128, 1, 0, 0), app.S_NUMx4(128, 1, 0, 0));
    assertEquals(Grib2NumericCodec.U_NUMx8(0, 0, 0, 0, 0, 0, 6, 131), app.U_NUMx8(0, 0, 0, 0, 0, 0, 6, 131));
    assertEquals(Grib2NumericCodec.U_NUMxI(new int[]{1, 0, 1}), app.U_NUMxI(new int[]{1, 0, 1}));
    assertEquals(Grib2NumericCodec.S_NUMxI(new int[]{1, 0, 1}), app.S_NUMxI(new int[]{1, 0, 1}));
    assertEquals(Grib2NumericCodec.getNthBit((byte) 0xA5, 3), app.getNthBit((byte) 0xA5, 3));
    assertEquals(Grib2NumericCodec.IntToBinary32(5), app.IntToBinary32(5));
    assertEquals(Grib2NumericCodec.IEEE32("00111111100000000000000000000000"),
                 app.IEEE32("00111111100000000000000000000000"), 1e-6f);
  }

  @Test
  void ringSelection_delegatesToGrib2RingSelection () {
    App app = GribTestSupport.newApp();

    for (float km : new float[]{0, -1, -5, 10}) {
      for (boolean isEnsemble : new boolean[]{false, true}) {
        assertEquals(Grib2RingSelection.wantsRing1(km), app.wantsRing1(km),
          "wantsRing1 mismatch at km=" + km);
        assertEquals(Grib2RingSelection.wantsRing2(km, isEnsemble), app.wantsRing2(km, isEnsemble),
          "wantsRing2 mismatch at km=" + km + " isEnsemble=" + isEnsemble);
        assertEquals(Grib2RingSelection.ringPointCount(km, isEnsemble), app.ringPointCount(km, isEnsemble),
          "ringPointCount mismatch at km=" + km + " isEnsemble=" + isEnsemble);
      }
    }
  }
}

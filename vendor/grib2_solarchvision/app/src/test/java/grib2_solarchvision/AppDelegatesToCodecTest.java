package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

/**
 * App.java's U_NUMx2/S_NUMx2/U_NUMx4/S_NUMx4/U_NUMx8/U_NUMxI/S_NUMxI/
 * getNthBit/IntToBinary32/IEEE32/wantsRing1/wantsRing2/ringPointCount/
 * sin_ang/cos_ang/tan_ang/asin_ang/acos_ang/atan_ang/atan2_ang/
 * dist_lon_lat/destinationPoint/bearingBetween/formatYYYYMMDDHH/
 * validTimeString/xmlEscape are now thin wrappers delegating to
 * Grib2NumericCodec/Grib2RingSelection/Grib2Geodesy/Grib2TimeFormat/
 * Grib2XmlUtil (see each one's own "- see GribXxx" comment in App.java).
 * NumericDecodeHelpersTest, RingSelectionTest, Grib2GeodesyTest,
 * Grib2TimeFormatTest, Grib2DataDecodeTest and Grib2XmlUtilTest test the
 * real logic directly against those classes (and can run fully offline -
 * see test/run_pure_tests_offline.sh); this file is the separate, narrow
 * guard that App's wrappers haven't drifted from what they delegate to -
 * e.g. someone editing one copy of a formula without the other. Needs a
 * real App instance (GribTestSupport), so unlike the tests above, this
 * one is Gradle-only, not part of the offline fallback.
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

  @Test
  void geodesyHelpers_delegateToGrib2Geodesy () {
    App app = GribTestSupport.newApp();

    assertEquals(Grib2Geodesy.sinAng(30), app.sin_ang(30));
    assertEquals(Grib2Geodesy.cosAng(60), app.cos_ang(60));
    assertEquals(Grib2Geodesy.tanAng(45), app.tan_ang(45));
    assertEquals(Grib2Geodesy.asinAng(1), app.asin_ang(1));
    assertEquals(Grib2Geodesy.acosAng(0), app.acos_ang(0));
    assertEquals(Grib2Geodesy.atanAng(1), app.atan_ang(1));
    assertEquals(Grib2Geodesy.atan2Ang(1, 1), app.atan2_ang(1, 1));
    assertEquals(Grib2Geodesy.distLonLat(0, 0, 1, 1), app.dist_lon_lat(0, 0, 1, 1));

    float[] expectedDest = Grib2Geodesy.destinationPoint(-79.4f, 43.7f, 230, 50);
    float[] actualDest = app.destinationPoint(-79.4f, 43.7f, 230, 50);
    assertArrayEquals(expectedDest, actualDest, 0.0f);

    assertEquals(Grib2Geodesy.bearingBetween(0, 0, 1, 1), app.bearingBetween(0, 0, 1, 1));
  }

  @Test
  void timeFormatHelpers_delegateToGrib2TimeFormat () {
    App app = GribTestSupport.newApp();

    assertEquals(Grib2TimeFormat.formatYYYYMMDDHH(2026, 1, 1, 6), app.formatYYYYMMDDHH(2026, 1, 1, 6));
    assertEquals(
      Grib2TimeFormat.validTimeString(App.DATA_ModelYear, App.DATA_ModelMonth, App.DATA_ModelDay, App.DATA_ModelRun, 24),
      app.validTimeString(24)
    );
  }

  @Test
  void xmlEscape_delegatesToGrib2XmlUtil () {
    App app = GribTestSupport.newApp();

    assertEquals(Grib2XmlUtil.xmlEscape("A & B <tag>"), app.xmlEscape("A & B <tag>"));
  }

  @Test
  void mathUtilHelpers_delegateToGrib2MathUtil () {
    App app = GribTestSupport.newApp();

    assertEquals(Grib2MathUtil.roundTo(7.3f, 5), app.roundTo(7.3f, 5));
    assertEquals(Grib2MathUtil.isInside(5, 5, 0, 0, 10, 10), app.isInside(5, 5, 0, 0, 10, 10));
  }

  @Test
  void projectionHelpers_delegateToGrib2Projection () {
    App app = GribTestSupport.newApp();
    // App's grid fields default to projection 0 with gridNx/gridNy = 0
    // (unset until a real GRIB2 message is decoded) - set a plain 1-degree
    // global grid directly so getLonLat/getIxIy have something real to
    // divide by, matching Grib2ProjectionTest's own plainLatLonGrid().
    app.gridTypeOfProjection = 0;
    app.gridLa1 = -90; app.gridLo1 = -180;
    app.gridLa2 = 90;  app.gridLo2 = 180;
    app.gridNx = 360;  app.gridNy = 180;

    Grib2Projection.GridConfig g = new Grib2Projection.GridConfig(
      0, -90, -180, 90, 180, 360, 180,
      0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0
    );

    assertArrayEquals(Grib2Projection.getLonLat(180, 90, g), app.getLonLat(180, 90), 0.0f);
    assertArrayEquals(Grib2Projection.getIxIy(0, 0, g), app.getIxIy(0, 0), 0.0f);
  }
}

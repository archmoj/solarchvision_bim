package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

// Regression guard for Grib2MathUtil's roundTo/isInside - small, already-
// pure utility methods with no direct tests before this extraction. Every
// expected value here was independently verified via a standalone
// javac/java run before this test was written.
class Grib2MathUtilTest {

  @Test
  void roundTo_closerToFloor_roundsDown () {
    // 7.3 is 2.3 above 5 and 2.7 below 10 - closer to the floor multiple.
    assertEquals(5.0f, Grib2MathUtil.roundTo(7.3f, 5), 0.0f);
  }

  @Test
  void roundTo_closerToCeil_roundsUp () {
    // 8.0 is 3 above 5 and 2 below 10 - closer to the ceiling multiple.
    assertEquals(10.0f, Grib2MathUtil.roundTo(8.0f, 5), 0.0f);
  }

  @Test
  void roundTo_exactMultiple_isUnchanged () {
    assertEquals(10.0f, Grib2MathUtil.roundTo(10.0f, 5), 0.0f);
  }

  @Test
  void roundTo_negativeValue () {
    assertEquals(-5.0f, Grib2MathUtil.roundTo(-7.3f, 5), 0.0f);
  }

  @Test
  void isInside_pointStrictlyInside_returnsOne () {
    assertEquals(1, Grib2MathUtil.isInside(5, 5, 0, 0, 10, 10));
  }

  @Test
  void isInside_pointOnLeftBoundary_returnsZero () {
    assertEquals(0, Grib2MathUtil.isInside(0, 5, 0, 0, 10, 10));
  }

  @Test
  void isInside_pointOnRightBoundary_returnsZero () {
    assertEquals(0, Grib2MathUtil.isInside(10, 5, 0, 0, 10, 10));
  }

  @Test
  void isInside_pointOutside_returnsZero () {
    assertEquals(0, Grib2MathUtil.isInside(-1, -1, 0, 0, 10, 10));
  }
}

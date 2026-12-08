package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;

// Regression guard for Grib2Geodesy. destinationPoint/bearingBetween place
// ring2's actual sample points and compute the XML "dist_angle" attribute,
// but before this extraction RingSelectionTest only ever checked ring
// point *counts* - never that a point lands at the right position or
// bearing. Every expected value here was independently verified via a
// standalone javac/java run (known trig identities, a known ~111.1
// km-per-degree equatorial longitude spacing, and destinationPoint/
// bearingBetween checked as inverses of each other) before this test was
// written - see Grib2Geodesy's own doc comment.
class Grib2GeodesyTest {

  private static final float EPS = 1e-4f;

  @Test
  void trigHelpers_matchKnownAngleIdentities () {
    assertEquals(0.5f, Grib2Geodesy.sinAng(30), EPS);
    assertEquals(0.5f, Grib2Geodesy.cosAng(60), EPS);
    assertEquals(1.0f, Grib2Geodesy.tanAng(45), EPS);
    assertEquals(90.0f, Grib2Geodesy.asinAng(1), EPS);
    assertEquals(90.0f, Grib2Geodesy.acosAng(0), EPS);
    assertEquals(45.0f, Grib2Geodesy.atan2Ang(1, 1), EPS);
  }

  @Test
  void distLonLat_sameSamePoint_isZero () {
    assertEquals(0.0f, Grib2Geodesy.distLonLat(45, 45, 45, 45), 0.0f);
  }

  @Test
  void distLonLat_oneEquatorialDegree_isAboutOneHundredElevenKm () {
    // One degree of longitude at the equator is ~111.1 km at Earth's mean
    // radius - a standard, independently-known reference figure.
    float d = Grib2Geodesy.distLonLat(0, 0, 1, 0);
    assertEquals(111.13f, d, 0.1f);
  }

  @Test
  void destinationPoint_dueEast_oneEquatorialDegree () {
    float oneDegKm = (2 * (float) Math.PI * Grib2Geodesy.EARTH_RADIUS_KM) / 360.0f;
    float[] dest = Grib2Geodesy.destinationPoint(0, 0, 90, oneDegKm);
    assertEquals(1.0f, dest[0], EPS);
    assertEquals(0.0f, dest[1], 1e-5f);
  }

  @Test
  void destinationPoint_dueNorth_oneEquatorialDegree () {
    float oneDegKm = (2 * (float) Math.PI * Grib2Geodesy.EARTH_RADIUS_KM) / 360.0f;
    float[] dest = Grib2Geodesy.destinationPoint(10, 0, 0, oneDegKm);
    assertEquals(10.0f, dest[0], EPS);
    assertEquals(1.0f, dest[1], EPS);
  }

  @Test
  void bearingBetween_isInverseOf_destinationPoint_east () {
    float oneDegKm = (2 * (float) Math.PI * Grib2Geodesy.EARTH_RADIUS_KM) / 360.0f;
    float[] dest = Grib2Geodesy.destinationPoint(0, 0, 90, oneDegKm);
    assertEquals(90.0f, Grib2Geodesy.bearingBetween(0, 0, dest[0], dest[1]), EPS);
  }

  @Test
  void bearingBetween_isInverseOf_destinationPoint_north () {
    float oneDegKm = (2 * (float) Math.PI * Grib2Geodesy.EARTH_RADIUS_KM) / 360.0f;
    float[] dest = Grib2Geodesy.destinationPoint(10, 0, 0, oneDegKm);
    assertEquals(0.0f, Grib2Geodesy.bearingBetween(10, 0, dest[0], dest[1]), EPS);
  }

  @Test
  void roundTrip_destinationPoint_thenDistLonLat_recoversDistance () {
    // A bearing that isn't a cardinal direction, to exercise the general
    // case rather than just the N/E axis-aligned ones above.
    float[] dest = Grib2Geodesy.destinationPoint(-79.4f, 43.7f, 230, 50);
    float roundTripDist = Grib2Geodesy.distLonLat(-79.4, 43.7, dest[0], dest[1]);
    assertEquals(50.0f, roundTripDist, 0.01f);
  }
}

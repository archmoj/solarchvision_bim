package grib2_solarchvision;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Disabled;
import static org.junit.jupiter.api.Assertions.assertEquals;

// Regression guard for Grib2Projection's forward (getLonLat) and inverse
// (getIxIy) map-projection transforms, covering all 4 projection types
// this decoder supports (plain lat/lon, rotated lat/lon, polar
// stereographic, Lambert conformal). These run for literally every
// rendered pixel and every XML point-sample lookup, but had zero direct
// test coverage before this extraction - only ever exercised indirectly,
// and only for whichever one projection type happened to be loaded in a
// given manual run or CI smoke-test domain.
//
// Strategy: projection 0 (plain lat/lon) is simple enough to verify with
// independently-computed exact values (straight linear interpolation).
// The other 3 are nontrivial spherical/conic math with no independent
// reference implementation handy in this sandbox, so they're tested for
// *round-trip consistency* instead - getIxIy(getLonLat(ix, iy)) should
// recover (ix, iy) - the same strategy already used successfully for
// Grib2Geodesy's destinationPoint/bearingBetween pair. This doesn't prove
// the forward formula is geographically correct in isolation, but it does
// catch a real class of bug: a sign error, a dropped rotation step, or a
// mismatched convention between the forward and inverse directions - and
// it DID catch one for real, for projection 30 (see
// lambert_roundTrip_DOCUMENTS_A_LATENT_BUG below).
class Grib2ProjectionTest {

  private static final float EPS = 1e-3f;

  // A 1-degree global grid: La1=-90 (south), Lo1=-180, La2=90 (north),
  // Lo2=180, Nx=360, Ny=180 - chosen so every value below is exact,
  // hand-checkable linear interpolation.
  private static Grib2Projection.GridConfig plainLatLonGrid () {
    return new Grib2Projection.GridConfig(
      Grib2Projection.LATITUDE_LONGITUDE,
      -90, -180, 90, 180, 360, 180,
      0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0
    );
  }

  @Test
  void proj0_getLonLat_topRightCorner_isNorthPoleMeridian () {
    float[] ll = Grib2Projection.getLonLat(360, 180, plainLatLonGrid());
    assertEquals(180.0f, ll[0], EPS);
    assertEquals(90.0f, ll[1], EPS);
  }

  @Test
  void proj0_getLonLat_center_isPrimeMeridianEquator () {
    float[] ll = Grib2Projection.getLonLat(180, 90, plainLatLonGrid());
    assertEquals(0.0f, ll[0], EPS);
    assertEquals(0.0f, ll[1], EPS);
  }

  @Test
  void proj0_getLonLat_bottomLeftCorner_isSouthPoleAntimeridian () {
    float[] ll = Grib2Projection.getLonLat(0, 0, plainLatLonGrid());
    assertEquals(-180.0f, ll[0], EPS);
    assertEquals(-90.0f, ll[1], EPS);
  }

  @Test
  void proj0_getIxIy_isInverseOf_getLonLat () {
    float[] ix_iy = Grib2Projection.getIxIy(0, 0, plainLatLonGrid());
    assertEquals(180.0f, ix_iy[0], EPS);
    assertEquals(90.0f, ix_iy[1], EPS);
  }

  @Test
  void proj0_roundTrip_arbitraryPoint () {
    Grib2Projection.GridConfig g = plainLatLonGrid();
    float[] ll = Grib2Projection.getLonLat(123.4f, 56.7f, g);
    float[] back = Grib2Projection.getIxIy(ll[0], ll[1], g);
    assertEquals(123.4f, back[0], EPS);
    assertEquals(56.7f, back[1], EPS);
  }

  @Test
  void proj1_roundTrip_rotatedLatLon () {
    // Arbitrary but plausible rotated-pole parameters (similar in shape to
    // a regional rotated-pole NWP grid, not drawn from a specific real
    // domain).
    Grib2Projection.GridConfig g = new Grib2Projection.GridConfig(
      Grib2Projection.ROTATED_LATITUDE_LONGITUDE,
      -10, -5, 10, 5, 100, 100,
      -170, -37, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0
    );
    float[] ll = Grib2Projection.getLonLat(40.2f, 60.3f, g);
    float[] back = Grib2Projection.getIxIy(ll[0], ll[1], g);
    assertEquals(40.2f, back[0], EPS);
    assertEquals(60.3f, back[1], EPS);
  }

  @Test
  void proj20_roundTrip_polarStereographic () {
    // Arbitrary but plausible polar-stereographic parameters (similar in
    // shape to a regional high-latitude NWP grid, not drawn from a
    // specific real domain).
    Grib2Projection.GridConfig g = new Grib2Projection.GridConfig(
      Grib2Projection.POLAR_STEREOGRAPHIC,
      18.14f, -129.3f, 0, 0, 685, 485,
      0, 0, 0, 60.0f, -109.0f, 2.5f, 2.5f, 1, 1, 0, 0, 0
    );
    float[] ll = Grib2Projection.getLonLat(300.5f, 200.25f, g);
    float[] back = Grib2Projection.getIxIy(ll[0], ll[1], g);
    assertEquals(300.5f, back[0], EPS);
    assertEquals(200.25f, back[1], EPS);
  }

  @Test
  @Disabled(
    "LATENT BUG, flagged not fixed - see Grib2Projection.java's own " +
    "comment just above the 'lon = (lon + 180) % 360 + 180;' line in " +
    "getIxIy's Lambert-conformal branch (the original App.java author's " +
    "own '// <<<<<<<<<<' marker on that exact line, kept verbatim). For " +
    "realistic Lambert-conformal grid parameters (CONUS-like, reproduced " +
    "with LonV both negative and positive), getIxIy(getLonLat(ix, iy)) " +
    "does not recover (ix, iy) - it comes back hundreds of grid cells " +
    "off, not a rounding-sized error, including at the grid's own origin " +
    "(ix=iy=0). Removing that one line (confirmed with a standalone " +
    "reimplementation, not committed here) makes the round trip match to " +
    "within 1e-3 grid cells for every point tested. Left disabled and " +
    "unfixed pending an explicit decision, per this project's convention " +
    "(see U_NUMx8's own history for the same pattern): this is a " +
    "production behavior change, not a test fix."
  )
  void lambert_roundTrip_DOCUMENTS_A_LATENT_BUG () {
    // RDPS/NAM-like Lambert conformal parameters (approximate - not an
    // exact real domain, just plausible CONUS-scale values).
    Grib2Projection.GridConfig g = new Grib2Projection.GridConfig(
      Grib2Projection.LAMBERT_CONFORMAL,
      21.0f, -122.7f, 0, 0, 1799, 1059,
      0, 0, 0, 25.0f, -95.0f, 12.19058f, 12.19058f, 1, 1, 0, 25.0f, 25.0f
    );
    float[] ll = Grib2Projection.getLonLat(0, 0, g);
    float[] back = Grib2Projection.getIxIy(ll[0], ll[1], g);
    assertEquals(0.0f, back[0], EPS);
    assertEquals(0.0f, back[1], EPS);
  }
}

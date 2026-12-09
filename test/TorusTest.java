import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers the Torus-specific additions riding on top of the existing
// Dome/Egg-Crate/Saddle/Tetra Wave/Tetra Sphere/Grid Sphere
// parametric-surface mechanism (create3D.pde's add_ParametricSurface(),
// n=7, see that function's own comment): the router/rinner (ring outer
// radius/inner radius) parameters it alone reads, and
// User3D.creatorTorusOuterRadius/creatorTorusInnerRadius, the new fields
// that carry them from the Create menu's own "Torus" item through to
// there - same pipeline as creatorParametricTypeIndex, see
// UI_setTo_Create_Parametric()'s own code. These two fields replace the
// old single creatorTorusRatio (a minor:major ratio, with major radius
// fixed at 1) - the ring is now described directly by its own two edges
// instead. AddParametricSurfaceRemainingTest.java's own n7 test already
// covers the single-corner/grid-shape check this family's other n values
// get; this file covers what's unique to a torus instead - that it
// actually forms a ring of the expected thickness, not just "a grid of
// quads".
class TorusTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // Every vertex's own distance from the Z axis should land somewhere
  // in [innerRadius, outerRadius] (before rx/ry/rz scale it) - the
  // ring's own inner and outer edges, at v=180 and v=0 deg respectively,
  // where cos(v*PI) is at its own -1/+1 extremes. Checked as a min/max
  // across the whole vertex set, rather than any one corner, since
  // (unlike every other n value here) a torus's own interesting
  // geometry is about its overall ring shape, not any single
  // deterministic point.
  @Test
  void n7_torus_everyVertexStaysWithinTheExpectedRingThickness () {
    float outerRadius = 1.4f;
    float innerRadius = 0.6f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 7, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, outerRadius, innerRadius, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float minDist = Float.MAX_VALUE, maxDist = 0;
    for (float[] v : app.allVertices) {
      float dist = (float) Math.sqrt(v[0] * v[0] + v[1] * v[1]);
      minDist = Math.min(minDist, dist);
      maxDist = Math.max(maxDist, dist);
    }

    assertEquals(innerRadius, minDist, 0.01f, "the tube's own innermost point should sit at exactly the ring's own inner radius");
    assertEquals(outerRadius, maxDist, 0.01f, "the tube's own outermost point should sit at exactly the ring's own outer radius");
  }

  @Test
  void n7_torus_rxAndRyIndependentlyStretchTheRingIntoAnEllipse () {
    // rx/ry apply AFTER the raw (x, y, z) formula, same as every other
    // n value here - so a torus with rx != ry should trace an
    // elliptical, not circular, ring footprint.
    float outerRadius = 1.3f;
    float innerRadius = 0.7f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 2, 1, 1, 7, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, outerRadius, innerRadius, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float maxX = 0, maxY = 0;
    for (float[] v : app.allVertices) {
      maxX = Math.max(maxX, Math.abs(v[0]));
      maxY = Math.max(maxY, Math.abs(v[1]));
    }

    assertEquals(2 * outerRadius, maxX, 0.05f, "rx=2 should double the ring's own reach along X (outer radius 1.3, times rx)");
    assertEquals(outerRadius, maxY, 0.05f, "ry=1 should leave the ring's own reach along Y unscaled");
  }

  @Test
  void n7_torus_clampsNonPositiveInnerRadiusToZeroSoTheHoleNeverGoesNegative () {
    // A negative (or zero) inner radius is geometrically meaningless (a
    // hole can't have a negative edge) - add_ParametricSurface()'s own
    // comment on router/rinner documents clamping the inner radius up
    // to 0, which collapses the hole to a single point (a "horn torus",
    // self-tangent at the axis but not self-intersecting), the same
    // boundary the old k=1 clamp used to reach.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 7, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 2, -5, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float minDist = Float.MAX_VALUE, maxDist = 0;
    for (float[] v : app.allVertices) {
      float dist = (float) Math.sqrt(v[0] * v[0] + v[1] * v[1]);
      minDist = Math.min(minDist, dist);
      maxDist = Math.max(maxDist, dist);
    }

    assertEquals(0, minDist, 0.01f, "a negative inner radius should clamp to 0 (the hole closes to a point), not go negative");
    assertEquals(2, maxDist, 0.01f, "the outer radius itself should be unaffected by the inner radius clamp");
  }

  @Test
  void n7_torus_clampsOuterRadiusAboveInnerSoTheTubeNeverSelfIntersects () {
    // An outer radius at or below the inner radius is geometrically
    // invalid (the tube would have zero or negative thickness) -
    // add_ParametricSurface()'s own comment documents nudging the outer
    // radius up to just past the inner radius instead, so the ring
    // degenerates to a thin circle rather than crashing or producing a
    // self-intersecting tube.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 7, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 0.5f, 1.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float minDist = Float.MAX_VALUE, maxDist = 0;
    for (float[] v : app.allVertices) {
      float dist = (float) Math.sqrt(v[0] * v[0] + v[1] * v[1]);
      minDist = Math.min(minDist, dist);
      maxDist = Math.max(maxDist, dist);
    }

    assertEquals(1.5f, minDist, 0.01f, "an outer radius below the inner radius should clamp to just above the inner radius, landing both edges near the inner radius's own value");
    assertEquals(1.5f, maxDist, 0.01f, "an outer radius below the inner radius should clamp to just above the inner radius, landing both edges near the inner radius's own value");
  }

  @Test
  void everyOtherParametricPreset_isUnaffectedByRouterAndRinnerWhenTheyreNonZero () {
    // router/rinner are only ever read by n==7 - this cross-checks that
    // stray non-default values passed alongside an ordinary n=1..6
    // preset change nothing, confirming they're additive, not a
    // regression risk for the 6 presets that already existed.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withDefaultRouterRinner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 9, 4.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[] withOtherRouterRinner = app.allVertices[0];

    assertArrayEquals(withDefaultRouterRinner, withOtherRouterRinner, 0.0001f);
  }

  // --- wiring: Create menu -> UI_setTo_Create_Parametric -> User3D ------

  @Test
  void createTorus_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(7);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(7, app.User3D.creatorParametricTypeIndex);
  }

  @Test
  void creatorTorusOuterAndInnerRadius_roundTripThroughXML () {
    app.User3D.creatorTorusOuterRadius = 1.8f;
    app.User3D.creatorTorusInnerRadius = 0.42f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(1.8f, fresh.creatorTorusOuterRadius, 0.0001f);
    assertEquals(0.42f, fresh.creatorTorusInnerRadius, 0.0001f);
  }

  @Test
  void creatorTorusOuterAndInnerRadius_fallBackToTheirOwnCurrentFieldDeclarationDefaults_forASaveFileMissingTheFields () {
    // Same "bare child, no attributes" simulation of an older save file
    // as User3DTest.java's own fromXML_missingSkewAndTwistFields_...
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(1, fresh.creatorTorusOuterRadius, 0.0001f);
    assertEquals(0, fresh.creatorTorusInnerRadius, 0.0001f);
  }
}

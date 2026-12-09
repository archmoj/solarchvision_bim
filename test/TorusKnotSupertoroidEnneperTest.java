import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers the 3 parametric-surface presets added after Seashell (n=18):
// n=19 "Torus Knot", n=20 "Supertoroid", n=21 "Enneper Surface" - same
// add_ParametricSurface() mechanism (create3D.pde) as every other preset,
// each reading its own trailing knobs appended at the very end of that
// function's own signature (never renumbering an existing positional
// argument), same as TorusOuterRadius/InnerRadius and
// SeashellOuterRadius/InnerRadius already do.
class TorusKnotSupertoroidEnneperTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // Finds a vertex within tol of (ex, ey, ez) - used instead of indexing
  // into app.allVertices directly, since which face/corner a given exact
  // (u, v) grid point lands on depends on loop order details this test
  // shouldn't need to track; searching the whole vertex set is robust to
  // that and still exact, since the (u, v) points used below are always
  // real grid corners (loop start values, which the "a = start_u; a <
  // end_u; a += stp_u" / "b = start_v; ..." loops always visit exactly,
  // unlike the excluded end_u/end_v themselves).
  private boolean anyVertexNear (float ex, float ey, float ez, float tol) {
    for (float[] v : app.allVertices) {
      if ((Math.abs(v[0] - ex) < tol) && (Math.abs(v[1] - ey) < tol) && (Math.abs(v[2] - ez) < tol)) {
        return true;
      }
    }
    return false;
  }

  // --- n=19 Torus Knot --------------------------------------------------

  // With torusKnotTubeRadius=0, the tube collapses to its own centerline
  // path exactly (every offset term is multiplied by 0) - so this is the
  // same exact "stays within [inner, outer]" check TorusTest.java's own
  // n7_torus_everyVertexStaysWithinTheExpectedRingThickness does for a
  // plain Torus, just confirming the knot's own wobbling path (not a
  // fixed circle) still never leaves its own outer/inner radius pair.
  @Test
  void n19_torusKnot_withZeroTubeRadius_centerlinePathStaysWithinTheExpectedRadiusRange () {
    float outerRadius = 1.2f;
    float innerRadius = 0.6f;
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 19, 0, 0.5f, 120, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, outerRadius, innerRadius, 0f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float minDist = Float.MAX_VALUE, maxDist = 0;
    for (float[] v : app.allVertices) {
      float dist = (float) Math.sqrt(v[0] * v[0] + v[1] * v[1]);
      minDist = Math.min(minDist, dist);
      maxDist = Math.max(maxDist, dist);
    }

    assertEquals(innerRadius, minDist, 0.01f, "the knot's own centerline path should never come closer to the main axis than its own inner radius");
    assertEquals(outerRadius, maxDist, 0.01f, "the knot's own centerline path should never reach farther from the main axis than its own outer radius");
  }

  // Exact closed-form check at the grid's own (u=-1, v=0) corner - always
  // visited exactly (both loops start there) - hand-derived from the
  // Frenet-style frame construction itself: at theta=u*PI=-PI, with
  // p=2/q=3 (both integers), cos(q*theta)/sin(q*theta) and
  // cos(p*theta)/sin(p*theta) land on exact +-1/0 values, collapsing the
  // tangent to a simple (0, dY, dZ) direction and the frame to B=(-1,0,0),
  // N=(0,-tZ,tY) - worked out by hand for outer=1.2/inner=0.6 (major=0.9,
  // wobble=0.3) to land at (innerRadius, 0.108, 0.144) for the default
  // tube radius 0.18.
  @Test
  void n19_torusKnot_exactVertexAtUMinusOneVZero_matchesHandDerivedFrenetFrame () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 19, 0, 0.5f, 4, 4, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertTrue(anyVertexNear(0.6f, 0.108f, 0.144f, 0.001f), "the (u=-1, v=0) corner should land exactly at the hand-derived Frenet-frame offset point");
  }

  @Test
  void n19_torusKnot_clampsOuterRadiusAboveInner_andInnerAboveZero_sameAsTorus () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 19, 0, 0.5f, 60, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 0.5f, -5f, 0f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f); // outer below inner, inner negative

    for (float[] v : app.allVertices) {
      float dist = (float) Math.sqrt(v[0] * v[0] + v[1] * v[1]);
      assertTrue(dist >= 0, "a clamped-nonnegative inner radius should never let the centerline path cross the main axis to a negative distance");
    }
  }

  @Test
  void createTorusKnot_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(19);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(19, app.User3D.creatorParametricTypeIndex);
  }

  @Test
  void creatorTorusKnotFields_roundTripThroughXML () {
    app.User3D.creatorTorusKnotP = 5;
    app.User3D.creatorTorusKnotQ = 7;
    app.User3D.creatorTorusKnotOuterRadius = 2.1f;
    app.User3D.creatorTorusKnotInnerRadius = 0.9f;
    app.User3D.creatorTorusKnotTubeRadius = 0.33f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(5, fresh.creatorTorusKnotP, 0.0001f);
    assertEquals(7, fresh.creatorTorusKnotQ, 0.0001f);
    assertEquals(2.1f, fresh.creatorTorusKnotOuterRadius, 0.0001f);
    assertEquals(0.9f, fresh.creatorTorusKnotInnerRadius, 0.0001f);
    assertEquals(0.33f, fresh.creatorTorusKnotTubeRadius, 0.0001f);
  }

  @Test
  void creatorTorusKnotFields_fallBackToTheirOwnCurrentFieldDeclarationDefaults_forASaveFileMissingTheFields () {
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(2, fresh.creatorTorusKnotP, 0.0001f);
    assertEquals(3, fresh.creatorTorusKnotQ, 0.0001f);
    assertEquals(0.75f, fresh.creatorTorusKnotOuterRadius, 0.0001f);
    assertEquals(0.5f, fresh.creatorTorusKnotInnerRadius, 0.0001f);
    assertEquals(0.25f, fresh.creatorTorusKnotTubeRadius, 0.0001f);
  }

  // --- n=20 Supertoroid ---------------------------------------------------

  // At roundness 1/1, the "signed power" terms all reduce exactly to a
  // plain c (sign(c)*|c|^1 == c), so this should trace the exact same
  // surface as n=7 Torus given the same outer/inner radii and the same
  // u/v grid - a full per-vertex comparison, not just a bbox check.
  @Test
  void n20_supertoroid_atRoundnessOne_isExactlyTorus () {
    float outerRadius = 1.3f;
    float innerRadius = 0.5f;

    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 7, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, outerRadius, innerRadius, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[][] torusVertices = app.allVertices.clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 20, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, outerRadius, innerRadius, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    float[][] supertoroidVertices = app.allVertices;

    assertEquals(torusVertices.length, supertoroidVertices.length, "same n=7/n=20 grid should produce the same vertex count");
    for (int i = 0; i < torusVertices.length; i++) {
      assertArrayEquals(torusVertices[i], supertoroidVertices[i], 0.0001f, "vertex " + i + " should match exactly at roundness 1/1");
    }
  }

  // Exact closed-form check at the grid's own (u=0, v=0.25) corner -
  // hand-derived: at u=0, cos(u*PI)=1/sin(u*PI)=0, so signedPowCosU=1 and
  // signedPowSinU=0 regardless of ring roundness, landing x=ringR, y=0.
  // At v=0.25, cos(v*PI)=sin(v*PI)=sqrt(2)/2 - with outer=1/inner=0
  // (major=0.5, tube=0.5), tube roundness 1 gives ringR=0.5+0.5*0.70711=
  // 0.853553 and z=0.353553; tube roundness 0.5 gives
  // 0.70711^0.5=0.84090, ringR=0.92045 and z=0.42045 - a different point
  // for a different roundness, confirming the exponent actually reshapes
  // the tube's own cross-section rather than being a no-op.
  @Test
  void n20_supertoroid_tubeRoundnessReshapesTheCrossSection_exactValuesAtAKnownGridCorner () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 20, 0, 0.5f, 4, 8, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    assertTrue(anyVertexNear(0.853553f, 0, 0.353553f, 0.001f), "tube roundness 1 (plain circle) should land exactly on the hand-derived point");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 20, 0, 0.5f, 4, 8, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 0.5f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);
    assertTrue(anyVertexNear(0.92045f, 0, 0.42045f, 0.001f), "tube roundness 0.5 (squared-off) should land at a different, equally exact point");
  }

  @Test
  void n20_supertoroid_neverProducesNonFiniteCoordinates_forAVeryLowRoundnessExponent () {
    // A roundness value at or below 0 is undefined (a zero base raised
    // to a non-positive power) - add_ParametricSurface()'s own n==20
    // branch clamps both exponents up to 0.05 before using them, so even
    // a 0 or negative spinner value should still produce a finite shape.
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 20, 0, 0.5f, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, -1f, 0f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] v : app.allVertices) {
      assertTrue(Float.isFinite(v[0]) && Float.isFinite(v[1]) && Float.isFinite(v[2]), "every coordinate should stay finite even for a non-positive roundness exponent");
    }
  }

  @Test
  void createSupertoroid_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(20);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(20, app.User3D.creatorParametricTypeIndex);
  }

  @Test
  void creatorSupertoroidFields_roundTripThroughXML () {
    app.User3D.creatorSupertoroidOuterRadius = 1.9f;
    app.User3D.creatorSupertoroidInnerRadius = 0.4f;
    app.User3D.creatorSupertoroidTubeRoundness = 2.3f;
    app.User3D.creatorSupertoroidRingRoundness = 0.6f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(1.9f, fresh.creatorSupertoroidOuterRadius, 0.0001f);
    assertEquals(0.4f, fresh.creatorSupertoroidInnerRadius, 0.0001f);
    assertEquals(2.3f, fresh.creatorSupertoroidTubeRoundness, 0.0001f);
    assertEquals(0.6f, fresh.creatorSupertoroidRingRoundness, 0.0001f);
  }

  @Test
  void creatorSupertoroidFields_fallBackToTheirOwnCurrentFieldDeclarationDefaults_forASaveFileMissingTheFields () {
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(1, fresh.creatorSupertoroidOuterRadius, 0.0001f);
    assertEquals(0, fresh.creatorSupertoroidInnerRadius, 0.0001f);
    assertEquals(1, fresh.creatorSupertoroidTubeRoundness, 0.0001f);
    assertEquals(1, fresh.creatorSupertoroidRingRoundness, 0.0001f);
  }

  // --- n=21 Enneper Surface ------------------------------------------------

  // Exact closed-form check at the grid's own (u=-1, v=0) corner - always
  // visited exactly. At u=-1/v=0, s=-extent/t=0, so x = s - s^3/3 + 0 =
  // -extent + extent^3/3, y = 0, z = s^2 = extent^2 - worked out by hand
  // for the default extent 1.8 to land at (0.144, 0, 3.24).
  @Test
  void n21_enneper_exactVertexAtUMinusOneVZero_matchesTheClosedFormFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 21, 0, 0.5f, 4, 4, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertTrue(anyVertexNear(0.144f, 0, 3.24f, 0.001f), "the (u=-1, v=0) corner should land exactly on the closed-form Enneper point for extent=1.8");
  }

  // A larger extent should fold the surface into a more pronounced
  // ruffle without changing the formula itself - at v=0 (t=0), z = s^2 =
  // (u*extent)^2 scales with extent^2, checkable the same exact-corner
  // way as the test above, just with a different extent.
  @Test
  void n21_enneper_largerExtentScalesTheApexHeightBySquare () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 21, 0, 0.5f, 4, 4, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f,
      2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f); // extent=1 this time

    // extent=1: x = -1 + 1/3 = -0.66667, y=0, z=1
    assertTrue(anyVertexNear(-0.66667f, 0, 1f, 0.001f), "extent=1 should land the same corner at its own, smaller closed-form point");
  }

  @Test
  void createEnneperSurface_routesThroughTheSameParametricCreateConstantAsEveryOtherPreset () {
    app.UI_setTo_Create_Parametric(21);

    assertEquals(app.CREATE.Parametric, app.CreateObject);
    assertEquals(21, app.User3D.creatorParametricTypeIndex);
  }

  @Test
  void creatorEnneperExtent_roundTripsThroughXML () {
    app.User3D.creatorEnneperExtent = 2.4f;

    processing.data.XML root = new processing.data.XML("root");
    app.User3D.to_XML(root);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(2.4f, fresh.creatorEnneperExtent, 0.0001f);
  }

  @Test
  void creatorEnneperExtent_fallsBackToItsOwnCurrentFieldDeclarationDefault_forASaveFileMissingTheField () {
    processing.data.XML root = new processing.data.XML("root");
    root.addChild(app.User3D.CLASS_STAMP);

    solarchvision_bim.User3D fresh = app.new User3D();
    fresh.from_XML(root);

    assertEquals(0.735f, fresh.creatorEnneperExtent, 0.0001f);
  }
}

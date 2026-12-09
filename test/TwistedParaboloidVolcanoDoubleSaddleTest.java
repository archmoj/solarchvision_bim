import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers n=25 "Twisted Paraboloid", n=26 "Morphing Superellipse
// Volcano" and n=27 "Quartic Double Saddle" - the three parametric-
// surface presets added after n=24 Pinched Hourglass, all three ported
// from archmoj/3dx-maxscript presets. Same "substantial grid +
// deterministic first-corner position" pattern as
// AddParametricSurfaceRemainingTest.java/DoubleConeTest.java, plus an
// invariant check per shape (n=25/27 have a clean algebraic relation
// between x/y/z that holds at every vertex, not just the one corner;
// n=26's own check is a bound instead, since its relation isn't as
// simple to invert).
class TwistedParaboloidVolcanoDoubleSaddleTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  private void assertSubstantialQuadGrid () {
    assertTrue(app.allFaces.nodes.length > 100);
    for (int[] face : app.allFaces.nodes) assertEquals(4, face.length);
  }

  // --- n=25 Twisted Paraboloid ---------------------------------------
  //
  // Ported from Box_F.3dx: x=U*cos(theta)-V*sin(theta),
  // y=V*cos(theta)+U*sin(theta), z=U^2+V^2-0.25, where U=u*twistaxial,
  // V=v*twistaxial and theta is a position-dependent rotation angle.
  // (x,y) is just (U,V) rotated, so a rotation-invariant check - x^2+y^2
  // should always equal U^2+V^2, i.e. z+0.25 - holds at every vertex
  // regardless of what the rotation angle itself works out to.

  @Test
  void n25_twistedParaboloid_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 25, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // U=V=-2 (u=v=-1, twistaxial=2); angle=(U*V)^1*10=40deg;
    // theta=40deg in radians; x=U*cos(theta)-V*sin(theta)~=-0.2465;
    // y=V*cos(theta)+U*sin(theta)~=-2.8177; z=U^2+V^2-0.25=7.75.
    assertArrayEquals(new float[]{-0.2465f, -2.8177f, 7.75f}, app.allVertices[0], 0.01f);
  }

  @Test
  void n25_twistedParaboloid_everyVertex_xSquaredPlusYSquaredEqualsZPlusQuarter () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 25, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] v : app.allVertices) {
      assertEquals(v[2] + 0.25f, v[0] * v[0] + v[1] * v[1], 0.01f,
        "x^2+y^2 should always equal z+0.25 - the (x,y) rotation preserves (U,V)'s own squared length, which is exactly what z+0.25 is");
    }
  }

  // twistpow=2 reproduces Box_E.3dx's own steeper swirl at the same
  // corner, through the scripted "Parametric" command rather than
  // calling add_ParametricSurface directly, same wiring-level check
  // ParametricSurfaceExtraKnobsTest.java's own turns=/etc. tests use.
  // These expected corners use the current default twistaxial
  // (sqrt(0.625), brought down from the source presets' own real 2 so
  // z's own max lands right at the nominal box - see this shape's own
  // comment in create3D.pde), not the 2 the direct add_ParametricSurface
  // calls above pass explicitly - the two default-dependent corners
  // here are deliberately NOT the same literal numbers as those
  // explicit-twistaxial=2 tests, even though every one of them is
  // exercising the exact same formula.
  @Test
  void twistpow_knob_defaultsToOne_thenReproducesBoxEsOwnSteeperSwirlWhenSetToTwo () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=25 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] defaultCorner = app.allVertices[0].clone();
    assertArrayEquals(new float[]{-0.6998f, -0.8719f, 1.0f}, defaultCorner, 0.01f,
      "no twistpow= at all should behave exactly like twistpow=1 (Box_F.3dx's own gentler swirl), at the current default twistaxial");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " twistpow=2");
    float[] boxECorner = app.allVertices[0];
    assertArrayEquals(new float[]{-0.7349f, -0.8426f, 1.0f}, boxECorner, 0.01f,
      "twistpow=2 should reproduce Box_E.3dx's own steeper swirl at this same corner, at the current default twistaxial");
  }

  // --- n=26 Morphing Superellipse Volcano -----------------------------

  @Test
  void n26_volcano_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 26, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // v=-1 maps to vReal=volcmin=2 (the roundest, tallest ring); at
    // theta=u*PI=-PI the superellipse radius reduces to 1/(0^2+1^2)^(1/2)
    // scaled by vReal*0.1=0.2, landing at x~=-0.2, y~=0;
    // z=((volcmax-vReal)*0.1)^2*0.5=(0.8)^2*0.5=0.32, the ring's own
    // tallest point.
    assertArrayEquals(new float[]{-0.2f, 0f, 0.32f}, app.allVertices[0], 0.01f);
  }

  // Every vertex's own z should stay within [0, zMax] - zMax is the
  // roundest ring's own height (at v=volcmin), 0 is the squarest ring's
  // own height (at v=volcmax) - the volcano never dips below its own
  // base or rises above its own tallest ring.
  @Test
  void n26_volcano_everyVertexZ_staysWithinTheRingHeightRange () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 26, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float zMax = (float) (Math.pow((10 - 2) * 0.1, 2) * 0.5);
    for (float[] v : app.allVertices) {
      assertTrue(v[2] >= -0.001f && v[2] <= zMax + 0.001f,
        "z=" + v[2] + " should stay within [0, " + zMax + "]");
    }
  }

  @Test
  void volcmin_volcmax_knobs_defaultToTwoAndTen () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=26 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " volcmin=2 volcmax=10");
    float[] explicitDefaults = app.allVertices[0];

    assertArrayEquals(noArgCorner, explicitDefaults, 0.0001f,
      "an older script line with no volcmin=/volcmax= at all should behave exactly like volcmin=2 volcmax=10");
  }

  // --- n=27 Quartic Double Saddle -------------------------------------
  //
  // x=u, y=v, z=(u^2-v^2)^2 directly - no rotation or stretch involved,
  // so z should match that formula exactly at every vertex, not just
  // the one corner.

  @Test
  void n27_quarticDoubleSaddle_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 27, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // x=u=-1; y=v=-1; z=(1-1)^2=0.
    assertArrayEquals(new float[]{-1, -1, 0}, app.allVertices[0], 0.01f);
  }

  @Test
  void n27_quarticDoubleSaddle_everyVertex_zMatchesTheQuarticFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 27, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] v : app.allVertices) {
      float expectedZ = (v[0] * v[0] - v[1] * v[1]) * (v[0] * v[0] - v[1] * v[1]);
      assertEquals(expectedZ, v[2], 0.01f, "z should always equal (x^2-y^2)^2");
    }
  }

  // Zero along the diagonal (x=y), same shape's own two saddle ridges
  // crossing right through the middle.
  @Test
  void n27_quarticDoubleSaddle_diagonalRow_staysAtZero () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 27, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    boolean foundDiagonalVertex = false;
    for (float[] v : app.allVertices) {
      if (Math.abs(v[0] - v[1]) < 0.001f) {
        foundDiagonalVertex = true;
        assertEquals(0f, v[2], 0.01f, "a vertex on the x=y diagonal should have z=0");
      }
    }
    assertTrue(foundDiagonalVertex, "the grid should include at least one vertex on the x=y diagonal");
  }
}

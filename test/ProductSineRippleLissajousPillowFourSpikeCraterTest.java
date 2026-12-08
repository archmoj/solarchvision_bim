import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers n=28 "Product-Sine Ripple", n=29 "Lissajous Pillow" and n=30
// "Four-Spike Crater" - the three parametric-surface presets added
// after n=27 Quartic Double Saddle, all three ported from
// archmoj/3dx-maxscript presets (n=29 from four presets that all share
// one identical formula: Box-B.3dx, Mesh-F3.3dx, Sphere_A.3dx and
// Morph-03.3dx). Same "substantial grid + deterministic first-corner
// position" pattern as TwistedParaboloidVolcanoDoubleSaddleTest.java,
// plus an invariant check per shape (n=28/30 have a clean algebraic
// relation between x/y/z that holds at every vertex, not just the one
// corner; n=29's own check is a set of bounds instead, same "bound
// instead of an exact relation" treatment n=26 Morphing Superellipse
// Volcano's own test already uses, since cos(u*PI) and cos(v*PI) can't
// both be recovered from x/y/z alone without an extra sin() unknown).
class ProductSineRippleLissajousPillowFourSpikeCraterTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  private void assertSubstantialQuadGrid () {
    assertTrue(app.allFaces.nodes.length > 100);
    for (int[] face : app.allFaces.nodes) assertEquals(4, face.length);
  }

  // --- n=28 Product-Sine Ripple ----------------------------------------
  //
  // Ported from Mesh-B3.3dx: x=u, y=v, z=sin((u*v)*180deg)/2, i.e.
  // sin(u*v*PI)/2 once converted to radians. x and y pass straight
  // through unchanged, so z should always equal sin(x*y*PI)/2 exactly,
  // at every vertex.

  @Test
  void n28_productSineRipple_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 28, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    assertSubstantialQuadGrid();
    // x=u=-1; y=v=-1; z=sin((-1*-1)*PI)/2=sin(PI)/2~=0.
    assertArrayEquals(new float[]{-1, -1, 0}, app.allVertices[0], 0.01f);
  }

  @Test
  void n28_productSineRipple_everyVertex_zMatchesTheSineFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 28, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    for (float[] v : app.allVertices) {
      float expectedZ = (float) Math.sin(v[0] * v[1] * Math.PI) / 2f;
      assertEquals(expectedZ, v[2], 0.01f, "z should always equal sin(x*y*PI)/2");
    }
  }

  // rippfreq doubling the sine's own argument should double how many
  // ripple crossings fall within the plate - checked through the
  // scripted "Parametric" command, same wiring-level pattern
  // ParametricSurfaceExtraKnobsTest.java's own turns=/etc. tests use.
  @Test
  void rippfreq_knob_defaultsToOne () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=28 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " rippfreq=1");
    float[] explicitDefault = app.allVertices[0];

    assertArrayEquals(noArgCorner, explicitDefault, 0.0001f,
      "an older script line with no rippfreq= at all should behave exactly like rippfreq=1");
  }

  // --- n=29 Lissajous Pillow --------------------------------------------
  //
  // Ported from Box-B.3dx/Mesh-F3.3dx/Sphere_A.3dx/Morph-03.3dx, all
  // four sharing one formula: x=cos(u*180)+cos(v*180),
  // y=cos(v*180)-cos(u*180), z=cos((u+v)*180). Each term is a sum or
  // difference of cosines bounded to [-1,1], so x and y each stay
  // within [-2,2] and z stays within [-1,1] at every vertex.

  @Test
  void n29_lissajousPillow_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 29, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    assertSubstantialQuadGrid();
    // u=v=-1; cos(-1*PI)=-1 for both; x=-1+-1=-2; y=-1-(-1)=0;
    // z=cos(-2*PI)=1.
    assertArrayEquals(new float[]{-2, 0, 1}, app.allVertices[0], 0.01f);
  }

  @Test
  void n29_lissajousPillow_everyVertex_staysWithinItsOwnCosineBounds () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 29, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    for (float[] v : app.allVertices) {
      assertTrue(v[0] >= -2.001f && v[0] <= 2.001f, "x=" + v[0] + " should stay within [-2, 2]");
      assertTrue(v[1] >= -2.001f && v[1] <= 2.001f, "y=" + v[1] + " should stay within [-2, 2]");
      assertTrue(v[2] >= -1.001f && v[2] <= 1.001f, "z=" + v[2] + " should stay within [-1, 1]");
    }
  }

  @Test
  void pillowfreq_knob_defaultsToOne () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=29 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " pillowfreq=1");
    float[] explicitDefault = app.allVertices[0];

    assertArrayEquals(noArgCorner, explicitDefault, 0.0001f,
      "an older script line with no pillowfreq= at all should behave exactly like pillowfreq=1");
  }

  // --- n=30 Four-Spike Crater --------------------------------------------
  //
  // Ported from Mesh-A2.3dx: x=u, y=v, z=u^2*v^2. x and y pass straight
  // through unchanged, so z should always equal x^2*y^2 exactly (with
  // the default craterpow=2), at every vertex - zero along both the x
  // and y axes (crater floor), rising to a spike of 1 at each corner.

  @Test
  void n30_fourSpikeCrater_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 30, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    assertSubstantialQuadGrid();
    // x=u=-1; y=v=-1; z=(-1)^2*(-1)^2=1, one of the four corner spikes.
    assertArrayEquals(new float[]{-1, -1, 1}, app.allVertices[0], 0.01f);
  }

  @Test
  void n30_fourSpikeCrater_everyVertex_zMatchesTheQuarticFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 30, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    for (float[] v : app.allVertices) {
      float expectedZ = v[0] * v[0] * v[1] * v[1];
      assertEquals(expectedZ, v[2], 0.01f, "z should always equal x^2*y^2 with the default craterpow=2");
    }
  }

  // Zero along the u axis (v=0), the crater floor between any two
  // adjacent spikes. stepsV=20 is even, so one grid line lands exactly
  // on v=0 (-1 + 10*(2/20) = 0).
  @Test
  void n30_fourSpikeCrater_vAxisRow_staysAtZero () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 30, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f);

    boolean foundAxisVertex = false;
    for (float[] v : app.allVertices) {
      if (Math.abs(v[1]) < 0.001f) {
        foundAxisVertex = true;
        assertEquals(0f, v[2], 0.01f, "a vertex on the v=0 axis should have z=0");
      }
    }
    assertTrue(foundAxisVertex, "stepsV=20 (even) should land a grid line exactly on v=0");
  }

  @Test
  void craterpow_knob_defaultsToTwo () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=30 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " craterpow=2");
    float[] explicitDefault = app.allVertices[0];

    assertArrayEquals(noArgCorner, explicitDefault, 0.0001f,
      "an older script line with no craterpow= at all should behave exactly like craterpow=2");
  }
}

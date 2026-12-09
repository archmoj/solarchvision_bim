import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers n=23 "Rounded Barrel" and n=24 "Pinched Hourglass", the two
// parametric-surface presets added after Double Cone (n=22) - both
// ported from archmoj/3dx-maxscript's Mesh-D1.3dx/Mesh-D2.3dx presets
// (x=u, y=(1/(1+u^2))*cos(v*180deg), z=(1/(1+u^2))*sin(v*180deg) for
// Mesh-D1, with y/z's own radius term flipped to 1-(1/(1+u^2)) for
// Mesh-D2), with u/v swapped to match this codebase's own "u is the
// angle, v is the axial position" surface-of-revolution convention
// (same layout n=22 Double Cone's own test file already uses), and v
// stretched by its own independent knob (barrelaxial/hourglassaxial,
// both defaulting to 1, brought down from the real axial half-width (2)
// the two source presets themselves used so axial's own range sits
// right at the nominal dx/dy/dz box - same "stretch before the formula
// sees it" idea as n==10 Hyperboloid of Revolution's own hhyp.
//
// n==23's radius (1/(1+axial^2)) is widest (1) at the middle (axial=0)
// and tapers smoothly toward both ends without ever reaching zero - a
// rounded barrel/spindle profile. n==24's own radius
// (1-(1/(1+axial^2))) is the exact complement: pinched to zero at the
// middle (every cross-section there collapsing onto the main axis,
// same "whole row collapses to a point" shape n==22 Double Cone's own
// apex has, just a full circle's worth of points collapsing onto the
// axis rather than a single shared apex point) and widening smoothly
// toward both ends - a pinched hourglass.
class RoundedBarrelPinchedHourglassTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  private void assertSubstantialQuadGrid () {
    assertTrue(app.allFaces.nodes.length > 100);
    for (int[] face : app.allFaces.nodes) assertEquals(4, face.length);
  }

  // --- n=23 Rounded Barrel ------------------------------------------

  @Test
  void n23_roundedBarrel_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 23, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // start_u = start_v = -1 (n==23 is not in the "half-width u" list).
    // theta = u*PI = -PI; axial = v*2 = -2; radius = 1/(1+4) = 0.2;
    // x=axial=-2; y=radius*cos(theta)=0.2*cos(-PI)=-0.2;
    // z=radius*sin(theta)=0.2*sin(-PI)~=0.
    assertArrayEquals(new float[]{-2, -0.2f, 0}, app.allVertices[0], 0.01f);
  }

  // The middle row (v=0, so axial=0) is where the barrel is widest -
  // radius = 1/(1+0) = 1, the largest value the profile ever reaches,
  // same "widest in the middle" shape a barrel/spindle is named for.
  @Test
  void n23_roundedBarrel_middleRow_reachesTheWidestRadiusOfOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 23, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    float maxRadius = 0;
    for (float[] v : app.allVertices) {
      float radius = (float) Math.sqrt(v[1] * v[1] + v[2] * v[2]);
      maxRadius = Math.max(maxRadius, radius);
    }
    assertEquals(1f, maxRadius, 0.01f, "the barrel's own middle row should reach radius 1, its widest point");
  }

  // Every vertex's own radius should match the profile formula exactly,
  // for whatever axial position (x) it landed at - not just the two
  // corners already checked above.
  @Test
  void n23_roundedBarrel_everyVertexRadiusMatchesItsOwnProfileFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 23, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] vtx : app.allVertices) {
      float axial = vtx[0];
      float expectedRadius = 1f / (1f + axial * axial);
      float actualRadius = (float) Math.sqrt(vtx[1] * vtx[1] + vtx[2] * vtx[2]);
      assertEquals(expectedRadius, actualRadius, 0.01f, "radius should always equal 1/(1+axial^2)");
    }
  }

  // --- n=24 Pinched Hourglass ----------------------------------------

  @Test
  void n24_pinchedHourglass_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 24, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // Same axial=-2/theta=-PI corner as n==23 above, but with the
    // complementary radius: 1-(1/(1+4)) = 0.8.
    // y=radius*cos(theta)=0.8*cos(-PI)=-0.8; z~=0.
    assertArrayEquals(new float[]{-2, -0.8f, 0}, app.allVertices[0], 0.01f);
  }

  // The middle row (v=0, axial=0) is the hourglass's own pinched waist
  // - radius = 1-(1/(1+0)) = 0, every vertex on that whole row
  // collapsing onto the main axis, the same "whole row collapses"
  // shape n==22 Double Cone's own apex row has.
  @Test
  void n24_pinchedHourglass_middleRow_collapsesOntoTheMainAxis () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 24, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    boolean foundWaistVertex = false;
    for (float[] v : app.allVertices) {
      if ((Math.abs(v[0]) < 0.001f) && (Math.abs(v[1]) < 0.001f) && (Math.abs(v[2]) < 0.001f)) {
        foundWaistVertex = true;
        break;
      }
    }
    assertTrue(foundWaistVertex, "the grid row at v=0 (the pinched waist) should land exactly on the main axis");
  }

  // Every vertex's own radius should match the complementary profile
  // formula exactly - n==24 is n==23's own radius subtracted from 1,
  // confirmed here independently rather than just assuming the
  // complement relationship holds past the two checked corners.
  @Test
  void n24_pinchedHourglass_everyVertexRadiusMatchesItsOwnProfileFormula () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 24, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] vtx : app.allVertices) {
      float axial = vtx[0];
      float expectedRadius = 1f - (1f / (1f + axial * axial));
      float actualRadius = (float) Math.sqrt(vtx[1] * vtx[1] + vtx[2] * vtx[2]);
      assertEquals(expectedRadius, actualRadius, 0.01f, "radius should always equal 1-(1/(1+axial^2))");
    }
  }

  // --- barrelaxial/hourglassaxial knobs (through the scripted
  // "Parametric" command, same wiring-level check
  // ParametricSurfaceExtraKnobsTest.java's own turns=/etc. tests use,
  // rather than calling add_ParametricSurface directly) ----------------

  @Test
  void barrelaxial_knob_defaultsToOne_thenActuallyStretchesTheAxialDomainWhenOverridden () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=23 r=0 u=20 v=20";

    app.runScriptLine(base); // no barrelaxial= at all - an older saved script line (though "older" now only in the sense of predating this knob's own retuning - every line that ever omitted barrelaxial= gets today's default, 1, whichever round it was saved in)
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " barrelaxial=1");
    float[] explicitCurrentDefault = app.allVertices[0].clone();

    assertArrayEquals(noArgCorner, explicitCurrentDefault, 0.0001f,
      "a script line with no barrelaxial= at all should behave exactly like barrelaxial=1 (brought down from Mesh-D1.3dx's own real axial half-width of 2, so axial's own range sits right at the nominal box)");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " barrelaxial=2");
    float[] stretchedMore = app.allVertices[0];

    // barrelaxial=2 is Mesh-D1.3dx's own real axial half-width - at the
    // grid's own first corner (v=-1) axial=-2, radius=1/(1+4)=0.2, a
    // visibly different (and smaller, since the shape is wider in
    // absolute x but further along its own tapering curve) radius than
    // the current default barrelaxial=1 case's own 0.5 at that same
    // corner.
    assertEquals(-2f, stretchedMore[0], 0.0001f, "x should equal axial, which equals v*barrelaxial=-1*2=-2 here");
    float stretchedRadius = (float) Math.sqrt(stretchedMore[1] * stretchedMore[1] + stretchedMore[2] * stretchedMore[2]);
    assertEquals(0.2f, stretchedRadius, 0.01f, "radius should equal 1/(1+axial^2)=1/(1+4)=0.2 with barrelaxial=2");
  }

  @Test
  void hourglassaxial_knob_defaultsToOne_thenActuallyStretchesTheAxialDomainWhenOverridden () {
    app.build_allActions();
    String base = "Parametric m=0 tes=0 lyr=0 x=0 y=0 z=0 dx=2 dy=2 dz=2 n=24 r=0 u=20 v=20";

    app.runScriptLine(base);
    float[] noArgCorner = app.allVertices[0].clone();

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " hourglassaxial=1");
    float[] explicitCurrentDefault = app.allVertices[0].clone();

    assertArrayEquals(noArgCorner, explicitCurrentDefault, 0.0001f,
      "a script line with no hourglassaxial= at all should behave exactly like hourglassaxial=1 (brought down from Mesh-D2.3dx's own real axial half-width of 2, so axial's own range sits right at the nominal box)");

    app.allVertices = new float[0][];
    app.allFaces.nodes = new int[0][];
    app.runScriptLine(base + " hourglassaxial=2");
    float[] stretchedMore = app.allVertices[0];

    assertEquals(-2f, stretchedMore[0], 0.0001f, "x should equal axial, which equals v*hourglassaxial=-1*2=-2 here");
    float stretchedRadius = (float) Math.sqrt(stretchedMore[1] * stretchedMore[1] + stretchedMore[2] * stretchedMore[2]);
    assertEquals(0.8f, stretchedRadius, 0.01f, "radius should equal 1-(1/(1+axial^2))=1-0.2=0.8 with hourglassaxial=2");
  }
}

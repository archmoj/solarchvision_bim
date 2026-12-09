import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers n=22 "Double Cone", the parametric-surface preset added after
// Enneper Surface (n=21): two cones joined tip to tip at a shared apex,
// ported from archmoj/3dx-maxscript's Mesh-C2.3dx preset (x=u,
// y=u*cos(v*180deg), z=u*sin(v*180deg) there), with u/v swapped to match
// this codebase's own "u is the angle, v is the axial position" surface-
// of-revolution convention (same layout n=10 Hyperboloid of
// Revolution/n=12 Catenoid/n=14 Tractricoid already use): theta=u*PI,
// x=v, y=v*cos(theta), z=v*sin(theta). No new knob parameter was needed
// (unlike several of this family's other presets), so this reuses the
// exact same add_ParametricSurface() positional-argument filler values
// AddParametricSurfaceRemainingTest.java's own n2/n3/n4 tests already do
// for their own no-extra-knob shapes, following that file's own
// "substantial grid + deterministic first-corner position" pattern.
class DoubleConeTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  private void assertSubstantialQuadGrid () {
    assertTrue(app.allFaces.nodes.length > 100);
    for (int[] face : app.allFaces.nodes) assertEquals(4, face.length);
  }

  @Test
  void n22_doubleCone_buildsAGrid_firstCornerAtUMinusOneVMinusOne () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 22, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    assertSubstantialQuadGrid();
    // start_u = start_v = -1 (n==22 is not in the "half-width u" list).
    // theta = u*PI = -PI; x=v=-1; y=v*cos(theta)=-1*cos(-PI)=1;
    // z=v*sin(theta)=-1*sin(-PI)~=0.
    assertArrayEquals(new float[]{-1, 1, 0}, app.allVertices[0], 0.01f);
  }

  // Exact closed-form check at the apex itself (v=0, any theta): both the
  // axial position and the radius are zero there, so every vertex on
  // that whole grid row collapses to the single shared tip point - the
  // defining feature of a double cone (one continuous surface, not two
  // separate disjoint cones).
  @Test
  void n22_doubleCone_apexRow_collapsesToTheSharedTipPoint () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 22, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    boolean foundApexVertex = false;
    for (float[] v : app.allVertices) {
      if ((Math.abs(v[0]) < 0.001f) && (Math.abs(v[1]) < 0.001f) && (Math.abs(v[2]) < 0.001f)) {
        foundApexVertex = true;
        break;
      }
    }
    assertTrue(foundApexVertex, "the grid row at v=0 (the shared apex) should land exactly on the origin");
  }

  // Every vertex's distance from the main (x) axis should equal |v| -
  // both cones' own radius grows linearly and symmetrically from the
  // shared apex, same whichever end (positive or negative v) it's on.
  @Test
  void n22_doubleCone_everyVertexRadiusMatchesItsOwnAxialPositionMagnitude () {
    app.Create3D.add_ParametricSurface(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 22, 0, 0, 20, 20, 2, 2, 2, 2, 2, (float)(0.45 * Math.PI), 2, 0.2f, 2.5f, 2.5f, 0.6f, 0.25f, 0.5f, 0.5f, 3, -1, 1, 1.5f, 0.5f, 1.2f, 0.72f, 2f, 3f, 1.2f, 0.6f, 0.18f, 1f, 0f, 1f, 1f, 1.8f, 2f, 2f, 2f, 10f, 1f, 2f, 10f, 1f, 1f, 2f, 0.5f);

    for (float[] v : app.allVertices) {
      float radius = (float) Math.sqrt(v[1] * v[1] + v[2] * v[2]);
      assertEquals(Math.abs(v[0]), radius, 0.01f, "radius should always equal |x| (the axial position)");
    }
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.Locale;

// Closes out the remaining rows of the Add/Create matrix (ADD-06 through
// ADD-10), each verified against the actual compiled sketch first.
//
// ADD-05 ("m:0 auto-tessellation") is NOT covered here - it's a purely
// visual comparison (does the m:0 box visibly subdivide under Create3D
// Display Tessellation > 0) with no headless-observable state to assert
// on; it would need an image-regression .svs/REC.png script, not a JUnit
// test. Left as a genuine gap for that different testing tier.
//
// ADD-07 needed the real convert_lonlat2XY() signature read first
// (functions.pde): it takes a REFERENCE (lon0,lat0) plus the TARGET
// (lon,lat) and returns the offset from that reference, not an absolute
// world position on its own - the test below calls it with the sketch's
// own current locationLongitude/locationLatitude as the reference, the
// same way Box's own geo:1 handling (applyGeoXY(), extraCommands.pde)
// does internally.
//
// ADD-10's router/rinner turned out to be RATIO values scaled by the
// command's own half-dx extent (add_ParametricSurface() is called with
// 0.5*dx/0.5*dy/0.5*dz, and the torus branch in create3D.pde uses
// router/rinner directly as TORUS_OUTER_RADIUS/TORUS_INNER_RADIUS before
// that half-extent scaling is applied on top) - confirmed directly: with
// dx:6 (half-extent 3) and router:3, the resulting points reach radius 9
// (3*3), not 3. Swapping router<rinner doesn't reject or cleanly swap
// the two values back into order - it degenerates to a paper-thin ring
// at (approximately) the INNER value given: create3D.pde's own
// outerR=max(router,rinner+tiny)/innerR=min(rinner,outerR-tiny) collapses
// both radii to within FLOAT_tiny of the larger (rinner-supplied) value
// when router<rinner, confirmed by both maxR and minR landing within
// 0.004 of each other instead of at their nominal (swapped) values.
class AddCreateRemainingTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-add-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.Terrain.Mesh = new float[2][2][3];
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
  }

  // ===== ADD-06: create at a negative/zero/huge coordinate =====

  @Test
  void createAtAHugeNegativeCoordinate_succeedsWithoutCrashing () {
    app.runScriptLine("Box m:1 x:-10000 y:0 z:0 dx:1 dy:1 dz:1 r:0");
    assertEquals(6, app.allFaces.nodes.length, "the box is created normally despite the huge negative coordinate");
    assertEquals(-9999.5, app.allPoints.getX(0), 1e-3, "it actually lands at the given (huge, negative) x (point 0 sits at x+dx/2)");
  }

  @Test
  void createAZeroDimensionBox_isSilentlyRejected_notADegenerateObject () {
    app.runScriptLine("Box m:1 x:5 y:0 z:0 dx:2 dy:2 dz:2 r:0"); // a normal box first, as a baseline
    assertEquals(6, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Box m:1 x:0 y:0 z:0 dx:0 dy:0 dz:0 r:0");

    assertEquals(6, app.allFaces.nodes.length,
        "a zero-dimension Box adds NO new faces at all - it's silently rejected, not created as a degenerate zero-size object");
    assertEquals(8, app.allPoints.getLength(), "no new points are added either");

    // Confirm the app itself is left in a perfectly normal, deletable state
    // afterward (no half-created leftover, no crash on later commands).
    app.runScriptLine("Select faces all");
    app.runScriptLine("Delete selection");
    assertEquals(0, app.allFaces.nodes.length, "the one real box is still cleanly deletable afterward");
  }

  // ===== ADD-07: create with geo:1 =====

  @Test
  void createWithGeo1_landsAtTheProjectedWorldPosition_notLiterallyAtTheLonLatValue () {
    float lon = -79.38f;
    float lat = 43.65f;
    float[] expectedOffset = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, lon, lat);

    app.runScriptLine(String.format(Locale.ROOT, "Box m:1 geo:1 x:%.6f y:%.6f z:0 dx:4 dy:4 dz:4 r:0", lon, lat));

    assertEquals(6, app.allFaces.nodes.length, "setup check");
    double cx = 0, cy = 0;
    for (int i = 0; i < app.allPoints.getLength(); i++) { cx += app.allPoints.getX(i); cy += app.allPoints.getY(i); }
    cx /= app.allPoints.getLength();
    cy /= app.allPoints.getLength();

    assertEquals(expectedOffset[0], cx, 1e-2, "the box's own center x matches the site reference's lon/lat projection, not the literal -79.38");
    assertEquals(expectedOffset[1], cy, 1e-2, "the box's own center y matches the site reference's lon/lat projection, not the literal 43.65");
    assertTrue(Math.abs(cx - lon) > 1000, "sanity: the projected position is nowhere near the raw lon value, confirming geo:1 really did reproject it");
  }

  // ===== ADD-08: rapid repeated creation (stress) =====

  @Test
  void fiftyRapidCreates_allAppearCorrectly_andSelectLastStillGrabsOnlyTheLast () {
    final int FACES_PER_CYLINDER = 26; // 24-sided ring + top + bottom cap, confirmed empirically
    for (int i = 0; i < 50; i++) {
      app.runScriptLine("Cylinder m:1 tes:0 lyr:0 x:" + i + " y:0 z:0 dx:1 dy:1 dz:4 deg:24 r:0");
    }

    assertEquals(50 * FACES_PER_CYLINDER, app.allFaces.nodes.length, "all 50 cylinders' own faces are present, no drops under rapid repeated creation");

    app.runScriptLine("Select faces last");
    assertEquals(1, app.Select3D.faceSelection.length, "a bare \"Select last\" still narrows to exactly the single most-recently-created face");
    assertEquals(50 * FACES_PER_CYLINDER - 1, app.Select3D.faceSelection[0], "...which is the very last face created, the 50th cylinder's own");
  }

  // ===== ADD-09: create inside an open BeginNewGroup =====

  @Test
  void twoBoxesCreatedInsideOneOpenBeginNewGroup_bothJoinTheSameGroup () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:0 y:0 z:0 r:0");
    app.runScriptLine("Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:10 y:0 z:0 r:0");

    assertEquals(1, app.allGroups.num, "both boxes join the ONE group opened by BeginNewGroup, rather than each becoming its own group");
    assertArrayEquals(new int[]{0, 11}, app.allGroups.Faces[0], "the single group's face range spans both boxes' own 6 faces each (12 total)");
    assertEquals(12, app.allFaces.nodes.length);
  }

  // ===== ADD-10: create a Parametric Torus (shape-specific params) =====

  @Test
  void parametricTorus_outerAndInnerRadiiMatchTheGivenParams_scaledByTheCommandsOwnHalfExtent () {
    app.runScriptLine("Parametric n:7 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:6 dy:6 dz:6 router:3 rinner:1 u:24 v:24");

    assertEquals(625, app.allFaces.nodes.length, "setup check");
    double maxR = 0, minR = Double.POSITIVE_INFINITY;
    for (int i = 0; i < app.allPoints.getLength(); i++) {
      double r = Math.hypot(app.allPoints.getX(i), app.allPoints.getY(i));
      maxR = Math.max(maxR, r);
      minR = Math.min(minR, r);
    }

    // router/rinner are ratios of the command's own half-dx extent (3,
    // from dx:6) - not absolute radii - so router:3 -> maxR=9, rinner:1 -> minR=3.
    assertEquals(9.0, maxR, 1e-2, "the torus's own outer reach matches router (3) scaled by the half-dx extent (3)");
    assertEquals(3.0, minR, 1e-2, "the torus's own inner hole edge matches rinner (1) scaled by the half-dx extent (3)");
  }

  @Test
  void parametricTorus_withRouterLessThanRinner_degeneratesToAPaperThinRing_ratherThanRejectingOrAutoSwapping () {
    app.runScriptLine("Parametric n:7 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:6 dy:6 dz:6 router:1 rinner:3 u:24 v:24");

    assertEquals(625, app.allFaces.nodes.length, "the command still succeeds (no rejection) even with router < rinner");
    double maxR = 0, minR = Double.POSITIVE_INFINITY;
    for (int i = 0; i < app.allPoints.getLength(); i++) {
      double r = Math.hypot(app.allPoints.getX(i), app.allPoints.getY(i));
      maxR = Math.max(maxR, r);
      minR = Math.min(minR, r);
    }

    // Confirmed NOT a clean swap back to router=3,rinner=1 (which would
    // give maxR=9/minR=3 again) - instead both collapse to within
    // FLOAT_tiny of each other, at (scaled) rinner's own value (~9), a
    // visibly degenerate paper-thin ring rather than a valid torus.
    assertTrue(Math.abs(maxR - minR) < 0.01, "outer and inner radii collapse to nearly the same value - a degenerate, paper-thin ring");
    assertEquals(9.0, maxR, 0.02, "the degenerate ring sits at (scaled) rinner's own value, not at the nominal (swapped) router's");
  }
}

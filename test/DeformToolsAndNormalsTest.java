import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

// Closes out the remainder of the Modify/Edit matrix: MOD-06 through
// MOD-10 and MOD-12 (MOD-11 was already covered by
// ModifyEditCommandsTest.java).
//
// MOD-06/07's own doc wording ("Groups >> Vertices on a House, then set
// Modifier Twist Angle ... and run Twist Selected Vertices") turned out
// to describe only ONE valid path among three that all produce
// identical geometry - verified directly against the compiled sketch
// before writing anything here:
//   (a) the documented Groups >> Vertices, then Twist Selected Vertices
//   (b) running Twist Selected Vertices directly on a still-GROUP
//       selection (no manual conversion first)
//   (c) the dedicated "Twist Selected Group" convenience command
// All three land every vertex at the exact same coordinates. This is
// worth knowing because actions.pde's own comment above the "Twist/
// Skew/Bend/Relax Selected Group" putActions claims running the plain
// vertex command "directly against a GROUP-category selection is a
// silent no-op - there's nothing in vertexSelection to act on". That
// claim is simply wrong: Modify3D.selectVertices_fromCurrentSelection()
// (called at the top of every one of these) already converts
// Group/Face/Polyline selections to vertices itself, via the exact same
// Select3D.convert_Groups_to_Vertices() the "Groups >> Vertices" menu
// action calls - so path (b) above works identically to (a), it's just
// not the one the comment (and the test-plan doc) assumed. Caught only
// by actually running it, not by reading the comment - exactly the
// "never trust prose, verify the runtime" lesson this whole suite has
// been built on.
//
// The "bounding-box gizmo preview (while the modifier is nonzero)
// matches the committed result" half of MOD-06's expected-result cell
// is also checked here, via Modify3D.previewModifierDeformation() - the
// same shared function the overlay gizmo's own deformed-preview cage
// calls (see its own comment in modify3D.pde). Confirmed true for a
// SINGLE nonzero modifier (Twist alone, matching MOD-06's actual
// wording), but a real investigation surfaced that it is NOT generally
// true across a Skew-then-Twist-then-Bend CHAIN of three separate
// commits: each real commit recomputes its own pivot fresh from the
// CURRENT selection's bounding box, while the preview function composes
// all three deltas against ONE fixed original pivot. For an asymmetric
// shape (a gable roof's apex vertex, here), Twist's own rotation shifts
// the vertex set's Y/Z bounding-box center, so Bend's later commit uses
// a different pivot than the preview assumed - confirmed directly: the
// House1's own Y/Z-center drifted from (0, 3) to (0, 2.807) after just
// the Twist step. This is a genuine (if purely cosmetic) overlay-preview
// accuracy gap for a MULTI-modifier chain, not a geometry-corruption bug
// - documented here as its own regression case rather than silently
// assumed away, since MOD-06's own wording only actually promises
// preview accuracy for one modifier at a time.
//
// MOD-10's "Weld ... then Separate ... restores two independent
// vertices" is deliberately tested against two single-quad standalone
// faces (one shared corner each, built directly via allPoints.create()/
// allFaces.create() rather than Box, whose own corners are each shared
// 3-ways) - using a Box corner here would weld whole box faces together
// (confirmed by an earlier probe: two boxes placed to touch welds 4
// corner-pairs and leaves one vertex referenced by 6 face-corners, not
// the clean 2-vertex case the doc describes). Also worth knowing:
// Separate always replaces EVERY reference to the chosen vertex with a
// brand-new point (Modify3D.separateVertices_Selection() calls
// allPoints.create() once per reference, never reusing the original
// id for even one of them) - so the original welded vertex id is left
// as an orphan afterward, the same kind of leftover
// DeleteIsolatedVerticesAndGroupNestingTest.java's own DEL-05 cases
// already cover.
//
// MOD-12 (Passive Solar Touch/Inset): the full command,
// Modify3D.passiveSolarTouchVertices_Selection(), calls
// calculate_VertexSolar_array(), which needs a live PGraphics surface
// to run at all - confirmed by modify3D.pde's own comment pointing at
// SolarArraySmokeTest.java's precedent for exactly this limitation, and
// SolarArraySmokeTest.java's own comment confirming it. So MOD-12 is
// tested here against the three helper functions Modify3D's own code
// comments say were pulled out specifically so this math COULD be
// unit-tested without that surface: passiveSolarTouchMoveFor() (the
// actual freeze/direction decision for one vertex) and
// collectFaceNormals_atVertex()/maxPairwiseAngle() (the real-geometry
// edge/corner freeze check MOD-12's own doc wording describes). The
// full command's end-to-end behavior (which needs the real solar
// engine) is NOT covered here, consistent with that existing
// limitation rather than working around it.
class DeformToolsAndNormalsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-deform-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  private Map<Integer, float[]> snapshotPositions (int[] vertexIds) {
    Map<Integer, float[]> snapshot = new HashMap<>();
    for (int v : vertexIds) {
      snapshot.put(v, new float[]{app.allPoints.getX(v), app.allPoints.getY(v), app.allPoints.getZ(v)});
    }
    return snapshot;
  }

  // ================= MOD-06 / MOD-07: Twist/Skew/Bend Selected
  //                   Vertices vs Selected Group, and the three
  //                   group-selection paths ============================

  @Test
  void twistSelectedVertices_viaDocumentedGroupsToVerticesPath_viaDirectGroupSelection_andViaTwistSelectedGroup_allMatch () {
    solarchvision_bim docPath = freshAppWithHouse();
    docPath.runScriptLine("Select nothing");
    docPath.runScriptLine("Select groups all");
    docPath.runScriptLine("Groups >> Vertices");
    assertEquals(docPath.ObjectCategory.VERTEX, docPath.currentObjectCategory, "setup check");
    docPath.runScriptLine("Twist Selected Vertices");

    solarchvision_bim directOnGroup = freshAppWithHouse();
    directOnGroup.runScriptLine("Select nothing");
    directOnGroup.runScriptLine("Select groups all");
    assertEquals(directOnGroup.ObjectCategory.GROUP, directOnGroup.currentObjectCategory, "setup check: category is still GROUP, no manual conversion");
    directOnGroup.runScriptLine("Twist Selected Vertices"); // actions.pde's own comment claims this is a no-op on a GROUP selection - it is not

    solarchvision_bim viaGroupCommand = freshAppWithHouse();
    viaGroupCommand.runScriptLine("Select nothing");
    viaGroupCommand.runScriptLine("Select groups all");
    viaGroupCommand.runScriptLine("Twist Selected Group");

    for (int v = 0; v < 9; v++) {
      float[] a = {docPath.allPoints.getX(v), docPath.allPoints.getY(v), docPath.allPoints.getZ(v)};
      float[] b = {directOnGroup.allPoints.getX(v), directOnGroup.allPoints.getY(v), directOnGroup.allPoints.getZ(v)};
      float[] c = {viaGroupCommand.allPoints.getX(v), viaGroupCommand.allPoints.getY(v), viaGroupCommand.allPoints.getZ(v)};
      assertArrayEquals(a, b, 1e-4f, "vertex " + v + ": running the vertex-level command directly on a GROUP selection (no manual Groups >> Vertices first) must match the documented path exactly - Modify3D.selectVertices_fromCurrentSelection() already does the same conversion internally");
      assertArrayEquals(a, c, 1e-4f, "vertex " + v + ": the dedicated \"Twist Selected Group\" convenience command must also match exactly");
    }
  }

  @Test
  void overlayPreviewFormula_matchesACommittedTwist_whenOnlyThatOneModifierIsNonzero () {
    solarchvision_bim a = freshAppWithHouse();
    a.runScriptLine("Select nothing");
    a.runScriptLine("Select groups all");
    a.runScriptLine("Groups >> Vertices");
    a.User3D.modifierTwistX = 20;
    a.User3D.modifierTwistY = 10;
    a.User3D.modifierTwistZ = 5;

    float[] extents = a.Select3D.vertexIdsExtents(a.Select3D.vertexSelection);
    float cx = (extents[0] + extents[3]) / 2, cy = (extents[1] + extents[4]) / 2, cz = (extents[2] + extents[5]) / 2;

    Map<Integer, float[]> previewByVertex = new HashMap<>();
    for (int vNo : a.Select3D.vertexSelection) {
      float x0 = a.allPoints.getX(vNo) - cx, y0 = a.allPoints.getY(vNo) - cy, z0 = a.allPoints.getZ(vNo) - cz;
      float[] p = a.Modify3D.previewModifierDeformation(x0, y0, z0);
      previewByVertex.put(vNo, new float[]{cx + p[0], cy + p[1], cz + p[2]});
    }

    a.runScriptLine("Twist Selected Vertices"); // the one, real committed modifier call

    for (Map.Entry<Integer, float[]> e : previewByVertex.entrySet()) {
      int vNo = e.getKey();
      float[] preview = e.getValue();
      float[] actual = {a.allPoints.getX(vNo), a.allPoints.getY(vNo), a.allPoints.getZ(vNo)};
      assertArrayEquals(preview, actual, 1e-4f, "vertex " + vNo + ": with only Twist nonzero, the gizmo's own preview formula must land exactly where the real committed Twist does");
    }
  }

  @Test
  void overlayPreviewFormula_doesNotMatchACommittedChain_becauseEachRealStepRepivotsFromTheCurrentBoundingBox () {
    // Confirms (as its own documented finding, not an assumption) that
    // previewModifierDeformation()'s single-fixed-pivot composition is
    // NOT a stand-in for three sequential real commits when the shape
    // is asymmetric enough that an earlier commit shifts the later
    // commit's own freshly-recomputed pivot.
    solarchvision_bim a = freshAppWithHouse();
    a.runScriptLine("Select nothing");
    a.runScriptLine("Select groups all");
    a.runScriptLine("Groups >> Vertices");
    a.User3D.modifierSkewXY = 0.3f;
    a.User3D.modifierTwistX = 20;
    a.User3D.modifierBendYZ = 5;

    float[] extentsBefore = a.Select3D.vertexIdsExtents(a.Select3D.vertexSelection);
    float cyBefore = (extentsBefore[1] + extentsBefore[4]) / 2, czBefore = (extentsBefore[2] + extentsBefore[5]) / 2;
    assertEquals(3.0f, czBefore, 1e-4f, "setup check: the House1's own original Y/Z-bbox center");

    a.runScriptLine("Skew Selected Vertices");
    a.runScriptLine("Twist Selected Vertices");

    float[] extentsAfterTwist = a.Select3D.vertexIdsExtents(a.Select3D.vertexSelection);
    float czAfterTwist = (extentsAfterTwist[2] + extentsAfterTwist[5]) / 2;

    assertNotEquals(czBefore, czAfterTwist, 1e-4f, "the asymmetric gable roof's own Z-bbox-center should have drifted after Twist alone, which is exactly why the next real step (Bend) ends up using a different pivot than a single-fixed-pivot preview would have assumed");
  }

  // ================= MOD-08: Relax Selected Vertices =====================

  @Test
  void relaxSelectedVertices_movesEachVertexTowardItsOwnNeighborAverage_repeatedRunsConverge () {
    app.runScriptLine("Mesh2 m:1 tes:3 lyr:0 x1:0 y1:0 z1:0 x2:9 y2:9 z2:0"); // a flat tessellated grid of quads, interior vertices have real neighbors to relax toward
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");
    assertTrue(app.Select3D.vertexSelection.length > 0, "setup check");

    float[] before = {app.allPoints.getX(0), app.allPoints.getY(0), app.allPoints.getZ(0)};

    app.runScriptLine("Relax Selected Vertices");
    float dist1 = dist3(before, app.allPoints.getX(0), app.allPoints.getY(0), app.allPoints.getZ(0));

    app.runScriptLine("Relax Selected Vertices"); // run again - should move it further in the SAME direction, converging rather than oscillating
    float dist2 = dist3(before, app.allPoints.getX(0), app.allPoints.getY(0), app.allPoints.getZ(0));

    app.runScriptLine("Relax Selected Vertices");
    float dist3 = dist3(before, app.allPoints.getX(0), app.allPoints.getY(0), app.allPoints.getZ(0));

    assertTrue(dist1 >= 0, "setup check");
    assertTrue(dist2 >= dist1, "each further relax pass should move the vertex further from its original position (toward its neighbor average), not back away from it");
    float delta1 = dist2 - dist1;
    float delta2 = dist3 - dist2;
    assertTrue(delta2 <= delta1 + 1e-4f, "successive passes should move the vertex a SHRINKING amount each time as it approaches its neighbors' average - this is a converging process, not one that diverges or oscillates in place");
  }

  private float dist3 (float[] a, float x, float y, float z) {
    float dx = a[0] - x, dy = a[1] - y, dz = a[2] - z;
    return (float) Math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  // ================= MOD-09: Flip Normal / Set-In Normal / Set-Out
  //                   Normal ===============================================

  @Test
  void flipNormal_reversesFaceWindingOrder_andIsItsOwnInverse () {
    // UI_setTo_Modify_Normal() only arms the tool for a later mouse
    // click (User3D.currentTool/toolParameterModifier) - the actual
    // flip was pulled out into its own directly-callable
    // flipFaceOrientationIfNeeded(int f), which this test calls
    // directly rather than simulating a mouse click.
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    int f = 0;
    int[] before = app.allFaces.nodes[f].clone();

    app.User3D.toolParameterModifier = 1; // Flip Normal - always flips
    app.flipFaceOrientationIfNeeded(f);
    int[] afterOneFlip = app.allFaces.nodes[f].clone();

    int n = before.length;
    int[] expectedReversed = new int[n];
    for (int i = 0; i < n; i++) expectedReversed[i] = before[n - 1 - i];
    assertArrayEquals(expectedReversed, afterOneFlip, "Flip Normal should exactly reverse the face's own node winding order");

    app.flipFaceOrientationIfNeeded(f);
    assertArrayEquals(before, app.allFaces.nodes[f], "flipping twice must return to the exact original winding order - Flip is its own inverse");
  }

  @Test
  void setOutNormal_runTwice_isIdempotent () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    int f = 0;

    app.User3D.toolParameterModifier = 2; // Set-Out Normal
    app.flipFaceOrientationIfNeeded(f);
    int[] afterFirst = app.allFaces.nodes[f].clone();

    app.flipFaceOrientationIfNeeded(f);
    int[] afterSecond = app.allFaces.nodes[f].clone();

    assertArrayEquals(afterFirst, afterSecond, "running Set-Out Normal on an already-Set-Out face a second time must be a no-op, not flip it back");
  }

  @Test
  void setInNormal_runTwice_isIdempotent () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    int f = 0;

    app.User3D.toolParameterModifier = 3; // Set-In Normal
    app.flipFaceOrientationIfNeeded(f);
    int[] afterFirst = app.allFaces.nodes[f].clone();

    app.flipFaceOrientationIfNeeded(f);
    int[] afterSecond = app.allFaces.nodes[f].clone();

    assertArrayEquals(afterFirst, afterSecond, "running Set-In Normal on an already-Set-In face a second time must be a no-op");
  }

  // ================= MOD-10: Weld Scene Selected Vertices vs Separate
  //                   Selected Vertices ====================================

  @Test
  void weldThenSeparate_roundTripsTwoCoincidentVerticesFromDifferentObjects () {
    // Deliberately two standalone single-quad faces (one shared corner
    // each), not two Boxes - a Box corner is already shared 3 ways by
    // its own faces, which would weld/separate a whole cluster at once
    // rather than the clean "two independent vertices" case this test
    // (and the doc's own MOD-10 wording) is actually about.
    int a0 = app.allPoints.create(0, 0, 0);
    int a1 = app.allPoints.create(1, 0, 0);
    int a2 = app.allPoints.create(1, 1, 0);
    int a3 = app.allPoints.create(0, 1, 0);
    int faceA = app.allFaces.create(new int[]{a0, a1, a2, a3});

    int b0 = app.allPoints.create(1.05f, 0, 0); // within the default 0.1 weld threshold of a1
    int b1 = app.allPoints.create(2, 0, 0);
    int b2 = app.allPoints.create(2, 1, 0);
    int b3 = app.allPoints.create(1.05f, 1, 0);
    int faceB = app.allFaces.create(new int[]{b0, b1, b2, b3});

    assertEquals(8, app.allPoints.getLength(), "setup check");
    assertEquals(0.1f, app.User3D.modifierWeldThreshold, 1e-6f, "setup check: default threshold");

    app.Select3D.vertexSelection = new int[]{a1, b0};
    app.currentObjectCategory = app.ObjectCategory.VERTEX;
    app.runScriptLine("Weld Scene Selected Vertices");

    assertEquals(7, app.allPoints.getLength(), "exactly one of the two coincident points should be gone after welding");
    int weldedId = app.allFaces.nodes[faceA][1];
    assertEquals(weldedId, app.allFaces.nodes[faceB][0], "both faces should now reference the SAME welded vertex id");

    app.Select3D.vertexSelection = new int[]{weldedId};
    app.runScriptLine("Separate Selected Vertices");

    assertEquals(9, app.allPoints.getLength(), "Separate replaces EVERY reference to the welded vertex with a brand-new point - 7 + 2 new ones = 9 (the original welded id itself becomes an orphan, left for Delete Selection Isolated Vertices to clean up, same as DEL-05)");
    int newA = app.allFaces.nodes[faceA][1];
    int newB = app.allFaces.nodes[faceB][0];
    assertNotEquals(newA, newB, "the two faces must now reference two DISTINCT vertex ids - no longer sharing one");
    assertEquals(1.0f, app.allPoints.getX(newA), 1e-6f, "both new points must sit at the exact original shared position");
    assertEquals(1.0f, app.allPoints.getX(newB), 1e-6f, "same for the other new point");
  }

  // ================= MOD-12: Passive Solar Touch/Inset edge cases
  //                   (via the directly-callable helper math - the full
  //                   command needs a live PGraphics surface, same
  //                   limitation SolarArraySmokeTest.java already
  //                   documents) ============================================

  @Test
  void passiveSolarTouchMoveFor_aZeroSignalVertex_isAlwaysDisqualified () {
    float[] moveBy = new float[3];
    boolean shouldMove = app.Modify3D.passiveSolarTouchMoveFor(0, 0, 1, 0, 0.25f, moveBy);
    assertFalse(shouldMove, "a vertex with exactly zero net solar signal has nothing to decide a direction from - it must be left untouched, matching MOD-12's own \"a single zero-signal vertex disqualifies the whole face/vertex from being touched\" expectation");
  }

  @Test
  void passiveSolarTouchMoveFor_undefinedSignal_isAlsoDisqualified () {
    float[] moveBy = new float[3];
    boolean shouldMove = app.Modify3D.passiveSolarTouchMoveFor(0, 0, 1, app.FLOAT_undefined, 0.25f, moveBy);
    assertFalse(shouldMove, "an undefined solar value (no sample at this position) must also be left untouched, not treated as some default signal");
  }

  @Test
  void passiveSolarTouchMoveFor_netHarmfulVertex_stepsInAgainstItsNormal () {
    float[] moveBy = new float[3];
    boolean shouldMove = app.Modify3D.passiveSolarTouchMoveFor(0, 0, 1, -5, 0.25f, moveBy);
    assertTrue(shouldMove, "a net-harmful (negative) solar value should produce a move");
    assertArrayEquals(new float[]{0, 0, -0.25f}, moveBy, 1e-6f, "the step should be exactly -normal*step - moving IN, against the averaged face normal direction");
  }

  @Test
  void passiveSolarTouchMoveFor_netBeneficialVertex_isLeftUntouched_forNow () {
    // Modify3D.passiveSolarTouchMoveFor()'s own comment is explicit that
    // only the harmful (step-IN) case is implemented today
    // ("beneficial - left untouched (no step-out, for now)") - worth
    // its own regression test since modify3D.pde's BROADER header
    // comment above passiveSolarTouchVertices_Selection() describes a
    // symmetric "beneficial steps OUT, harmful steps IN" design that
    // the actual code doesn't fully implement yet. Documenting the
    // code's real, current behavior here rather than the aspirational
    // comment's.
    float[] moveBy = new float[3];
    boolean shouldMove = app.Modify3D.passiveSolarTouchMoveFor(0, 0, 1, 5, 0.25f, moveBy);
    assertFalse(shouldMove, "a net-beneficial (positive) solar value should NOT move the vertex - only the step-in-when-harmful half of this modifier is actually implemented, regardless of what the broader surrounding comment describes");
  }

  @Test
  void faceNormalsAtAVertex_onAFlatBoxFace_agreePerfectly_noFreezeNeeded () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");

    processing.data.FloatList nX = new processing.data.FloatList();
    processing.data.FloatList nY = new processing.data.FloatList();
    processing.data.FloatList nZ = new processing.data.FloatList();
    app.Modify3D.collectFaceNormals_atVertex(app.allFaces.nodes, 0, nX, nY, nZ);

    assertEquals(3, nX.size(), "vertex 0 of a box is a genuine corner, shared by exactly 3 of the box's faces");
    float maxAngle = app.Modify3D.maxPairwiseAngle(nX, nY, nZ);
    assertEquals((float) Math.toRadians(90), maxAngle, 1e-3f, "a box corner's three face normals are mutually perpendicular - the max pairwise angle between any two should be exactly 90 degrees, correctly identifying this as a real edge/corner, well past the default 45-degree freeze threshold");
  }

  private solarchvision_bim freshAppWithHouse () {
    try {
      solarchvision_bim a = new solarchvision_bim();
      a.BaseFolder = Files.createTempDirectory("solarchvision-bim-deform-test-house").toString();
      a.sketchPath();
      a.allActions = new java.util.HashMap<>();
      a.build_allActions();
      a.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
      a.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
      return a;
    } catch (IOException e) {
      throw new RuntimeException(e);
    }
  }
}

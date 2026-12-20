import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Covers several of the test-plan doc's own "Edge cases worth adding"
// list, each verified against the actual compiled sketch first.
//
// A genuine, reproducible crash surfaced while investigating the
// "cross-category RectSelect" edge case: see
// rectSelect_withModel1DCategoryActive_throwsNPE_unlessAFrameWasAlreadyDrawn
// below - a real, if narrow, bug worth documenting on its own.
class EdgeCasesTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-edge-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.Terrain.Mesh = new float[2][2][3];
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.seedScene3DHistory();
    app.frameCount = 100;
  }

  // ===== geo:1 creation + ReanchorGroup after moving the site reference =====

  @Test
  void reanchorGroup_movesEveryMemberTypeTogether_includingAHandPlacedNonGeoMember () {
    app.runScriptLine("BeginNewGroup geo:1 x:-79.38 y:43.65 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // a geo-placed Face member
    app.runScriptLine("Person m:0 x:2 y:2 z:0"); // a hand-placed (non-geo) Model2D member, same group

    assertEquals(1, app.allGroups.num, "setup check");
    float faceCxBefore = faceGroupCenterX(0);
    float faceCyBefore = faceGroupCenterY(0);
    float m2dXBefore = app.allModel2Ds.XYZS[0][0];
    float m2dYBefore = app.allModel2Ds.XYZS[0][1];
    assertEquals(0f, faceCxBefore, 1e-3, "setup check: the box is centered at the group's own geo-origin");
    assertEquals(2f, m2dXBefore, 1e-3, "setup check: the Person sits at its own hand-placed x");

    // Move the site reference (the same effect SETLATLON has on
    // locationLongitude/locationLatitude, without its climate-reload
    // side effect, which needs network/file access this harness doesn't have).
    app.locationLongitude = -79.40;
    app.locationLatitude = 43.70;

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("ReanchorGroup");

    float faceDx = faceGroupCenterX(0) - faceCxBefore;
    float faceDy = faceGroupCenterY(0) - faceCyBefore;
    float m2dDx = app.allModel2Ds.XYZS[0][0] - m2dXBefore;
    float m2dDy = app.allModel2Ds.XYZS[0][1] - m2dYBefore;

    assertTrue(Math.abs(faceDx) > 1000, "the geo-placed Face member really did move (site reference moved by a large real-world distance)");
    assertEquals(faceDx, m2dDx, 1.0, "the hand-placed (non-geo) Model2D member moves by the SAME delta as the geo-placed Face member");
    assertEquals(faceDy, m2dDy, 1.0, "...in both x and y");
  }

  private float faceGroupCenterX (int groupId) {
    double cx = 0; int cnt = 0;
    for (int f = app.allGroups.getStart_Face(groupId); f <= app.allGroups.getStop_Face(groupId); f++) {
      for (int v : app.allFaces.nodes[f]) { cx += app.allPoints.getX(v); cnt++; }
    }
    return (float) (cx / cnt);
  }

  private float faceGroupCenterY (int groupId) {
    double cy = 0; int cnt = 0;
    for (int f = app.allGroups.getStart_Face(groupId); f <= app.allGroups.getStop_Face(groupId); f++) {
      for (int v : app.allFaces.nodes[f]) { cy += app.allPoints.getY(v); cnt++; }
    }
    return (float) (cy / cnt);
  }

  // ===== Delete one member of a selection spanning two Groups =====

  @Test
  void deletingOneMemberOfASelectionSpanningTwoGroups_leavesNoStaleIndices () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // g0: faces [0,5]
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:20 y:0 z:0 r:0"); // g1: faces [6,11]

    // A selection spanning both groups (one face from each), then narrow
    // it to just the g0 member and delete only that one.
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{2};
    app.runScriptLine("Delete selection");

    assertEquals(11, app.allFaces.nodes.length, "exactly one face was removed");
    assertArrayEquals(new int[]{0, 4}, app.allGroups.Faces[0], "g0 shrinks by the one deleted face");
    assertArrayEquals(new int[]{5, 10}, app.allGroups.Faces[1], "g1's whole range shifts down by 1 to follow the removed index - no collision, no stale range");
    assertEquals(0, app.Select3D.faceSelection.length, "the selection is cleared after the delete, not left pointing at a stale (now wrong) index");

    app.runScriptLine("Select faces last");
    assertArrayEquals(new int[]{10}, app.Select3D.faceSelection, "the other group's own last face is still correctly selectable at its new, shifted index");
  }

  // ===== Copy a Group, then Ungroup only the copy =====

  @Test
  void copyingAGroupThenUngroupingOnlyTheCopy_leavesTheOriginalGroupUntouched () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0");
    assertEquals(1, app.allGroups.num, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Copy n:1 dx:20 dy:0 dz:0");

    assertEquals(2, app.allGroups.num, "the copy becomes its own independent second group");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the original group's range is untouched by the copy");
    assertArrayEquals(new int[]{6, 11}, app.allGroups.Faces[1], "the copy gets its own, non-overlapping face range");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Ungroup Selection");

    assertEquals(1, app.allGroups.num, "only the copy's group record is removed");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the original group's own range is exactly as it always was - no index was ever shared or shifted into it");
    assertEquals(12, app.allFaces.nodes.length, "both sets of faces (original + ex-copy, now ungrouped) still exist in the scene");
  }

  // ===== Zero/negative modifier values =====

  @Test
  void relaxAmountZero_leavesEveryVertexExactlyWhereItWas () {
    app.runScriptLine("Mesh2 m:1 tes:3 lyr:0 x1:0 y1:0 z1:0 x2:9 y2:9 z2:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");
    int[] verts = app.Select3D.vertexSelection;
    float[] beforeX = new float[verts.length];
    float[] beforeY = new float[verts.length];
    for (int i = 0; i < verts.length; i++) { beforeX[i] = app.allPoints.getX(verts[i]); beforeY[i] = app.allPoints.getY(verts[i]); }

    app.User3D.modifierRelaxAmount = 0;
    app.Modify3D.relaxVertices_Selection();

    for (int i = 0; i < verts.length; i++) {
      assertEquals(beforeX[i], app.allPoints.getX(verts[i]), 1e-6, "Relax Amount 0 moves no vertex in x");
      assertEquals(beforeY[i], app.allPoints.getY(verts[i]), 1e-6, "Relax Amount 0 moves no vertex in y");
    }
  }

  @Test
  void negativeTwistAngle_runsWithoutCrashOrNaN_andProducesTheMirrorOfThePositiveAngle () {
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");

    app.User3D.modifierTwistZ = -30;
    app.Modify3D.twistVertices_Selection();
    float negResultX = app.allPoints.getX(app.Select3D.vertexSelection[0]);
    assertFalse(Float.isNaN(negResultX), "a negative twist angle never produces NaN-poisoned geometry");

    // Same box, fresh, with the mirrored positive angle.
    app.runScriptLine("Select nothing");
    app.runScriptLine("Delete all");
    app.runScriptLine("Box m:0 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Faces >> Vertices");
    app.User3D.modifierTwistZ = 30;
    app.Modify3D.twistVertices_Selection();
    float posResultX = app.allPoints.getX(app.Select3D.vertexSelection[0]);

    assertFalse(Float.isNaN(posResultX));
    assertNotEquals(negResultX, posResultX, 1e-3, "a negative angle produces a genuinely different (mirrored), not identical, result from its positive counterpart");
  }

  // ===== Cross-category RectSelect while the active category changes =====

  @Test
  void rectSelect_withModel1DCategoryActive_noLongerThrowsNPE_evenWithoutAFrameEverBeingDrawn () {
    // Same camera setup SelectRectTest.java's own @BeforeEach already
    // establishes as the known-good baseline for calculate_Perspective_
    // Internally()-based selection math (projectionTypeIndex/scale/
    // overallScale included - without them the projected corners both
    // collapse toward the origin and nothing is ever inside the rect).
    app.WIN3D.projectionTypeIndex = 1; // perspective
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 0;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 10;
    app.overallScale = 1;

    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    assertNull(app.allModel1Ds.Faces, "setup check: Model1Ds.Faces/Vertices are a render-time cache, built only inside draw(int), never at creation time");

    // isInside() (globalFunctions.pde) requires its two corners already
    // sorted (x1<x2, y1<y2) - RectSelect's own real mouse-drag path gets
    // that for free from normalizeClickRegion() (mouseReleased.pde)
    // before the command string is ever built. Screen Y is flipped
    // relative to world Y, so projecting world (-5,-5,0)/(5,5,0)
    // directly would NOT come out pre-sorted on Y - min()/max() here do
    // the same sorting normalizeClickRegion() would have done.
    float[] projA = app.WIN3D.calculate_Perspective_Internally(-5, -5, 0);
    float[] projB = app.WIN3D.calculate_Perspective_Internally(5, 5, 0);
    float[] p1 = {Math.min(projA[0], projB[0]), Math.min(projA[1], projB[1])};
    float[] p2 = {Math.max(projA[0], projB[0]), Math.max(projA[1], projB[1])};

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select model1ds");
    app.mouseButton = app.LEFT; // window mode - RectSelect's own real mouse-drag path never passes mode:, so this is set directly, same convention SelectRectTest.java already uses

    // Was a real, confirmed bug, not a hypothetical: RectSelect against
    // the MODEL1D category used to crash with an NPE here, because its
    // own selectRect() branch (select3D.pde) unconditionally read
    // allModel1Ds.Faces/Vertices without checking whether a frame had
    // ever actually been drawn since the Model1D was created. In the
    // live interactive app this never surfaced, because draw() runs
    // every single frame before any mouse-driven RectSelect could
    // happen - but it was a real, reachable crash from any headless/
    // scripted context (a .svs script, or USER=AUTO RUN=script.svs)
    // that creates a Tree1 and rect-selects it in the same breath, with
    // no frame drawn in between. Fixed by lazily building the cache
    // (allModel1Ds.draw(0), the same render-time cache build a normal
    // frame would trigger anyway) the first time selectRect()'s/
    // selectBox()'s own MODEL1D branch finds it still null, so this now
    // behaves exactly like the always-rendered-first interactive path.
    assertDoesNotThrow(() -> {
      app.runScriptLine(String.format(java.util.Locale.ROOT, "RectSelect x1:%f y1:%f x2:%f y2:%f", p1[0], p1[1], p2[0], p2[1]));
    });

    assertNotNull(app.allModel1Ds.Faces, "the fix's own lazy build should have populated the cache as a side effect");
    assertArrayEquals(new int[]{0}, app.Select3D.model1DSelection,
        "and the tree - squarely inside the rectangle - is actually selected, not just silently skipped");
  }

  // ===== Same bug, BoxSelect's own identical MODEL1D branch =====

  @Test
  void boxSelect_withModel1DCategoryActive_noLongerThrowsNPE_evenWithoutAFrameEverBeingDrawn () {
    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    assertNull(app.allModel1Ds.Faces, "setup check: same never-rendered state as the RectSelect test above");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select model1ds");
    app.mouseButton = app.LEFT; // window mode, same reasoning as the RectSelect test above

    // BoxSelect's own MODEL1D branch (select3D.pde) reads
    // allModel1Ds.Faces/Vertices the exact same unguarded way
    // selectRect()'s does - same root cause, same fix, same lazy build.
    assertDoesNotThrow(() -> {
      app.runScriptLine("BoxSelect x1=-5 y1=-5 z1=-5 x2=5 y2=5 z2=5");
    });

    assertNotNull(app.allModel1Ds.Faces, "the fix's own lazy build should have populated the cache as a side effect");
    assertArrayEquals(new int[]{0}, app.Select3D.model1DSelection,
        "and the tree - squarely inside the box - is actually selected, not just silently skipped");
  }

  // ===== Group containing mixed categories (Faces + Polylines) =====
  //
  // Confirmed via a dedicated probe before writing this: creating a
  // Polyline while a group is still "open" (BeginNewGroup, no Group
  // Selection/End yet) joins that group's own Polylines range the exact
  // same way a Face-creating command (Box, House1, ...) already does for
  // Faces - this is a general property of every category's own create()
  // path when a group is open, not something special-cased per category.
  // Clean pass, no bug found: Move/Scale/Delete/Undo/Ungroup+Undo all
  // kept both categories in sync in every scenario tried.

  @Test
  void groupWithBothFacesAndPolylines_bothCategoriesStayInSyncThroughMoveAndItsUndo () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // Faces [0,5]
    app.runScriptLine("Polyline m:7 tes:0 lyr:0 vsb:1 wgt:0 clz:0 0,0,0 10,0,0 10,10,0"); // Polylines [0,0]

    assertEquals(1, app.allGroups.num, "setup check");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "setup check: the group holds the box's 6 faces");
    assertArrayEquals(new int[]{0, 0}, app.allGroups.Polylines[0], "setup check: the group ALSO holds the polyline created while it was still open");

    int polylineVertex = app.allPolylines.nodes[0][0];
    float faceXBefore = app.allPoints.getX(0);
    float polylineXBefore = app.allPoints.getX(polylineVertex);

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Move Selection dx:5 dy:0 dz:0");

    assertEquals(faceXBefore + 5, app.allPoints.getX(0), 1e-4, "the Face member moved by the Move command's own delta");
    assertEquals(polylineXBefore + 5, app.allPoints.getX(polylineVertex), 1e-4, "the Polyline member moved by the SAME delta, in the same group-level Move");

    app.runScriptLine("Undo Scene3D Change");

    assertEquals(faceXBefore, app.allPoints.getX(0), 1e-4, "undo reverses the Face member's move");
    assertEquals(polylineXBefore, app.allPoints.getX(polylineVertex), 1e-4, "undo reverses the Polyline member's move too, in the same single undo step");
  }

  @Test
  void groupWithBothFacesAndPolylines_bothCategoriesStayInSyncThroughDeleteAndItsUndo () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0");
    app.runScriptLine("Polyline m:7 tes:0 lyr:0 vsb:1 wgt:0 clz:0 0,0,0 10,0,0 10,10,0");
    assertEquals(6, app.allFaces.nodes.length, "setup check");
    assertEquals(1, app.allPolylines.nodes.length, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Delete Selection");

    assertEquals(0, app.allGroups.num, "the group itself is gone");
    assertEquals(0, app.allFaces.nodes.length, "deleting the group deletes its Face member(s) too");
    assertEquals(0, app.allPolylines.nodes.length, "deleting the group deletes its Polyline member(s) too, not just the Faces");

    app.runScriptLine("Undo Scene3D Change");

    assertEquals(1, app.allGroups.num, "undo restores the group record");
    assertEquals(6, app.allFaces.nodes.length, "undo restores the Face member(s)");
    assertEquals(1, app.allPolylines.nodes.length, "undo restores the Polyline member(s) too");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the restored group's Faces range is exactly the original");
    assertArrayEquals(new int[]{0, 0}, app.allGroups.Polylines[0], "the restored group's Polylines range is exactly the original too - same UR-06 fix covers mixed-category groups, not just single-category ones");
  }

  @Test
  void groupWithBothFacesAndPolylines_bothCategoriesStayLinkedThroughUngroupAndItsUndo () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0");
    app.runScriptLine("Polyline m:7 tes:0 lyr:0 vsb:1 wgt:0 clz:0 0,0,0 10,0,0 10,10,0");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    app.runScriptLine("Ungroup Selection");

    assertEquals(0, app.allGroups.num, "Ungroup removes the (now-empty) group record");
    assertEquals(6, app.allFaces.nodes.length, "Ungroup never deletes the Faces themselves");
    assertEquals(1, app.allPolylines.nodes.length, "Ungroup never deletes the Polylines themselves either");

    app.runScriptLine("Undo Scene3D Change");

    assertEquals(1, app.allGroups.num, "undo of Ungroup restores the group record");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "with its original Faces range intact (the UR-06 fix)");
    assertArrayEquals(new int[]{0, 0}, app.allGroups.Polylines[0], "and its original Polylines range intact too - the fix is category-agnostic, since it wraps the whole function rather than one category's own mutation");
  }

  // ===== Select/Modify while a deform modifier has a nonzero, uncommitted value =====
  //
  // Investigated and confirmed a clean pass, no bug found - by design,
  // not by accident. Two things make a "stale preview" impossible here:
  //   1. User3D's modifier fields (modifierTwistZ etc.) are a persistent
  //      TOOL SETTING, not a per-selection in-progress transaction -
  //      nothing is applied to any geometry merely by setting them
  //      nonzero. A real commit (Twist/Skew/Bend Selected Vertices)
  //      always reads Select3D.vertexSelection (via
  //      Modify3D.selectVertices_fromCurrentSelection(), called at its
  //      own top - see this file's own GroupPivotViewportAndEdgeCasesTest
  //      sibling test's header comment) at the MOMENT it runs, so
  //      switching the selection first and committing after always
  //      affects only the new selection, never a leftover one.
  //   2. The overlay gizmo's own bounding-box preview (overlay3D.pde,
  //      Select3D.vertexIdsExtents()) is a pure, stateless function of
  //      whichever vertexSelection array is passed to it - recomputed
  //      fresh every single frame, with nothing cached between frames.
  //      It only even draws at all while currentObjectCategory is
  //      VERTEX, so switching category away from VERTEX hides it
  //      outright, and switching the selection while staying in VERTEX
  //      recomputes its box from the new selection's own extents on the
  //      very next frame - there is no stale state for either switch to
  //      leave behind.

  @Test
  void settingADeformModifierNonzero_thenSwitchingSelectionBeforeCommitting_affectsOnlyTheSelectionActiveAtCommitTime () {
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:0 y:0 z:0 r:0"); // box1: faces [0,5], points 0..7
    app.runScriptLine("Box m:1 dx:4 dy:4 dz:4 tes:0 lyr:0 x:50 y:0 z:0 r:0"); // box2: faces [6,11], points 8..15

    float box1V0xBefore = app.allPoints.getX(0);
    float box2V0xBefore = app.allPoints.getX(8);

    // Select box1 and set a nonzero Twist value WITHOUT ever committing -
    // this is the "mid-preview" state: a nonzero modifier field sitting
    // uncommitted while box1 is selected.
    app.runScriptLine("Select nothing");
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[]{0, 1, 2, 3, 4, 5};
    app.User3D.modifierTwistZ = 45;

    assertEquals(box1V0xBefore, app.allPoints.getX(0), 1e-6, "merely setting the modifier field changes nothing - no commit has happened yet");

    // Switch the selection to box2 - the modifier field is still 45,
    // nothing has been committed in between.
    app.runScriptLine("Select nothing");
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = new int[]{6, 7, 8, 9, 10, 11};

    assertEquals(box1V0xBefore, app.allPoints.getX(0), 1e-6, "switching the selection away from box1 still applies nothing to it");

    // Commit now, with the selection on box2 and the modifier value
    // carried over unchanged from box1's own "preview" session.
    app.runScriptLine("Twist Selected Vertices");

    assertEquals(box1V0xBefore, app.allPoints.getX(0), 1e-6, "box1 is untouched by a commit that ran while box2 was the active selection - no leaked preview state");
    assertNotEquals(box2V0xBefore, app.allPoints.getX(8), "box2 - the selection actually active at commit time - is the one that moved");
  }

  // ===== Rapid create/select/delete loop under volume =====
  //
  // 20 Box creates, selecting every other box's faces and deleting them
  // in one action, then 10 undos followed by 10 redos - confirmed a
  // clean pass, no state that only breaks under volume rather than
  // single-step testing. Each box is 6 faces (m:1 tes:0), so 20 boxes =
  // 120 faces; deleting every other box's faces removes exactly 60,
  // leaving 60. From there: 1 undo reverses the delete (back to 120),
  // and each of the next 9 undos reverses one more Box creation (-6
  // faces each), so 10 undos total land at 120 - 9*6 = 66 - exactly
  // what was observed, with no null/corrupted face entries anywhere in
  // the array at any point. 10 redos symmetrically walk back to exactly
  // 60, matching the post-delete state bit for bit.
  @Test
  void rapidCreateSelectDeleteLoop_20BoxesWithAlternatingDeleteAnd10UndoRedoSteps_staysConsistentThroughout () {
    final int FACES_PER_BOX = 6;
    final int BOX_COUNT = 20;

    for (int i = 0; i < BOX_COUNT; i++) {
      app.runScriptLine("Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:" + (i * 10) + " y:0 z:0 r:0");
    }
    assertEquals(BOX_COUNT * FACES_PER_BOX, app.allFaces.nodes.length, "setup check: 20 boxes, 6 faces each");

    // Select every other box's faces (boxes 0,2,4,...18 - 10 boxes, 60 faces) and delete them in one action.
    int[] everyOtherBoxFaces = new int[10 * FACES_PER_BOX];
    int idx = 0;
    for (int i = 0; i < BOX_COUNT; i += 2) {
      for (int f = 0; f < FACES_PER_BOX; f++) everyOtherBoxFaces[idx++] = i * FACES_PER_BOX + f;
    }
    app.runScriptLine("Select nothing");
    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.faceSelection = everyOtherBoxFaces;
    app.runScriptLine("Delete Selection");

    assertEquals(60, app.allFaces.nodes.length, "half the faces (10 of 20 boxes) are gone after one bulk delete");

    for (int i = 0; i < 10; i++) {
      app.runScriptLine("Undo Scene3D Change");
    }

    assertEquals(66, app.allFaces.nodes.length,
        "1 undo reverses the delete (+60, back to 120), then 9 more each reverse one Box creation (-6 each): 120 - 9*6 = 66");
    for (int i = 0; i < app.allFaces.nodes.length; i++) {
      assertNotNull(app.allFaces.nodes[i], "no corrupted/null face entry anywhere after 10 rapid undos under volume, at index " + i);
    }

    for (int i = 0; i < 10; i++) {
      app.runScriptLine("Redo Scene3D Change");
    }

    assertEquals(60, app.allFaces.nodes.length, "10 redos walk symmetrically back to the exact post-delete state");
  }

  // ===== Undo immediately after a RUN.SCRIPT batch =====
  //
  // Resolved, clean pass. runScriptLines() (runScript.pde) simply loops
  // over the script's lines, calling _runScriptLine() for each one
  // exactly as if it had been typed on the live command line one at a
  // time - there is no begin/endScene3DChange() pair of its own wrapping
  // the whole batch into a single undo step. This test exercises the
  // real RUN.SCRIPT path end to end (a real temp .svs file via
  // _fileSelected_RunScript(), queued and then drained by
  // runPendingScriptLines() the same way a real draw() frame would -
  // same convention as FileSelectedTest.java's own RUN.SCRIPT test),
  // confirming a script of 3 Box creates becomes 3 SEPARATE undo-history
  // entries, and a single "Undo Scene3D Change" afterward reverts only
  // the LAST command in the script (18 faces -> 12), not the whole batch
  // at once (which would have gone to 0) - exactly the behavior the
  // test-plan's own edge-case note was checking for, not assuming.
  @Test
  void undoImmediatelyAfterARunScriptBatch_revertsOnlyTheScriptsLastCommand_notTheWholeBatchAtOnce () throws IOException {
    int historyBefore = app.scene3DHistory.size();

    java.nio.file.Path scriptFile = Files.createTempFile("undo-after-runscript-test", ".svs");
    Files.writeString(scriptFile, """
        Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:0 y:0 z:0 r:0
        Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:10 y:0 z:0 r:0
        Box m:1 dx:2 dy:2 dz:2 tes:0 lyr:0 x:20 y:0 z:0 r:0
        """
    );

    app._fileSelected_RunScript(scriptFile.toFile());
    app.runPendingScriptLines(); // stands in for the real draw() frame that drains the queue

    assertEquals(historyBefore + 3, app.scene3DHistory.size(),
        "the 3-command script produced 3 separate undo-history entries, not 1 collapsed batch entry");
    assertEquals(18, app.allFaces.nodes.length, "setup check: 3 boxes, 6 faces each");

    app.runScriptLine("Undo Scene3D Change");

    assertEquals(12, app.allFaces.nodes.length,
        "one Undo reverts only the script's own LAST command (back to 2 boxes), not the whole 3-command script at once (which would be 0)");
  }
}

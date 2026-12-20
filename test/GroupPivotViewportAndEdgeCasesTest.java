import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Covers the test plan's remaining Group/Ungroup rows (GRP-05, GRP-08),
// its Undo/Redo stack-independence row (UR-10), and two of its "Edge
// cases and combinations" scenarios (multi-Group delete index-shift,
// Copy-a-Group-then-ungroup-only-the-copy).
//
// KEY INFRASTRUCTURE FACT found while verifying GRP-05, not previously
// needed by any other file in this suite: Select3D.BoundingBox is
// computed LAZILY. revise_BoundingBox() only sets a dirty flag
// (update_BoundingBox = true); the actual math
// (Select3D.calculate_BoundingBox()) normally runs once per frame from
// draw(), same as undoRedoViewport3D.pde's own trackViewport3DChange()
// (see UR-10 below). A bare `new solarchvision_bim()` never runs a real
// draw() frame (UndoRedoTest.java's own comment on this), so
// Select3D.BoundingBox silently stays all-zero after a plain
// runScriptLine("Select ...") unless a test calls
// Select3D.calculate_BoundingBox() itself - confirmed directly: without
// it, "Begin New Group at Pivot" always pivoted at (0,0,0), identical to
// the Origin variant, even with a selection sitting at (30,10,5).
class GroupPivotViewportAndEdgeCasesTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-grp-vp-edge-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  // ================= GRP-05: Begin New Group at Origin vs at Pivot =====

  @Test
  void beginNewGroupAtOrigin_alwaysPivotsAtTheWorldOrigin () {
    app.runScriptLine("Begin New Group at Origin");

    assertArrayEquals(new float[]{0, 0, 0, 1, 1, 1, 0, 0, 0}, app.allGroups.Pivots[0], 1e-6f, "the Origin variant's pivot should sit at the world origin regardless of where anything else in the scene is");
  }

  @Test
  void beginNewGroupAtPivot_usesTheCurrentSelectionsBoundingBoxCenter () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:30 y:10 z:5 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Select faces all");
    app.Select3D.calculate_BoundingBox(); // see header comment - normally a per-frame poll, forced here

    app.runScriptLine("Begin New Group at Pivot");

    float[] pivot = app.allGroups.Pivots[0];
    assertEquals(30f, pivot[0], 1e-6f, "the Pivot variant's pivot X should match the selected box's own center, not the origin");
    assertEquals(10f, pivot[1], 1e-6f, "likewise Y");
    assertEquals(5f, pivot[2], 1e-6f, "likewise Z");
  }

  // ================= GRP-08: Faces >> Groups spanning two source Groups

  @Test
  void facesToGroups_onFacesFromTwoDifferentSourceGroups_recoversBothDistinctly () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // group0: faces 0-8
    app.runScriptLine("BeginNewGroup x:50 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:50 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // group1: faces 9-17
    assertEquals(2, app.allGroups.num, "setup check");

    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17};

    app.runScriptLine("Faces >> Groups");

    assertArrayEquals(new int[]{0, 1}, app.Select3D.groupSelection, "both original groups should be recovered in the selection - not merged into a single group, and not just one of the two");
  }

  // ================= UR-10: Scene3D vs Viewport3D stacks stay
  //                   independent ========================================

  @Test
  void undoScene3DChange_neverTouchesTheViewport3DStack () throws IOException {
    app.Terrain.Mesh = new float[app.Terrain.rowCount][app.Terrain.columnCount][3];
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.seedScene3DHistory();
    app.seedViewport3DHistory();
    // seedViewport3DHistory() runs at frameCount 0, and
    // trackViewport3DChange()'s own "still the same gesture as last
    // frame" check compares against viewport3DHistoryLastChangeFrame,
    // which also starts at -1 - so -1 == (frameCount - 1) is already
    // true at frameCount 0, and the very first tracked change would
    // overwrite the seeded baseline entry in place instead of adding a
    // new undoable step (confirmed directly: without this line, "Undo:
    // no viewport change to undo" fires because nothing was ever added
    // to undo back to). A real run can never hit this, since draw()
    // always advances frameCount well past 0 before any viewport change
    // can happen - same convention as frameCount=100 in
    // MouseClickedCreateMoveTest.java/KeyPressedGuardsTest.java/etc.
    app.frameCount = 100;

    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    assertEquals(6, app.allFaces.nodes.length, "setup check");

    // A Viewport3D-only change: WIN3D's own camera rotation. Recorded by
    // calling trackViewport3DChange() directly - normally a per-frame
    // poll from draw(), which a headless instance never runs (see
    // header comment on the same pattern for Select3D.BoundingBox).
    float rotationBefore = app.WIN3D.rotationZ;
    app.WIN3D.rotationZ = rotationBefore + 30;
    app.trackViewport3DChange();
    assertEquals(rotationBefore + 30, app.WIN3D.rotationZ, 1e-6f, "setup check");

    app.undoScene3DChange();

    assertEquals(0, app.allFaces.nodes.length, "the Scene3D undo should still revert the box");
    assertEquals(rotationBefore + 30, app.WIN3D.rotationZ, 1e-6f, "but the Viewport3D-only camera rotation must be completely untouched by a Scene3D undo");
  }

  @Test
  void undoViewport3DChange_neverTouchesTheScene3DStack () throws IOException {
    app.Terrain.Mesh = new float[app.Terrain.rowCount][app.Terrain.columnCount][3];
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.seedScene3DHistory();
    app.seedViewport3DHistory();
    app.frameCount = 100; // see the other UR-10 test's own comment on why this is needed

    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    int facesAfterCreate = app.allFaces.nodes.length;

    float rotationBefore = app.WIN3D.rotationZ;
    app.WIN3D.rotationZ = rotationBefore + 30;
    app.trackViewport3DChange();

    app.undoViewport3DChange();

    assertEquals(rotationBefore, app.WIN3D.rotationZ, 1e-6f, "the camera rotation should be undone");
    assertEquals(facesAfterCreate, app.allFaces.nodes.length, "but the box created on the Scene3D stack must be completely unaffected by a Viewport3D undo");
  }

  // ================= Edge case: multi-Group delete, non-adjacent,
  //                   index-shift correctness ============================

  @Test
  void deletingTwoNonAdjacentGroupsTogether_leavesTheMiddleUngroupedGroupIntact () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // group0: faces 0-5
    app.runScriptLine("BeginNewGroup x:20 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // group1: faces 6-14 - kept
    app.runScriptLine("BeginNewGroup x:40 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:40 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // group2: faces 15-20
    assertEquals(3, app.allGroups.num, "setup check");
    double group1VertXBefore = app.allPoints.getX(app.allFaces.nodes[6][0]);
    assertEquals(16.0, group1VertXBefore, 1e-9, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    app.Select3D.groupSelection = new int[]{0, 2}; // delete the two flanking groups, skip the middle one

    app.runScriptLine("Delete selection");

    assertEquals(1, app.allGroups.num, "only the untouched middle group should remain");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "it should now own faces 0-8 (renumbered down from 6-14), still all 9 of its own faces - no corruption from deleting groups on both sides of it in one call");
    assertEquals(9, app.allFaces.nodes.length, "only the middle group's 9 faces should remain - both flanking groups' faces (6+6=12) gone");
    assertEquals(group1VertXBefore, app.allPoints.getX(app.allFaces.nodes[0][0]), 1e-9, "the surviving group's own geometry must be untouched by the shift, just renumbered");
  }

  // ================= Edge case: Copy a Group, then Ungroup only the
  //                   copy ================================================

  @Test
  void copyingAGroup_thenUngroupingOnlyTheCopy_leavesTheOriginalGroupUntouched () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // group0: 9 faces
    assertEquals(1, app.allGroups.num, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    app.runScriptLine("Copy n:1 dx:30 dy:0 dz:0");
    assertEquals(2, app.allGroups.num, "setup check: the copy is its own, separate group");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "setup check: original group's own range");
    assertArrayEquals(new int[]{9, 17}, app.allGroups.Faces[1], "setup check: the copy's own range");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last"); // the copy, group index 1

    app.runScriptLine("Ungroup Selection");

    assertEquals(1, app.allGroups.num, "only the copy's group record should be gone - the original group must still exist");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "the original group's own range must be completely untouched, and must not have been renumbered or merged with the now-ungrouped copy's faces");
    assertEquals(18, app.allFaces.nodes.length, "ungrouping never deletes geometry - both the original's 9 faces and the copy's now-standalone 9 faces should still exist");
  }
}

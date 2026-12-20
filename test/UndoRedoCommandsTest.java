import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;

// Command-level coverage for the Undo/Redo matrix's Scene3D-stack rows
// (UR-01, UR-02, UR-03, UR-07, UR-08, UR-09) - complementing
// GroupSelectionWorkflowTest.java's own undoRedo_roundTripsAGroupSelectionCleanly
// (UR-05). Same setup UndoRedoTest.java/SaveProjectTest.java use
// (Terrain.Mesh init + reset_project_folder_to_default()/
// update_project_folders()/update_input_folders(), all needed before
// seedScene3DHistory() establishes the one baseline entry everything
// else undoes back to).
//
// UR-10 (Scene3D vs Viewport3D stacks staying independent) and UR-11
// (undo across a delete-then-recreate index-shift sequence, DEL-06) are
// NOT covered here yet - the Viewport3D stack (camera/shading undo) and
// DEL-06's own multi-group index-shift scenario need more investigation
// before they can be asserted on confidently; left for a follow-up pass.
class UndoRedoCommandsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.Terrain.Mesh = new float[app.Terrain.rowCount][app.Terrain.columnCount][3];
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-undoredo-cmd-test").toString();
    app.sketchPath();
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.seedScene3DHistory(); // establishes the one baseline entry every undo below returns to
  }

  // ================= UR-01 / UR-02: undo then redo a single create =====

  @Test
  void undoThenRedo_aSingleCreate_roundTripsCleanly () {
    assertEquals(0, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    assertEquals(6, app.allFaces.nodes.length, "setup check");

    app.undoScene3DChange(); // UR-01
    assertEquals(0, app.allFaces.nodes.length, "the box should fully disappear - back to the pre-create count");

    app.redoScene3DChange(); // UR-02
    assertEquals(6, app.allFaces.nodes.length, "the box should fully reappear");
  }

  // ================= UR-03: undo a Delete restores full state ==========

  @Test
  void undoADelete_restoresTheExactSameGeometryAtTheSameIndex () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Box m:2 tes:0 lyr:0 x:20 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    double secondBoxVertXBefore = app.allPoints.getX(app.allFaces.nodes[6][0]);
    assertEquals(12, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{6, 7, 8, 9, 10, 11}; // just the 2nd box
    app.runScriptLine("Delete selection");
    assertEquals(6, app.allFaces.nodes.length, "setup check");

    app.undoScene3DChange();

    assertEquals(12, app.allFaces.nodes.length, "the deleted box's 6 faces should come back - not a partial restore");
    assertEquals(secondBoxVertXBefore, app.allPoints.getX(app.allFaces.nodes[6][0]), 1e-9, "it should come back at index 6, with the identical geometry - not appended as a new object at a new index");
  }

  // ================= UR-07: a new action after Undo discards the redo
  //                   branch ===========================================

  @Test
  void aNewActionAfterUndo_discardsTheRedoBranch_undoneObjectNeverReappears () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.undoScene3DChange();
    assertEquals(0, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Cylinder m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:8 deg:24 r:0");
    int facesAfterCylinder = app.allFaces.nodes.length;
    assertTrue(facesAfterCylinder > 0, "setup check: the cylinder should exist");

    app.redoScene3DChange(); // the old Box redo branch should be gone now

    assertEquals(facesAfterCylinder, app.allFaces.nodes.length, "redo should be a no-op (the Box's redo branch was discarded the moment a new action ran) - the face count must stay exactly at the cylinder's own count, never jump up by the Box's original 6");
  }

  // ================= UR-08 / UR-09: undo/redo past the end of history ===

  @Test
  void undoPastTheStartOfHistory_isASafeNoOp_notACrash () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.undoScene3DChange();
    assertEquals(0, app.allFaces.nodes.length, "setup check: the one undoable action is now undone");

    assertDoesNotThrow(() -> { app.undoScene3DChange(); return null; });
    assertEquals(0, app.allFaces.nodes.length, "state should stay exactly as it was - no corruption from the extra undo");
  }

  @Test
  void redoPastTheEndOfHistory_isASafeNoOp_notACrash () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    int facesAfterCreate = app.allFaces.nodes.length;

    assertDoesNotThrow(() -> { app.redoScene3DChange(); return null; });
    assertEquals(facesAfterCreate, app.allFaces.nodes.length, "state should be completely unaffected");
  }
}

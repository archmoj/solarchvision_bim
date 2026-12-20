import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Closes out the remainder of the Select matrix: SEL-01, SEL-03 through
// SEL-10 (SEL-02 and SEL-11 were already covered by
// GroupSelectionWorkflowTest.java and SelectCommandDispatchBugTest.java
// respectively).
//
// SEL-06/07/08/09 turned out to be fully command-bar/API testable
// without any mouse-drag simulation, once their actual mechanics were
// read rather than assumed:
//   - RectSelect's x1/y1/x2/y2 are SCREEN-space pixels
//     (extraCommands.pde's own __RECTSELECT__ header comment is
//     explicit that this is the one command deliberately not run
//     through the shared geo/world-space helper every other command
//     uses) - so this file gets exact screen coordinates for a world
//     vertex via the same WIN3D.calculate_Perspective_Internally(x,y,z)
//     call Select3D.rectTest_vertex() itself uses internally, rather
//     than guessing or hardcoding a screen/world ratio.
//   - BoxSelect's x1/y1/z1/x2/y2/z2 ARE plain world-space (its own
//     header comment: "the world-space AABB counterpart to
//     RECTSELECT"), with the usual optional geo:1 lon/lat conversion -
//     this one needed no projection math at all.
//   - mouseButton (LEFT=window, RIGHT=crossing - rectTest_vertex()'s/
//     boxTest_vertex()'s own shared convention) and
//     addNewSelectionToPreviousSelection (0=replace, 1=Shift-add,
//     -1=Ctrl-subtract - select3D.pde's own toggleSelection()) are both
//     plain fields a test can set directly, the same values the real
//     keyboard-modifier handling in solarchvision_bim.pde's own
//     keyPressed()/keyReleased() sets before a live mouse drag calls
//     through to the exact same selectRect()/selectBox() methods.
// Verified empirically against the compiled sketch before writing
// anything here, same as every other file in this suite.
class SelectMatrixExtendedTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-select-matrix-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    // Same calculate_Click3D()-family camera setup SelectRectTest.java
    // already establishes for WIN3D.calculate_Perspective_Internally().
    app.WIN3D.projectionTypeIndex = 1;
    app.WIN3D.scale = 1;
    app.WIN3D.cameraFieldOfView = (float) Math.toRadians(60);
    app.WIN3D.rotationX = 0;
    app.WIN3D.rotationZ = 0;
    app.WIN3D.cameraX = 0;
    app.WIN3D.cameraY = 0;
    app.WIN3D.cameraZ = 10;
    app.overallScale = 1;
  }

  // ================= SEL-01: last on a single-category object ===========

  @Test
  void selectSolidsLast_afterThreeBoxes_selectsOnlyTheThird () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Solid x:10 y:0 z:0 px:1 py:1 pz:1 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0 v:1");
    app.runScriptLine("Solid x:20 y:0 z:0 px:1 py:1 pz:1 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0 v:1");
    app.runScriptLine("Solid x:30 y:0 z:0 px:1 py:1 pz:1 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0 v:1");
    assertEquals(3, app.allSolids.DEF.length, "setup check: 3 solids (the Box populates a different category)");

    app.runScriptLine("Select solids last");

    assertEquals(app.ObjectCategory.SOLID, app.currentObjectCategory, "setup check");
    assertArrayEquals(new int[]{2}, app.Select3D.solidSelection, "only the 3rd (most recently created) solid should be selected");
  }

  // ================= SEL-03: last N ordering =============================

  @Test
  void selectGroupsLastN_selectsAllFour_inAscendingCreationOrder () {
    for (int i = 0; i < 4; i++) {
      app.runScriptLine("BeginNewGroup x:" + (i * 20) + " y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
      app.runScriptLine("Box m:1 tes:0 lyr:0 x:" + (i * 20) + " y:0 z:0 dx:4 dy:4 dz:4 r:0");
    }
    assertEquals(4, app.allGroups.num, "setup check");

    app.runScriptLine("Select groups last 4");

    assertArrayEquals(new int[]{0, 1, 2, 3}, app.Select3D.groupSelection, "all 4 groups should be selected, in ascending creation order - exactly what a following order-sensitive op (e.g. Link Current Selection) would need");
  }

  // ================= SEL-04: all / nothing / invert round-trip ===========

  @Test
  void selectAllNothingInvert_roundTripsCorrectlyOnFaces () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // 6 faces
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // 6 more
    assertEquals(12, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Select faces all");
    assertEquals(12, app.Select3D.faceSelection.length, "Select all on FACE category should select every face in the scene");

    app.runScriptLine("Select nothing");
    assertEquals(0, app.Select3D.faceSelection.length, "Select nothing should clear it");

    app.runScriptLine("Select invert");
    assertEquals(12, app.Select3D.faceSelection.length, "inverting an EMPTY selection should re-select everything");

    app.runScriptLine("Select invert");
    assertEquals(0, app.Select3D.faceSelection.length, "inverting a FULL selection should clear it back to empty");
  }

  // ================= SEL-05: category switch keeps/loses the right
  //                   members ==============================================

  @Test
  void groupsToVerticesToGroups_roundTripsToTheSameGroupsSelected () {
    for (int i = 0; i < 3; i++) {
      app.runScriptLine("BeginNewGroup x:" + (i * 20) + " y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
      app.runScriptLine("House1 m:1 tes:0 lyr:0 x:" + (i * 20) + " y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    }
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    app.Select3D.groupSelection = new int[]{0, 2}; // only the 1st and 3rd group, skipping the middle one
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory, "setup check");

    app.runScriptLine("Groups >> Vertices");
    assertEquals(app.ObjectCategory.VERTEX, app.currentObjectCategory, "setup check");
    assertTrue(app.Select3D.vertexSelection.length > 0, "setup check");

    app.runScriptLine("Vertices >> Groups");

    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory, "setup check");
    assertArrayEquals(new int[]{0, 2}, app.Select3D.groupSelection, "round-tripping Groups >> Vertices >> Groups should land back on exactly the same 2 groups originally selected - not all 3, and not a partial/empty set");
  }

  // ================= SEL-06: RectSelect window vs crossing ===============

  @Test
  void rectSelectWindow_excludesAPartlyCoveredBox_crossingIncludesIt () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");  // fully inside the rect below: corners x in [-2,2]
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:6 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // only partly covered: corners x in [4,8]

    // Build a screen-space rect that fully contains box A's extreme
    // corner but only box B's NEAR corner, using the sketch's own real
    // projection math rather than a hand-derived screen/world ratio.
    float[] boxA_extreme = app.WIN3D.calculate_Perspective_Internally(2, 2, 2);
    float[] boxB_near = app.WIN3D.calculate_Perspective_Internally(4, -2, -2);
    float rx1 = -Math.abs(boxA_extreme[0]) - 1, ry1 = -Math.abs(boxA_extreme[1]) - 1;
    float rx2 = Math.abs(boxB_near[0]) + 1, ry2 = Math.abs(boxA_extreme[1]) + 1;

    app.currentObjectCategory = app.ObjectCategory.FACE;

    app.mouseButton = app.LEFT; // window mode
    app.addNewSelectionToPreviousSelection = 0;
    app.Select3D.selectRect(rx1, ry1, rx2, ry2);
    assertArrayEquals(new int[]{0, 1, 2, 3, 4, 5}, app.Select3D.faceSelection, "window mode: box A (fully inside) should be selected, box B (only partly covered) should be entirely excluded - EVERY corner of a face must be inside for it to count");

    app.Select3D.deselect_Faces();
    app.mouseButton = app.RIGHT; // crossing mode
    app.Select3D.selectRect(rx1, ry1, rx2, ry2);
    assertTrue(app.Select3D.faceSelection.length > 6, "crossing mode: box A should still be fully selected, PLUS at least some of box B's faces - ANY corner inside is enough to include that face");
    boolean anyBoxBFaceIncluded = false;
    for (int f : app.Select3D.faceSelection) if (f >= 6) anyBoxBFaceIncluded = true;
    assertTrue(anyBoxBFaceIncluded, "at least one of box B's own faces (6-11) must be included in crossing mode, confirming the partly-covered box is no longer excluded the way it was in window mode");
  }

  // ================= SEL-07: BoxSelect does not select Groups directly ===

  @Test
  void boxSelect_withGroupCategoryActive_selectsNothing_butWorksOnceConvertedToFaces () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    app.Select3D.deselect_Groups();
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory, "setup check");

    app.mouseButton = app.LEFT;
    app.addNewSelectionToPreviousSelection = 0;
    app.Select3D.selectBox(-20, -20, -20, 20, 20, 20); // a huge box that would obviously contain the house

    assertEquals(0, app.Select3D.groupSelection.length, "BoxSelect has no GROUP-category branch at all (select3D.pde's own selectBox() comment: \"mirrors selectRect() ... minus Group\") - with GROUP active it must select nothing, however large the box is");

    app.currentObjectCategory = app.ObjectCategory.FACE;
    app.Select3D.selectBox(-20, -20, -20, 20, 20, 20);
    assertEquals(9, app.Select3D.faceSelection.length, "the SAME BoxSelect call must work normally once the category is switched to FACE - confirming the house's own faces genuinely are within that box, and GROUP really is the one excluded category, not a setup mistake");

    app.runScriptLine("Faces >> Groups");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "converting the BoxSelect'd faces to Groups afterward does recover the house's own group entry - BoxSelect just can't reach it directly");
  }

  // ================= SEL-08: BoxSelect geo:1 =============================

  @Test
  void boxSelectGeo1_selectsTheSameObjectAsTheEquivalentWorldSpaceBox () {
    app.locationLongitude = -79.38;
    app.locationLatitude = 43.65;

    double testLon = -79.379, testLat = 43.651;
    float[] xy = app.funcs.convert_lonlat2XY(app.locationLongitude, app.locationLatitude, testLon, testLat);

    app.runScriptLine("Box m:1 tes:0 lyr:0 x:" + xy[0] + " y:" + xy[1] + " z:0 dx:4 dy:4 dz:4 r:0");
    app.currentObjectCategory = app.ObjectCategory.FACE;

    app.mouseButton = app.LEFT;
    app.addNewSelectionToPreviousSelection = 0;
    app.Select3D.selectBox(xy[0] - 3, xy[1] - 3, -3, xy[0] + 3, xy[1] + 3, 3);
    int[] worldSpaceResult = app.Select3D.faceSelection.clone();
    assertEquals(6, worldSpaceResult.length, "setup check: the box's own 6 faces, selected in plain world-space x/y");

    app.Select3D.deselect_Faces();
    app.runScriptLine(String.format(java.util.Locale.ROOT,
        "BoxSelect x1:%s y1:%s z1:-3 x2:%s y2:%s z2:3 geo:1",
        testLon - 0.00003, testLat - 0.00003, testLon + 0.00003, testLat + 0.00003));

    assertArrayEquals(worldSpaceResult, app.Select3D.faceSelection, "the same physical area described in lon/lat with geo:1 must select exactly the same faces as the plain world x/y box");
  }

  // ================= SEL-09: add/subtract combining =======================

  @Test
  void rectSelectAddThenSubtract_combinesAndRemovesCorrectly () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");   // faces 0-5
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // faces 6-11
    app.currentObjectCategory = app.ObjectCategory.FACE;

    app.mouseButton = app.LEFT;
    app.addNewSelectionToPreviousSelection = 0; // replace
    app.Select3D.selectBox(-3, -3, -3, 3, 3, 3);
    assertArrayEquals(new int[]{0, 1, 2, 3, 4, 5}, app.Select3D.faceSelection, "setup check: replace-mode selects only box A");

    app.addNewSelectionToPreviousSelection = 1; // Shift-add
    app.Select3D.selectBox(17, -3, -3, 23, 3, 3);
    assertArrayEquals(new int[]{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11}, app.Select3D.faceSelection, "Shift-add should keep box A's existing selection AND add box B's faces - not replace it");

    app.addNewSelectionToPreviousSelection = -1; // Ctrl-subtract
    app.Select3D.selectBox(-3, -3, -3, 3, 3, 3);
    assertArrayEquals(new int[]{6, 7, 8, 9, 10, 11}, app.Select3D.faceSelection, "Ctrl-subtract over box A's own area should remove exactly box A's faces from the existing selection, leaving box B's untouched - not a silent replace and not clearing everything");
  }

  // ================= SEL-10: select with nothing in the scene ============

  @Test
  void selectAllAndSelectSolidsLast_onAnEmptyScene_doNotCrash_selectionStaysEmpty () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Delete all");
    assertEquals(0, app.allFaces.nodes.length, "setup check: scene is now empty");

    assertDoesNotThrow(() -> app.runScriptLine("Select all"));
    assertEquals(0, app.Select3D.faceSelection.length, "Select all on an empty FACE category should stay empty, not throw");

    assertDoesNotThrow(() -> app.runScriptLine("Select solids last"));
    assertEquals(0, app.Select3D.solidSelection.length, "Select solids last with zero solids in the scene should stay empty, not throw or crash");
  }
}

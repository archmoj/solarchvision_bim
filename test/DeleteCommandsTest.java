import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Command-level coverage for DELETE (command/docs/core-commands.md's own
// "Selection and editing" section: "Delete all/selection/groups/
// model2ds/model1ds/vertices/faces/solids/sections/cameras") and its
// named (putAction) siblings "Delete Scene Empty Groups"/"Delete
// Selection Isolated Vertices" - the one area the test plan's own
// coverage-map table flagged as having no dedicated command/test/*.svs
// script yet.
//
// Every scenario here was verified against the actual compiled sketch
// first - see GroupSelectionWorkflowTest.java's own header comment on
// why that matters. One correction that came out of doing so here too:
// Model1Ds is NOT populated by Polyline/Arc (those create a separate
// Polylines category - allPolylines, matched by DELETE's own "lines"
// word, not "model1ds"), and Model2Ds is NOT populated by Mesh2-6 (those
// create plain Faces, the same family as Box/House1). The only command
// that actually creates a Model1Ds entry is Tree1 (the parametric
// fractal tree); Model2Ds is Person + Tree2. Confirmed directly:
// running Tree1 then Person then Tree2 then Polyline left
// allModel1Ds.num=1, allModel2Ds.num=2, allPolylines.nodes.length=1.
class DeleteCommandsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-delete-test").toString();
    app.sketchPath(); // see RunScriptTest.java's own comment on why this is needed before any loadImage()/loadStrings()/createInput()

    // "Delete Scene Empty Groups"/"Delete Selection Isolated Vertices"
    // are named (putAction) commands dispatched through app.allActions -
    // a fresh app never populates that itself. "Delete all/selection/
    // ..." itself is a direct DELETE switch-case in runScript.pde and
    // does NOT need this, but building it here too costs nothing and
    // keeps every test in this file able to use either form.
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  private void twoStandaloneBoxes () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:4 dy:4 dz:4 r:0");
  }

  // ================= DEL-01: Delete selection on a single Face ========

  @Test
  void deleteSelection_removesOnlyTheSelectedFace () {
    twoStandaloneBoxes();
    assertEquals(12, app.allFaces.nodes.length, "setup check: 2 boxes x 6 faces");

    app.runScriptLine("Select faces all");
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces last"); // the single most-recently-created face (index 11)
    assertArrayEquals(new int[]{11}, app.Select3D.faceSelection, "setup check");

    app.runScriptLine("Delete selection");

    assertEquals(11, app.allFaces.nodes.length, "exactly one face should be gone");
  }

  // ================= DEL-02: Delete selection on a Group ==============

  @Test
  void deleteSelection_onAGroup_removesEveryMemberFaceAndTheGroupItself () {
    twoStandaloneBoxes();
    app.runScriptLine("Select faces all");
    app.runScriptLine("Group Selection");
    assertEquals(1, app.allGroups.num, "setup check");
    assertEquals(12, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "setup check");

    app.runScriptLine("Delete selection");

    assertEquals(0, app.allGroups.num, "the group record itself should be gone");
    assertEquals(0, app.allFaces.nodes.length, "every member face should be gone too - no orphaned geometry left behind");
  }

  // ================= DEL-03: category-wide delete ======================

  @Test
  void deleteAllModel1Ds_onlyAffectsModel1Ds () {
    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    app.runScriptLine("Person m:0 x:10 y:0 z:0");
    app.runScriptLine("Tree2 m:0 x:20 y:0 z:0 h:4");
    app.runScriptLine("Polyline m:1 tes:4 lyr:0 wgt:0 clz:1 0,0,0 4,0,0 4,4,2 0,4,2");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:30 z:0 dx:4 dy:4 dz:4 r:0");
    assertEquals(1, app.allModel1Ds.num, "setup check: Tree1 only");
    assertEquals(2, app.allModel2Ds.num, "setup check: Person + Tree2");
    assertEquals(1, app.allPolylines.nodes.length, "setup check");
    assertEquals(6, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Delete All Model1Ds");

    assertEquals(0, app.allModel1Ds.num, "the tree should be gone");
    assertEquals(2, app.allModel2Ds.num, "Model2Ds should be completely untouched");
    assertEquals(1, app.allPolylines.nodes.length, "Polylines should be completely untouched");
    assertEquals(6, app.allFaces.nodes.length, "Faces should be completely untouched");
  }

  // ================= DEL-04: Delete All =================================

  @Test
  void deleteAll_clearsEveryCategoryAtOnce () {
    app.runScriptLine("Tree1 m:1 seed:1 degree:3 x:0 y:0 z:0 h:5 r:0.2 tilt:20 twist:30 ratio:0.7 base:0.3 trunk:0.3 leaf:0.3");
    app.runScriptLine("Polyline m:1 tes:4 lyr:0 wgt:0 clz:1 0,0,0 4,0,0 4,4,2 0,4,2");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Select faces all");
    app.runScriptLine("Group Selection");
    assertEquals(1, app.allGroups.num, "setup check");
    assertEquals(1, app.allModel1Ds.num, "setup check");
    assertEquals(1, app.allPolylines.nodes.length, "setup check");

    app.runScriptLine("Delete all");

    assertEquals(0, app.allGroups.num);
    assertEquals(0, app.allFaces.nodes.length);
    assertEquals(0, app.allModel1Ds.num);
    assertEquals(0, app.allPolylines.nodes.length);
  }

  // ================= DEL-07: deleting an empty selection is a no-op ===

  @Test
  void deleteSelection_withNothingSelected_isANoOp () {
    twoStandaloneBoxes();
    app.runScriptLine("Select faces all");
    app.runScriptLine("Select nothing");

    app.runScriptLine("Delete selection");

    assertEquals(12, app.allFaces.nodes.length, "nothing should have been touched");
  }

  // ================= DEL-08: "last" after a delete never dangles =======

  @Test
  void selectLast_afterADelete_pointsAtWhateverIsNowLast_neverTheDeletedObject () {
    twoStandaloneBoxes();
    app.runScriptLine("Select faces all");
    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces last");
    assertArrayEquals(new int[]{11}, app.Select3D.faceSelection, "setup check");

    app.runScriptLine("Delete selection");
    assertEquals(11, app.allFaces.nodes.length, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select faces last");

    assertArrayEquals(new int[]{10}, app.Select3D.faceSelection, "should point at the new last face (index 10), never a dangling reference to the deleted index 11");
  }

  // ================= Delete Scene Empty Groups (GRP-11 / DEL cleanup) ==

  @Test
  void deleteSceneEmptyGroups_removesOnlyGroupsWithNoMembers () {
    twoStandaloneBoxes();
    app.runScriptLine("Select faces all");
    app.runScriptLine("Group Selection");
    assertEquals(1, app.allGroups.num, "setup check: one real, populated group");

    // Create a second, genuinely empty group the same way
    // GroupSelectionWorkflowTest's own
    // groupSelection_withCategorySetButNothingSelected_stillCreatesAnEmptyGroup()
    // confirmed is possible: run Group Selection with the right category
    // active but nothing selected.
    app.runScriptLine("Select faces all");
    app.runScriptLine("Select nothing");
    app.runScriptLine("Group Selection");
    assertEquals(2, app.allGroups.num, "setup check: the 2nd group is real but empty");
    assertEquals(-1, app.allGroups.getStop_Face(1), "setup check: confirms group 1 is the empty one");

    app.runScriptLine("Delete Scene Empty Groups");

    assertEquals(1, app.allGroups.num, "only the empty group should have been removed");
    assertTrue(app.allGroups.getStop_Face(0) >= app.allGroups.getStart_Face(0), "the surviving group should still be the real, populated one");
  }
}

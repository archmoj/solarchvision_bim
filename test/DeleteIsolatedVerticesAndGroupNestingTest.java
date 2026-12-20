import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Closes out the remaining rows of the Delete/Remove matrix (DEL-05,
// DEL-06, DEL-09) and the Group/Ungroup matrix (GRP-06), each verified
// against the actual compiled sketch first.
//
// DEL-05's own setup needed real investigation: a plain "Delete
// selection" on a Face selection ALREADY calls
// Delete3D.isolatedVertices_Selection() as part of the same composite
// call (see delete3D.pde's own header comment, quoted in the earlier
// DeleteCommandsTest.java), so by the time "Delete Selection Isolated
// Vertices" is run afterward there's nothing left to clean up - confirmed
// directly: deleting a whole box's faces via "Delete selection" already
// drops allPoints.getLength() on its own, with the explicit isolated-
// vertex command then finding (and changing) nothing. The command only
// has real, observable work to do after a CATEGORY-WIDE delete ("Delete
// faces"/"Delete lines"), which does NOT pair itself with a matching
// isolated-vertex cleanup (__DELETE__'s own per-category cases in
// extraCommands.pde just call the category's own makeEmpty(0)) - that
// asymmetry is itself worth knowing before writing any other test that
// assumes category-wide deletes behave like "Delete selection".
//
// GRP-06 resolves cleanly once read rather than guessed at: there is no
// group-of-groups nesting feature in this app at all. group_Selection()
// (groups.pde) only ever wraps the CURRENTLY ACTIVE category's own
// selection array - GROUP itself is not even one of the categories its
// own createNewGroup==1 branch checks for (only SOLID/FACE/POLYLINE/
// MODEL2D/MODEL1D are). So "Group Selection" with the Group category
// active is a guaranteed no-op, and "select a Group plus a standalone
// Solid together" can't really combine them either - selecting a
// different category just switches currentObjectCategory, leaving the
// previous category's own selection array populated but inert; Group
// Selection then acts on the active one alone.
class DeleteIsolatedVerticesAndGroupNestingTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-del-isolatedverts-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  // ================= DEL-05: Delete Selection Isolated Vertices ========

  @Test
  void categoryWideFaceDelete_leavesEveryPointOrphaned_thenIsolatedVerticesCleansAllOfIt () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:30 y:0 z:0 dx:8 dy:8 dz:8 r:0");
    assertEquals(16, app.allPoints.getLength(), "setup check: 8 points per box, none shared between them");

    app.runScriptLine("Delete faces"); // category-wide, NOT "Delete selection"
    assertEquals(0, app.allFaces.nodes.length, "setup check");
    assertEquals(16, app.allPoints.getLength(), "unlike \"Delete selection\", a category-wide face delete should NOT auto-prune now-orphaned points");

    app.runScriptLine("Select vertices all");
    assertEquals(16, app.Select3D.vertexSelection.length, "setup check");

    app.runScriptLine("Delete Selection Isolated Vertices");

    assertEquals(0, app.allPoints.getLength(), "every one of the 16 points should now be gone - none of them are referenced by anything");
  }

  @Test
  void isolatedVerticesCommand_removesOnlyTheTrulyOrphanedOnes_vertexStillUsedByAFaceSurvives () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:8 r:0"); // 8 points, all used by its 6 faces
    app.runScriptLine("Polyline m:1 tes:4 lyr:0 wgt:0 clz:1 30,0,0 34,0,0 34,4,2 30,4,2"); // 4 more points, used only by this polyline
    assertEquals(12, app.allPoints.getLength(), "setup check");
    double boxVertXBefore = app.allPoints.getX(0);

    app.runScriptLine("Delete lines"); // category-wide polyline delete - its own points become orphaned, the box's stay in use
    assertEquals(0, app.allPolylines.nodes.length, "setup check");
    assertEquals(12, app.allPoints.getLength(), "setup check: no auto-prune from a category-wide delete, same asymmetry as the Face case above");

    app.runScriptLine("Select vertices all");
    assertEquals(12, app.Select3D.vertexSelection.length, "setup check");

    app.runScriptLine("Delete Selection Isolated Vertices");

    assertEquals(8, app.allPoints.getLength(), "only the polyline's own 4 orphaned points should be gone - the box's 8 still-used points must survive");
    assertEquals(6, app.allFaces.nodes.length, "the box's own faces must be completely unaffected by cleaning up an unrelated polyline's orphaned vertices");
    assertEquals(boxVertXBefore, app.allPoints.getX(0), 1e-9, "and the surviving point's own data must be unchanged, not shifted to a different index incorrectly");
  }

  // ================= DEL-06: delete from the middle of an index range,
  //                   then create again ===================================

  @Test
  void deletingAMiddleGroup_thenCreatingAnother_causesNoIndexCorruption () {
    for (int i = 0; i < 5; i++) {
      app.runScriptLine("BeginNewGroup x:" + (i * 20) + " y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
      app.runScriptLine("Box m:1 tes:0 lyr:0 x:" + (i * 20) + " y:0 z:0 dx:4 dy:4 dz:4 r:0");
    }
    assertEquals(5, app.allGroups.num, "setup check");
    assertArrayEquals(new int[]{12, 17}, app.allGroups.Faces[2], "setup check: the 3rd group, to be deleted");
    assertArrayEquals(new int[]{24, 29}, app.allGroups.Faces[4], "setup check: the 5th (last) group");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    app.Select3D.groupSelection = new int[]{2}; // the 3rd group (index 2), from the middle of the range
    app.runScriptLine("Delete selection");

    assertEquals(4, app.allGroups.num, "setup check: exactly one group gone");
    assertEquals(24, app.allFaces.nodes.length, "setup check: 30 - 6 = 24");
    assertArrayEquals(new int[]{0, 5}, app.allGroups.Faces[0], "the two groups before the deleted one must be completely unaffected");
    assertArrayEquals(new int[]{6, 11}, app.allGroups.Faces[1], "likewise");
    assertArrayEquals(new int[]{12, 17}, app.allGroups.Faces[2], "the group that used to be 4th should now correctly occupy index 2, renumbered down by exactly one");
    assertArrayEquals(new int[]{18, 23}, app.allGroups.Faces[3], "and the former 5th group now at index 3");

    app.runScriptLine("Box m:1 tes:0 lyr:0 x:100 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // a brand-new object after the delete

    assertEquals(4, app.allGroups.num, "the new box should join the still-open last group (index 3), not create a stray 5th group");
    assertEquals(30, app.allFaces.nodes.length, "24 + 6 new faces");
    assertArrayEquals(new int[]{18, 29}, app.allGroups.Faces[3], "the last group's own range should extend to include the new box's 6 faces, with no collision against any of the other 4 groups' now-renumbered indices");
  }

  // ================= DEL-09: category-level delete of a Group's own
  //                   Faces, not via Delete selection ======================

  @Test
  void deleteAllFaces_onAGroupsOwnMembers_leavesAConsistentEmptyGroupRecord () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    assertEquals(1, app.allGroups.num, "setup check");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "setup check");

    app.runScriptLine("Delete All Faces"); // category-level, not Delete selection on the group

    assertEquals(0, app.allFaces.nodes.length, "every face should be gone");
    assertEquals(1, app.allGroups.num, "the Group RECORD itself should still exist (not immediately cleaned up)");
    assertArrayEquals(new int[]{0, -1}, app.allGroups.Faces[0], "it should be left in the same stop<start empty-group convention GroupSelectionWorkflowTest.java's own groupSelection_withCategorySetButNothingSelected_stillCreatesAnEmptyGroup() established - consistent, not a special case");

    // and GRP-11's own cleanup command handles it from here, same as any other empty group
    app.runScriptLine("Delete Scene Empty Groups");
    assertEquals(0, app.allGroups.num, "the now-empty group record should be cleaned up by the dedicated command, same as any other empty group");
  }

  // ================= GRP-06: there is no Group-of-groups nesting =======

  @Test
  void groupSelection_withTheGroupCategoryActive_isAGuaranteedNoOp_noNestingExists () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    app.runScriptLine("BeginNewGroup x:30 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:30 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    assertEquals(2, app.allGroups.num, "setup check: two separate, ordinary groups");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    assertArrayEquals(new int[]{0, 1}, app.Select3D.groupSelection, "setup check");

    app.runScriptLine("Group Selection"); // attempting to nest the two groups into one

    assertEquals(2, app.allGroups.num, "GROUP is not one of group_Selection()'s own groupable categories (only SOLID/FACE/POLYLINE/MODEL2D/MODEL1D are) - this must be a true no-op, not a group-of-groups or any other structure");
  }

  @Test
  void selectingAGroupThenADifferentCategory_switchesAwayRatherThanCombining () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    app.runScriptLine("Solid x:30 y:0 z:0 px:2 py:2 pz:2 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0 v:1");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups all");
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory, "setup check");

    app.runScriptLine("Select solids all"); // selecting a different category

    assertEquals(app.ObjectCategory.SOLID, app.currentObjectCategory, "the active category should switch to Solid");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "the Group selection array is left populated but now inert - there is no \"combined\" multi-category selection");

    app.runScriptLine("Group Selection");

    assertEquals(2, app.allGroups.num, "Group Selection should wrap only the now-active Solid selection into a brand-new 2nd group - the already-selected (but inactive) Group from before is left completely untouched, never merged in");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "the original group's own range must be unaffected");
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Command-level coverage for the "Group"/"Ungroup"/"Attach"/"BeginNewGroup"
// workflow (command/README.md's own "Groups" section, under Other menu
// commands), and for the auto-grouping behavior "Object creation" in
// core-commands.md implies for BeginNewGroup. This sits above the existing
// unit-level GroupsTest.java (which exercises allGroups' own array
// bookkeeping directly) - these tests instead drive the same commands a
// person typing into the command bar would, so they catch a bug in command
// dispatch/category-switching itself, not just in allGroups' internals.
//
// Every scenario here was first verified against the actual compiled
// sketch (not assumed from the docs alone) via a throwaway probe, because
// two assumptions that looked plausible from command/docs/*.md turned out
// to be wrong:
//
//   1. Box/House1/Cylinder/etc. do NOT create a Group of their own. A
//      Group only exists once BeginNewGroup (or "Group Selection") has
//      been run, and every face-creating command run afterward joins
//      whichever Group is currently open - it does not start a new one.
//      (See beginNewGroupedCreate_joinsTheSameOpenGroupAcrossCreates().)
//
//   2. "Select all" alone does NOT select Faces - currentObjectCategory
//      defaults to ObjectCategory.GROUP (globalVariables.pde), not FACE,
//      so "Group Selection" right after a bare "Select all" is a silent
//      no-op: group_Selection() only acts when the *current* category is
//      SOLID/FACE/POLYLINE/MODEL2D/MODEL1D. The category word has to be
//      given explicitly ("Select faces all") for Group Selection to have
//      anything to do. (See groupSelection_withDefaultGroupCategory_isANoOp().)
class GroupSelectionWorkflowTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-groupworkflow-test").toString();
    app.sketchPath(); // see RunScriptTest.java's own comment on why this is needed before any loadImage()/loadStrings()/createInput()

    // "Group Selection"/"Ungroup Selection"/"Attach Selection to Last
    // Group" are named (putAction) commands, dispatched through
    // app.allActions - a fresh app never populates that itself
    // (build_allActions() is normally only ever called from setup()).
    // Same requirement UndoRedoTest.java's own comment documents.
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  private void threeStandaloneBoxes () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:4 dy:4 dz:4 r:0");
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:40 y:0 z:0 dx:4 dy:4 dz:4 r:0");
  }

  // ================= GRP-01: Group Selection ==========================

  @Test
  void groupSelection_wrapsSelectedFacesIntoOneNewGroup () {
    threeStandaloneBoxes();
    assertEquals(18, app.allFaces.nodes.length, "setup check: 3 boxes x 6 faces each");
    assertEquals(0, app.allGroups.num, "setup check: no group exists yet - see GroupProbe's own finding");

    app.runScriptLine("Select faces all"); // explicit category word, not bare "Select all" - see groupSelection_withDefaultGroupCategory_isANoOp()
    assertEquals(18, app.Select3D.faceSelection.length, "setup check");

    app.runScriptLine("Group Selection");

    assertEquals(1, app.allGroups.num, "all 18 faces should land in exactly one new group");
    assertEquals(18, app.allFaces.nodes.length, "group_Selection() clones the selection into the group and deletes the originals - net face count is unchanged");
    assertArrayEquals(new int[]{0, 17}, app.allGroups.Faces[0], "the new group should own the full 0..17 face range");
  }

  @Test
  void groupSelection_withDefaultGroupCategory_isANoOp () {
    // currentObjectCategory defaults to ObjectCategory.GROUP
    // (globalVariables.pde), so a bare "Select all" - with no category
    // word - selects nothing Group Selection can act on, even with
    // plenty of Faces on screen. This is the gotcha a GUI user could
    // easily trip over by assuming "Select all" means "select
    // everything there is to select".
    threeStandaloneBoxes();

    app.runScriptLine("Select all"); // no category word -> stays at the default GROUP category
    app.runScriptLine("Group Selection");

    assertEquals(0, app.allGroups.num, "Group Selection should be a no-op: nothing of the active (GROUP) category was selected");
    assertEquals(18, app.allFaces.nodes.length, "faces should be completely untouched");
  }

  @Test
  void groupSelection_withCategorySetButNothingSelected_stillCreatesAnEmptyGroup () {
    // NOT a no-op, despite first appearances - confirmed by running this
    // exact sequence against the compiled app (an earlier version of
    // this test assumed otherwise and failed). group_Selection()
    // (groups.pde) checks only whether the *category* is one it handles
    // (run_process, based on currentObjectCategory alone) before
    // unconditionally calling beginNewGroup() - the loop that would
    // clone the actual selected faces into it runs afterward and simply
    // has nothing to iterate when the selection is empty. Net effect: a
    // real, empty Group gets added to the scene (allGroups.num goes from
    // 0 to 1) with no faces in it at all - a start>stop "null" range,
    // same convention GroupsTest.java's own
    // getters_fallBackToASafeDefaultWhenTheWholeArrayIsEmpty() documents
    // for an empty group. This is exactly the kind of orphaned-group
    // state GRP-11/DEL-09 (Delete Scene Empty Groups) exists to clean up.
    threeStandaloneBoxes();

    app.runScriptLine("Select faces all");
    app.runScriptLine("Select nothing");
    app.runScriptLine("Group Selection");

    assertEquals(1, app.allGroups.num, "Group Selection creates a group even with nothing selected, as long as the active category matches");
    assertEquals(18, app.allGroups.getStart_Face(0), "the new empty group's own start/stop range - 18 is where the next face would land, after the 3 boxes' own 18 faces (0..17)");
    assertEquals(-1, app.allGroups.getStop_Face(0), "stop < start is this app's own convention for an empty group - see allGroups.Faces[i][1]");
    assertEquals(18, app.allFaces.nodes.length, "no faces should have been cloned - the selection was empty");
  }

  // ================= GRP-02: Ungroup Selection =========================

  @Test
  void ungroupSelection_restoresStandaloneFacesAndRemovesTheGroup () {
    threeStandaloneBoxes();
    app.runScriptLine("Select faces all");
    app.runScriptLine("Group Selection");
    assertEquals(1, app.allGroups.num, "setup check");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "setup check");

    app.runScriptLine("Ungroup Selection");

    assertEquals(0, app.allGroups.num, "the group record itself should be gone");
    assertEquals(18, app.allFaces.nodes.length, "the 18 faces should still exist, just ungrouped");
  }

  // ================= BeginNewGroup's own "currently open group" rule ===

  @Test
  void beginNewGroupedCreate_joinsTheSameOpenGroupAcrossCreates () {
    // Core creation-command finding this file's own header comment
    // describes: BeginNewGroup opens a group, and EVERY subsequent
    // face-creating command joins that SAME group - not one new group
    // per shape - until something else (Ungroup/Delete/a new
    // BeginNewGroup) changes what's open.
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    assertEquals(1, app.allGroups.num, "setup check: BeginNewGroup itself creates the one group");

    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");

    assertEquals(1, app.allGroups.num, "a second House1 after the first should join the SAME group, not start a new one");
    assertEquals(18, app.allFaces.nodes.length, "2 houses x 9 faces each");
    assertArrayEquals(new int[]{0, 17}, app.allGroups.Faces[0], "the one group should own every face from both houses");
  }

  @Test
  void faceCreatingCommand_withoutAnyOpenGroup_staysUngrouped () {
    // The flip side of the same rule, and ADD-02b's own scenario: with
    // no BeginNewGroup ever run, House1/House2/House3 back to back never
    // create a group at all.
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    app.runScriptLine("House2 m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");
    app.runScriptLine("House3 m:1 tes:0 lyr:0 x:40 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0");

    assertEquals(0, app.allGroups.num, "none of these should have created a group");
    assertTrue(app.allFaces.nodes.length > 0, "setup check: faces were created");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    assertEquals(0, app.Select3D.groupSelection.length, "nothing at the Group level exists to select");
  }

  // ================= Undo/Redo across a Group Selection (UR-05) ========

  @Test
  void undoRedo_roundTripsAGroupSelectionCleanly () {
    threeStandaloneBoxes();
    app.seedScene3DHistory();
    int sizeBefore = app.scene3DHistory.size();

    app.runScriptLine("Select faces all");
    app.runScriptLine("Group Selection");
    assertEquals(1, app.allGroups.num, "setup check");
    assertEquals(sizeBefore + 1, app.scene3DHistory.size(), "Group Selection should record exactly one undo step, not one per face/category conversion - see group_Selection()'s own beginScene3DChange()/endScene3DChange() wrap");

    app.undoScene3DChange();
    assertEquals(0, app.allGroups.num, "undo should fully remove the group again");
    assertEquals(18, app.allFaces.nodes.length, "and restore the 18 original (ungrouped) faces");

    app.redoScene3DChange();
    assertEquals(1, app.allGroups.num, "redo should re-create the group");
    assertEquals(18, app.allFaces.nodes.length);
  }
}

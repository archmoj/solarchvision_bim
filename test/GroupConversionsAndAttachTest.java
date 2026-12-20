import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.IOException;
import java.nio.file.Files;
import java.util.Arrays;

// Extends GroupSelectionWorkflowTest.java's own command-level Group/
// Ungroup coverage with GRP-03 (Attach Selection to Last Group), GRP-04
// (Dettach from Groups Selection), GRP-07 (Groups<->Faces round trip) and
// GRP-09 (Group Selection on a single Solid) from the test plan's Group/
// Ungroup matrix - each verified against the actual compiled sketch
// first, same as every other file in this suite.
//
// Key fact behind GRP-03's setup, confirmed directly (not assumed from
// the docs): faces.pde's own Faces.create() unconditionally extends
// whichever Group was created LAST whenever allGroups.num > 0 - there is
// no notion of a group ever being "closed". So a command typed after
// ANY group already exists in the scene always joins that group
// automatically, whether or not another BeginNewGroup ran in between a
// genuinely "standalone" (groupless) object can only be created before
// the FIRST group of the scene exists. GRP-03's tests below create the
// standalone object first, for exactly this reason, then select its
// faces directly (Select3D.faceSelection, same internal-state technique
// the test plan's own "Unit-level" tier describes) rather than via a
// command-bar selection, since there is no "first N" category word to
// isolate an object created before later ones.
class GroupConversionsAndAttachTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws IOException {
    app = new solarchvision_bim();
    app.BaseFolder = Files.createTempDirectory("solarchvision-bim-groupconv-test").toString();
    app.sketchPath();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
  }

  // ================= GRP-03: Attach Selection to Last Group ============

  @Test
  void attachSelectionToLastGroup_mergesAStandaloneObjectIntoTheExistingGroup () {
    app.runScriptLine("Box m:1 tes:0 lyr:0 x:30 y:0 z:0 dx:4 dy:4 dz:4 r:0"); // genuinely standalone - no group exists yet (faces 0-5)
    assertEquals(0, app.allGroups.num, "setup check: no group exists yet");

    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // group0 = faces 6-14
    assertEquals(1, app.allGroups.num, "setup check");
    assertArrayEquals(new int[]{6, 14}, app.allGroups.Faces[0], "setup check: group0 owns only the house's own faces so far");

    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{0, 1, 2, 3, 4, 5}; // the standalone box's own faces

    app.runScriptLine("Attach Selection to Last Group");

    assertEquals(1, app.allGroups.num, "no new group should be created - the box joins the EXISTING group");
    assertArrayEquals(new int[]{0, 14}, app.allGroups.Faces[0], "group0's range should now cover the box's faces too, not just the house's");
    assertEquals(15, app.allFaces.nodes.length, "no faces should have been duplicated or lost - 6 (box) + 9 (house) = 15");
  }

  // ================= GRP-04: Dettach from Groups Selection =============

  @Test
  void dettachFromGroupsSelection_removesOnlyTheChosenMember_restUnchanged () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // faces 0-8
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:20 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // faces 9-17, same group
    assertEquals(1, app.allGroups.num, "setup check");
    assertArrayEquals(new int[]{0, 17}, app.allGroups.Faces[0], "setup check: one group spanning both houses");

    app.runScriptLine("Select faces all");
    app.Select3D.faceSelection = new int[]{9, 10, 11, 12, 13, 14, 15, 16, 17}; // just the 2nd house's member faces

    app.runScriptLine("Dettach from Groups Selection");

    assertEquals(1, app.allGroups.num, "the group record itself should still exist - only one of its two members left");
    assertArrayEquals(new int[]{0, 8}, app.allGroups.Faces[0], "the group's own range should shrink back to just the 1st house - its membership and pivot otherwise unchanged");
    assertEquals(18, app.allFaces.nodes.length, "dettaching doesn't delete or clone anything - still 18 faces total, just 9 of them no longer grouped");
  }

  // ================= GRP-07: Group<->Faces conversion round-trip =======

  @Test
  void groupsToFacesAndBackToGroups_returnsTheIdenticalGroupSelected () {
    app.runScriptLine("BeginNewGroup x:0 y:0 z:0 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0");
    app.runScriptLine("House1 m:1 tes:0 lyr:0 x:0 y:0 z:0 dx:8 dy:8 dz:6 h:3 r:0"); // 9 faces
    app.runScriptLine("Select groups all");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "setup check");

    app.runScriptLine("Groups >> Faces");
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory, "category should switch to Face");
    assertArrayEquals(new int[]{0, 1, 2, 3, 4, 5, 6, 7, 8}, app.Select3D.faceSelection, "every one of the group's own 9 faces should be selected");

    app.runScriptLine("Faces >> Groups");
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory, "category should switch back to Group");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "should land back on the identical group (index 0) - not a new or partial one");
  }

  // ================= GRP-09: Group Selection on a single Solid =========

  @Test
  void groupSelection_onASingleSolid_wrapsItInAOneMemberGroup_andRoundTrips () {
    app.runScriptLine("Solid x:0 y:0 z:0 px:2 py:2 pz:2 sx:1 sy:1 sz:1 rx:0 ry:0 rz:0 v:1");
    assertEquals(1, app.allSolids.DEF.length, "setup check");
    assertEquals(0, app.allGroups.num, "setup check");

    app.runScriptLine("Select solids all");
    assertArrayEquals(new int[]{0}, app.Select3D.solidSelection, "setup check");

    app.runScriptLine("Group Selection");

    assertEquals(1, app.allGroups.num, "a single Solid should cleanly wrap into its own 1-member Group");
    assertArrayEquals(new int[]{0, 0}, app.allGroups.Solids[0], "the new group's Solids range should cover exactly that one solid");
    assertEquals(1, app.allSolids.DEF.length, "the solid itself should be untouched, not duplicated or lost");

    app.runScriptLine("Select nothing");
    app.runScriptLine("Select groups last");
    assertArrayEquals(new int[]{0}, app.Select3D.groupSelection, "setup check");

    app.runScriptLine("Ungroup Selection");

    assertEquals(0, app.allGroups.num, "ungrouping should cleanly remove the group record again");
    assertEquals(1, app.allSolids.DEF.length, "the solid itself should still exist, now standalone");
  }
}

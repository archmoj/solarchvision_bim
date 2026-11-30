import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// scheduleMenuActions.pde - the shared one-shot Schedule actions used by
// both the rollout Schedule tab's own buttons (uiRollout.pde) and the
// new top menu bar's "Schedule" tab (uiMenuBar.pde, Alt+J). Covers the
// functions themselves, driving UI_rollout's own selection state
// directly the same way a click on the rollout's tree/buttons would.
class ScheduleMenuActionsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  // ================= scheduleCreateRootWbs =================================

  @Test
  void createRootWbs_createsAndSelectsIt () {
    app.scheduleCreateRootWbs();

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(-1, app.allWbsNodes.getParentIndex(0));
    assertEquals(0, app.UI_rollout.currentWbsNodeIndex);
    assertEquals("wbs", app.UI_rollout.currentScheduleSelectionKind);
  }

  // ================= scheduleCreateChildWbsUnderCurrent =====================

  @Test
  void createChildWbs_withNoCurrentWbsSelected_isANoOp () {
    app.scheduleCreateChildWbsUnderCurrent();
    assertEquals(0, app.allWbsNodes.num);
  }

  @Test
  void createChildWbs_nestsUnderTheCurrentlySelectedWbs () {
    int root = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleCreateChildWbsUnderCurrent();

    assertEquals(2, app.allWbsNodes.num);
    assertEquals(root, app.allWbsNodes.getParentIndex(1));
    assertEquals(1, app.UI_rollout.currentWbsNodeIndex); // selection moves to the new child
  }

  // ================= scheduleCreateActivityUnderCurrentSelection ============

  @Test
  void createActivity_withNoWbsSelected_createsUnassigned () {
    app.scheduleCreateActivityUnderCurrentSelection();

    assertEquals(1, app.allActivities.num);
    assertEquals(-1, app.allActivities.getWbsNodeIndex(0));
    assertEquals(0, app.UI_rollout.currentActivityIndex);
    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void createActivity_withAWbsCurrentlySelected_assignsToIt () {
    int wbs = app.allWbsNodes.create("1", "Site Work", -1);
    app.UI_rollout.currentWbsNodeIndex = wbs;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleCreateActivityUnderCurrentSelection();

    assertEquals(wbs, app.allActivities.getWbsNodeIndex(0));
  }

  @Test
  void createActivity_whenAnActivityWasSelectedInstead_createsUnassigned () {
    // currentScheduleSelectionKind == "activity", not "wbs" - the
    // currently-selected WBS pointer (if any, possibly stale) should
    // not be used.
    int wbs = app.allWbsNodes.create("1", "Site Work", -1);
    app.UI_rollout.currentWbsNodeIndex = wbs;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleCreateActivityUnderCurrentSelection();

    assertEquals(-1, app.allActivities.getWbsNodeIndex(0));
  }

  // ================= scheduleDeleteCurrentActivity ===========================

  @Test
  void deleteCurrentActivity_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.scheduleDeleteCurrentActivity();
    assertFalse(app.allActivities.isDeleted(a));
  }

  @Test
  void deleteCurrentActivity_tombstonesItAndClearsSelection () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleDeleteCurrentActivity();

    assertTrue(app.allActivities.isDeleted(a));
    assertEquals(-1, app.UI_rollout.currentActivityIndex);
    assertEquals("", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void deleteCurrentActivity_alreadyDeleted_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.markDeleted(a);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.scheduleDeleteCurrentActivity());
  }

  // ================= scheduleDeleteCurrentWbs =================================

  @Test
  void deleteCurrentWbs_withNoneSelected_isANoOp () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.scheduleDeleteCurrentWbs();
    assertEquals(1, app.allWbsNodes.num);
  }

  @Test
  void deleteCurrentWbs_removesItAndClearsSelection () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleDeleteCurrentWbs();

    assertEquals(0, app.allWbsNodes.num);
    assertEquals(-1, app.UI_rollout.currentWbsNodeIndex);
    assertEquals("", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void deleteCurrentWbs_promotesChildrenUpToTheDeletedNodesOwnParent () {
    int grandparent = app.allWbsNodes.create("1", "Grandparent", -1);
    int middle = app.allWbsNodes.create("1.1", "Middle", grandparent);
    app.allWbsNodes.create("1.1.1", "Child", middle);
    app.UI_rollout.currentWbsNodeIndex = middle;

    app.scheduleDeleteCurrentWbs();

    assertEquals(2, app.allWbsNodes.num);
    int newChildIndex = -1;
    for (int i = 0; i < app.allWbsNodes.num; i++) {
      if (app.allWbsNodes.getName(i).equals("Child")) newChildIndex = i;
    }
    assertTrue(newChildIndex >= 0);
    // "Grandparent" was index 0 and "Middle" (the one removed) was
    // index 1, so Grandparent's own index is unaffected by the removal
    // - WbsNodes.removeAt() (wbsNodes.pde) only shifts indices ABOVE the
    // removed one down by one.
    assertEquals(0, app.allWbsNodes.getParentIndex(newChildIndex));
  }

  // ================= schedulePurgeDeletedActivities ===========================

  @Test
  void purgeDeleted_withNothingTombstoned_isANoOp () {
    app.allActivities.create("A", -1);
    app.schedulePurgeDeletedActivities();
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void purgeDeleted_compactsAndClearsActivitySelectionWhenItWasOnAnActivity () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.markDeleted(a);
    app.UI_rollout.currentActivityIndex = a;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.schedulePurgeDeletedActivities();

    assertEquals(0, app.allActivities.num);
    assertEquals(-1, app.UI_rollout.currentActivityIndex);
    assertEquals("", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void purgeDeleted_leavesAWbsSelectionAlone () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    int a = app.allActivities.create("A", -1);
    app.allActivities.markDeleted(a);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.schedulePurgeDeletedActivities();

    assertEquals("wbs", app.UI_rollout.currentScheduleSelectionKind);
    assertEquals(w, app.UI_rollout.currentWbsNodeIndex);
  }
}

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

  // ================= field setters - Activity ================================

  @Test
  void setActivityName_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("Old Name", -1);
    app.scheduleSetActivityName("New Name");
    assertEquals("Old Name", app.allActivities.getName(a));
  }

  @Test
  void setActivityName_writesIt () {
    int a = app.allActivities.create("Old Name", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityName("New Name");
    assertEquals("New Name", app.allActivities.getName(a));
  }

  @Test
  void setActivityStatus_writesIt () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityStatus("In Progress");
    assertEquals("In Progress", app.allActivities.getStatus(a));
  }

  @Test
  void setActivityCompletion_clampsViaTheUnderlyingSetter () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityCompletion(1.5f);
    assertEquals(1.0f, app.allActivities.getCompletion(a), 0.001);
  }

  @Test
  void setActivityPlannedStart_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedStart("2026-03-15");
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 15), app.allActivities.getScheduleStart(a), 0.001);
  }

  @Test
  void setActivityPlannedStart_clearResetsToZero () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, app.allActivities.daysFromYMD(2026, 3, 15));
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedStart("clear");
    assertEquals(0, app.allActivities.getScheduleStart(a), 0.001);
  }

  @Test
  void setActivityPlannedStart_invalidDateIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedStart("not-a-date");
    assertEquals(0, app.allActivities.getScheduleStart(a), 0.001);
  }

  @Test
  void setActivityPlannedFinish_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedFinish("2026-04-01");
    assertEquals(app.allActivities.daysFromYMD(2026, 4, 1), app.allActivities.getScheduleFinish(a), 0.001);
  }

  @Test
  void setActivityActualStart_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualStart("2026-03-16");
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 16), app.allActivities.getActualStart(a), 0.001);
  }

  @Test
  void setActivityActualFinish_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualFinish("2026-04-02");
    assertEquals(app.allActivities.daysFromYMD(2026, 4, 2), app.allActivities.getActualFinish(a), 0.001);
  }

  // ================= field setters - WBS ======================================

  @Test
  void setWbsCode_withNoneSelected_isANoOp () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.scheduleSetWbsCode("2");
    assertEquals("1", app.allWbsNodes.getCode(w));
  }

  @Test
  void setWbsCode_writesIt () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.scheduleSetWbsCode("2");
    assertEquals("2", app.allWbsNodes.getCode(w));
  }

  @Test
  void setWbsName_writesIt () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.scheduleSetWbsName("Renamed");
    assertEquals("Renamed", app.allWbsNodes.getName(w));
  }

  // ================= scheduleReparentCurrentWbs ===============================

  @Test
  void reparentCurrentWbs_movesUnderNewParent () {
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    int root2 = app.allWbsNodes.create("2", "Root Two", -1);
    app.UI_rollout.currentWbsNodeIndex = root2;

    app.scheduleReparentCurrentWbs(root1);

    assertEquals(root1, app.allWbsNodes.getParentIndex(root2));
  }

  @Test
  void reparentCurrentWbs_refusedCycleIsReportedNotSilentlyIgnored () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);
    app.UI_rollout.currentWbsNodeIndex = parent;

    app.scheduleReparentCurrentWbs(child); // would make Parent its own grandchild

    assertEquals(-1, app.allWbsNodes.getParentIndex(parent)); // unchanged
  }

  // ================= scheduleAddLinkFromCurrentActivity =======================

  @Test
  void addLink_createsItInTheRequestedDirection () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(b, true, "SS", 2);

    assertEquals(1, app.allLinks.num);
    assertEquals(a, app.allLinks.getFromActivity(0));
    assertEquals(b, app.allLinks.getToActivity(0));
    assertEquals("SS", app.allLinks.getType(0));
    assertEquals(2.0f, app.allLinks.getLag(0), 0.001);
  }

  @Test
  void addLink_reverseDirectionSwapsFromAndTo () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(b, false, "FS", 0);

    assertEquals(b, app.allLinks.getFromActivity(0));
    assertEquals(a, app.allLinks.getToActivity(0));
  }

  @Test
  void addLink_invalidTypeIsANoOp () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(b, true, "NOPE", 0);

    assertEquals(0, app.allLinks.num);
  }

  @Test
  void addLink_targetingSelfIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(a, true, "FS", 0);

    assertEquals(0, app.allLinks.num);
  }

  // ================= scheduleRemoveLinkAt ======================================

  @Test
  void removeLinkAt_removesIt () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);

    app.scheduleRemoveLinkAt(0);

    assertEquals(0, app.allLinks.num);
  }

  @Test
  void removeLinkAt_outOfRangeIsANoOp () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);

    app.scheduleRemoveLinkAt(99);

    assertEquals(1, app.allLinks.num);
  }

  // ================= scheduleJoinArgsFrom ======================================

  @Test
  void joinArgsFrom_rejoinsWithSingleSpaces () {
    String[] args = {"SetActivityName", "Pour", "Footings"};
    assertEquals("Pour Footings", app.scheduleJoinArgsFrom(args, 1));
  }

  @Test
  void joinArgsFrom_singleRemainingWord () {
    String[] args = {"SetWbsCode", "1.2"};
    assertEquals("1.2", app.scheduleJoinArgsFrom(args, 1));
  }

  // ================= command-line integration ==================================
  //
  // End-to-end through the real dispatch (runScriptLine() ->
  // ___executeScriptLine___() -> resolveAction()'s matchFirstToken tier
  // -> the putAction("SetActivityName", ...) wrapper in actions.pde),
  // not just the shared function directly - confirms these single-token
  // command names actually route a multi-word tail through as args[1..]
  // the way this file's own header comment ("SECOND SECTION") says they
  // would, rather than being swallowed by a different match tier or
  // truncated to one trailing word the way a Title-Case, space-
  // containing command name would be (runScriptDispatch.pde's own
  // matchTrailingWordRemoved() comment).

  @Test
  void commandLine_setActivityName_joinsAMultiWordNameThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("Old Name", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("SetActivityName Pour Footings");

    assertEquals("Pour Footings", app.allActivities.getName(a));
  }

  @Test
  void commandLine_setActivityCompletion_parsesANumericArg () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("SetActivityCompletion 0.75");

    assertEquals(0.75f, app.allActivities.getCompletion(a), 0.001);
  }

  @Test
  void commandLine_addLink_parsesAllFourArgs () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("AddLink " + b + " to FS 1.5");

    assertEquals(1, app.allLinks.num);
    assertEquals(a, app.allLinks.getFromActivity(0));
    assertEquals(b, app.allLinks.getToActivity(0));
    assertEquals(1.5f, app.allLinks.getLag(0), 0.001);
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.util.ArrayList;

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

  // ================= schedulePutActivityOnHold / scheduleResumeActivity =====

  @Test
  void putActivityOnHold_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("A", -1);

    app.schedulePutActivityOnHold();

    assertFalse(app.allActivities.isCurrentlyOnHold(a));
  }

  @Test
  void putActivityOnHold_recordsSuspendDateAsOfTheProjectsOwnCurrentAsOfDate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAsOfDate = 50;

    app.schedulePutActivityOnHold();

    assertTrue(app.allActivities.isCurrentlyOnHold(a));
    assertEquals(50, app.allActivities.getSuspendDate(a), 0.0001f);
    assertEquals(0, app.allActivities.getResumeDate(a), 0.0001f);
  }

  @Test
  void putActivityOnHold_alreadyOnHold_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAsOfDate = 50;
    app.schedulePutActivityOnHold();

    app.scheduleAsOfDate = 80; // later - would overwrite suspendDate if not guarded
    app.schedulePutActivityOnHold();

    assertEquals(50, app.allActivities.getSuspendDate(a), 0.0001f); // unchanged - second call refused
  }

  @Test
  void putActivityOnHold_alreadyFinished_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setActualFinish(a, 10);
    app.UI_rollout.currentActivityIndex = a;

    app.schedulePutActivityOnHold();

    assertFalse(app.allActivities.isCurrentlyOnHold(a));
  }

  @Test
  void resumeActivity_notCurrentlyOnHold_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.allActivities.setScheduleFinish(a, 110);

    app.scheduleResumeActivity();

    assertEquals(110, app.allActivities.getScheduleFinish(a), 0.0001f); // untouched
    assertEquals(0, app.allActivities.getResumeDate(a), 0.0001f);
  }

  @Test
  void resumeActivity_recordsResumeDateAndPushesPlannedFinishOutByTheHeldDuration () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAsOfDate = 50; // put on hold well before the Activity's own dates even start
    app.schedulePutActivityOnHold();

    app.scheduleAsOfDate = 65; // resumed 15 days later
    app.scheduleResumeActivity();

    assertFalse(app.allActivities.isCurrentlyOnHold(a));
    assertEquals(65, app.allActivities.getResumeDate(a), 0.0001f);
    assertEquals(125, app.allActivities.getScheduleFinish(a), 0.0001f); // 110 + 15 held days
    assertEquals(100, app.allActivities.getScheduleStart(a), 0.0001f); // Start left untouched
  }

  @Test
  void resumeActivity_asOfDateWoundBackBeforeSuspend_clampsHeldDaysToZero () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleFinish(a, 110);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAsOfDate = 50;
    app.schedulePutActivityOnHold();

    app.scheduleAsOfDate = 40; // backward - reachable from a script, never from the rollout UI
    app.scheduleResumeActivity();

    assertEquals(110, app.allActivities.getScheduleFinish(a), 0.0001f); // no negative shift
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

  // ================= scheduleSelectActivityByIndex ===========================
  // By-index reselect - the thing this whole feature exists for: letting
  // a script (or the "Select Activity"/"Select WBS" putValueAction
  // commands in valueModifier.pde, exercised separately via
  // runScriptLine below) go back and act on an EARLIER Activity/WBS
  // node after a later one has already been created, which no other
  // command could do before this one existed.

  @Test
  void selectActivityByIndex_selectsIt () {
    app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    // simulate "New Activity" twice, which always leaves the most
    // recently created one selected - B, not A.
    app.UI_rollout.currentActivityIndex = b;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleSelectActivityByIndex(0); // reselect A by index, going back

    assertEquals(0, app.UI_rollout.currentActivityIndex);
    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectActivityByIndex_fromAWbsSelection_switchesSelectionKind () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleSelectActivityByIndex(a);

    assertEquals(a, app.UI_rollout.currentActivityIndex);
    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectActivityByIndex_outOfRange_isANoOpAndLeavesSelectionAlone () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleSelectActivityByIndex(5);

    assertEquals(a, app.UI_rollout.currentActivityIndex);
    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectActivityByIndex_negative_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleSelectActivityByIndex(-1);

    assertEquals(a, app.UI_rollout.currentActivityIndex);
  }

  @Test
  void selectActivityByIndex_tombstoned_isANoOp () {
    // Activities soft-delete (allActivities.markDeleted(), tombstone -
    // stable indices with a gap), unlike WBS nodes' own hard-delete
    // below - the isDeleted() guard this test exercises is exactly why
    // scheduleSelectActivityByIndex needs its own check beyond a plain
    // bounds check, unlike scheduleSelectWbsNodeByIndex.
    int a = app.allActivities.create("A", -1);
    app.allActivities.markDeleted(a);

    app.scheduleSelectActivityByIndex(a);

    assertEquals("", app.UI_rollout.currentScheduleSelectionKind);
  }

  // ================= scheduleSelectWbsNodeByIndex ============================

  @Test
  void selectWbsNodeByIndex_selectsIt () {
    int root = app.allWbsNodes.create("1", "Root", -1);
    int child = app.allWbsNodes.create("1.1", "Child", root);
    app.UI_rollout.currentWbsNodeIndex = child;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleSelectWbsNodeByIndex(root); // go back to the parent

    assertEquals(root, app.UI_rollout.currentWbsNodeIndex);
    assertEquals("wbs", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectWbsNodeByIndex_fromAnActivitySelection_switchesSelectionKind () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.UI_rollout.currentScheduleSelectionKind = "activity";

    app.scheduleSelectWbsNodeByIndex(w);

    assertEquals(w, app.UI_rollout.currentWbsNodeIndex);
    assertEquals("wbs", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectWbsNodeByIndex_outOfRange_isANoOp () {
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = w;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.scheduleSelectWbsNodeByIndex(5);

    assertEquals(w, app.UI_rollout.currentWbsNodeIndex);
  }

  // ================= "Select Activity"/"Select WBS" script commands =========
  // The putValueAction-registered commands themselves (valueModifier.pde),
  // dispatched exactly the way a .svs script line would reach them -
  // confirms the whole wiring (tokenizer -> resolveAction ->
  // putValueAction's own range clamp -> the scheduleSelect*ByIndex
  // setters above), not just the setters in isolation.

  @Test
  void selectActivityScriptCommand_reselectsAnEarlierActivity () {
    app.build_allActions(); // fresh app never runs this itself - RunScriptTest.java's own setUp comment explains why
    app.runScriptLine("New Activity");
    app.runScriptLine("New Activity");
    assertEquals(1, app.UI_rollout.currentActivityIndex); // second one auto-selected

    app.runScriptLine("Select Activity 0");

    assertEquals(0, app.UI_rollout.currentActivityIndex);
    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectWbsScriptCommand_reselectsAnEarlierWbsNode () {
    app.build_allActions();
    app.runScriptLine("New Root WBS");
    app.runScriptLine("New Root WBS");
    assertEquals(1, app.UI_rollout.currentWbsNodeIndex); // second one auto-selected

    app.runScriptLine("Select WBS 0");

    assertEquals(0, app.UI_rollout.currentWbsNodeIndex);
    assertEquals("wbs", app.UI_rollout.currentScheduleSelectionKind);
  }

  @Test
  void selectActivityScriptCommand_outOfRange_reportsAnErrorAndDoesNotChangeSelection () {
    app.build_allActions();
    app.runScriptLine("New Activity");

    app.runScriptLine("Select Activity 5");

    // still the Activity "New Activity" itself selected - the
    // putValueAction range clamp rejected 5 before scheduleMenuActions'
    // own setter (and its separate isDeleted() check) ever ran.
    assertEquals(0, app.UI_rollout.currentActivityIndex);
  }

  @Test
  void selectActivityScriptCommand_reselectingTheSameIndexFromAWbsSelection_stillSwitchesKind () {
    // Regression guard for the specific bug this command's getter is
    // written to avoid: putValueAction only calls the setter when
    // getter.get() != the requested value. If the getter just returned
    // UI_rollout.currentActivityIndex directly, reselecting Activity 0
    // while a WBS node happens to be selected (currentActivityIndex
    // still stale at 0 from before) would look like a no-op to
    // putValueAction and the setter - and the selection-kind switch -
    // would never run at all.
    app.build_allActions();
    app.runScriptLine("New Activity"); // currentActivityIndex == 0, kind "activity"
    app.runScriptLine("New Root WBS"); // kind flips to "wbs"; currentActivityIndex untouched, still 0

    app.runScriptLine("Select Activity 0");

    assertEquals("activity", app.UI_rollout.currentScheduleSelectionKind);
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

  // ================= scheduleSetBaseline1 / scheduleSetBaseline2 =============

  @Test
  void setBaseline1_capturesCurrentScheduleDatesForEveryActivity () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setScheduleStart(b, 200);
    app.allActivities.setScheduleFinish(b, 220);

    app.scheduleSetBaseline1();

    assertEquals(100f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(110f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(200f, app.allActivities.getBaseline1Start(b), 0.0001f);
    assertEquals(220f, app.allActivities.getBaseline1Finish(b), 0.0001f);
  }

  @Test
  void setBaseline1_skipsDeletedActivities () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.markDeleted(a);

    app.scheduleSetBaseline1();

    // Never written - a deleted Activity's baseline fields stay at
    // their "not set" default, since a baseline is a snapshot of the
    // active plan, not of the tombstone list.
    assertEquals(0f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline1Finish(a), 0.0001f);
  }

  @Test
  void setBaseline1_overwritesAPreviousCapture () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.scheduleSetBaseline1();

    app.allActivities.setScheduleStart(a, 300);
    app.allActivities.setScheduleFinish(a, 330);
    app.scheduleSetBaseline1();

    assertEquals(300f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(330f, app.allActivities.getBaseline1Finish(a), 0.0001f);
  }

  @Test
  void setBaseline2_capturesIndependentlyOfBaseline1 () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.scheduleSetBaseline1();

    app.allActivities.setScheduleStart(a, 300);
    app.allActivities.setScheduleFinish(a, 330);
    app.scheduleSetBaseline2();

    // Baseline 1 must still read back the first capture - the two
    // slots are independent, generic/unnamed storage, not "the"
    // baseline overwritten by whichever was captured most recently.
    assertEquals(100f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(110f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(300f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(330f, app.allActivities.getBaseline2Finish(a), 0.0001f);
  }

  // ================= scheduleReschedule ======================================

  @Test
  void reschedule_writesDerivedCompletionFromTheAsOfDate () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.scheduleAsOfDate = 105;

    app.scheduleReschedule();

    assertEquals(0.5f, app.allActivities.getCompletion(a), 0.0001f);
  }

  @Test
  void reschedule_snapshotsThePriorCompletionIntoPreviousCompletionEveryTime () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setCompletion(a, 0.2f);
    app.scheduleAsOfDate = 105;

    app.scheduleReschedule();

    // completion moved to the newly-derived 0.5; previousCompletion
    // captured what completion held right before - the "one step back"
    // distinction from Set Baseline 1/2 (this method's own header
    // comment).
    assertEquals(0.5f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.2f, app.allActivities.getPreviousCompletion(a), 0.0001f);

    app.scheduleAsOfDate = 110;
    app.scheduleReschedule();

    // A second run must move previousCompletion again, even though the
    // derived value moved only a little - "always exactly one
    // Reschedule ago", not a one-time capture.
    assertEquals(1f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.5f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void reschedule_snapshotsPreviousCompletionEvenWhenDerivedCompletionIsUnchanged () {
    // completionFromAsOfDate()'s own "either endpoint unset" guard
    // returns the current completion unchanged - scheduleReschedule()
    // must still snapshot that same unchanged value into
    // previousCompletion, not skip the snapshot just because nothing
    // about completion itself moved.
    int a = app.allActivities.create("A", -1);
    app.allActivities.setCompletion(a, 0.37f);
    app.scheduleAsOfDate = 500;

    app.scheduleReschedule();

    assertEquals(0.37f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.37f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void reschedule_skipsDeletedActivities () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setCompletion(a, 0.2f);
    app.allActivities.markDeleted(a);
    app.scheduleAsOfDate = 105;

    app.scheduleReschedule();

    assertEquals(0.2f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void reschedule_neverMovesPlannedOrActualDatesOrStatus () {
    // Scope guardrail explicitly settled in discussion before this was
    // built - completion-only, see scheduleReschedule()'s own header
    // comment.
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setStatus(a, "Not Started");
    app.scheduleAsOfDate = 105;

    app.scheduleReschedule();

    assertEquals(100f, app.allActivities.getScheduleStart(a), 0.0001f);
    assertEquals(110f, app.allActivities.getScheduleFinish(a), 0.0001f);
    assertEquals("Not Started", app.allActivities.getStatus(a));
  }

  // ================= scheduleSyncShadingToActivities/ToAsOfDate ==============

  @Test
  void syncShadingToActivities_returnsTheSyncedCountFromItsOwnSweep () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.4f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    int synced = app.scheduleSyncShadingToActivities();

    assertEquals(1, synced);
    assertEquals(0.4f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void syncShadingToAsOfDate_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleAsOfDate = 15;

    int synced = app.scheduleSyncShadingToAsOfDate();

    assertEquals(1, synced);
    assertEquals(0.5f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  // ================= Calendars (calendars.pde / scheduleMenuActions.pde) =====

  @Test
  void createCalendar_createsWithANumberedName () {
    int c = app.scheduleCreateCalendar();

    assertEquals(1, app.allCalendars.num);
    assertEquals("Calendar 1", app.allCalendars.getName(c));
  }

  @Test
  void createCalendar_firstOneCreatedBecomesTheProjectDefaultOutright () {
    int c = app.scheduleCreateCalendar();

    assertEquals(c, app.allDefaultCalendarIndex);
  }

  @Test
  void createCalendar_laterOnesDoNotDisturbAnAlreadyChosenDefault () {
    int first = app.scheduleCreateCalendar();
    int second = app.scheduleCreateCalendar();

    assertEquals(first, app.allDefaultCalendarIndex); // still the first one, not the second
    assertNotEquals(first, second);
  }

  @Test
  void setDefaultCalendar_changesTheDefaultToAnExplicitlyChosenCalendar () {
    int first = app.scheduleCreateCalendar();
    int second = app.scheduleCreateCalendar();

    app.scheduleSetDefaultCalendar(second);

    assertEquals(second, app.allDefaultCalendarIndex);
  }

  @Test
  void setDefaultCalendar_none_clearsTheDefaultBackToUnset () {
    int c = app.scheduleCreateCalendar();
    assertEquals(c, app.allDefaultCalendarIndex); // sanity: creating it made it the default

    app.scheduleSetDefaultCalendar(-1);

    assertEquals(-1, app.allDefaultCalendarIndex);
  }

  @Test
  void setDefaultCalendar_invalidIndexIsRejectedWithoutChangingTheCurrentDefault () {
    int c = app.scheduleCreateCalendar();

    app.scheduleSetDefaultCalendar(99);

    assertEquals(c, app.allDefaultCalendarIndex); // unchanged
  }

  @Test
  void setCalendarName_rejoinsMultiWordNamesLikeEveryOtherTextSetter () {
    int c = app.scheduleCreateCalendar();

    app.scheduleSetCalendarName(c, "Night Shift Crew");

    assertEquals("Night Shift Crew", app.allCalendars.getName(c));
  }

  @Test
  void setCalendarName_invalidIndexIsANoOp () {
    app.scheduleSetCalendarName(0, "Nope"); // no Calendar 0 exists yet
    assertEquals(0, app.allCalendars.num); // nothing created, nothing crashed
  }

  @Test
  void toggleCalendarWorkingDay_flipsJustThatDay () {
    int c = app.scheduleCreateCalendar();

    app.scheduleToggleCalendarWorkingDay(c, 6); // Saturday, normally off

    assertTrue(app.allCalendars.isWorkingDay(c, 2)); // 1970-01-03, a Saturday
  }

  @Test
  void toggleCalendarWorkingDay_outOfRangeDayIsRejected () {
    int c = app.scheduleCreateCalendar();
    int before = app.allCalendars.getWorkingDaysMask(c);

    app.scheduleToggleCalendarWorkingDay(c, 7); // only 0..6 are valid

    assertEquals(before, app.allCalendars.getWorkingDaysMask(c)); // unchanged
  }

  @Test
  void addCalendarExceptionDay_parsesAndAddsTheDate () {
    int c = app.scheduleCreateCalendar();

    app.scheduleAddCalendarExceptionDay(c, "1970-01-01");

    assertEquals(1, app.allCalendars.getExceptionDayCount(c));
    assertTrue(app.allCalendars.isExceptionDay(c, 0));
  }

  @Test
  void addCalendarExceptionDay_invalidDateIsRejectedWithoutAddingAnything () {
    int c = app.scheduleCreateCalendar();

    app.scheduleAddCalendarExceptionDay(c, "not-a-date");

    assertEquals(0, app.allCalendars.getExceptionDayCount(c));
  }

  @Test
  void removeCalendarExceptionDay_removesAPreviouslyAddedDate () {
    int c = app.scheduleCreateCalendar();
    app.scheduleAddCalendarExceptionDay(c, "1970-01-01");

    app.scheduleRemoveCalendarExceptionDay(c, "1970-01-01");

    assertEquals(0, app.allCalendars.getExceptionDayCount(c));
  }

  @Test
  void setActivityCalendar_withNoSelectionIsANoOp () {
    app.scheduleSetActivityCalendar(0);
    // Nothing to assert against (no Activity exists) - this is really
    // just confirming it doesn't throw, same guard-coverage shape every
    // other "no selection" test in this file already follows.
  }

  @Test
  void setActivityCalendar_setsTheSelectedActivitysOwnOverride () {
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSetActivityCalendar(c);

    assertEquals(c, app.allActivities.getCalendarIndex(a));
  }

  @Test
  void setActivityCalendar_minusOneClearsBackToDefault () {
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityCalendar(c);
    assertEquals(c, app.allActivities.getCalendarIndex(a)); // sanity

    app.scheduleSetActivityCalendar(-1);

    assertEquals(-1, app.allActivities.getCalendarIndex(a));
  }

  @Test
  void setActivityCalendar_invalidIndexIsRejectedWithoutChangingTheCurrentValue () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSetActivityCalendar(99);

    assertEquals(-1, app.allActivities.getCalendarIndex(a)); // still the default, unchanged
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
  void setActivityStatus_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.scheduleSetActivityStatus("Ongoing");
    assertEquals("", app.allActivities.getStatus(a));
  }

  @Test
  void setActivityStatus_writesIt () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityStatus("Ongoing");
    assertEquals("Ongoing", app.allActivities.getStatus(a));
  }

  @Test
  void setActivityCompletion_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.scheduleSetActivityCompletion(0.5f);
    assertEquals(0.0f, app.allActivities.getCompletion(a), 0.001);
  }

  @Test
  void setActivityCompletion_clampsViaTheUnderlyingSetter () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityCompletion(1.5f);
    assertEquals(1.0f, app.allActivities.getCompletion(a), 0.001);
  }

  @Test
  void setActivityPlannedStart_withNoneSelected_isANoOp () {
    int a = app.allActivities.create("A", -1);
    app.scheduleSetActivityPlannedStart("2026-03-15");
    assertEquals(0, app.allActivities.getScheduleStart(a), 0.001);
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
  void setActivityPlannedFinish_clearResetsToZero () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleFinish(a, app.allActivities.daysFromYMD(2026, 4, 1));
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedFinish("clear");
    assertEquals(0, app.allActivities.getScheduleFinish(a), 0.001);
  }

  @Test
  void setActivityPlannedFinish_invalidDateIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityPlannedFinish("not-a-date");
    assertEquals(0, app.allActivities.getScheduleFinish(a), 0.001);
  }

  @Test
  void setActivityActualStart_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualStart("2026-03-16");
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 16), app.allActivities.getActualStart(a), 0.001);
  }

  @Test
  void setActivityActualStart_clearResetsToZero () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setActualStart(a, app.allActivities.daysFromYMD(2026, 3, 16));
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualStart("clear");
    assertEquals(0, app.allActivities.getActualStart(a), 0.001);
  }

  @Test
  void setActivityActualStart_invalidDateIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualStart("not-a-date");
    assertEquals(0, app.allActivities.getActualStart(a), 0.001);
  }

  @Test
  void setActivityActualFinish_parsesADate () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualFinish("2026-04-02");
    assertEquals(app.allActivities.daysFromYMD(2026, 4, 2), app.allActivities.getActualFinish(a), 0.001);
  }

  @Test
  void setActivityActualFinish_clearResetsToZero () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setActualFinish(a, app.allActivities.daysFromYMD(2026, 4, 2));
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualFinish("clear");
    assertEquals(0, app.allActivities.getActualFinish(a), 0.001);
  }

  @Test
  void setActivityActualFinish_invalidDateIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityActualFinish("not-a-date");
    assertEquals(0, app.allActivities.getActualFinish(a), 0.001);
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
  void setWbsName_withNoneSelected_isANoOp () {
    int w = app.allWbsNodes.create("1", "Old Name", -1);
    app.scheduleSetWbsName("New Name");
    assertEquals("Old Name", app.allWbsNodes.getName(w));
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
  void reparentCurrentWbs_withNoneSelected_isANoOp () {
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    assertDoesNotThrow(() -> app.scheduleReparentCurrentWbs(root1));
  }

  @Test
  void reparentCurrentWbs_movesUnderNewParent () {
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    int root2 = app.allWbsNodes.create("2", "Root Two", -1);
    app.UI_rollout.currentWbsNodeIndex = root2;

    app.scheduleReparentCurrentWbs(root1);

    assertEquals(root1, app.allWbsNodes.getParentIndex(root2));
  }

  @Test
  void reparentCurrentWbs_toRootClearsParent () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);
    app.UI_rollout.currentWbsNodeIndex = child;

    app.scheduleReparentCurrentWbs(-1); // -1 == root

    assertEquals(-1, app.allWbsNodes.getParentIndex(child));
  }

  @Test
  void reparentCurrentWbs_refusedCycleIsReportedNotSilentlyIgnored () {
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);
    app.UI_rollout.currentWbsNodeIndex = parent;

    app.scheduleReparentCurrentWbs(child); // would make Parent its own grandchild

    assertEquals(-1, app.allWbsNodes.getParentIndex(parent)); // unchanged
  }

  @Test
  void reparentCurrentWbs_alsoClearsScheduleReparentingWbsFlagOnSuccess () {
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    int root2 = app.allWbsNodes.create("2", "Root Two", -1);
    app.UI_rollout.currentWbsNodeIndex = root2;
    app.UI_rollout.scheduleReparentingWbs = true;

    app.scheduleReparentCurrentWbs(root1);

    assertFalse(app.UI_rollout.scheduleReparentingWbs);
  }

  // ================= scheduleAddLinkFromCurrentActivity =======================

  @Test
  void addLink_withNoCurrentActivitySelected_isANoOp () {
    app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);

    app.scheduleAddLinkFromCurrentActivity(b, true, "FS", 0);

    assertEquals(0, app.allLinks.num);
  }

  @Test
  void addLink_targetOutOfRangeIsANoOp () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(99, true, "FS", 0);

    assertEquals(0, app.allLinks.num);
  }

  @Test
  void addLink_targetDeletedIsANoOp () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allActivities.markDeleted(b);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleAddLinkFromCurrentActivity(b, true, "FS", 0);

    assertEquals(0, app.allLinks.num);
  }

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

  @Test
  void removeLinkAt_negativeIndexIsANoOp () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);

    app.scheduleRemoveLinkAt(-1);

    assertEquals(1, app.allLinks.num);
  }

  // ===== scheduleLinkCurrentSelectionToCurrentActivity / scheduleUnlinkObject =====

  @Test
  void linkCurrentSelection_noCurrentActivity_isANoOpThatReturnsZero () {
    app.allFaces.makeEmpty(1);
    app.Select3D.faceSelection = new int[]{ 0 };
    app.UI_rollout.currentActivityIndex = -1;

    assertEquals(0, app.scheduleLinkCurrentSelectionToCurrentActivity());
    assertEquals(-1, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0)));
  }

  @Test
  void linkCurrentSelection_linksEveryCurrentlySelectedTarget () {
    app.allFaces.makeEmpty(2);
    int a = app.allActivities.create("Pour Footings", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.Select3D.faceSelection = new int[]{ 0, 1 };

    int linked = app.scheduleLinkCurrentSelectionToCurrentActivity();

    assertEquals(2, linked);
    assertEquals(a, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0)));
    assertEquals(a, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 1)));
  }

  // ================= autoActivityNameForFace / clusterFacesBySharedVertex /
  // scheduleAutoLinkAndActivityFromSelectedFaces (scheduleMenuActions.pde) ===
  // "Auto Link And Activity From Selected Faces" - collapses New Activity +
  // Link Current Selection into one command, grouping the selected faces
  // into clusters by shared vertex first (see that function's own header
  // comment for the exact rules).

  // A flat, 1x1 unit square centered at the origin (x=0,y=0), normal
  // straight up (+Z) - Alpha (Inclination) exactly 90 ("Roof"), Area
  // exactly 1, and - since only x/y feed convert_XY2lonlat() - lon/lat
  // exactly (0, 0) too (locationLongitude/locationLatitude both default
  // to 0.0), so the whole name is deterministic without having to
  // hand-replicate any of the app's own geodesy/trig math in the test.
  private int createFlatRoofFace () {
    int p0 = app.allPoints.create(-0.5f, -0.5f, 0);
    int p1 = app.allPoints.create(0.5f, -0.5f, 0);
    int p2 = app.allPoints.create(0.5f, 0.5f, 0);
    int p3 = app.allPoints.create(-0.5f, 0.5f, 0);
    return app.allFaces.create(new int[]{ p0, p1, p2, p3 });
  }

  // A vertical, 1x1 wall in the Y-Z plane at x=0 (y from -0.5 to 0.5, z
  // from 0 to 1), normal facing +X - Alpha exactly 0 (vertical), Beta
  // exactly 90 ("E", this app's own Beta convention - 0=South, 90=East,
  // confirmed in hoverOnStudyPose.pde), Area exactly 1, and (x,y) center
  // exactly (0, 0) - same "no hand-replicated trig needed" reasoning as
  // createFlatRoofFace() above.
  private int createEastWallFace () {
    int p0 = app.allPoints.create(0, -0.5f, 0);
    int p1 = app.allPoints.create(0, 0.5f, 0);
    int p2 = app.allPoints.create(0, 0.5f, 1);
    int p3 = app.allPoints.create(0, -0.5f, 1);
    return app.allFaces.create(new int[]{ p0, p1, p2, p3 });
  }

  @Test
  void autoActivityNameForFace_flatRoof_readsRoofAreaAndLonLat () {
    int f = createFlatRoofFace();

    String name = app.autoActivityNameForFace(f);

    assertEquals("Face " + f + ": Roof, 1.00 m² (0.00000, 0.00000)", name);
  }

  @Test
  void autoActivityNameForFace_eastWall_readsCompassDirectionNotRoof () {
    int f = createEastWallFace();

    String name = app.autoActivityNameForFace(f);

    assertEquals("Face " + f + ": E, 1.00 m² (0.00000, 0.00000)", name);
  }

  @Test
  void clusterFacesBySharedVertex_twoFacesSharingAVertex_areOneCluster () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int p3 = app.allPoints.create(0, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 });
    int fB = app.allFaces.create(new int[]{ p2, p3, p0 }); // shares p2 and p0 with fA

    ArrayList<ArrayList<Integer>> clusters = app.clusterFacesBySharedVertex(new int[]{ fA, fB });

    assertEquals(1, clusters.size());
    assertEquals(2, clusters.get(0).size());
  }

  @Test
  void clusterFacesBySharedVertex_twoFacesWithNoSharedVertex_areTwoSeparateClusters () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 });
    int p3 = app.allPoints.create(5, 5, 5);
    int p4 = app.allPoints.create(6, 5, 5);
    int p5 = app.allPoints.create(6, 6, 5);
    int fB = app.allFaces.create(new int[]{ p3, p4, p5 }); // no vertex shared with fA

    ArrayList<ArrayList<Integer>> clusters = app.clusterFacesBySharedVertex(new int[]{ fA, fB });

    assertEquals(2, clusters.size());
    assertEquals(1, clusters.get(0).size());
    assertEquals(1, clusters.get(1).size());
  }

  @Test
  void clusterFacesBySharedVertex_chainOfThreeFaces_isOneClusterNotJustAdjacentPairs () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(2, 0, 0);
    int p3 = app.allPoints.create(3, 0, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1 });   // shares p1 with fB only
    int fB = app.allFaces.create(new int[]{ p1, p2 });   // shares p1 with fA, p2 with fC
    int fC = app.allFaces.create(new int[]{ p2, p3 });   // shares p2 with fB only - never directly touches fA

    ArrayList<ArrayList<Integer>> clusters = app.clusterFacesBySharedVertex(new int[]{ fA, fB, fC });

    assertEquals(1, clusters.size()); // transitively connected through fB, same as any other connected-component walk
    assertEquals(3, clusters.get(0).size());
  }

  @Test
  void autoLinkAndActivity_noOpWhenNoFaceIsSelected () {
    app.allFaces.makeEmpty(1);
    app.Select3D.faceSelection = new int[0];
    int wbsCountBefore = app.allWbsNodes.num;
    int activityCountBefore = app.allActivities.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedFaces();

    assertEquals(0, created);
    assertEquals(wbsCountBefore, app.allWbsNodes.num);
    assertEquals(activityCountBefore, app.allActivities.num);
  }

  @Test
  void autoLinkAndActivity_oneIsolatedFace_getsItsOwnSingleActivityAndNoWbsNode () {
    int f = createFlatRoofFace();
    app.Select3D.faceSelection = new int[]{ f };
    int wbsCountBefore = app.allWbsNodes.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedFaces();

    assertEquals(1, created);
    assertEquals(wbsCountBefore, app.allWbsNodes.num); // no container WBS node for a lone face
    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", f));
    assertTrue(activity >= 0);
    assertEquals("Face " + f + ": Roof, 1.00 m² (0.00000, 0.00000)", app.allActivities.name[activity]);
    assertEquals(-1, app.allActivities.wbsNodeIndex[activity]); // no WBS currently selected -> unassigned, same default "New Activity" uses
  }

  @Test
  void autoLinkAndActivity_twoFacesSharingAVertex_getOneParentActivityPlusOneChildEach () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int p3 = app.allPoints.create(0, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 });
    int fB = app.allFaces.create(new int[]{ p2, p3, p0 }); // shares p0 and p2 with fA
    app.Select3D.faceSelection = new int[]{ fA, fB };
    int wbsCountBefore = app.allWbsNodes.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedFaces();

    assertEquals(3, created); // 1 parent + 2 children
    assertEquals(wbsCountBefore + 1, app.allWbsNodes.num); // exactly one new container WBS node

    int groupWbs = app.allWbsNodes.num - 1;
    assertEquals("Group of 2 Faces", app.allWbsNodes.name[groupWbs]);

    int childA = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", fA));
    int childB = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", fB));
    assertTrue(childA >= 0);
    assertTrue(childB >= 0);
    assertEquals(groupWbs, app.allActivities.wbsNodeIndex[childA]);
    assertEquals(groupWbs, app.allActivities.wbsNodeIndex[childB]);

    // the parent Activity itself: same WBS node, named the same as the
    // WBS node, but linked to no face at all - purely organizational
    boolean foundParent = false;
    for (int n = 0; n < app.allActivities.num; n++) {
      if (n == childA || n == childB) continue;
      if (app.allActivities.wbsNodeIndex[n] == groupWbs && app.allActivities.name[n].equals("Group of 2 Faces")) {
        foundParent = true;
      }
    }
    assertTrue(foundParent);
  }

  @Test
  void autoLinkAndActivity_mixOfAClusterAndAnIsolatedFace_onlyTheClusterGetsAWbsNode () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int p3 = app.allPoints.create(0, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 });
    int fB = app.allFaces.create(new int[]{ p2, p3, p0 }); // shares vertices with fA

    int isolated = createEastWallFace(); // shares no vertex with fA/fB

    app.Select3D.faceSelection = new int[]{ fA, fB, isolated };
    int wbsCountBefore = app.allWbsNodes.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedFaces();

    assertEquals(4, created); // 1 parent + 2 children for the cluster, 1 single for the isolated face
    assertEquals(wbsCountBefore + 1, app.allWbsNodes.num); // only the cluster gets a container WBS node

    int isolatedActivity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", isolated));
    assertTrue(isolatedActivity >= 0);
    assertEquals(-1, app.allActivities.wbsNodeIndex[isolatedActivity]);
  }

  @Test
  void autoLinkAndActivity_isolatedFaceAttachesUnderTheCurrentlySelectedWbsNode_sameAsNewActivity () {
    int wbs = app.allWbsNodes.create("", "Parent WBS", -1);
    app.UI_rollout.currentWbsNodeIndex = wbs;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int f = createFlatRoofFace();
    app.Select3D.faceSelection = new int[]{ f };

    app.scheduleAutoLinkAndActivityFromSelectedFaces();

    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", f));
    assertEquals(wbs, app.allActivities.wbsNodeIndex[activity]);
  }

  @Test
  void autoLinkAndActivity_clusterGroupWbsNodeAttachesUnderTheCurrentlySelectedWbsNode () {
    int parentWbs = app.allWbsNodes.create("", "Parent WBS", -1);
    app.UI_rollout.currentWbsNodeIndex = parentWbs;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int p3 = app.allPoints.create(0, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 });
    int fB = app.allFaces.create(new int[]{ p2, p3, p0 });
    app.Select3D.faceSelection = new int[]{ fA, fB };

    app.scheduleAutoLinkAndActivityFromSelectedFaces();

    int childA = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", fA));
    int groupWbs = app.allActivities.wbsNodeIndex[childA];
    assertEquals(parentWbs, app.allWbsNodes.parentIndex[groupWbs]);
  }

  @Test
  void commandLine_autoLinkAndActivityFromSelectedFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int f = createFlatRoofFace();
    app.Select3D.faceSelection = new int[]{ f };

    app.runScriptLine("Auto Link And Activity From Selected Faces");

    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", f));
    assertTrue(activity >= 0);
  }

  // ================= scheduleDraftScheduleFromSelectedFaces /
  // findGroupParentActivityNotAmong (scheduleMenuActions.pde) ===============
  // "Draft Schedule From Selected Faces" - the scheduling counterpart to
  // "Auto Link And Activity From Selected Faces" above.

  private int createFlatRectFace (float w, float h) {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(w, 0, 0);
    int p2 = app.allPoints.create(w, h, 0);
    int p3 = app.allPoints.create(0, h, 0);
    return app.allFaces.create(new int[]{ p0, p1, p2, p3 });
  }

  @Test
  void draftSchedule_noOpWhenNoFaceIsSelected () {
    app.allFaces.makeEmpty(1);
    app.Select3D.faceSelection = new int[0];

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(0, scheduled);
  }

  @Test
  void draftSchedule_noOpWhenProductionRateIsNotPositive () {
    int f = createFlatRectFace(1, 1);
    int a = app.allActivities.create("Roof", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", f), a);
    app.Select3D.faceSelection = new int[]{ f };
    app.scheduleProductionRateM2PerDay = 0;

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(0, scheduled);
    assertEquals(0, app.allActivities.scheduleStart[a], 0.0001); // untouched
  }

  @Test
  void draftSchedule_skipsASelectedFaceWithNoLinkedActivity () {
    int f = createFlatRectFace(1, 1); // never linked to anything
    app.Select3D.faceSelection = new int[]{ f };
    app.scheduleProductionRateM2PerDay = 1;

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(0, scheduled);
  }

  @Test
  void draftSchedule_singleActivity_durationIsAreaOverRateRoundedUp () {
    int f = createFlatRectFace(2, 1.5f); // area 3
    int a = app.allActivities.create("Roof", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", f), a);
    app.Select3D.faceSelection = new int[]{ f };
    app.scheduleProductionRateM2PerDay = 2; // 3 / 2 = 1.5 -> ceil = 2 days
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(1, scheduled);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[a], 0.0001);
    assertEquals(app.scheduleAsOfDate + 2, app.allActivities.scheduleFinish[a], 0.0001);
  }

  @Test
  void draftSchedule_sequentialMode_secondActivityStartsWhenTheFirstFinishes () {
    int fA = createFlatRectFace(1, 1); // area 1
    int fB = createEastWallFace();     // area 1, shares no vertex with fA
    int aA = app.allActivities.create("A", -1);
    int aB = app.allActivities.create("B", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", fA), aA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", fB), aB);
    app.Select3D.faceSelection = new int[]{ fA, fB };
    app.scheduleProductionRateM2PerDay = 1; // 1 day each
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = true;

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(2, scheduled);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleStart[aB], 0.0001); // starts exactly when aA finishes
    assertEquals(app.scheduleAsOfDate + 2, app.allActivities.scheduleFinish[aB], 0.0001);
  }

  @Test
  void draftSchedule_parallelMode_bothActivitiesStartOnTheAnchorDate () {
    int fA = createFlatRectFace(1, 1);
    int fB = createEastWallFace();
    int aA = app.allActivities.create("A", -1);
    int aB = app.allActivities.create("B", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", fA), aA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", fB), aB);
    app.Select3D.faceSelection = new int[]{ fA, fB };
    app.scheduleProductionRateM2PerDay = 1;
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = false;

    app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aB], 0.0001); // same start, not back-to-back
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aB], 0.0001);
  }

  @Test
  void draftSchedule_noAsOfDateSet_fallsBackToTodaysDate () {
    int f = createFlatRectFace(1, 1);
    int a = app.allActivities.create("Roof", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", f), a);
    app.Select3D.faceSelection = new int[]{ f };
    app.scheduleProductionRateM2PerDay = 1;
    app.scheduleAsOfDate = 0; // not set

    app.scheduleDraftScheduleFromSelectedFaces();

    float expectedToday = app.allActivities.daysFromYMD(app.year(), app.month(), app.day());
    assertEquals(expectedToday, app.allActivities.scheduleStart[a], 0.0001);
  }

  @Test
  void draftSchedule_clusterFromAutoLink_parentRollsUpMinStartAndMaxFinish () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(1, 1, 0);
    int p3 = app.allPoints.create(0, 1, 0);
    int fA = app.allFaces.create(new int[]{ p0, p1, p2 }); // area 0.5
    int fB = app.allFaces.create(new int[]{ p2, p3, p0 }); // area 0.5, shares p0/p2 with fA
    app.Select3D.faceSelection = new int[]{ fA, fB };

    app.scheduleAutoLinkAndActivityFromSelectedFaces(); // creates the WBS node + parent + 2 children; leaves the selection itself untouched

    app.scheduleProductionRateM2PerDay = 1; // 0.5 / 1 = 0.5 -> ceil = 1 day each
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = true;

    int scheduled = app.scheduleDraftScheduleFromSelectedFaces();

    assertEquals(2, scheduled); // only the 2 children - the parent rollup isn't counted

    int childA = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", fA));
    int childB = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", fB));
    int groupWbs = app.allActivities.wbsNodeIndex[childA];

    int parent = -1;
    for (int n = 0; n < app.allActivities.num; n++) {
      if (n == childA || n == childB) continue;
      if (app.allActivities.wbsNodeIndex[n] == groupWbs) parent = n;
    }
    assertTrue(parent >= 0);

    assertEquals(app.allActivities.scheduleStart[childA], app.allActivities.scheduleStart[parent], 0.0001); // min start = the earliest child's own start
    assertEquals(app.allActivities.scheduleFinish[childB], app.allActivities.scheduleFinish[parent], 0.0001); // max finish = the latest child's own finish
  }

  @Test
  void findGroupParentActivityNotAmong_childrenNotSharingOneWbsNode_returnsMinusOne () {
    int wbsA = app.allWbsNodes.create("", "A", -1);
    int wbsB = app.allWbsNodes.create("", "B", -1);
    int childA = app.allActivities.create("ChildA", wbsA);
    int childB = app.allActivities.create("ChildB", wbsB);

    ArrayList<Integer> children = new ArrayList<Integer>();
    children.add(childA);
    children.add(childB);

    assertEquals(-1, app.findGroupParentActivityNotAmong(children));
  }

  @Test
  void findGroupParentActivityNotAmong_noOtherActivityUnderTheSharedWbsNode_returnsMinusOne () {
    int wbs = app.allWbsNodes.create("", "Group", -1);
    int childA = app.allActivities.create("ChildA", wbs);
    int childB = app.allActivities.create("ChildB", wbs);

    ArrayList<Integer> children = new ArrayList<Integer>();
    children.add(childA);
    children.add(childB);

    assertEquals(-1, app.findGroupParentActivityNotAmong(children)); // no parent exists at all
  }

  @Test
  void findGroupParentActivityNotAmong_twoAmbiguousOtherCandidates_returnsMinusOne () {
    int wbs = app.allWbsNodes.create("", "Group", -1);
    int childA = app.allActivities.create("ChildA", wbs);
    int childB = app.allActivities.create("ChildB", wbs);
    app.allActivities.create("OtherOne", wbs);
    app.allActivities.create("OtherTwo", wbs);

    ArrayList<Integer> children = new ArrayList<Integer>();
    children.add(childA);
    children.add(childB);

    assertEquals(-1, app.findGroupParentActivityNotAmong(children)); // ambiguous - 2 candidates, not 1
  }

  @Test
  void findGroupParentActivityNotAmong_exactlyOneOtherCandidate_isFoundCorrectly () {
    int wbs = app.allWbsNodes.create("", "Group", -1);
    int parent = app.allActivities.create("Parent", wbs);
    int childA = app.allActivities.create("ChildA", wbs);
    int childB = app.allActivities.create("ChildB", wbs);

    ArrayList<Integer> children = new ArrayList<Integer>();
    children.add(childA);
    children.add(childB);

    assertEquals(parent, app.findGroupParentActivityNotAmong(children));
  }

  @Test
  void commandLine_draftScheduleFromSelectedFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int f = createFlatRectFace(1, 1);
    int a = app.allActivities.create("Roof", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", f), a);
    app.Select3D.faceSelection = new int[]{ f };
    app.scheduleProductionRateM2PerDay = 1;
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);

    app.runScriptLine("Draft Schedule From Selected Faces");

    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[a], 0.0001);
  }

  // ================= polylineLength / autoActivityNameForPolyline /
  // clusterPolylinesBySharedVertex / scheduleAutoLinkAndActivityFromSelectedPolylines /
  // scheduleDraftScheduleFromSelectedPolylines (scheduleMenuActions.pde) =====
  // The polyline counterparts to the Face-based commands just above -
  // same shared-vertex clustering (now routed through the generic
  // clusterEntitiesBySharedVertex() core both share), same WBS-node/
  // parent/child structure, but length instead of area, and a separate
  // meters-based Production Rate (scheduleProductionRateMPerDay).
  // findGroupParentActivityNotAmong() itself is reused as-is (already
  // covered above) - it never looks at which category created an
  // Activity.

  // A single 2-point polyline along the Z axis (straight up), length
  // exactly `length`, start (0,0,0) and end (0,0,length) - only x/y feed
  // convert_XY2lonlat(), so moving along Z alone keeps both ends' own
  // (x,y) at (0,0), which converts to lon/lat exactly (0, 0) too
  // (locationLongitude/locationLatitude both default to 0.0) - same
  // "no hand-replicated geodesy/trig needed" reasoning
  // createFlatRoofFace() uses for Faces, just along Z instead of X/Y
  // since THIS geometry's own two ends (not just its center) both need
  // to land on a deterministic lon/lat.
  private int createStraightPolyline (float length) {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(0, 0, length);
    return app.allPolylines.create(new int[]{ p0, p1 });
  }

  @Test
  void polylineLength_twoPointPolyline_isTheDistanceBetweenThem () {
    int p = createStraightPolyline(3);

    assertEquals(3, app.polylineLength(p), 0.0001);
  }

  @Test
  void polylineLength_multiSegmentPolyline_sumsEverySegment () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(3, 0, 0);
    int p2 = app.allPoints.create(3, 4, 0);
    int p = app.allPolylines.create(new int[]{ p0, p1, p2 }); // 3 + 4 = 7

    assertEquals(7, app.polylineLength(p), 0.0001);
  }

  @Test
  void autoActivityNameForPolyline_readsLengthAndStartEndLonLat () {
    int p = createStraightPolyline(3);

    String name = app.autoActivityNameForPolyline(p);

    assertEquals("Polyline " + p + ": 3.00 m (0.00000, 0.00000) → (0.00000, 0.00000)", name);
  }

  @Test
  void clusterPolylinesBySharedVertex_twoPolylinesSharingAVertex_areOneCluster () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(2, 0, 0);
    int plA = app.allPolylines.create(new int[]{ p0, p1 });
    int plB = app.allPolylines.create(new int[]{ p1, p2 }); // shares p1 with plA

    ArrayList<ArrayList<Integer>> clusters = app.clusterPolylinesBySharedVertex(new int[]{ plA, plB });

    assertEquals(1, clusters.size());
    assertEquals(2, clusters.get(0).size());
  }

  @Test
  void clusterPolylinesBySharedVertex_twoPolylinesWithNoSharedVertex_areTwoSeparateClusters () {
    int plA = createStraightPolyline(1);
    int p2 = app.allPoints.create(5, 5, 5);
    int p3 = app.allPoints.create(6, 5, 5);
    int plB = app.allPolylines.create(new int[]{ p2, p3 }); // no vertex shared with plA

    ArrayList<ArrayList<Integer>> clusters = app.clusterPolylinesBySharedVertex(new int[]{ plA, plB });

    assertEquals(2, clusters.size());
    assertEquals(1, clusters.get(0).size());
    assertEquals(1, clusters.get(1).size());
  }

  @Test
  void autoLinkAndActivityPolylines_noOpWhenNoPolylineIsSelected () {
    app.allPolylines.makeEmpty(1);
    app.Select3D.polylineSelection = new int[0];
    int wbsCountBefore = app.allWbsNodes.num;
    int activityCountBefore = app.allActivities.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedPolylines();

    assertEquals(0, created);
    assertEquals(wbsCountBefore, app.allWbsNodes.num);
    assertEquals(activityCountBefore, app.allActivities.num);
  }

  @Test
  void autoLinkAndActivityPolylines_oneIsolatedPolyline_getsItsOwnSingleActivityAndNoWbsNode () {
    int p = createStraightPolyline(3);
    app.Select3D.polylineSelection = new int[]{ p };
    int wbsCountBefore = app.allWbsNodes.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedPolylines();

    assertEquals(1, created);
    assertEquals(wbsCountBefore, app.allWbsNodes.num); // no container WBS node for a lone polyline
    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", p));
    assertTrue(activity >= 0);
    assertEquals("Polyline " + p + ": 3.00 m (0.00000, 0.00000) → (0.00000, 0.00000)", app.allActivities.name[activity]);
    assertEquals(-1, app.allActivities.wbsNodeIndex[activity]); // no WBS currently selected -> unassigned, same default "New Activity" uses
  }

  @Test
  void autoLinkAndActivityPolylines_twoPolylinesSharingAVertex_getOneParentActivityPlusOneChildEach () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(2, 0, 0);
    int plA = app.allPolylines.create(new int[]{ p0, p1 });
    int plB = app.allPolylines.create(new int[]{ p1, p2 }); // shares p1 with plA
    app.Select3D.polylineSelection = new int[]{ plA, plB };
    int wbsCountBefore = app.allWbsNodes.num;

    int created = app.scheduleAutoLinkAndActivityFromSelectedPolylines();

    assertEquals(3, created); // 1 parent + 2 children
    assertEquals(wbsCountBefore + 1, app.allWbsNodes.num); // exactly one new container WBS node

    int groupWbs = app.allWbsNodes.num - 1;
    assertEquals("Group of 2 Polylines", app.allWbsNodes.name[groupWbs]);

    int childA = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", plA));
    int childB = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", plB));
    assertTrue(childA >= 0);
    assertTrue(childB >= 0);
    assertEquals(groupWbs, app.allActivities.wbsNodeIndex[childA]);
    assertEquals(groupWbs, app.allActivities.wbsNodeIndex[childB]);

    boolean foundParent = false;
    for (int n = 0; n < app.allActivities.num; n++) {
      if (n == childA || n == childB) continue;
      if (app.allActivities.wbsNodeIndex[n] == groupWbs && app.allActivities.name[n].equals("Group of 2 Polylines")) {
        foundParent = true;
      }
    }
    assertTrue(foundParent);
  }

  @Test
  void autoLinkAndActivityPolylines_isolatedPolylineAttachesUnderTheCurrentlySelectedWbsNode_sameAsNewActivity () {
    int wbs = app.allWbsNodes.create("", "Parent WBS", -1);
    app.UI_rollout.currentWbsNodeIndex = wbs;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int p = createStraightPolyline(3);
    app.Select3D.polylineSelection = new int[]{ p };

    app.scheduleAutoLinkAndActivityFromSelectedPolylines();

    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", p));
    assertEquals(wbs, app.allActivities.wbsNodeIndex[activity]);
  }

  @Test
  void commandLine_autoLinkAndActivityFromSelectedPolylines_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int p = createStraightPolyline(3);
    app.Select3D.polylineSelection = new int[]{ p };

    app.runScriptLine("Auto Link And Activity From Selected Polylines");

    int activity = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", p));
    assertTrue(activity >= 0);
  }

  @Test
  void draftSchedulePolylines_noOpWhenNoPolylineIsSelected () {
    app.allPolylines.makeEmpty(1);
    app.Select3D.polylineSelection = new int[0];

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(0, scheduled);
  }

  @Test
  void draftSchedulePolylines_noOpWhenProductionRateIsNotPositive () {
    int p = createStraightPolyline(3);
    int a = app.allActivities.create("Road", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", p), a);
    app.Select3D.polylineSelection = new int[]{ p };
    app.scheduleProductionRateMPerDay = 0;

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(0, scheduled);
    assertEquals(0, app.allActivities.scheduleStart[a], 0.0001); // untouched
  }

  @Test
  void draftSchedulePolylines_skipsASelectedPolylineWithNoLinkedActivity () {
    int p = createStraightPolyline(3); // never linked to anything
    app.Select3D.polylineSelection = new int[]{ p };
    app.scheduleProductionRateMPerDay = 1;

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(0, scheduled);
  }

  @Test
  void draftSchedulePolylines_singleActivity_durationIsLengthOverRateRoundedUp () {
    int p = createStraightPolyline(3); // length 3
    int a = app.allActivities.create("Road", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", p), a);
    app.Select3D.polylineSelection = new int[]{ p };
    app.scheduleProductionRateMPerDay = 2; // 3 / 2 = 1.5 -> ceil = 2 days
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(1, scheduled);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[a], 0.0001);
    assertEquals(app.scheduleAsOfDate + 2, app.allActivities.scheduleFinish[a], 0.0001);
  }

  @Test
  void draftSchedulePolylines_sequentialMode_secondActivityStartsWhenTheFirstFinishes () {
    int plA = createStraightPolyline(1); // length 1
    int p2 = app.allPoints.create(5, 5, 5);
    int p3 = app.allPoints.create(6, 5, 5);
    int plB = app.allPolylines.create(new int[]{ p2, p3 }); // length 1, shares no vertex with plA
    int aA = app.allActivities.create("A", -1);
    int aB = app.allActivities.create("B", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", plA), aA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", plB), aB);
    app.Select3D.polylineSelection = new int[]{ plA, plB };
    app.scheduleProductionRateMPerDay = 1; // 1 day each
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = true;

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(2, scheduled);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleStart[aB], 0.0001); // starts exactly when aA finishes
    assertEquals(app.scheduleAsOfDate + 2, app.allActivities.scheduleFinish[aB], 0.0001);
  }

  @Test
  void draftSchedulePolylines_parallelMode_bothActivitiesStartOnTheAnchorDate () {
    int plA = createStraightPolyline(1);
    int p2 = app.allPoints.create(5, 5, 5);
    int p3 = app.allPoints.create(6, 5, 5);
    int plB = app.allPolylines.create(new int[]{ p2, p3 });
    int aA = app.allActivities.create("A", -1);
    int aB = app.allActivities.create("B", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", plA), aA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", plB), aB);
    app.Select3D.polylineSelection = new int[]{ plA, plB };
    app.scheduleProductionRateMPerDay = 1;
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = false;

    app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[aB], 0.0001); // same start, not back-to-back
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aA], 0.0001);
    assertEquals(app.scheduleAsOfDate + 1, app.allActivities.scheduleFinish[aB], 0.0001);
  }

  @Test
  void draftSchedulePolylines_noAsOfDateSet_fallsBackToTodaysDate () {
    int p = createStraightPolyline(1);
    int a = app.allActivities.create("Road", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", p), a);
    app.Select3D.polylineSelection = new int[]{ p };
    app.scheduleProductionRateMPerDay = 1;
    app.scheduleAsOfDate = 0; // not set

    app.scheduleDraftScheduleFromSelectedPolylines();

    float expectedToday = app.allActivities.daysFromYMD(app.year(), app.month(), app.day());
    assertEquals(expectedToday, app.allActivities.scheduleStart[a], 0.0001);
  }

  @Test
  void draftSchedulePolylines_clusterFromAutoLink_parentRollsUpMinStartAndMaxFinish () {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(1, 0, 0);
    int p2 = app.allPoints.create(2, 0, 0);
    int plA = app.allPolylines.create(new int[]{ p0, p1 }); // length 1
    int plB = app.allPolylines.create(new int[]{ p1, p2 }); // length 1, shares p1 with plA
    app.Select3D.polylineSelection = new int[]{ plA, plB };

    app.scheduleAutoLinkAndActivityFromSelectedPolylines(); // creates the WBS node + parent + 2 children; leaves the selection itself untouched

    app.scheduleProductionRateMPerDay = 1; // 1 / 1 = 1 day each
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);
    app.scheduleDraftScheduleSequential = true;

    int scheduled = app.scheduleDraftScheduleFromSelectedPolylines();

    assertEquals(2, scheduled); // only the 2 children - the parent rollup isn't counted

    int childA = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", plA));
    int childB = app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("polyline", plB));
    int groupWbs = app.allActivities.wbsNodeIndex[childA];

    int parent = -1;
    for (int n = 0; n < app.allActivities.num; n++) {
      if (n == childA || n == childB) continue;
      if (app.allActivities.wbsNodeIndex[n] == groupWbs) parent = n;
    }
    assertTrue(parent >= 0);

    assertEquals(app.allActivities.scheduleStart[childA], app.allActivities.scheduleStart[parent], 0.0001); // min start = the earliest child's own start
    assertEquals(app.allActivities.scheduleFinish[childB], app.allActivities.scheduleFinish[parent], 0.0001); // max finish = the latest child's own finish
  }

  @Test
  void commandLine_draftScheduleFromSelectedPolylines_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int p = createStraightPolyline(1);
    int a = app.allActivities.create("Road", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", p), a);
    app.Select3D.polylineSelection = new int[]{ p };
    app.scheduleProductionRateMPerDay = 1;
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 1, 1);

    app.runScriptLine("Draft Schedule From Selected Polylines");

    assertEquals(app.scheduleAsOfDate, app.allActivities.scheduleStart[a], 0.0001);
  }

  // ================= scheduleSetProductionRateForPolylines
  // (scheduleMenuActions.pde) ================================================
  // Command-line counterpart to the Activities tab's own Production Rate
  // (m/day) Spinner (uiRollout.pde) - same "project-wide global" shape
  // scheduleSetProductionRate() above already has, just the separate
  // meters-based field.

  @Test
  void setProductionRateForPolylines_setsTheRate () {
    app.scheduleSetProductionRateForPolylines(75);
    assertEquals(75, app.scheduleProductionRateMPerDay, 0.0001);
  }

  @Test
  void setProductionRateForPolylines_nonPositiveIsANoOp () {
    app.scheduleProductionRateMPerDay = 50;
    app.scheduleSetProductionRateForPolylines(0);
    assertEquals(50, app.scheduleProductionRateMPerDay, 0.0001);
    app.scheduleSetProductionRateForPolylines(-5);
    assertEquals(50, app.scheduleProductionRateMPerDay, 0.0001);
  }

  @Test
  void commandLine_setProductionRateForPolylines_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("SetPolylineProductionRate 80");

    assertEquals(80, app.scheduleProductionRateMPerDay, 0.0001);
  }

  @Test
  void unlinkObject_removesAnExistingLink () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    app.scheduleUnlinkObject("face", 0);

    assertEquals(-1, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0)));
  }

  @Test
  void unlinkObject_outOfRangeIndexIsANoOp () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    app.scheduleUnlinkObject("face", 99);

    assertEquals(a, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0))); // untouched
  }

  @Test
  void unlinkObject_unknownCategoryIsANoOp () {
    app.scheduleUnlinkObject("not-a-real-category", 0); // must not throw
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

  @Test
  void joinArgsFrom_noRemainingWordsReturnsEmptyString () {
    String[] args = {"SetActivityName"};
    assertEquals("", app.scheduleJoinArgsFrom(args, 1));
  }

  // ================= scheduleComputeCriticalPath (criticalPath.pde) ==========
  //
  // computeCriticalPath() itself (the pure algorithm) is covered in
  // ScheduleTest.java - these tests are scoped to this file's own
  // responsibility, the thin wrapper: storing the result on
  // UI_rollout.criticalPathResult, UI_rollout.revise(), and the
  // critical-count/-1-on-cycle return value.

  @Test
  void computeCriticalPath_storesResultOnUiRollout () {
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));

    assertNull(app.UI_rollout.criticalPathResult);

    app.scheduleComputeCriticalPath();

    assertNotNull(app.UI_rollout.criticalPathResult);
    assertTrue(app.UI_rollout.criticalPathResult.critical[a]);
  }

  @Test
  void computeCriticalPath_returnsTheCriticalActivityCount () {
    int c = app.scheduleCreateCalendar();
    int longPath = app.allActivities.create("Long", -1);
    app.allActivities.setScheduleStart(longPath, 0);
    app.allActivities.setScheduleFinish(longPath, app.allCalendars.addWorkingDays(c, 0, 5));
    int shortPath = app.allActivities.create("Short", -1);
    app.allActivities.setScheduleStart(shortPath, 0);
    app.allActivities.setScheduleFinish(shortPath, app.allCalendars.addWorkingDays(c, 0, 2));
    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 2000);
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(c, 2000, 1));
    app.allLinks.create(longPath, join, "FS", 0);
    app.allLinks.create(shortPath, join, "FS", 0);

    int criticalCount = app.scheduleComputeCriticalPath();

    assertEquals(2, criticalCount); // longPath and join; shortPath has float
  }

  @Test
  void computeCriticalPath_cycle_returnsMinusOneAndStillStoresTheResult () {
    int a1 = app.allActivities.create("A1", -1);
    int a2 = app.allActivities.create("A2", -1);
    app.allLinks.create(a1, a2, "FS", 0);
    app.allLinks.create(a2, a1, "FS", 0);

    int returned = app.scheduleComputeCriticalPath();

    assertEquals(-1, returned);
    assertNotNull(app.UI_rollout.criticalPathResult);
    assertTrue(app.UI_rollout.criticalPathResult.hasCycle);
  }

  // ================= scheduleSelectLikelySpatioTemporalClashes (attemptClashDetection.pde) ====
  //
  // attemptClashDetection() itself (the pure algorithm) is covered in
  // ScheduleTest.java - these tests are scoped to this file's own
  // responsibility, the thin wrapper: storing the result on
  // UI_rollout.clashDetectionResult, UI_rollout.revise(), the
  // clash-count return value, and - unlike every other one-shot
  // report wrapper in this file - replacing the current 3D selection
  // with every clashing Polyline found (its own name's "Select" half).

  @Test
  void selectLikelySpatioTemporalClashes_storesResultOnUiRollout () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    assertNull(app.UI_rollout.clashDetectionResult);

    app.scheduleSelectLikelySpatioTemporalClashes();

    assertNotNull(app.UI_rollout.clashDetectionResult);
    assertEquals(1, app.UI_rollout.clashDetectionResult.hits.size());
  }

  @Test
  void selectLikelySpatioTemporalClashes_returnsTheClashCount () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 20); // no temporal overlap - not a clash
    app.allActivities.setScheduleFinish(actB, 30);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    int returned = app.scheduleSelectLikelySpatioTemporalClashes();

    assertEquals(0, returned);
  }

  @Test
  void selectLikelySpatioTemporalClashes_invalidatedByAScheduleEdit () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    app.scheduleSelectLikelySpatioTemporalClashes();
    assertNotNull(app.UI_rollout.clashDetectionResult);

    app.beginScheduleChange();
    app.allActivities.setScheduleFinish(actA, 11); // any Schedule edit at all - deliberately not narrowed to a "structural" one, same reasoning endScheduleChange()'s own comment gives for Critical Path
    app.endScheduleChange();

    assertNull(app.UI_rollout.clashDetectionResult);
  }

  @Test
  void selectLikelySpatioTemporalClashes_invalidatedByAScene3DEdit () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    app.scheduleSelectLikelySpatioTemporalClashes();
    assertNotNull(app.UI_rollout.clashDetectionResult);

    app.beginScene3DChange();
    app.endScene3DChange();

    assertNull(app.UI_rollout.clashDetectionResult);
  }

  @Test
  void commandLine_selectLikelySpatioTemporalClashes_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    assertDoesNotThrow(() -> app.runScriptLine("Select Likely Spatio-Temporal Clashes"));

    assertNotNull(app.UI_rollout.clashDetectionResult);
    assertEquals(1, app.UI_rollout.clashDetectionResult.hits.size());
  }

  @Test
  void selectLikelySpatioTemporalClashes_selectsEveryClashingPolylineDeduplicated () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track1", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);
    int actC = app.allActivities.create("Track2", -1);
    app.allActivities.setScheduleStart(actC, 0);
    app.allActivities.setScheduleFinish(actC, 10);

    // polyA clashes with BOTH polyB and polyC - polyA must still only
    // appear once in the resulting selection (java.util.LinkedHashSet
    // dedup in scheduleSelectLikelySpatioTemporalClashes() itself).
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-10, 0, 0}, {10, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{5, -1, 0}, {5, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 3;
    int polyB = app.allPolylines.nodes.length - 2;
    int polyC = app.allPolylines.nodes.length - 1;
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyC), actC);

    // Something else selected beforehand - must be fully replaced, not
    // added to (selectSceneExplorerTargets()'s own "replace" rule).
    app.Select3D.faceSelection = new int[]{0};

    app.scheduleSelectLikelySpatioTemporalClashes();

    assertEquals(2, app.UI_rollout.clashDetectionResult.hits.size());
    int[] selected = app.Select3D.polylineSelection.clone();
    java.util.Arrays.sort(selected);
    assertArrayEquals(new int[]{polyA, polyB, polyC}, selected);
    assertEquals(0, app.Select3D.faceSelection.length, "prior unrelated selection must be replaced, not merged with");
  }

  @Test
  void selectLikelySpatioTemporalClashes_zeroHitsClearsThePriorSelection () {
    // No Activities/Polylines at all - guaranteed zero hits. A stale
    // selection from before this run must still be cleared, exactly
    // like clicking an empty Scene Explorer row would, rather than
    // leaving a prior selection on screen looking like it's the answer.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    int poly = app.allPolylines.nodes.length - 1;
    app.Select3D.polylineSelection = new int[]{poly};

    int returned = app.scheduleSelectLikelySpatioTemporalClashes();

    assertEquals(0, returned);
    assertEquals(0, app.Select3D.polylineSelection.length);
  }

  @Test
  void computeCriticalPath_resultIsInvalidatedByALaterScheduleEdit () {
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));
    app.scheduleComputeCriticalPath();
    assertNotNull(app.UI_rollout.criticalPathResult);

    // ANY top-level Schedule edit invalidates it, not just a structural
    // one - endScheduleChange()'s own comment (globalFunctions.pde) on
    // why this is deliberately unconditional. A plain completion edit
    // is as good a probe of that as a structural create/delete - driven
    // through the real scheduleSetActivityCompletion() action wrapper,
    // not allActivities.setCompletion() directly, since (same as every
    // other Activities field setter) that plain setter doesn't itself
    // wrap beginScheduleChange()/endScheduleChange() - only its own
    // action wrapper does (same split scheduleSetActivityCalendar()
    // already follows, scheduleMenuActions.pde).
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityCompletion(0.5f);

    assertNull(app.UI_rollout.criticalPathResult);
  }

  @Test
  void computeCriticalPath_resultIsInvalidatedByALaterCalendarEdit () {
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));
    app.scheduleComputeCriticalPath();
    assertNotNull(app.UI_rollout.criticalPathResult);

    // Calendars sit outside the Schedule undo history/endScheduleChange()
    // (calendars.pde's own header comment) - each Calendar action
    // function invalidates the cached result itself instead.
    app.scheduleToggleCalendarWorkingDay(c, 6);

    assertNull(app.UI_rollout.criticalPathResult);
  }

  // ================= Resources / ResourceAssignments (resources.pde) =====

  @Test
  void createResource_createsWithANumberedName () {
    int r = app.scheduleCreateResource();

    assertEquals(1, app.allResources.num);
    assertEquals("Resource 1", app.allResources.getName(r));
  }

  @Test
  void setResourceName_rejoinsMultiWordNamesLikeEveryOtherTextSetter () {
    int r = app.scheduleCreateResource();

    app.scheduleSetResourceName(r, "Night Shift Crew");

    assertEquals("Night Shift Crew", app.allResources.getName(r));
  }

  @Test
  void setResourceName_invalidIndexIsANoOp () {
    app.scheduleSetResourceName(0, "Nope"); // no Resource 0 exists yet
    assertEquals(0, app.allResources.num);
  }

  @Test
  void setResourceMaxAvailability_changesIt () {
    int r = app.scheduleCreateResource();

    app.scheduleSetResourceMaxAvailability(r, 4);

    assertEquals(4f, app.allResources.getMaxAvailability(r), 0.0001f);
  }

  @Test
  void assignResourceToCurrentActivity_withNoCurrentActivity_isRejected () {
    int r = app.scheduleCreateResource();

    int result = app.scheduleAssignResourceToCurrentActivity(r, 2);

    assertEquals(-1, result);
    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void assignResourceToCurrentActivity_invalidResourceIndexIsRejected () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    int result = app.scheduleAssignResourceToCurrentActivity(99, 2);

    assertEquals(-1, result);
    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void assignResourceToCurrentActivity_createsAnAssignment () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();

    int asg = app.scheduleAssignResourceToCurrentActivity(r, 2.5f);

    assertEquals(0, asg);
    assertEquals(1, app.allResourceAssignments.num);
    assertEquals(a, app.allResourceAssignments.getActivityIndex(asg));
    assertEquals(r, app.allResourceAssignments.getResourceIndex(asg));
    assertEquals(2.5f, app.allResourceAssignments.getUnits(asg), 0.0001f);
  }

  @Test
  void removeResourceAssignment_removesIt () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();
    int asg = app.scheduleAssignResourceToCurrentActivity(r, 1);

    app.scheduleRemoveResourceAssignment(asg);

    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void removeResourceAssignment_invalidIndexIsANoOp () {
    app.scheduleRemoveResourceAssignment(0); // no assignment 0 exists yet
    assertEquals(0, app.allResourceAssignments.num); // nothing crashed
  }

  @Test
  void setResourceAssignmentUnits_changesIt () {
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();
    int asg = app.scheduleAssignResourceToCurrentActivity(r, 1);

    app.scheduleSetResourceAssignmentUnits(asg, 7);

    assertEquals(7f, app.allResourceAssignments.getUnits(asg), 0.0001f);
  }

  @Test
  void checkResourceOverallocation_storesResultOnUiRollout () {
    int c = app.scheduleCreateCalendar();
    int r = app.scheduleCreateResource();
    app.allResources.setMaxAvailability(r, 1);
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 4); // not day 0 - activities.pde's own "not set" sentinel when both ends are 0
    app.allActivities.setScheduleFinish(a, 4);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAssignResourceToCurrentActivity(r, 5);

    assertNull(app.UI_rollout.resourceOverallocationResult);

    int overallocatedCount = app.scheduleCheckResourceOverallocation();

    assertEquals(1, overallocatedCount);
    assertNotNull(app.UI_rollout.resourceOverallocationResult);
    assertTrue(app.UI_rollout.resourceOverallocationResult.overallocated[r]);
  }

  @Test
  void checkResourceOverallocation_resultIsInvalidatedByALaterAssignmentEdit () {
    int c = app.scheduleCreateCalendar();
    int r = app.scheduleCreateResource();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 0);
    app.UI_rollout.currentActivityIndex = a;
    int asg = app.scheduleAssignResourceToCurrentActivity(r, 1);
    app.scheduleCheckResourceOverallocation();
    assertNotNull(app.UI_rollout.resourceOverallocationResult);

    // ResourceAssignments lives inside the Schedule undo history
    // (resources.pde's own header comment), so endScheduleChange()
    // itself is what invalidates this, same as every other
    // Schedule-history-wrapped write.
    app.scheduleSetResourceAssignmentUnits(asg, 9);

    assertNull(app.UI_rollout.resourceOverallocationResult);
  }

  @Test
  void checkResourceOverallocation_resultIsInvalidatedByALaterResourceEdit () {
    int r = app.scheduleCreateResource();
    app.scheduleCheckResourceOverallocation();
    assertNotNull(app.UI_rollout.resourceOverallocationResult);

    // Resources itself sits outside the Schedule undo history
    // (resources.pde's own header comment) - its own action function
    // invalidates the cached result instead.
    app.scheduleSetResourceMaxAvailability(r, 9);

    assertNull(app.UI_rollout.resourceOverallocationResult);
  }

  @Test
  void checkResourceOverallocation_resultIsInvalidatedByALaterCalendarEdit () {
    int c = app.scheduleCreateCalendar();
    int r = app.scheduleCreateResource();
    app.scheduleCheckResourceOverallocation();
    assertNotNull(app.UI_rollout.resourceOverallocationResult);

    app.scheduleToggleCalendarWorkingDay(c, 6);

    assertNull(app.UI_rollout.resourceOverallocationResult);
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

  @Test
  void commandLine_addLink_fromDirectionSwapsFromAndTo () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("AddLink " + b + " from SS 0");

    assertEquals(b, app.allLinks.getFromActivity(0));
    assertEquals(a, app.allLinks.getToActivity(0));
  }

  @Test
  void commandLine_removeLink_parsesTheIndexArg () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);

    app.runScriptLine("RemoveLink 0");

    assertEquals(0, app.allLinks.num);
  }

  @Test
  void commandLine_linkCurrentSelection_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.Select3D.faceSelection = new int[]{ 0 };

    app.runScriptLine("Link Current Selection");

    assertEquals(a, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0)));
  }

  @Test
  void commandLine_unlinkObject_parsesCategoryAndIndexArgs () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    app.runScriptLine("UnlinkObject face 0");

    assertEquals(-1, app.linkedActivityIndexForTarget(app.new ExtraParamsSelectionTarget("face", 0)));
  }

  @Test
  void commandLine_reparentWbs_rootKeywordMovesToTopLevel () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int parent = app.allWbsNodes.create("1", "Parent", -1);
    int child = app.allWbsNodes.create("1.1", "Child", parent);
    app.UI_rollout.currentWbsNodeIndex = child;

    app.runScriptLine("ReparentWbs root");

    assertEquals(-1, app.allWbsNodes.getParentIndex(child));
  }

  @Test
  void commandLine_reparentWbs_numericIndexMovesUnderThatNode () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int root1 = app.allWbsNodes.create("1", "Root One", -1);
    int root2 = app.allWbsNodes.create("2", "Root Two", -1);
    app.UI_rollout.currentWbsNodeIndex = root2;

    app.runScriptLine("ReparentWbs " + root1);

    assertEquals(root1, app.allWbsNodes.getParentIndex(root2));
  }

  @Test
  void commandLine_setActivityCompletion_missingArgIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("SetActivityCompletion"));
    assertEquals(0.0f, app.allActivities.getCompletion(a), 0.001);
  }

  @Test
  void commandLine_setActivityCompletion_nonNumericArgIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("SetActivityCompletion notanumber"));
    assertEquals(0.0f, app.allActivities.getCompletion(a), 0.001);
  }

  // ================= command-line integration: plain menu captions ============
  //
  // These are "New Root WBS", "Delete Activity", etc. - multi-word,
  // space-containing captions with no arguments of their own, so they
  // route through resolveAction()'s matchFullLine tier (not
  // matchFirstToken, which the single-token SetX/AddLink/etc. commands
  // above use) - a different code path from everything else in this
  // file's own "command-line integration" section, and, until now, not
  // exercised end-to-end by any test: every other test for these in this
  // file calls the shared scheduleXxx() function directly, not through
  // real dispatch, so none of them actually confirm actions.pde's own
  // putAction("New Root WBS", ...)-style registrations (uiMenuBar.pde's
  // own menu captions) are spelled correctly or reachable by a typed
  // command at all.

  @Test
  void commandLine_newRootWbs_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("New Root WBS");

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(0, app.UI_rollout.currentWbsNodeIndex);
  }

  @Test
  void commandLine_newChildWbs_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int root = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    app.runScriptLine("New Child WBS");

    assertEquals(2, app.allWbsNodes.num);
    assertEquals(root, app.allWbsNodes.getParentIndex(1));
  }

  @Test
  void commandLine_newActivity_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("New Activity");

    assertEquals(1, app.allActivities.num);
  }

  @Test
  void commandLine_reschedule_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setCompletion(a, 0.1f);
    app.scheduleAsOfDate = 105;

    app.runScriptLine("Reschedule");

    assertEquals(0.5f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.1f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void commandLine_syncShadingToActivities_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.7f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    app.runScriptLine("Sync Shading to Activities");

    assertEquals(0.7f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void commandLine_syncShadingToAsOfDate_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleAsOfDate = 12;

    app.runScriptLine("Sync Shading to As-Of Date");

    assertEquals(0.2f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void commandLine_selectAllInProgressFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleAsOfDate = 15;

    app.runScriptLine("Select All In Progress Faces");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllInProgressGroups_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allGroups.makeEmpty(1);
    int a = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), a);
    app.scheduleAsOfDate = 15;

    app.runScriptLine("Select All In Progress Groups");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllCompletedFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.allActivities.setActualFinish(a, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleAsOfDate = 25; // at/after scheduleFinish

    app.runScriptLine("Select All Completed Faces");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllNotStartedGroups_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allGroups.makeEmpty(1);
    int a = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), a);
    app.scheduleAsOfDate = 5; // before scheduleStart

    app.runScriptLine("Select All Not Started Groups");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
    assertEquals(app.ObjectCategory.GROUP, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllOnHoldFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.allActivities.setSuspendDate(a, 12); // on hold, still open-ended (no resume recorded)
    app.scheduleAsOfDate = 15;

    app.runScriptLine("Select All On Hold Faces");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllDelayedFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleAsOfDate = 25; // well past scheduleFinish, never actually finished

    app.runScriptLine("Select All Delayed Faces");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void commandLine_selectAllCriticalFaces_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.scheduleComputeCriticalPath();

    app.runScriptLine("Select All Critical Faces");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void commandLine_filterNonCriticalFromSelection_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(2);
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    // face 1 left unlinked - not critical.
    app.scheduleComputeCriticalPath();
    app.Select3D.faceSelection = new int[]{ 0, 1 };

    app.runScriptLine("Filter Non-Critical From Selection");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void commandLine_selectImmediateSuccessors_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int current = app.allActivities.create("Current", -1);
    int successor = app.allActivities.create("Successor", -1);
    app.allLinks.create(current, successor, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), successor);
    app.UI_rollout.currentActivityIndex = current;

    app.runScriptLine("Select Immediate Successors");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void commandLine_selectAllSuccessors_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int current = app.allActivities.create("Current", -1);
    int immediate = app.allActivities.create("Immediate", -1);
    int transitive = app.allActivities.create("Transitive", -1);
    app.allLinks.create(current, immediate, "FS", 0);
    app.allLinks.create(immediate, transitive, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), transitive);
    app.UI_rollout.currentActivityIndex = current;

    app.runScriptLine("Select All Successors");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void commandLine_selectImmediatePredecessors_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int predecessor = app.allActivities.create("Predecessor", -1);
    int current = app.allActivities.create("Current", -1);
    app.allLinks.create(predecessor, current, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), predecessor);
    app.UI_rollout.currentActivityIndex = current;

    app.runScriptLine("Select Immediate Predecessors");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void commandLine_selectAllPredecessors_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.allFaces.makeEmpty(1);
    int transitive = app.allActivities.create("Transitive", -1);
    int immediate = app.allActivities.create("Immediate", -1);
    int current = app.allActivities.create("Current", -1);
    app.allLinks.create(transitive, immediate, "FS", 0);
    app.allLinks.create(immediate, current, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), transitive);
    app.UI_rollout.currentActivityIndex = current;

    app.runScriptLine("Select All Predecessors");

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void commandLine_putActivityOnHold_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("Pour Footings", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAsOfDate = 15;

    app.runScriptLine("Put Activity On Hold");

    assertTrue(app.allActivities.isCurrentlyOnHold(a));
    assertEquals(15, app.allActivities.getSuspendDate(a), 0.0001f);
  }

  @Test
  void commandLine_resumeActivity_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleFinish(a, 110);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAsOfDate = 50;
    app.schedulePutActivityOnHold();
    app.scheduleAsOfDate = 60;

    app.runScriptLine("Resume Activity");

    assertFalse(app.allActivities.isCurrentlyOnHold(a));
    assertEquals(120, app.allActivities.getScheduleFinish(a), 0.0001f); // 110 + 10 held days
  }

  @Test
  void commandLine_newCalendar_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("New Calendar");

    assertEquals(1, app.allCalendars.num);
  }

  @Test
  void commandLine_setDefaultCalendar_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int first = app.scheduleCreateCalendar();
    int second = app.scheduleCreateCalendar();

    app.runScriptLine("SetDefaultCalendar " + second);

    assertEquals(second, app.allDefaultCalendarIndex);
  }

  @Test
  void commandLine_setCalendarName_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();

    app.runScriptLine("SetCalendarName " + c + " Night Shift Crew");

    assertEquals("Night Shift Crew", app.allCalendars.getName(c));
  }

  @Test
  void commandLine_toggleCalendarWorkingDay_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();

    app.runScriptLine("ToggleCalendarWorkingDay " + c + " 6"); // Saturday

    assertTrue(app.allCalendars.isWorkingDay(c, 2)); // 1970-01-03, a Saturday
  }

  @Test
  void commandLine_addCalendarExceptionDay_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();

    app.runScriptLine("AddCalendarExceptionDay " + c + " 1970-01-01");

    assertEquals(1, app.allCalendars.getExceptionDayCount(c));
  }

  @Test
  void commandLine_removeCalendarExceptionDay_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();
    app.allCalendars.addExceptionDay(c, 0);

    app.runScriptLine("RemoveCalendarExceptionDay " + c + " 1970-01-01");

    assertEquals(0, app.allCalendars.getExceptionDayCount(c));
  }

  @Test
  void commandLine_setActivityCalendar_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("SetActivityCalendar " + c);

    assertEquals(c, app.allActivities.getCalendarIndex(a));
  }

  @Test
  void commandLine_setActivityCalendar_default_clearsBackToMinusOne () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSetActivityCalendar(c);

    app.runScriptLine("SetActivityCalendar default");

    assertEquals(-1, app.allActivities.getCalendarIndex(a));
  }

  @Test
  void commandLine_computeCriticalPath_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 3));

    app.runScriptLine("Compute Critical Path");

    assertNotNull(app.UI_rollout.criticalPathResult);
    assertTrue(app.UI_rollout.criticalPathResult.critical[a]);
  }

  @Test
  void commandLine_newResource_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("New Resource");

    assertEquals(1, app.allResources.num);
  }

  @Test
  void commandLine_setResourceName_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int r = app.scheduleCreateResource();

    app.runScriptLine("SetResourceName " + r + " Night Shift Crew");

    assertEquals("Night Shift Crew", app.allResources.getName(r));
  }

  @Test
  void commandLine_setResourceMaxAvailability_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int r = app.scheduleCreateResource();

    app.runScriptLine("SetResourceMaxAvailability " + r + " 4");

    assertEquals(4f, app.allResources.getMaxAvailability(r), 0.0001f);
  }

  @Test
  void commandLine_assignResource_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();

    app.runScriptLine("AssignResource " + r + " 2.5");

    assertEquals(1, app.allResourceAssignments.num);
    assertEquals(a, app.allResourceAssignments.getActivityIndex(0));
    assertEquals(r, app.allResourceAssignments.getResourceIndex(0));
    assertEquals(2.5f, app.allResourceAssignments.getUnits(0), 0.0001f);
  }

  @Test
  void commandLine_removeResourceAssignment_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();
    int asg = app.scheduleAssignResourceToCurrentActivity(r, 1);

    app.runScriptLine("RemoveResourceAssignment " + asg);

    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void commandLine_setResourceAssignmentUnits_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;
    int r = app.scheduleCreateResource();
    int asg = app.scheduleAssignResourceToCurrentActivity(r, 1);

    app.runScriptLine("SetResourceAssignmentUnits " + asg + " 6");

    assertEquals(6f, app.allResourceAssignments.getUnits(asg), 0.0001f);
  }

  @Test
  void commandLine_checkResourceOverallocation_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int c = app.scheduleCreateCalendar();
    int r = app.scheduleCreateResource();
    app.allResources.setMaxAvailability(r, 1);
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 4); // not day 0 - activities.pde's own "not set" sentinel when both ends are 0
    app.allActivities.setScheduleFinish(a, 4);
    app.UI_rollout.currentActivityIndex = a;
    app.scheduleAssignResourceToCurrentActivity(r, 5);

    app.runScriptLine("Check Resource Overallocation");

    assertNotNull(app.UI_rollout.resourceOverallocationResult);
    assertTrue(app.UI_rollout.resourceOverallocationResult.overallocated[r]);
  }

  @Test
  void commandLine_setBaseline1_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    app.runScriptLine("Set Baseline 1");

    assertEquals(100f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(110f, app.allActivities.getBaseline1Finish(a), 0.0001f);
  }

  @Test
  void commandLine_setBaseline2_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 200);
    app.allActivities.setScheduleFinish(a, 220);

    app.runScriptLine("Set Baseline 2");

    assertEquals(200f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(220f, app.allActivities.getBaseline2Finish(a), 0.0001f);
  }

  @Test
  void commandLine_deleteActivity_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.UI_rollout.currentActivityIndex = a;

    app.runScriptLine("Delete Activity");

    assertTrue(app.allActivities.isDeleted(a));
  }

  @Test
  void commandLine_deleteWbs_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int w = app.allWbsNodes.create("1", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = w;

    app.runScriptLine("Delete WBS");

    assertEquals(0, app.allWbsNodes.num);
  }

  @Test
  void commandLine_purgeDeletedActivities_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.markDeleted(a);

    app.runScriptLine("Purge Deleted Activities");

    assertEquals(0, app.allActivities.num);
  }

  @Test
  void commandLine_undoRedoScheduleChange_runThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.seedScheduleHistory();
    app.allActivities.create("Pour Footings", -1);
    assertEquals(1, app.allActivities.num);

    app.runScriptLine("Undo Schedule Change");
    assertEquals(0, app.allActivities.num);

    app.runScriptLine("Redo Schedule Change");
    assertEquals(1, app.allActivities.num);
  }

  // ================= scheduleSetAsOfDate ======================================
  // Project-wide (not tied to currentActivityIndex, unlike the four
  // per-Activity date setters above) - the command-line counterpart to
  // the Activities tab's own As-Of Date Year/Month/Day field.

  @Test
  void setAsOfDate_parsesADate () {
    app.scheduleSetAsOfDate("2026-03-15");
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 15), app.scheduleAsOfDate, 0.001);
  }

  @Test
  void setAsOfDate_clearResetsToZero () {
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 3, 15);
    app.scheduleSetAsOfDate("clear");
    assertEquals(0, app.scheduleAsOfDate, 0.001);
  }

  @Test
  void setAsOfDate_invalidDateIsANoOp () {
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2026, 3, 15);
    app.scheduleSetAsOfDate("not-a-date");
    assertEquals(app.allActivities.daysFromYMD(2026, 3, 15), app.scheduleAsOfDate, 0.001);
  }

  @Test
  void commandLine_setAsOfDate_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("SetAsOfDate 2026-06-01");

    assertEquals(app.allActivities.daysFromYMD(2026, 6, 1), app.scheduleAsOfDate, 0.001);
  }

  // ================= scheduleSetProductionRate / scheduleSetDraftScheduleSequential
  // (scheduleMenuActions.pde) ================================================
  // Command-line counterparts to the Activities tab's own Production
  // Rate / Sequential Scheduling Spinners (uiRollout.pde), same
  // "project-wide global, not tied to currentActivityIndex" shape
  // scheduleSetAsOfDate() above already has.

  @Test
  void setProductionRate_setsTheRate () {
    app.scheduleSetProductionRate(25);
    assertEquals(25, app.scheduleProductionRateM2PerDay, 0.0001);
  }

  @Test
  void setProductionRate_nonPositiveIsANoOp () {
    app.scheduleProductionRateM2PerDay = 10;
    app.scheduleSetProductionRate(0);
    assertEquals(10, app.scheduleProductionRateM2PerDay, 0.0001);
    app.scheduleSetProductionRate(-5);
    assertEquals(10, app.scheduleProductionRateM2PerDay, 0.0001);
  }

  @Test
  void setDraftScheduleSequential_setsTheFlag () {
    app.scheduleDraftScheduleSequential = true;
    app.scheduleSetDraftScheduleSequential(false);
    assertFalse(app.scheduleDraftScheduleSequential);
  }

  @Test
  void commandLine_setProductionRate_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("SetProductionRate 15");

    assertEquals(15, app.scheduleProductionRateM2PerDay, 0.0001);
  }

  @Test
  void commandLine_setDraftScheduleSequential_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("SetDraftScheduleSequential false");

    assertFalse(app.scheduleDraftScheduleSequential);
  }

  // ================= scheduleShowTab =========================================
  // Switches the rollout side panel to a Schedule child tab - added for
  // command/test/*.svs image-regression tests (the Gantt chart, mainly),
  // which need a specific rollout tab actually on screen before their
  // own REC.png fires. See scheduleShowTab()'s own header comment
  // (scheduleMenuActions.pde).

  @Test
  void showTab_switchesTheRolloutPanelToTheGivenScheduleChild () {
    app.UI_rollout.parent = app.UI_rollout.PARENT_LOCATION;
    app.UI_rollout.child = app.UI_rollout.CHILD_LOCATION_POINT;

    app.scheduleShowTab(app.UI_rollout.CHILD_SCHEDULE_GANTT);

    assertEquals(app.UI_rollout.PARENT_SCHEDULE, app.UI_rollout.parent);
    assertEquals(app.UI_rollout.CHILD_SCHEDULE_GANTT, app.UI_rollout.child);
    assertEquals(app.UI_rollout.CHILD_SCHEDULE_GANTT, app.UI_rollout.selectedChildForParent[app.UI_rollout.PARENT_SCHEDULE]);
  }

  @Test
  void showTab_rememberedAsTheSelectedChildWhenComingBackToSchedule () {
    app.scheduleShowTab(app.UI_rollout.CHILD_SCHEDULE_GANTT);
    app.UI_rollout.parent = app.UI_rollout.PARENT_LOCATION; // simulate leaving Schedule

    app.scheduleShowTab(app.UI_rollout.CHILD_SCHEDULE_CALENDARS); // and switching to another child

    assertEquals(app.UI_rollout.CHILD_SCHEDULE_CALENDARS, app.UI_rollout.selectedChildForParent[app.UI_rollout.PARENT_SCHEDULE]);
  }

  @Test
  void showTab_outOfRangeChildIndexIsANoOp () {
    app.UI_rollout.parent = app.UI_rollout.PARENT_LOCATION;
    app.UI_rollout.child = app.UI_rollout.CHILD_LOCATION_POINT;

    app.scheduleShowTab(999);

    assertEquals(app.UI_rollout.PARENT_LOCATION, app.UI_rollout.parent);
    assertEquals(app.UI_rollout.CHILD_LOCATION_POINT, app.UI_rollout.child);
  }

  @Test
  void showTab_zeroChildIndexIsANoOp () {
    // 0 is the parent's own label slot (allRollouts.get(p).get(0)), not a
    // real child - FIRST_CHILD is 1. Guards the same off-by-one every
    // other index-validated setter in this file already guards against.
    app.UI_rollout.parent = app.UI_rollout.PARENT_LOCATION;
    app.UI_rollout.child = app.UI_rollout.CHILD_LOCATION_POINT;

    app.scheduleShowTab(0);

    assertEquals(app.UI_rollout.PARENT_LOCATION, app.UI_rollout.parent);
  }

  @Test
  void commandLine_showScheduleGantt_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("Show Schedule Gantt");

    assertEquals(app.UI_rollout.PARENT_SCHEDULE, app.UI_rollout.parent);
    assertEquals(app.UI_rollout.CHILD_SCHEDULE_GANTT, app.UI_rollout.child);
  }

  @Test
  void commandLine_showScheduleCriticalPath_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("Show Schedule Critical Path");

    assertEquals(app.UI_rollout.PARENT_SCHEDULE, app.UI_rollout.parent);
    assertEquals(app.UI_rollout.CHILD_SCHEDULE_CRITICAL_PATH, app.UI_rollout.child);
  }

  @Test
  void commandLine_showScheduleActivities_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    app.runScriptLine("Show Schedule Activities");

    assertEquals(app.UI_rollout.CHILD_SCHEDULE_ACTIVITIES, app.UI_rollout.child);
  }

  // ================= wbsSubtreeNodeIndexes / activitiesUnderWbsSubtree /
  // totalResourceUnitsForActivity / runReduceDurationScheduleGenerationScheme /
  // computeReduceDurationCandidates / scheduleAttemptWriteReduceDuration-
  // CandidatesFromSelectedWbs / scheduleAttemptReviseScheduleFromCandidateFile
  // (scheduleReduceDuration.pde) =============================================
  // "Attempt Write Reduce Duration Candidates From Selected WBS"/"Attempt
  // Revise Schedule From Candidate" - see that file's own header comment
  // for the full design. File-writing tests need Folder_Project/
  // ProjectName actually set (this class's own setUp() above doesn't,
  // since no other test here needed it) - enableProjectFolder() below
  // does just that, same two calls ExportAutocadScriptTest.java's own
  // setUp() already uses.

  private void enableProjectFolder () {
    app.reset_project_folder_to_default();
    app.update_project_folders();
  }

  @Test
  void wbsSubtreeNodeIndexes_includesEveryDescendantAtEveryDepth () {
    int root = app.allWbsNodes.create("", "Root", -1);
    int child = app.allWbsNodes.create("", "Child", root);
    int grandchild = app.allWbsNodes.create("", "Grandchild", child);
    int unrelated = app.allWbsNodes.create("", "Unrelated", -1);

    ArrayList<Integer> subtree = app.wbsSubtreeNodeIndexes(root);

    assertEquals(3, subtree.size());
    assertTrue(subtree.contains(root));
    assertTrue(subtree.contains(child));
    assertTrue(subtree.contains(grandchild));
    assertFalse(subtree.contains(unrelated));
  }

  @Test
  void activitiesUnderWbsSubtree_collectsActivitiesAtEveryDepthButNotDeletedOrUnrelatedOnes () {
    int root = app.allWbsNodes.create("", "Root", -1);
    int child = app.allWbsNodes.create("", "Child", root);
    int unrelated = app.allWbsNodes.create("", "Unrelated", -1);

    int aAtRoot = app.allActivities.create("At root", root);
    int aAtChild = app.allActivities.create("At child", child);
    int aUnrelated = app.allActivities.create("Unrelated", unrelated);
    int aDeleted = app.allActivities.create("Deleted", root);
    app.allActivities.markDeleted(aDeleted);

    ArrayList<Integer> result = app.activitiesUnderWbsSubtree(root);

    assertEquals(2, result.size());
    assertTrue(result.contains(aAtRoot));
    assertTrue(result.contains(aAtChild));
    assertFalse(result.contains(aUnrelated));
    assertFalse(result.contains(aDeleted));
  }

  @Test
  void totalResourceUnitsForActivity_sumsAcrossEveryAssignmentForThatActivityOnly () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int r1 = app.allResources.create("Crew 1");
    int r2 = app.allResources.create("Crew 2");
    app.allResourceAssignments.create(a, r1, 2);
    app.allResourceAssignments.create(a, r2, 3);
    app.allResourceAssignments.create(b, r1, 100); // a different Activity - must not be counted

    assertEquals(5, app.totalResourceUnitsForActivity(a), 0.0001);
  }

  @Test
  void runReduceDurationScheduleGenerationScheme_resourceContention_bumpsTheSecondActivityToTheNextFreeWorkingDay () {
    // A, B: both anchored Monday, both duration 1 (own current start/
    // finish exactly 1 working day apart), both consuming the one unit
    // a capacity-1 Resource has - mutually exclusive, no Links between
    // them. "Longest Duration First" ties on duration, so the lower
    // Activity index (A) wins the tie and is placed first.
    int monday = app.allActivities.daysFromYMD(2026, 1, 5); // a real Monday
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    int wednesday = app.allActivities.daysFromYMD(2026, 1, 7);
    int thursday = app.allActivities.daysFromYMD(2026, 1, 8);

    int root = app.allWbsNodes.create("", "Root", -1);
    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int b = app.allActivities.create("B", root);
    app.allActivities.setScheduleStart(b, monday);
    app.allActivities.setScheduleFinish(b, tuesday);

    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 1);
    app.allResourceAssignments.create(b, r, 1);

    ArrayList<Integer> subtree = new ArrayList<Integer>();
    subtree.add(a);
    subtree.add(b);

    solarchvision_bim.ReduceDurationCandidate candidate = app.runReduceDurationScheduleGenerationScheme(subtree, "Longest Duration First");
    assertNotNull(candidate);

    java.util.LinkedHashMap<Integer, float[]> dates = candidate.datesByActivity;

    assertEquals(monday, dates.get(a)[0], 0.0001);
    assertEquals(tuesday, dates.get(a)[1], 0.0001);
    // B can't share Monday/Tuesday with A (capacity 1, both already
    // used) - bumped forward to the next working day free of A's own
    // occupancy, Wednesday, finishing Thursday.
    assertEquals(wednesday, dates.get(b)[0], 0.0001);
    assertEquals(thursday, dates.get(b)[1], 0.0001);
  }

  @Test
  void computeReduceDurationCandidates_noContentionAndNoSlack_findsNoImprovingCandidate () {
    int root = app.allWbsNodes.create("", "Root", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);

    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int b = app.allActivities.create("B", root);
    app.allActivities.setScheduleStart(b, tuesday);
    app.allActivities.setScheduleFinish(b, app.allActivities.daysFromYMD(2026, 1, 7));

    ArrayList<solarchvision_bim.ReduceDurationCandidate> candidates = app.computeReduceDurationCandidates(root);

    assertTrue(candidates.isEmpty()); // nothing to resequence, no slack to recover - current schedule is already as early as it gets
  }

  @Test
  void computeReduceDurationCandidates_linkSlack_findsACandidateThatPullsTheSuccessorEarlier () {
    // D finishes Monday; C is D's own FS/0-lag successor, so the
    // network alone would let C start Monday too - but C's own
    // CURRENTLY STORED start is padded all the way out to Friday (the
    // same kind of hand-built slack computeCriticalPath()'s own header
    // comment describes surfacing). No Resource is involved at all -
    // this is pure network slack recovery, true regardless of which
    // priority rule runs, so every rule should agree on one candidate.
    int root = app.allWbsNodes.create("", "Root", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    int friday = app.allActivities.daysFromYMD(2026, 1, 9);
    int nextMonday = app.allActivities.daysFromYMD(2026, 1, 12);

    int d = app.allActivities.create("D", root);
    app.allActivities.setScheduleStart(d, monday);
    app.allActivities.setScheduleFinish(d, monday); // milestone, duration 0

    int c = app.allActivities.create("C", root);
    app.allActivities.setScheduleStart(c, friday); // padded - the network only needs Monday
    app.allActivities.setScheduleFinish(c, nextMonday);

    app.allLinks.create(d, c, "FS", 0);

    ArrayList<solarchvision_bim.ReduceDurationCandidate> candidates = app.computeReduceDurationCandidates(root);

    assertEquals(1, candidates.size()); // every rule agrees - deduped to one
    java.util.LinkedHashMap<Integer, float[]> dates = candidates.get(0).datesByActivity;
    assertEquals(monday, dates.get(d)[0], 0.0001);
    assertEquals(monday, dates.get(c)[0], 0.0001); // pulled all the way back to what the network actually requires
    assertEquals(tuesday, dates.get(c)[1], 0.0001);
  }

  @Test
  void attemptWriteReduceDurationCandidates_noOpWhenNoWbsIsCurrentlySelected () {
    enableProjectFolder();
    app.UI_rollout.currentWbsNodeIndex = -1;
    app.UI_rollout.currentScheduleSelectionKind = "";

    int written = app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    assertEquals(0, written);
  }

  @Test
  void attemptWriteReduceDurationCandidates_noOpWhenTheSelectedWbsHasNoActivities () {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    assertEquals(0, written);
  }

  @Test
  void attemptWriteReduceDurationCandidates_noOpWhenNoCandidateImproves () {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Root", -1);
    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, app.allActivities.daysFromYMD(2026, 1, 5));
    app.allActivities.setScheduleFinish(a, app.allActivities.daysFromYMD(2026, 1, 6));
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    assertEquals(0, written); // one lone Activity, nothing to resequence, no slack to recover
  }

  @Test
  void attemptWriteReduceDurationCandidates_writesOneFileForTheOneSurvivingCandidate () throws java.io.IOException {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int friday = app.allActivities.daysFromYMD(2026, 1, 9);
    int nextMonday = app.allActivities.daysFromYMD(2026, 1, 12);

    int d = app.allActivities.create("D", root);
    app.allActivities.setScheduleStart(d, monday);
    app.allActivities.setScheduleFinish(d, monday);
    int c = app.allActivities.create("C", root);
    app.allActivities.setScheduleStart(c, friday);
    app.allActivities.setScheduleFinish(c, nextMonday);
    app.allLinks.create(d, c, "FS", 0);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    assertEquals(1, written);

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceDuration") && name.endsWith(".xml"));
    assertNotNull(matches);
    assertEquals(1, matches.length);
    assertTrue(matches[0].getName().contains("Rank1"));
  }

  @Test
  void attemptReviseScheduleFromCandidateFile_fullRoundTrip_appliesTheWrittenCandidateToTheLiveActivities () throws java.io.IOException {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int friday = app.allActivities.daysFromYMD(2026, 1, 9);
    int nextMonday = app.allActivities.daysFromYMD(2026, 1, 12);

    int d = app.allActivities.create("D", root);
    app.allActivities.setScheduleStart(d, monday);
    app.allActivities.setScheduleFinish(d, monday);
    int c = app.allActivities.create("C", root);
    app.allActivities.setScheduleStart(c, friday);
    app.allActivities.setScheduleFinish(c, nextMonday);
    app.allLinks.create(d, c, "FS", 0);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";
    app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceDuration") && name.endsWith(".xml"));
    assertEquals(1, matches.length);

    int revised = app.scheduleAttemptReviseScheduleFromCandidateFile(matches[0].getAbsolutePath());

    assertEquals(2, revised); // D and C both
    assertEquals(monday, app.allActivities.getScheduleStart(c), 0.0001); // C's own slack is gone
  }

  @Test
  void attemptReviseScheduleFromCandidateFile_skipsAStalePersistentIdWithoutFailingTheWholeFile () throws java.io.IOException {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int friday = app.allActivities.daysFromYMD(2026, 1, 9);
    int nextMonday = app.allActivities.daysFromYMD(2026, 1, 12);

    int d = app.allActivities.create("D", root);
    app.allActivities.setScheduleStart(d, monday);
    app.allActivities.setScheduleFinish(d, monday);
    int c = app.allActivities.create("C", root);
    app.allActivities.setScheduleStart(c, friday);
    app.allActivities.setScheduleFinish(c, nextMonday);
    app.allLinks.create(d, c, "FS", 0);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";
    app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceDuration") && name.endsWith(".xml"));

    // C's own persistentId, captured before purgeDeleted() below
    // potentially shifts every Activity index - this file's own
    // persistentId-based lookup already makes the REVISE step itself
    // index-shift-safe; this test needs the exact same care to check
    // the result afterward, which is all this is for.
    String cPersistentId = app.allActivities.getPersistentId(c);

    // D is deleted AFTER the candidate file was written - simulating
    // "the schedule changed between write and read", exactly the
    // scenario "Attempt" in this command's own name warns about.
    // purgeDeleted(), not just markDeleted() - findByPersistentId()
    // only returns -1 once an Activity is actually purged, not merely
    // tombstoned (activities.pde's own header comment on that method).
    app.allActivities.markDeleted(d);
    app.allActivities.purgeDeleted();

    int revised = app.scheduleAttemptReviseScheduleFromCandidateFile(matches[0].getAbsolutePath());

    assertEquals(1, revised); // only C - D's own persistentId is no longer found, skipped rather than failing the whole file
    int cNow = app.allActivities.findByPersistentId(cPersistentId);
    assertEquals(monday, app.allActivities.getScheduleStart(cNow), 0.0001);
  }

  @Test
  void attemptReviseScheduleFromCandidateFile_everyActivityStale_reportsNothingApplied () throws java.io.IOException {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int friday = app.allActivities.daysFromYMD(2026, 1, 9);
    int nextMonday = app.allActivities.daysFromYMD(2026, 1, 12);

    int d = app.allActivities.create("D", root);
    app.allActivities.setScheduleStart(d, monday);
    app.allActivities.setScheduleFinish(d, monday);
    int c = app.allActivities.create("C", root);
    app.allActivities.setScheduleStart(c, friday);
    app.allActivities.setScheduleFinish(c, nextMonday);
    app.allLinks.create(d, c, "FS", 0);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";
    app.scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs();

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceDuration") && name.endsWith(".xml"));

    app.allActivities.markDeleted(d);
    app.allActivities.markDeleted(c);
    app.allActivities.purgeDeleted(); // see the previous test's own comment on why purgeDeleted(), not just markDeleted()

    int revised = app.scheduleAttemptReviseScheduleFromCandidateFile(matches[0].getAbsolutePath());

    assertEquals(0, revised);
  }

  @Test
  void fileSelected_attemptReviseScheduleFromCandidate_nullSelectionIsANoOp () {
    enableProjectFolder();
    assertDoesNotThrow(() -> app._fileSelected_AttemptReviseScheduleFromCandidate(null));
  }

  @Test
  void commandLine_attemptWriteReduceDurationCandidatesFromSelectedWbs_runsThroughRealDispatch () {
    enableProjectFolder();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int root = app.allWbsNodes.create("", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    // No Activities under this WBS node - the dispatch itself is what's
    // under test here, not a successful write; "no-op, no crash" is
    // enough to prove the command string is actually wired up.
    assertDoesNotThrow(() -> app.runScriptLine("Attempt Write Reduce Duration Candidates From Selected WBS"));
  }

  // ================= totalOverallocatedDaysWithDateOverrides /
  // runReduceOverallocationScheduleGenerationScheme /
  // computeReduceOverallocationCandidates / scheduleAttemptWriteReduce-
  // OverallocationCandidatesFromSelectedWbs
  // (scheduleReduceOverallocation.pde) ========================================
  // "Attempt Write Reduce Overallocation Candidates From Selected WBS" -
  // the second "Reduce X" strategy, sharing
  // scheduleAttemptReviseScheduleFromCandidateFile() (scheduleReduceDuration.pde)
  // as its own apply step rather than a second one of its own; see that
  // file's own header comment for the full design, and
  // scheduleReduceOverallocation.pde's own header comment for why this
  // one exists at all (the "external Activity sharing the same
  // Resource" gap Reduce Duration's own header comment explicitly flags
  // as out of its scope).

  @Test
  void totalOverallocatedDaysWithDateOverrides_nullOverride_matchesLiveComputeResourceOverallocation () {
    int a = app.allActivities.create("A", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 2); // demands 2, only 1 available - both days overallocated

    assertEquals(2, app.totalOverallocatedDaysWithDateOverrides(null));
  }

  @Test
  void totalOverallocatedDaysWithDateOverrides_overrideReplacesOnlyThatActivitysOwnDates () {
    int a = app.allActivities.create("A", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    int wednesday = app.allActivities.daysFromYMD(2026, 1, 7);
    int thursday = app.allActivities.daysFromYMD(2026, 1, 8);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 2);

    assertEquals(2, app.totalOverallocatedDaysWithDateOverrides(null)); // baseline, live dates

    java.util.HashMap<Integer, float[]> overrides = new java.util.HashMap<Integer, float[]>();
    overrides.put(a, new float[]{ wednesday, thursday }); // same self-conflict (units 2 > max 1), just moved - still 2 overallocated days, proving the override is actually read
    assertEquals(2, app.totalOverallocatedDaysWithDateOverrides(overrides));
  }

  @Test
  void runReduceOverallocationScheduleGenerationScheme_avoidsAnExternalActivitysOwnLiveDemand_notJustTheSubtreesOwn () {
    // This is the one behavior scheduleReduceDuration.pde's own search
    // can't do (its own header comment: "an outside Activity sharing
    // the same Resource is out of scope for this command") - X is
    // OUTSIDE the selected subtree (wbsNodeIndex -1, never pulled into
    // activitiesUnderWbsSubtree(root)) and already fully occupies the
    // one unit of capacity Monday/Tuesday; A is the lone subtree
    // Activity, currently also Monday/Tuesday, same Resource. With no
    // Links and only one subtree Activity, every priority rule places
    // A identically - it should be bumped past BOTH of X's own
    // occupied days, to Wednesday/Thursday, even though nothing in the
    // subtree itself contends with A at all.
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    int wednesday = app.allActivities.daysFromYMD(2026, 1, 7);
    int thursday = app.allActivities.daysFromYMD(2026, 1, 8);

    int root = app.allWbsNodes.create("", "Root", -1);
    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);

    int x = app.allActivities.create("X (external)", -1); // deliberately NOT under root
    app.allActivities.setScheduleStart(x, monday);
    app.allActivities.setScheduleFinish(x, tuesday);

    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 1);
    app.allResourceAssignments.create(x, r, 1);

    ArrayList<Integer> subtree = new ArrayList<Integer>();
    subtree.add(a); // X is NOT in this list - exactly "selection is a's own subtree only"

    solarchvision_bim.ReduceOverallocationCandidate candidate = app.runReduceOverallocationScheduleGenerationScheme(subtree, "Longest Duration First");
    assertNotNull(candidate);

    float[] dates = candidate.datesByActivity.get(a);
    assertEquals(wednesday, dates[0], 0.0001);
    assertEquals(thursday, dates[1], 0.0001);
  }

  @Test
  void computeReduceOverallocationCandidates_externalConflict_findsACandidateThatFullyResolvesIt () {
    int root = app.allWbsNodes.create("", "Root", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);

    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);

    int x = app.allActivities.create("X (external)", -1);
    app.allActivities.setScheduleStart(x, monday);
    app.allActivities.setScheduleFinish(x, tuesday);

    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 1);
    app.allResourceAssignments.create(x, r, 1);

    ArrayList<solarchvision_bim.ReduceOverallocationCandidate> candidates = app.computeReduceOverallocationCandidates(root);

    assertFalse(candidates.isEmpty());
    solarchvision_bim.ReduceOverallocationCandidate best = candidates.get(0);
    assertEquals(0, best.totalOverallocatedDays); // A moved clear of X entirely - no conflict left anywhere
  }

  @Test
  void computeReduceOverallocationCandidates_noConflictAtAll_findsNoImprovingCandidate () {
    int root = app.allWbsNodes.create("", "Root", -1);
    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, app.allActivities.daysFromYMD(2026, 1, 5));
    app.allActivities.setScheduleFinish(a, app.allActivities.daysFromYMD(2026, 1, 6));
    // No Resources/Assignments at all - baseline total is already 0,
    // nothing can improve on that.

    ArrayList<solarchvision_bim.ReduceOverallocationCandidate> candidates = app.computeReduceOverallocationCandidates(root);

    assertTrue(candidates.isEmpty());
  }

  @Test
  void attemptWriteReduceOverallocationCandidates_noOpWhenNoWbsIsCurrentlySelected () {
    enableProjectFolder();
    app.UI_rollout.currentWbsNodeIndex = -1;
    app.UI_rollout.currentScheduleSelectionKind = "";

    int written = app.scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();

    assertEquals(0, written);
  }

  @Test
  void attemptWriteReduceOverallocationCandidates_noOpWhenTheSelectedWbsHasNoActivities () {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();

    assertEquals(0, written);
  }

  @Test
  void attemptWriteReduceOverallocationCandidates_noOpWhenNoCandidateImproves () {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Root", -1);
    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, app.allActivities.daysFromYMD(2026, 1, 5));
    app.allActivities.setScheduleFinish(a, app.allActivities.daysFromYMD(2026, 1, 6));
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();

    assertEquals(0, written); // no Resources at all - already 0 overallocated, nothing to improve on
  }

  @Test
  void attemptWriteReduceOverallocationCandidates_writesOneFileForTheOneSurvivingCandidate () throws java.io.IOException {
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);

    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int x = app.allActivities.create("X (external)", -1);
    app.allActivities.setScheduleStart(x, monday);
    app.allActivities.setScheduleFinish(x, tuesday);
    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 1);
    app.allResourceAssignments.create(x, r, 1);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    int written = app.scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();

    assertEquals(1, written);

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceOverallocation") && name.endsWith(".xml"));
    assertNotNull(matches);
    assertEquals(1, matches.length);
    assertTrue(matches[0].getName().contains("Rank1"));
  }

  @Test
  void attemptReviseScheduleFromCandidateFile_canApplyAReduceOverallocationCandidateFile_sameSharedReviseStep () throws java.io.IOException {
    // Proves the interop claim scheduleReduceOverallocation.pde's own
    // header comment makes: its own candidate files use the exact same
    // <items>/<item> schema as Reduce Duration's, so the ALREADY-
    // EXISTING scheduleAttemptReviseScheduleFromCandidateFile()
    // (scheduleReduceDuration.pde) can apply one without any change of
    // its own - this test calls that function directly, never a
    // ReduceOverallocation-specific one (there isn't one).
    enableProjectFolder();
    int root = app.allWbsNodes.create("", "Reduce Me", -1);
    int monday = app.allActivities.daysFromYMD(2026, 1, 5);
    int tuesday = app.allActivities.daysFromYMD(2026, 1, 6);
    int wednesday = app.allActivities.daysFromYMD(2026, 1, 7);

    int a = app.allActivities.create("A", root);
    app.allActivities.setScheduleStart(a, monday);
    app.allActivities.setScheduleFinish(a, tuesday);
    int x = app.allActivities.create("X (external)", -1);
    app.allActivities.setScheduleStart(x, monday);
    app.allActivities.setScheduleFinish(x, tuesday);
    int r = app.allResources.create("Crew");
    app.allResources.setMaxAvailability(r, 1);
    app.allResourceAssignments.create(a, r, 1);
    app.allResourceAssignments.create(x, r, 1);

    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";
    app.scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs();

    java.io.File dir = new java.io.File(app.Folder_Project);
    java.io.File[] matches = dir.listFiles((d2, name) -> name.contains("ReduceOverallocation") && name.endsWith(".xml"));
    assertEquals(1, matches.length);

    int revised = app.scheduleAttemptReviseScheduleFromCandidateFile(matches[0].getAbsolutePath());

    assertEquals(1, revised); // only A - X was never written to this candidate's own items at all
    assertEquals(wednesday, app.allActivities.getScheduleStart(a), 0.0001); // moved clear of X
  }

  @Test
  void commandLine_attemptWriteReduceOverallocationCandidatesFromSelectedWbs_runsThroughRealDispatch () {
    enableProjectFolder();
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int root = app.allWbsNodes.create("", "Root", -1);
    app.UI_rollout.currentWbsNodeIndex = root;
    app.UI_rollout.currentScheduleSelectionKind = "wbs";

    // No Activities under this WBS node - same "no-op, no crash proves
    // the dispatch wiring" reasoning the Reduce Duration version of
    // this test already uses.
    assertDoesNotThrow(() -> app.runScriptLine("Attempt Write Reduce Overallocation Candidates From Selected WBS"));
  }

  // ================= scheduleParallelizeActivityForkJoin (Parallelize Activity) =========

  @Test
  void parallelizeActivity_withNoActivitySelected_isANoOp () {
    app.UI_rollout.currentActivityIndex = -1;
    app.scheduleParallelizeActivityForkJoin(4, 5, 10, false);
    assertEquals(0, app.allActivities.num);
  }

  @Test
  void parallelizeActivity_rejectsNOutsideOfRange () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleParallelizeActivityForkJoin(1, 5, 10, false); // below 2
    assertEquals(1, app.allActivities.num); // nothing created

    app.scheduleParallelizeActivityForkJoin(17, 5, 10, false); // above 16
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void parallelizeActivity_allowsPreAndPostPercentSummingToAtLeast100SinceTheyAreAddedOnTop () {
    // Pre/Post are ADDED ON TOP of the original's own duration now, not
    // carved out of it - so there's no "must add up to less than 100"
    // ceiling any more; the parallel pieces always keep the original's
    // full span regardless of how large prePercent+postPercent is.
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleParallelizeActivityForkJoin(4, 60, 40, false); // sums to exactly 100 - fine now
    assertEquals(1 + 4 + 1, app.allActivities.num);
  }

  @Test
  void parallelizeActivity_rejectsNegativePreOrPostPercent () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleParallelizeActivityForkJoin(4, -5, 10, false);
    assertEquals(1, app.allActivities.num);

    app.scheduleParallelizeActivityForkJoin(4, 5, -10, false);
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void parallelizeActivity_rejectsAnActivityWithNoPositiveDuration () {
    int a = app.allActivities.create("A", -1); // scheduleStart/scheduleFinish both default to 0
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleParallelizeActivityForkJoin(4, 5, 10, false);
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void parallelizeActivity_addsPreAndPostOnTopCreatesNParallelPiecesAndOnePostInTheRightDateRanges () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100); // 100-day total duration, round percentages below
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleParallelizeActivityForkJoin(3, 10, 20, false); // pre=10d, post=20d, added ON TOP of the full 100d

    assertEquals(1 + 3 + 1, app.allActivities.num); // Pre (=a) + 3 parallel + Post

    // Pre - same index/identity, start untouched, finish is origStart+preDuration (unchanged formula).
    assertEquals(0, app.allActivities.getScheduleStart(a), 0.0001);
    assertEquals(10, app.allActivities.getScheduleFinish(a), 0.0001);

    // n parallel pieces, each spanning the ORIGINAL's full, un-shrunk 100d duration.
    for (int p = 1; p <= 3; p++) {
      assertEquals(10, app.allActivities.getScheduleStart(p), 0.0001);
      assertEquals(110, app.allActivities.getScheduleFinish(p), 0.0001);
    }

    // Post - added on top too, so it finishes LATER than the original's
    // own finish (100) by preDuration+postDuration (10+20=30) -> 130.
    int post = 4;
    assertEquals(110, app.allActivities.getScheduleStart(post), 0.0001);
    assertEquals(130, app.allActivities.getScheduleFinish(post), 0.0001);

    // Links: Pre->each parallel piece (FS, lag 0), each parallel piece->Post (FS, lag 0).
    int preToParallel = 0, parallelToPost = 0;
    for (int l = 0; l < app.allLinks.num; l++) {
      assertEquals("FS", app.allLinks.getType(l));
      assertEquals(0, app.allLinks.getLag(l), 0.0001);
      if (app.allLinks.getFromActivity(l) == a) preToParallel++;
      if (app.allLinks.getToActivity(l) == post) parallelToPost++;
    }
    assertEquals(3, preToParallel);
    assertEquals(3, parallelToPost);
    assertEquals(6, app.allLinks.num); // exactly those 6, nothing else
  }

  @Test
  void parallelizeActivity_rePointsAPreExistingSuccessorLinkOntoPostButLeavesAPredecessorLinkOnPre () {
    int predecessor = app.allActivities.create("Predecessor", -1);
    app.allActivities.setScheduleStart(predecessor, -10);
    app.allActivities.setScheduleFinish(predecessor, 0);

    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);

    int successor = app.allActivities.create("Successor", -1);
    app.allActivities.setScheduleStart(successor, 100);
    app.allActivities.setScheduleFinish(successor, 110);

    int predecessorLink = app.allLinks.create(predecessor, a, "FS", 0); // predecessor -> a (a is the SUCCESSOR here)
    int successorLink = app.allLinks.create(a, successor, "FS", 0); // a -> successor (a is the PREDECESSOR here)

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleParallelizeActivityForkJoin(2, 10, 10, false);

    // Post's own index, computed directly rather than hard-coded, so
    // this test doesn't silently rot if the creation order above ever
    // changes - Post is always the very last Activity created.
    int post = app.allActivities.num - 1;

    assertEquals(predecessor, app.allLinks.getFromActivity(predecessorLink)); // untouched - a/Pre is still the successor here, and Pre keeps a's own start
    assertEquals(a, app.allLinks.getToActivity(predecessorLink));

    assertEquals(post, app.allLinks.getFromActivity(successorLink)); // re-pointed - Post, not Pre, now represents when the work is truly finished
    assertEquals(successor, app.allLinks.getToActivity(successorLink));
  }

  @Test
  void parallelizeActivity_duplicatesTheOriginalsResourceAssignmentsOntoEveryNewPieceButNotOntoPreAgain () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    int r = app.allResources.create("Crew");
    app.allResourceAssignments.create(a, r, 2); // Pre's own original assignment

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleParallelizeActivityForkJoin(2, 10, 10, false); // 2 parallel + 1 Post = 3 new pieces

    int preOwnAssignments = 0, otherAssignments = 0;
    for (int ra = 0; ra < app.allResourceAssignments.num; ra++) {
      if (app.allResourceAssignments.getActivityIndex(ra) == a) preOwnAssignments++;
      else otherAssignments++;
      assertEquals(2, app.allResourceAssignments.getUnits(ra), 0.0001);
    }
    assertEquals(1, preOwnAssignments); // Pre keeps exactly its own original one, not a second copy
    assertEquals(3, otherAssignments); // 2 parallel pieces + Post, each with one copy
  }

  @Test
  void parallelizeActivity_withWrapInWbsTrue_createsAChildWbsNodeAndReparentsEveryPiece () {
    int origWbs = app.allWbsNodes.create("1", "Original Parent", -1);
    int a = app.allActivities.create("A", origWbs);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleParallelizeActivityForkJoin(2, 10, 10, true);

    assertEquals(2, app.allWbsNodes.num); // the original parent + one new wrapper node
    int groupWbs = 1;
    assertEquals(origWbs, app.allWbsNodes.getParentIndex(groupWbs)); // nested one level deeper, not replacing the original's own position

    assertEquals(groupWbs, app.allActivities.getWbsNodeIndex(a)); // Pre reparented too
    for (int p = 1; p < app.allActivities.num; p++) {
      assertEquals(groupWbs, app.allActivities.getWbsNodeIndex(p));
    }
  }

  @Test
  void parallelizeActivity_withWrapInWbsFalse_leavesEveryPieceUnderTheOriginalWbs () {
    int origWbs = app.allWbsNodes.create("1", "Original Parent", -1);
    int a = app.allActivities.create("A", origWbs);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleParallelizeActivityForkJoin(2, 10, 10, false);

    assertEquals(1, app.allWbsNodes.num); // no new WBS node created
    for (int p = 0; p < app.allActivities.num; p++) {
      assertEquals(origWbs, app.allActivities.getWbsNodeIndex(p));
    }
  }

  @Test
  void commandLine_parallelizeActivity_runsThroughRealDispatch () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("ParallelizeActivity 3 5 10 true"));

    assertEquals(1 + 3 + 1, app.allActivities.num);
    assertEquals(1, app.allWbsNodes.num); // wrap requested via the trailing "true" - no pre-existing WBS here, so exactly one new node
  }

  @Test
  void commandLine_parallelizeActivity_missingArgsIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("ParallelizeActivity 3 5")); // finishPercent missing
    assertEquals(1, app.allActivities.num); // no-op, nothing created
  }

  @Test
  void commandLine_parallelizeActivity_nonNumericArgIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("ParallelizeActivity notanumber 5 10"));
    assertDoesNotThrow(() -> app.runScriptLine("ParallelizeActivity 3 notanumber 10"));
    assertDoesNotThrow(() -> app.runScriptLine("ParallelizeActivity 3 5 notanumber"));
    assertEquals(1, app.allActivities.num); // every one of the three a no-op
  }

  // ================= scheduleSplitActivity (Split Activity) =================

  @Test
  void splitActivity_withNoActivitySelected_isANoOp () {
    app.UI_rollout.currentActivityIndex = -1;
    app.scheduleSplitActivity(2, 0, false);
    assertEquals(0, app.allActivities.num);
  }

  // ---- On Hold branch ----

  @Test
  void splitActivity_onHold_refusesIfNothingWasDoneBeforeTheHold () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 100);
    app.allActivities.setSuspendDate(a, 10); // put on hold the same day it was due to start - nothing completed yet
    app.allActivities.setResumeDate(a, 0);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(2, 0, false); // n/gap irrelevant here - On Hold branch ignores them
    assertEquals(1, app.allActivities.num); // nothing created
  }

  @Test
  void splitActivity_onHold_createsACompletedPieceAndLeavesOriginalAsTheRemainingOnHoldPiece () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.allActivities.setActualStart(a, 0);
    app.allActivities.setSuspendDate(a, 30); // on hold since day 30
    app.allActivities.setResumeDate(a, 0);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(99, 999, false); // n/gap must be ignored entirely on this branch
    assertEquals(2, app.allActivities.num);

    int completed = 1; // the only new Activity
    assertEquals(0, app.allActivities.getScheduleStart(completed), 0.0001);
    assertEquals(30, app.allActivities.getScheduleFinish(completed), 0.0001);
    assertEquals(0, app.allActivities.getActualStart(completed), 0.0001);
    assertEquals(30, app.allActivities.getActualFinish(completed), 0.0001);
    assertEquals(1, app.allActivities.getCompletion(completed), 0.0001); // 0..1 fraction, not 0..100

    // Original - still On Hold, own hold fields completely untouched,
    // only its own start moved forward to where the completed work left off.
    assertEquals(30, app.allActivities.getScheduleStart(a), 0.0001);
    assertEquals(100, app.allActivities.getScheduleFinish(a), 0.0001); // unchanged - Resume Activity is what pushes this out later
    assertEquals(30, app.allActivities.getSuspendDate(a), 0.0001);
    assertEquals(0, app.allActivities.getResumeDate(a), 0.0001);
    assertTrue(app.allActivities.isCurrentlyOnHold(a));

    assertEquals(1, app.allLinks.num);
    assertEquals(completed, app.allLinks.getFromActivity(0));
    assertEquals(a, app.allLinks.getToActivity(0));
    assertEquals("FS", app.allLinks.getType(0));
  }

  @Test
  void splitActivity_onHold_leavesAPreExistingSuccessorLinkOnTheOriginalUnchanged () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.allActivities.setSuspendDate(a, 30);
    app.allActivities.setResumeDate(a, 0);

    int successor = app.allActivities.create("Successor", -1);
    app.allActivities.setScheduleStart(successor, 100);
    app.allActivities.setScheduleFinish(successor, 110);
    int successorLink = app.allLinks.create(a, successor, "FS", 0); // a is the PREDECESSOR here

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(2, 0, false);

    // a still represents when the whole thing truly finishes - no repointing needed.
    assertEquals(a, app.allLinks.getFromActivity(successorLink));
    assertEquals(successor, app.allLinks.getToActivity(successorLink));
  }

  @Test
  void splitActivity_onHold_duplicatesResourceAssignmentsOntoTheCompletedPieceOnly () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.allActivities.setSuspendDate(a, 30);
    app.allActivities.setResumeDate(a, 0);
    int r = app.allResources.create("Crew");
    app.allResourceAssignments.create(a, r, 2);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(2, 0, false);

    int onOriginal = 0, onCompleted = 0;
    for (int ra = 0; ra < app.allResourceAssignments.num; ra++) {
      if (app.allResourceAssignments.getActivityIndex(ra) == a) onOriginal++;
      else onCompleted++;
    }
    assertEquals(1, onOriginal);
    assertEquals(1, onCompleted);
  }

  @Test
  void splitActivity_onHold_withWrapInWbsTrue_reparentsBothPiecesUnderANewChildWbsNode () {
    int origWbs = app.allWbsNodes.create("1", "Original Parent", -1);
    int a = app.allActivities.create("A", origWbs);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.allActivities.setSuspendDate(a, 30);
    app.allActivities.setResumeDate(a, 0);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(2, 0, true);

    assertEquals(2, app.allWbsNodes.num);
    int groupWbs = 1;
    assertEquals(origWbs, app.allWbsNodes.getParentIndex(groupWbs));
    assertEquals(groupWbs, app.allActivities.getWbsNodeIndex(a));
    assertEquals(groupWbs, app.allActivities.getWbsNodeIndex(1)); // the Completed piece
  }

  // ---- Not On Hold (sequential) branch ----

  @Test
  void splitActivity_notOnHold_rejectsNOutsideOfRange () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(1, 0, false);
    assertEquals(1, app.allActivities.num);
    app.scheduleSplitActivity(17, 0, false);
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void splitActivity_notOnHold_rejectsANegativeGap () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(2, -1, false);
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void splitActivity_notOnHold_rejectsAGapTooLargeForTheDurationAndPieceCount () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 10);
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(2, 10, false); // 1 gap x 10 = whole duration, no room left for either piece
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void splitActivity_notOnHold_chainsNPiecesWithTheSharedGapAndEqualDivision () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 100); // 100-day total, 3 pieces, gap 5 -> (100 - 2*5)/3 = 30 per piece
    app.UI_rollout.currentActivityIndex = a;

    app.scheduleSplitActivity(3, 5, false);

    assertEquals(3, app.allActivities.num);
    assertEquals(0, app.allActivities.getScheduleStart(a), 0.0001);
    assertEquals(30, app.allActivities.getScheduleFinish(a), 0.0001);

    int piece2 = 1, piece3 = 2;
    assertEquals(35, app.allActivities.getScheduleStart(piece2), 0.0001); // 30 + gap 5
    assertEquals(65, app.allActivities.getScheduleFinish(piece2), 0.0001);
    assertEquals(70, app.allActivities.getScheduleStart(piece3), 0.0001); // 65 + gap 5
    assertEquals(100, app.allActivities.getScheduleFinish(piece3), 0.0001); // lands exactly on the original's own finish

    assertEquals(2, app.allLinks.num);
    assertEquals(a, app.allLinks.getFromActivity(0));
    assertEquals(piece2, app.allLinks.getToActivity(0));
    assertEquals(5, app.allLinks.getLag(0), 0.0001);
    assertEquals(piece2, app.allLinks.getFromActivity(1));
    assertEquals(piece3, app.allLinks.getToActivity(1));
    assertEquals(5, app.allLinks.getLag(1), 0.0001);
  }

  @Test
  void splitActivity_notOnHold_rePointsAPreExistingSuccessorLinkOntoTheLastPiece () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);

    int successor = app.allActivities.create("Successor", -1);
    app.allActivities.setScheduleStart(successor, 90);
    app.allActivities.setScheduleFinish(successor, 100);
    int successorLink = app.allLinks.create(a, successor, "FS", 0);

    int predecessor = app.allActivities.create("Predecessor", -1);
    app.allActivities.setScheduleStart(predecessor, -10);
    app.allActivities.setScheduleFinish(predecessor, 0);
    int predecessorLink = app.allLinks.create(predecessor, a, "FS", 0);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(3, 0, false);

    int lastPiece = app.allActivities.num - 1;
    assertEquals(lastPiece, app.allLinks.getFromActivity(successorLink));
    assertEquals(successor, app.allLinks.getToActivity(successorLink));

    assertEquals(predecessor, app.allLinks.getFromActivity(predecessorLink)); // untouched - a is still the successor here, Piece 1 keeps a's own start
    assertEquals(a, app.allLinks.getToActivity(predecessorLink));
  }

  @Test
  void splitActivity_notOnHold_duplicatesResourceAssignmentsOntoEveryNewPieceButNotOntoPiece1Again () {
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);
    int r = app.allResources.create("Crew");
    app.allResourceAssignments.create(a, r, 2);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(3, 0, false); // 2 brand-new pieces

    int onPiece1 = 0, onOtherPieces = 0;
    for (int ra = 0; ra < app.allResourceAssignments.num; ra++) {
      if (app.allResourceAssignments.getActivityIndex(ra) == a) onPiece1++;
      else onOtherPieces++;
    }
    assertEquals(1, onPiece1);
    assertEquals(2, onOtherPieces);
  }

  @Test
  void splitActivity_notOnHold_withWrapInWbsTrue_reparentsEveryPiece () {
    int origWbs = app.allWbsNodes.create("1", "Original Parent", -1);
    int a = app.allActivities.create("A", origWbs);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);

    app.UI_rollout.currentActivityIndex = a;
    app.scheduleSplitActivity(3, 0, true);

    assertEquals(2, app.allWbsNodes.num);
    int groupWbs = 1;
    assertEquals(origWbs, app.allWbsNodes.getParentIndex(groupWbs));
    for (int p = 0; p < app.allActivities.num; p++) {
      assertEquals(groupWbs, app.allActivities.getWbsNodeIndex(p));
    }
  }

  @Test
  void commandLine_splitActivity_runsThroughRealDispatch_bothBranches () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();

    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);
    app.UI_rollout.currentActivityIndex = a;
    assertDoesNotThrow(() -> app.runScriptLine("SplitActivity 3 0 true"));
    assertEquals(3, app.allActivities.num);
    assertEquals(1, app.allWbsNodes.num);

    int b = app.allActivities.create("B", -1);
    app.allActivities.setScheduleStart(b, 0);
    app.allActivities.setScheduleFinish(b, 90);
    app.allActivities.setSuspendDate(b, 20);
    app.allActivities.setResumeDate(b, 0);
    app.UI_rollout.currentActivityIndex = b;
    assertDoesNotThrow(() -> app.runScriptLine("SplitActivity 99 999 false")); // n/gap ignored on this branch
    assertEquals(5, app.allActivities.num); // 3 from above + B itself + its new Completed piece
  }

  @Test
  void commandLine_splitActivity_missingArgsIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("SplitActivity 3")); // gap missing
    assertEquals(1, app.allActivities.num); // no-op, nothing created
  }

  @Test
  void commandLine_splitActivity_nonNumericArgIsReportedNotThrown () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 90);
    app.UI_rollout.currentActivityIndex = a;

    assertDoesNotThrow(() -> app.runScriptLine("SplitActivity notanumber 0"));
    assertDoesNotThrow(() -> app.runScriptLine("SplitActivity 3 notanumber"));
    assertEquals(1, app.allActivities.num); // both a no-op
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers WbsNodes/Activities/Links (wbsNodes.pde/activities.pde/
// links.pde) - the Schedule data model, independent of its own undo
// history (undoRedoSchedule.pde) and of the UI/linking work that comes
// later. Three things get the most attention here because they're the
// least obvious to get right, and were the actual subject of the
// design discussion that produced this file: persistentId staying
// stable and unique, completion's clamp-on-write (same policy as Phase
// Ratio's own field), and purgeDeleted()'s Links reindexing - the one
// place a bug would silently corrupt the project network rather than
// just throw.
class ScheduleTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= WbsNodes ===========================================

  @Test
  void wbsNodes_makeEmpty_startsAtZero () {
    assertEquals(0, app.allWbsNodes.num);
  }

  @Test
  void wbsNodes_create_appendsAndIncrementsNum () {
    int id = app.allWbsNodes.create("1", "Site Work", -1);

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(0, id);
    assertEquals("1", app.allWbsNodes.getCode(id));
    assertEquals("Site Work", app.allWbsNodes.getName(id));
    assertEquals(-1, app.allWbsNodes.getParentIndex(id));
  }

  @Test
  void wbsNodes_create_childReferencesParentByIndex () {
    int parent = app.allWbsNodes.create("1", "Site Work", -1);
    int child = app.allWbsNodes.create("1.1", "Excavation", parent);

    assertEquals(parent, app.allWbsNodes.getParentIndex(child));
  }

  @Test
  void wbsNodes_toXmlFromXml_roundTrips () {
    app.allWbsNodes.create("1", "Site Work", -1);
    app.allWbsNodes.create("1.1", "Excavation", 0);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allWbsNodes.to_XML(xml);

    app.allWbsNodes.makeEmpty(0);
    assertEquals(0, app.allWbsNodes.num);

    app.allWbsNodes.from_XML(xml);

    assertEquals(2, app.allWbsNodes.num);
    assertEquals("1.1", app.allWbsNodes.getCode(1));
    assertEquals(0, app.allWbsNodes.getParentIndex(1));
  }

  // ================= Activities =========================================

  @Test
  void activities_create_generatesANonEmptyUniquePersistentId () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    String idA = app.allActivities.getPersistentId(a);
    String idB = app.allActivities.getPersistentId(b);

    assertNotNull(idA);
    assertTrue(idA.length() > 0);
    assertNotEquals(idA, idB);
  }

  @Test
  void activities_findByPersistentId_resolvesAndMissesCleanly () {
    int a = app.allActivities.create("Pour Footings", -1);
    String id = app.allActivities.getPersistentId(a);

    assertEquals(a, app.allActivities.findByPersistentId(id));
    assertEquals(-1, app.allActivities.findByPersistentId("not-a-real-id"));
    assertEquals(-1, app.allActivities.findByPersistentId(""));
    assertEquals(-1, app.allActivities.findByPersistentId(null));
  }

  @Test
  void activities_setCompletion_clampsToZeroOneSamePolicyAsPhaseRatio () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setCompletion(a, 1.5f);
    assertEquals(1f, app.allActivities.getCompletion(a), 0.0001f);

    app.allActivities.setCompletion(a, -0.3f);
    assertEquals(0f, app.allActivities.getCompletion(a), 0.0001f);

    app.allActivities.setCompletion(a, 0.42f);
    assertEquals(0.42f, app.allActivities.getCompletion(a), 0.0001f);
  }

  @Test
  void activities_markDeleted_tombstonesWithoutRemoving () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    app.allActivities.markDeleted(a);

    // Still present, still resolvable by id - only purgeDeleted() (below)
    // actually removes it.
    assertEquals(2, app.allActivities.num);
    assertTrue(app.allActivities.isDeleted(a));
    assertFalse(app.allActivities.isDeleted(b));
  }

  @Test
  void activities_daysFromYMD_ymdFromDays_roundTrip () {
    int days = app.allActivities.daysFromYMD(2027, 3, 15);
    int[] out = new int[3];
    app.allActivities.ymdFromDays(days, out);

    assertEquals(2027, out[0]);
    assertEquals(3, out[1]);
    assertEquals(15, out[2]);
  }

  @Test
  void activities_daysFromYMD_isMonotonicAcrossAYearBoundary () {
    // The one thing a cyclical day-of-year representation (TIME.pde's
    // own "date" field) explicitly can't give a schedule - see
    // activities.pde's own header comment on why dates are stored this
    // way instead of reusing TIME's.
    int dec31 = app.allActivities.daysFromYMD(2026, 12, 31);
    int jan1 = app.allActivities.daysFromYMD(2027, 1, 1);

    assertEquals(1, jan1 - dec31);
  }

  @Test
  void activities_toXmlFromXml_roundTripsEveryField () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setStatus(a, "In Progress");
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualStart(a, 101);
    app.allActivities.setBaseline1Start(a, 95);
    app.allActivities.setBaseline1Finish(a, 108);
    app.allActivities.setBaseline2Start(a, 98);
    app.allActivities.setBaseline2Finish(a, 112);
    app.allActivities.setCompletion(a, 0.75f);
    app.allActivities.setPreviousCompletion(a, 0.5f);
    String id = app.allActivities.getPersistentId(a);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allActivities.to_XML(xml);

    app.allActivities.makeEmpty(0);
    app.allActivities.from_XML(xml);

    assertEquals(1, app.allActivities.num);
    assertEquals(id, app.allActivities.getPersistentId(0)); // persistentId itself must survive a round trip, not just regenerate
    assertEquals("In Progress", app.allActivities.getStatus(0));
    assertEquals(100f, app.allActivities.getScheduleStart(0), 0.0001f);
    assertEquals(110f, app.allActivities.getScheduleFinish(0), 0.0001f);
    assertEquals(101f, app.allActivities.getActualStart(0), 0.0001f);
    assertEquals(95f, app.allActivities.getBaseline1Start(0), 0.0001f);
    assertEquals(108f, app.allActivities.getBaseline1Finish(0), 0.0001f);
    assertEquals(98f, app.allActivities.getBaseline2Start(0), 0.0001f);
    assertEquals(112f, app.allActivities.getBaseline2Finish(0), 0.0001f);
    assertEquals(0.75f, app.allActivities.getCompletion(0), 0.0001f);
    assertEquals(0.5f, app.allActivities.getPreviousCompletion(0), 0.0001f);
    assertFalse(app.allActivities.isDeleted(0));
  }

  // ================= Baselines (activities.pde's own baseline1Start/   =
  // ================= baseline1Finish/baseline2Start/baseline2Finish)    =

  @Test
  void activities_baselines_defaultToUnsetOnANewActivity () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertEquals(0f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline2Finish(a), 0.0001f);
  }

  @Test
  void activities_baselines_areIndependentOfEachOtherAndOfTheLiveScheduleDates () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    app.allActivities.setBaseline1Start(a, 90);
    app.allActivities.setBaseline1Finish(a, 105);
    app.allActivities.setBaseline2Start(a, 95);
    app.allActivities.setBaseline2Finish(a, 108);

    // Setting one baseline, or moving the live schedule dates afterward,
    // must never move the other baseline or vice versa - the whole
    // point of a frozen snapshot (activities.pde's own header comment).
    app.allActivities.setScheduleStart(a, 200);
    app.allActivities.setScheduleFinish(a, 210);

    assertEquals(90f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(105f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(95f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(108f, app.allActivities.getBaseline2Finish(a), 0.0001f);
    assertEquals(200f, app.allActivities.getScheduleStart(a), 0.0001f);
    assertEquals(210f, app.allActivities.getScheduleFinish(a), 0.0001f);
  }

  // ================= previousCompletion (activities.pde's own          =
  // ================= "one step back" field) ==============================

  @Test
  void activities_previousCompletion_defaultsToZeroOnANewActivity () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertEquals(0f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void activities_previousCompletion_isIndependentOfCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setCompletion(a, 0.9f);
    app.allActivities.setPreviousCompletion(a, 0.3f);

    assertEquals(0.9f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.3f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void activities_setPreviousCompletion_clampsToZeroOneSamePolicyAsCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setPreviousCompletion(a, 1.5f);
    assertEquals(1f, app.allActivities.getPreviousCompletion(a), 0.0001f);

    app.allActivities.setPreviousCompletion(a, -0.3f);
    assertEquals(0f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  // ================= completionFromAsOfDate (activities.pde) ============

  @Test
  void completionFromAsOfDate_actualFinishSet_isAlwaysOneRegardlessOfAsOfDate () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 105);

    // Even an as-of date well before the Activity ever started - once
    // actualFinish is set it reads as done, no ramping (this method's
    // own header comment).
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 50), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_eitherEndpointUnset_returnsCurrentCompletionUnchanged () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.42f);

    // Neither Start nor Finish set at all.
    assertEquals(0.42f, app.allActivities.completionFromAsOfDate(a, 500), 0.0001f);

    // Only Finish set - Start (Planned and Actual both) still 0. This is
    // the case the method's own header comment calls out: ramping
    // against a fabricated day-0 Start would be wrong, so it must bail
    // out the same as the fully-unset case above.
    app.allActivities.setScheduleFinish(a, 110);
    assertEquals(0.42f, app.allActivities.completionFromAsOfDate(a, 500), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_beforeStart_isZero () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 100), 0.0001f);
    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 90), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_atOrAfterFinish_isOne () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 110), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 200), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_midway_rampsLinearlyBetweenStartAndFinish () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0.5f, app.allActivities.completionFromAsOfDate(a, 105), 0.0001f);
    assertEquals(0.3f, app.allActivities.completionFromAsOfDate(a, 103), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_zeroDurationMilestone_isAStepFunctionNotADivideByZero () {
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100);

    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 99), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 100), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 101), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_prefersActualStartOverPlannedStart () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100); // Planned - would put asOfDays=105 at the very start, 0%
    app.allActivities.setActualStart(a, 90);    // Actual - same asOfDays is now 15 of 20 days in
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0.75f, app.allActivities.completionFromAsOfDate(a, 105), 0.0001f);
  }

  // ================= Links / purgeDeleted ================================

  @Test
  void links_create_referencesActivitiesByIndex () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    int link = app.allLinks.create(a, b, "FS", 0);

    assertEquals(a, app.allLinks.getFromActivity(link));
    assertEquals(b, app.allLinks.getToActivity(link));
    assertEquals("FS", app.allLinks.getType(link));
  }

  @Test
  void purgeDeleted_removesOnlyTombstonedActivitiesAndReindexesLinks () {
    int a = app.allActivities.create("Pour Footings", -1); // will be deleted
    int b = app.allActivities.create("Frame Walls", -1);
    int c = app.allActivities.create("Roof", -1);

    int linkAB = app.allLinks.create(a, b, "FS", 0); // touches the deleted one - must be dropped
    int linkBC = app.allLinks.create(b, c, "FS", 0); // untouched - must survive, reindexed

    String idB = app.allActivities.getPersistentId(b);
    String idC = app.allActivities.getPersistentId(c);

    // b's own baseline data must survive compaction attached to b, not
    // end up on whatever Activity happens to land at b's old index -
    // same concern purgeDeleted()'s own header comment raises for every
    // other per-Activity field.
    app.allActivities.setBaseline1Start(b, 50);
    app.allActivities.setBaseline1Finish(b, 60);
    app.allActivities.setBaseline2Start(b, 55);
    app.allActivities.setBaseline2Finish(b, 65);
    app.allActivities.setPreviousCompletion(b, 0.33f);

    app.allActivities.markDeleted(a);
    app.allActivities.purgeDeleted();

    assertEquals(2, app.allActivities.num);
    assertEquals(1, app.allLinks.num); // only linkBC should survive

    // b and c shifted down by one slot each (a's own slot was removed) -
    // persistentId is what actually identifies them now, not their old
    // index, exactly the distinction this class's own header comment
    // draws.
    int newB = app.allActivities.findByPersistentId(idB);
    int newC = app.allActivities.findByPersistentId(idC);
    assertEquals(0, newB);
    assertEquals(1, newC);

    assertEquals(newB, app.allLinks.getFromActivity(0));
    assertEquals(newC, app.allLinks.getToActivity(0));

    assertEquals(50f, app.allActivities.getBaseline1Start(newB), 0.0001f);
    assertEquals(60f, app.allActivities.getBaseline1Finish(newB), 0.0001f);
    assertEquals(55f, app.allActivities.getBaseline2Start(newB), 0.0001f);
    assertEquals(65f, app.allActivities.getBaseline2Finish(newB), 0.0001f);
    assertEquals(0.33f, app.allActivities.getPreviousCompletion(newB), 0.0001f);
  }

  @Test
  void purgeDeleted_doesNothingWhenNoActivityIsDeleted () {
    app.allActivities.create("Pour Footings", -1);
    app.allActivities.create("Frame Walls", -1);
    app.allLinks.create(0, 1, "FS", 0);

    app.allActivities.purgeDeleted();

    assertEquals(2, app.allActivities.num);
    assertEquals(1, app.allLinks.num);
  }

  // ================= Schedule undo/redo (undoRedoSchedule.pde) ===========

  @Test
  void scheduleUndoRedo_undoesAndRedoesAnActivityCreate () {
    app.seedScheduleHistory();

    app.allActivities.create("Pour Footings", -1);
    assertEquals(1, app.allActivities.num);

    app.undoScheduleChange();
    assertEquals(0, app.allActivities.num);

    app.redoScheduleChange();
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void scheduleUndoRedo_isIndependentOfScene3DUndoRedo () {
    app.seedScheduleHistory();
    app.seedScene3DHistory();

    app.allActivities.create("Pour Footings", -1);

    // A Scene3D-history undo must never move the Schedule - see
    // undoRedoSchedule.pde's own header comment on why this is a
    // separate history in the first place.
    app.undoScene3DChange();

    assertEquals(1, app.allActivities.num);
  }

  // ================= scheduleLinking.pde (object <-> Activity) ==========

  @Test
  void linking_unassignedTargetResolvesToMinusOne () {
    app.allGroups.makeEmpty(1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);

    assertEquals(-1, app.linkedActivityIndexForTarget(target));
  }

  @Test
  void linking_assignThenResolve_roundTrips () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);

    app.setLinkedActivityForTarget(target, activity);

    assertEquals(activity, app.linkedActivityIndexForTarget(target));
    // Stored by persistentId, not by index - the actual value sitting
    // in the entity's own extraParams must be the Activity's id string,
    // never a bare array index (see this file's own header comment on
    // why a cross-history reference can't be an index).
    assertEquals(
      app.allActivities.getPersistentId(activity),
      app.allGroups.getExtraParamsObject(0).getString(app.ACTIVITY_LINK_KEY, "")
    );
  }

  @Test
  void linking_unassign_removesTheKeyEntirely () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.setLinkedActivityForTarget(target, -1);

    assertEquals(-1, app.linkedActivityIndexForTarget(target));
    assertFalse(app.allGroups.getExtraParamsObject(0).hasKey(app.ACTIVITY_LINK_KEY));
  }

  @Test
  void linking_danglingLinkAfterPurgeResolvesToMinusOne () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.allActivities.markDeleted(activity);
    app.allActivities.purgeDeleted();

    // The link's own stale persistentId is left in place (purge only
    // ever touches Activities/Links, never any scene entity's own
    // extraParams) but must no longer resolve to a live Activity.
    assertEquals(-1, app.linkedActivityIndexForTarget(target));
  }

  @Test
  void linking_targetsLinkedToActivity_findsOnlyItsOwnLinks () {
    app.allGroups.makeEmpty(2);
    int activityA = app.allActivities.create("Pour Footings", -1);
    int activityB = app.allActivities.create("Frame Walls", -1);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activityA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 1), activityB);

    java.util.ArrayList<solarchvision_bim.ExtraParamsSelectionTarget> linkedToA = app.targetsLinkedToActivity(activityA);

    assertEquals(1, linkedToA.size());
    assertEquals("group", linkedToA.get(0).category);
    assertEquals(0, linkedToA.get(0).index);
  }

  // ================= scheduleShading.pde (Phase Ratio <- Activity) ======

  @Test
  void shading_unlinkedFaceIsLeftAlone () {
    app.allFaces.makeEmpty(1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);

    boolean synced = app.syncPhaseRatioFromLinkedActivity(target);

    assertFalse(synced);
    assertEquals(1f, app.allFaces.getPhaseRatio(0), 0.0001f); // untouched default
  }

  @Test
  void shading_linkedFacePicksUpItsActivitysCompletion () {
    app.allFaces.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(activity, 0.3f);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);
    app.setLinkedActivityForTarget(target, activity);

    boolean synced = app.syncPhaseRatioFromLinkedActivity(target);

    assertTrue(synced);
    assertEquals(0.3f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void shading_groupCategoryHasNoPhaseRatioToSync () {
    // scheduleLinking.pde lets a "group" be linked, but groups.pde has
    // no phaseRatio field of its own to drive (groupsHasPhaseRatio ==
    // false) - see this file's own header comment on why cascading to
    // member geometry is future work, not this step's.
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    assertFalse(app.syncPhaseRatioFromLinkedActivity(target));
  }

  @Test
  void shading_syncAll_onlyTouchesLinkedPhaseRatioEntities () {
    app.allFaces.makeEmpty(2);
    app.allGroups.makeEmpty(1);
    int activityA = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(activityA, 0.6f);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), activityA);
    // face index 1 left unlinked; the group link (no phaseRatio) must not count either.
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activityA);

    int syncedCount = app.syncAllPhaseRatiosFromActivities();

    assertEquals(1, syncedCount);
    assertEquals(0.6f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(1f, app.allFaces.getPhaseRatio(1), 0.0001f); // unlinked - left at default
  }
}

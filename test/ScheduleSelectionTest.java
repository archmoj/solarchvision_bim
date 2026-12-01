import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// scheduleSelection.pde - "select every entity whose linked Activity is
// in progress", the selection counterpart to scheduleShading.pde's own Phase
// Ratio sync (ScheduleTest.java's own "Group-link cascade" section, just
// above its own "scheduleShading.pde (Phase Ratio <- As-Of Date, "4D")"
// one, is the direct precedent this file mirrors: same direct-link vs.
// Group-cascade precedence, same fixtures, just asserting a REPLACED
// selection array instead of a written phaseRatio value).
class ScheduleSelectionTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= selectInProgressEntitiesOfCategory - direct links =====

  @Test
  void selectsOnlyTheDirectlyLinkedFaceWhoseActivityIsInProgress () {
    app.allFaces.makeEmpty(2);
    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);
    // face index 1 left unlinked entirely.

    int count = app.selectInProgressEntitiesOfCategory("face", 15); // strictly between 10 and 20

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void excludesADirectlyLinkedFaceWhoseActivityIsNotInProgressAtTheGivenDate () {
    app.allFaces.makeEmpty(1);
    int notYetStarted = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(notYetStarted, 10);
    app.allActivities.setScheduleFinish(notYetStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), notYetStarted);

    int count = app.selectInProgressEntitiesOfCategory("face", 5); // before scheduleStart

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void replacesWhateverWasSelectedBefore_notAnAddToOrToggle () {
    app.allFaces.makeEmpty(3);
    app.Select3D.faceSelection = new int[]{ 1, 2 }; // some unrelated prior selection

    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);

    app.selectInProgressEntitiesOfCategory("face", 15);

    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection); // 1 and 2 are gone, even though neither is linked at all
  }

  @Test
  void switchesTheCurrentObjectCategory_sameAsAnyOtherSelectCommand () {
    app.allSolids.makeEmpty(1); // some unrelated prior/default category
    app.allFaces.makeEmpty(1);
    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);

    app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(app.ObjectCategory.FACE, app.currentObjectCategory);
  }

  @Test
  void nothingLinkedAtAll_selectsNothing () {
    app.allFaces.makeEmpty(2);

    int count = app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void worksForGroupsToo_directLinkOnly_noCascadeToOrFromAnotherGroup () {
    // A Group is never itself a member of another Group in this
    // codebase (only Faces/Polylines/Solids/Model1Ds/Model2Ds are, via
    // groupMemberRange()) - selectInProgressEntitiesOfCategory()'s own
    // categoryHasPhaseRatio() guard skips the cascade step entirely for
    // "group", so this is judged purely by each Group's own direct
    // link, same as any other category with no link at all.
    app.allGroups.makeEmpty(2);
    int inProgress = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), inProgress);
    // group index 1 left unlinked entirely.

    int count = app.selectInProgressEntitiesOfCategory("group", 15);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void worksForSolidsToo_notJustFaces () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int inProgress = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), inProgress);

    int count = app.selectInProgressEntitiesOfCategory("solid", 15);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  // ===== Group-link cascade (same precedence as scheduleShading.pde's own
  // ===== syncGroupCascade(), mirrored by inProgressGroupCascadeForCategory()) ==

  @Test
  void linkedGroupCascadesItsOwnInProgressVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 1); // owns faces 0 and 1; face 2 is outside the group entirely

    int inProgress = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), inProgress);

    int count = app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(2, count);
    assertArrayEquals(new int[]{ 0, 1 }, app.Select3D.faceSelection); // face 2 left out - outside the group's own range
  }

  @Test
  void linkedGroupThatIsNotInProgress_cascadesExclusionToo () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);

    int notInProgress = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(notInProgress, 10);
    app.allActivities.setScheduleFinish(notInProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), notInProgress);

    int count = app.selectInProgressEntitiesOfCategory("face", 25); // after scheduleFinish - already done, not in progress

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void aDirectPerEntityLinkOutranksItsOwnGroupsCascade_evenWhenTheVerdictsDisagree () {
    app.allFaces.makeEmpty(2);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 1); // owns both faces

    int groupActivity = app.allActivities.create("Frame Walls", -1); // in progress at asOfDays=15
    app.allActivities.setScheduleStart(groupActivity, 10);
    app.allActivities.setScheduleFinish(groupActivity, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), groupActivity);

    int faceActivity = app.allActivities.create("Install Window", -1); // NOT in progress at asOfDays=15 - already finished
    app.allActivities.setScheduleStart(faceActivity, 1);
    app.allActivities.setScheduleFinish(faceActivity, 5);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), faceActivity); // more specific than the group's own cascade

    int count = app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(1, count); // face 1 (cascaded, in progress); face 0's own direct link says "not in progress", overriding the group
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection);
  }

  @Test
  void twoOverlappingGroups_theLowerIndexedGroupWins () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(2);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);
    app.allGroups.setStart_Face(1, 0);
    app.allGroups.setStop_Face(1, 0); // both groups claim the same one face

    int inProgressActivity = app.allActivities.create("Group 0 Activity", -1);
    app.allActivities.setScheduleStart(inProgressActivity, 10);
    app.allActivities.setScheduleFinish(inProgressActivity, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), inProgressActivity);

    int notInProgressActivity = app.allActivities.create("Group 1 Activity", -1);
    app.allActivities.setScheduleStart(notInProgressActivity, 1);
    app.allActivities.setScheduleFinish(notInProgressActivity, 5);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 1), notInProgressActivity);

    int count = app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(1, count); // Group 0's own cascade (in progress) claimed the face first
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void unlinkedGroupCascadesNothing () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);
    // no link set on the group at all

    int count = app.selectInProgressEntitiesOfCategory("face", 15);

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  // ================= scheduleSelectAllInProgressFaces and siblings =========
  // (scheduleMenuActions.pde) - the plain, no-argument, putAction-able
  // commands that supply the project's own current scheduleAsOfDate,
  // same "no separate date to pass" shape scheduleSyncShadingToAsOfDate()
  // itself already has.

  @Test
  void selectAllInProgressFaces_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllInProgressPolylines_usesTheProjectsOwnCurrentAsOfDate () {
    app.allPolylines.makeEmpty(1);
    int inProgress = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllInProgressSolids_usesTheProjectsOwnCurrentAsOfDate () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int inProgress = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllInProgressModel1Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int inProgress = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllInProgressModel2Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int inProgress = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllInProgressGroups_usesTheProjectsOwnCurrentAsOfDate () {
    app.allGroups.makeEmpty(1);
    int inProgress = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), inProgress);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllInProgressGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= selectCompletedEntitiesOfCategory ===================
  // (scheduleSelection.pde) - same engine, generic over
  // ActivityStatusPredicate; this section exercises the Completed
  // predicate specifically: direct link, exclusion, and the Group
  // cascade, mirroring the In Progress section's own structure above.

  @Test
  void selectCompleted_selectsOnlyTheDirectlyLinkedFaceWhoseActivityIsFinished () {
    app.allFaces.makeEmpty(2);
    int finished = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), finished);
    // face index 1 left unlinked entirely.

    int count = app.selectCompletedEntitiesOfCategory("face", 25); // at/after scheduleFinish

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_excludesADirectlyLinkedFaceWhoseActivityIsNotYetFinished () {
    app.allFaces.makeEmpty(1);
    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);

    int count = app.selectCompletedEntitiesOfCategory("face", 15); // still in progress, not yet finished

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_linkedGroupCascadesItsOwnCompletedVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int finished = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), finished);
    // No face carries its own direct link at all.

    int count = app.selectCompletedEntitiesOfCategory("face", 25);

    assertEquals(3, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_worksForGroupsToo_directLinkOnly_noCascade () {
    app.allGroups.makeEmpty(1);
    int finished = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), finished);

    int count = app.selectCompletedEntitiesOfCategory("group", 25);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= selectNotStartedEntitiesOfCategory ======================
  // Same shape again, for the Not Started predicate.

  @Test
  void selectNotStarted_selectsOnlyTheDirectlyLinkedFaceWhoseActivityHasNotStarted () {
    app.allFaces.makeEmpty(2);
    int notStarted = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), notStarted);

    int count = app.selectNotStartedEntitiesOfCategory("face", 5); // before scheduleStart

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectNotStarted_excludesADirectlyLinkedFaceWhoseActivityHasAlreadyStarted () {
    app.allFaces.makeEmpty(1);
    int inProgress = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(inProgress, 10);
    app.allActivities.setScheduleFinish(inProgress, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), inProgress);

    int count = app.selectNotStartedEntitiesOfCategory("face", 15); // already in progress

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectNotStarted_linkedGroupCascadesItsOwnNotStartedVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int notStarted = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), notStarted);

    int count = app.selectNotStartedEntitiesOfCategory("face", 5);

    assertEquals(3, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
  }

  @Test
  void selectNotStarted_worksForGroupsToo_directLinkOnly_noCascade () {
    app.allGroups.makeEmpty(1);
    int notStarted = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), notStarted);

    int count = app.selectNotStartedEntitiesOfCategory("group", 5);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= scheduleSelectAllCompleted<X> and siblings ==========
  // (scheduleMenuActions.pde) - same "no separate date to pass, uses the
  // project's own current scheduleAsOfDate" shape as the In Progress wrapper
  // tests above, one per category.

  @Test
  void selectAllCompletedFaces_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int finished = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllCompletedPolylines_usesTheProjectsOwnCurrentAsOfDate () {
    app.allPolylines.makeEmpty(1);
    int finished = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllCompletedSolids_usesTheProjectsOwnCurrentAsOfDate () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int finished = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllCompletedModel1Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int finished = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllCompletedModel2Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int finished = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllCompletedGroups_usesTheProjectsOwnCurrentAsOfDate () {
    app.allGroups.makeEmpty(1);
    int finished = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 20); // actually finished, not just past its own Finish date on faith
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), finished);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllCompletedGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= scheduleSelectAllNotStarted<X> and siblings ============

  @Test
  void selectAllNotStartedFaces_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int notStarted = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllNotStartedPolylines_usesTheProjectsOwnCurrentAsOfDate () {
    app.allPolylines.makeEmpty(1);
    int notStarted = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllNotStartedSolids_usesTheProjectsOwnCurrentAsOfDate () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int notStarted = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllNotStartedModel1Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int notStarted = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllNotStartedModel2Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int notStarted = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllNotStartedGroups_usesTheProjectsOwnCurrentAsOfDate () {
    app.allGroups.makeEmpty(1);
    int notStarted = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(notStarted, 10);
    app.allActivities.setScheduleFinish(notStarted, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), notStarted);
    app.scheduleAsOfDate = 5;

    int count = app.scheduleSelectAllNotStartedGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= selectOnHoldEntitiesOfCategory =======================
  // (scheduleSelection.pde) - the Activities.isOnHoldAsOf()-driven
  // predicate, plus the exclusion it imposes on the three predicates
  // above (In Progress/Completed/Not Started each AND their own isXAsOf() with
  // !isOnHoldAsOf() - the design decision this feature was built
  // around).

  @Test
  void selectOnHold_selectsOnlyTheDirectlyLinkedFaceWhoseActivityIsOnHold () {
    app.allFaces.makeEmpty(2);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);
    // face index 1 left unlinked entirely.

    int count = app.selectOnHoldEntitiesOfCategory("face", 15); // after suspendDate, no resume recorded

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectOnHold_excludesADirectlyLinkedFaceThatHasNeverBeenPutOnHold () {
    app.allFaces.makeEmpty(1);
    int neverHeld = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(neverHeld, 10);
    app.allActivities.setScheduleFinish(neverHeld, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), neverHeld);

    int count = app.selectOnHoldEntitiesOfCategory("face", 15);

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectOnHold_linkedGroupCascadesItsOwnOnHoldVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int onHold = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), onHold);

    int count = app.selectOnHoldEntitiesOfCategory("face", 15);

    assertEquals(3, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
  }

  @Test
  void selectOnHold_worksForGroupsToo_directLinkOnly_noCascade () {
    app.allGroups.makeEmpty(1);
    int onHold = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), onHold);

    int count = app.selectOnHoldEntitiesOfCategory("group", 15);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void selectInProgress_excludesAFaceWhoseActivityIsOnHold_evenThoughItsDatesWouldOtherwiseReadInProgress () {
    app.allFaces.makeEmpty(1);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(onHold, 10);
    app.allActivities.setScheduleFinish(onHold, 20); // dates alone say "in progress" at asOfDays=15
    app.allActivities.setSuspendDate(onHold, 12); // but it's been put on hold since day 12
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);

    assertTrue(app.allActivities.isInProgressAsOf(onHold, 15)); // the raw date-only predicate still says true...

    int count = app.selectInProgressEntitiesOfCategory("face", 15); // ...but the selection command excludes it anyway

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_excludesAFaceWhoseActivityIsOnHold_evenPastItsOwnFinishDate () {
    app.allFaces.makeEmpty(1);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(onHold, 10);
    app.allActivities.setScheduleFinish(onHold, 20);
    app.allActivities.setSuspendDate(onHold, 12); // still on hold, open-ended
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);

    int count = app.selectCompletedEntitiesOfCategory("face", 25); // well past scheduleFinish

    assertEquals(0, count); // on-hold wins over "the Finish date has passed"
  }

  @Test
  void selectNotStarted_excludesAFaceWhoseActivityIsOnHold_evenBeforeItsOwnStartDate () {
    app.allFaces.makeEmpty(1);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(onHold, 10);
    app.allActivities.setScheduleFinish(onHold, 20);
    app.allActivities.setSuspendDate(onHold, 5); // put on hold before it ever started
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);

    int count = app.selectNotStartedEntitiesOfCategory("face", 7); // before scheduleStart

    assertEquals(0, count); // on-hold wins over "not started yet"
  }

  @Test
  void selectInProgress_onceResumed_noLongerExcludesAtTheResumedAsOfDate () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 30); // pushed out by Resume in a real workflow, kept simple here
    app.allActivities.setSuspendDate(a, 12);
    app.allActivities.setResumeDate(a, 18); // closed historical window [12, 18)
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);

    int count = app.selectInProgressEntitiesOfCategory("face", 20); // after resumeDate - no longer on hold

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  // ================= scheduleSelectAllOnHold<X> and siblings =============
  // (scheduleMenuActions.pde)

  @Test
  void selectAllOnHoldFaces_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllOnHoldPolylines_usesTheProjectsOwnCurrentAsOfDate () {
    app.allPolylines.makeEmpty(1);
    int onHold = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllOnHoldSolids_usesTheProjectsOwnCurrentAsOfDate () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int onHold = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllOnHoldModel1Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int onHold = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllOnHoldModel2Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int onHold = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllOnHoldGroups_usesTheProjectsOwnCurrentAsOfDate () {
    app.allGroups.makeEmpty(1);
    int onHold = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setSuspendDate(onHold, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), onHold);
    app.scheduleAsOfDate = 15;

    int count = app.scheduleSelectAllOnHoldGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= selectDelayedEntitiesOfCategory ======================
  // (scheduleSelection.pde) - the Activities.isDelayedAsOf()-driven
  // predicate, plus the exclusion it imposes on selectCompleted... (and
  // the exclusion On Hold imposes on this one), the design decision
  // this feature was built around.

  @Test
  void selectDelayed_selectsOnlyTheDirectlyLinkedFaceWhosePastItsOwnFinishWithNoActualFinish () {
    app.allFaces.makeEmpty(2);
    int delayed = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), delayed);
    // face index 1 left unlinked entirely.

    int count = app.selectDelayedEntitiesOfCategory("face", 25); // well past scheduleFinish, never actually finished

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectDelayed_excludesADirectlyLinkedFaceThatActuallyFinished () {
    app.allFaces.makeEmpty(1);
    int finished = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(finished, 10);
    app.allActivities.setScheduleFinish(finished, 20);
    app.allActivities.setActualFinish(finished, 18); // actually finished before the Finish date even passed
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), finished);

    int count = app.selectDelayedEntitiesOfCategory("face", 25);

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectDelayed_excludesADirectlyLinkedFaceNotYetPastItsOwnFinishDate () {
    app.allFaces.makeEmpty(1);
    int onTrack = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(onTrack, 10);
    app.allActivities.setScheduleFinish(onTrack, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onTrack);

    int count = app.selectDelayedEntitiesOfCategory("face", 15); // still before scheduleFinish

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectDelayed_linkedGroupCascadesItsOwnDelayedVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int delayed = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), delayed);

    int count = app.selectDelayedEntitiesOfCategory("face", 25);

    assertEquals(3, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
  }

  @Test
  void selectDelayed_worksForGroupsToo_directLinkOnly_noCascade () {
    app.allGroups.makeEmpty(1);
    int delayed = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), delayed);

    int count = app.selectDelayedEntitiesOfCategory("group", 25);

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void selectDelayed_excludesAFaceWhoseActivityIsOnHold_evenThoughItsDatesWouldOtherwiseReadDelayed () {
    app.allFaces.makeEmpty(1);
    int onHold = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(onHold, 10);
    app.allActivities.setScheduleFinish(onHold, 20); // dates alone say "delayed" at asOfDays=25
    app.allActivities.setSuspendDate(onHold, 12); // but it's been put on hold since day 12
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), onHold);

    assertTrue(app.allActivities.isDelayedAsOf(onHold, 25)); // the raw date-only predicate still says true...

    int count = app.selectDelayedEntitiesOfCategory("face", 25); // ...but the selection command excludes it anyway

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_excludesAFaceWhoseActivityIsDelayed_evenPastItsOwnFinishDateWithNoActualFinish () {
    app.allFaces.makeEmpty(1);
    int delayed = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    // no actualFinish ever recorded.
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), delayed);

    assertTrue(app.allActivities.isCompletedAsOf(delayed, 25)); // the raw date-only predicate still says "completed"...

    int count = app.selectCompletedEntitiesOfCategory("face", 25); // ...but the selection command excludes it as Delayed instead

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCompleted_stillSelectsAFaceWhoseActivityActuallyFinished_evenLate () {
    app.allFaces.makeEmpty(1);
    int finishedLate = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(finishedLate, 10);
    app.allActivities.setScheduleFinish(finishedLate, 20);
    app.allActivities.setActualFinish(finishedLate, 30); // finished, but after its own Planned Finish
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), finishedLate);

    int count = app.selectCompletedEntitiesOfCategory("face", 35);

    assertEquals(1, count); // actually finished wins - not Delayed, however late it ran
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  // ================= scheduleSelectAllDelayed<X> and siblings ============
  // (scheduleMenuActions.pde)

  @Test
  void selectAllDelayedFaces_usesTheProjectsOwnCurrentAsOfDate () {
    app.allFaces.makeEmpty(1);
    int delayed = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllDelayedPolylines_usesTheProjectsOwnCurrentAsOfDate () {
    app.allPolylines.makeEmpty(1);
    int delayed = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllDelayedSolids_usesTheProjectsOwnCurrentAsOfDate () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int delayed = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllDelayedModel1Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int delayed = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllDelayedModel2Ds_usesTheProjectsOwnCurrentAsOfDate () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int delayed = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllDelayedGroups_usesTheProjectsOwnCurrentAsOfDate () {
    app.allGroups.makeEmpty(1);
    int delayed = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(delayed, 10);
    app.allActivities.setScheduleFinish(delayed, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), delayed);
    app.scheduleAsOfDate = 25;

    int count = app.scheduleSelectAllDelayedGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= selectCriticalEntitiesOfCategory =====================
  // (scheduleSelection.pde) - unlike every predicate above, this reads
  // ONLY the cached UI_rollout.criticalPathResult (whatever the most
  // recent scheduleComputeCriticalPath() run left there), takes no
  // asOfDays, and imposes no On-Hold/Delayed exclusion the other way
  // either - selectCriticalEntitiesOfCategory()'s own header comment on
  // why.

  @Test
  void selectCritical_selectsOnlyTheDirectlyLinkedFaceWhoseActivityIsCriticalInTheCachedResult () {
    app.allFaces.makeEmpty(2);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), solo);
    // face index 1 left unlinked entirely.
    app.scheduleComputeCriticalPath();

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectCritical_excludesADirectlyLinkedFaceWhoseActivityHasFloat () {
    app.allFaces.makeEmpty(1);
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
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), shortPath); // the one with float
    app.scheduleComputeCriticalPath();

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCritical_selectsNothingWhenCriticalPathHasNeverBeenComputed () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    // scheduleComputeCriticalPath() deliberately never called.

    assertNull(app.UI_rollout.criticalPathResult);

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCritical_selectsNothingWhenTheCachedResultHasACycle () {
    app.allFaces.makeEmpty(1);
    int a1 = app.allActivities.create("A1", -1);
    int a2 = app.allActivities.create("A2", -1);
    app.allLinks.create(a1, a2, "FS", 0);
    app.allLinks.create(a2, a1, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a1);
    app.scheduleComputeCriticalPath();
    assertTrue(app.UI_rollout.criticalPathResult.hasCycle);

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(0, count);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void selectCritical_linkedGroupCascadesItsOwnCriticalVerdictToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(3, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
  }

  @Test
  void selectCritical_worksForGroupsToo_directLinkOnly_noCascade () {
    app.allGroups.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.selectCriticalEntitiesOfCategory("group");

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void selectCritical_doesNotExcludeAFaceWhoseActivityIsAlsoOnHold_unlikeTheOtherFourCommands () {
    // Critical is orthogonal to the as-of-date status family - settled
    // design, selectCriticalEntitiesOfCategory()'s own header comment -
    // so an Activity being On Hold has no bearing on it whatsoever.
    app.allFaces.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.allActivities.setSuspendDate(solo, 1); // also on hold
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.selectCriticalEntitiesOfCategory("face");

    assertEquals(1, count); // still selected - On Hold never excludes from Critical
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  // ================= scheduleSelectAllCritical<X> and siblings ===========
  // (scheduleMenuActions.pde)

  @Test
  void selectAllCriticalFaces_usesTheCachedCriticalPathResult () {
    app.allFaces.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalFaces();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  @Test
  void selectAllCriticalPolylines_usesTheCachedCriticalPathResult () {
    app.allPolylines.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Dig Trench", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalPolylines();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.polylineSelection);
  }

  @Test
  void selectAllCriticalSolids_usesTheCachedCriticalPathResult () {
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalSolids();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllCriticalModel1Ds_usesTheCachedCriticalPathResult () {
    app.allModel1Ds.create(0, 0, 4, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Run Conduit", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model1d", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalModel1Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model1DSelection);
  }

  @Test
  void selectAllCriticalModel2Ds_usesTheCachedCriticalPathResult () {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Plant Trees", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("model2d", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalModel2Ds();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.model2DSelection);
  }

  @Test
  void selectAllCriticalGroups_usesTheCachedCriticalPathResult () {
    app.allGroups.makeEmpty(1);
    int c = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(c, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), solo);
    app.scheduleComputeCriticalPath();

    int count = app.scheduleSelectAllCriticalGroups();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  // ================= filterNonCriticalFromCurrentSelection ===================
  // (scheduleSelection.pde) - narrows whatever is ALREADY selected, across
  // however many categories at once, rather than replacing one category's
  // whole selection the way every selectXEntitiesOfCategory() above does.

  @Test
  void filterNonCriticalFromSelection_narrowsAMixedSelectionAcrossCategoriesToOnlyTheCriticalLinkedEntities () {
    app.allFaces.makeEmpty(2);
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int cal = app.scheduleCreateCalendar();
    int criticalActivity = app.allActivities.create("Critical", -1);
    app.allActivities.setScheduleStart(criticalActivity, 0);
    app.allActivities.setScheduleFinish(criticalActivity, app.allCalendars.addWorkingDays(cal, 0, 3));
    int floatActivity = app.allActivities.create("Short", -1);
    app.allActivities.setScheduleStart(floatActivity, 0);
    app.allActivities.setScheduleFinish(floatActivity, app.allCalendars.addWorkingDays(cal, 0, 2));
    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 2000);
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(cal, 2000, 1));
    app.allLinks.create(criticalActivity, join, "FS", 0);
    app.allLinks.create(floatActivity, join, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), criticalActivity);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), floatActivity); // has float - not critical
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), criticalActivity);
    app.scheduleComputeCriticalPath();

    app.Select3D.faceSelection = new int[]{ 0, 1 };
    app.Select3D.solidSelection = new int[]{ 0 };

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(2, remaining);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection); // face 1 dropped - not critical
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection); // kept - still critical
  }

  @Test
  void filterNonCriticalFromSelection_dropsASelectedFaceWithNoActivityLinkAtAll () {
    app.allFaces.makeEmpty(1);
    // face 0 never linked to any Activity at all.
    app.Select3D.faceSelection = new int[]{ 0 };

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(0, remaining);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void filterNonCriticalFromSelection_keepsAFaceWithNoDirectLinkThatInheritsCriticalFromItsLinkedGroup () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int cal = app.scheduleCreateCalendar();
    int solo = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(solo, 0);
    app.allActivities.setScheduleFinish(solo, app.allCalendars.addWorkingDays(cal, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), solo);
    app.scheduleComputeCriticalPath();

    app.Select3D.faceSelection = new int[]{ 1 }; // no direct link of its own - only reachable via the Group

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(1, remaining);
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection);
  }

  @Test
  void filterNonCriticalFromSelection_neverAddsAnEntityThatWasNotAlreadySelected () {
    app.allFaces.makeEmpty(2);
    int cal = app.scheduleCreateCalendar();
    int criticalActivity = app.allActivities.create("Critical", -1);
    app.allActivities.setScheduleStart(criticalActivity, 0);
    app.allActivities.setScheduleFinish(criticalActivity, app.allCalendars.addWorkingDays(cal, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), criticalActivity);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), criticalActivity); // also critical, but never selected
    app.scheduleComputeCriticalPath();

    app.Select3D.faceSelection = new int[]{ 0 }; // only face 0 is selected to begin with

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(1, remaining);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection); // face 1 never pulled in, however critical
  }

  @Test
  void filterNonCriticalFromSelection_dropsEverythingWhenCriticalPathHasNeverBeenComputed () {
    app.allFaces.makeEmpty(1);
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, 10);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.Select3D.faceSelection = new int[]{ 0 };
    // scheduleComputeCriticalPath() deliberately never called.

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(0, remaining);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void filterNonCriticalFromSelection_dropsEverythingWhenTheCachedResultHasACycle () {
    app.allFaces.makeEmpty(1);
    int a1 = app.allActivities.create("A1", -1);
    int a2 = app.allActivities.create("A2", -1);
    app.allLinks.create(a1, a2, "FS", 0);
    app.allLinks.create(a2, a1, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a1);
    app.scheduleComputeCriticalPath();
    app.Select3D.faceSelection = new int[]{ 0 };

    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(0, remaining);
    assertArrayEquals(new int[0], app.Select3D.faceSelection);
  }

  @Test
  void filterNonCriticalFromSelection_onAnAlreadyEmptySelection_isANoOpThatReturnsZero () {
    int remaining = app.filterNonCriticalFromCurrentSelection();

    assertEquals(0, remaining);
  }

  // ================= scheduleFilterNonCriticalFromSelection (scheduleMenuActions.pde) =====

  @Test
  void scheduleFilterNonCriticalFromSelection_delegatesToFilterNonCriticalFromCurrentSelection () {
    app.allFaces.makeEmpty(2);
    int cal = app.scheduleCreateCalendar();
    int criticalActivity = app.allActivities.create("Critical", -1);
    app.allActivities.setScheduleStart(criticalActivity, 0);
    app.allActivities.setScheduleFinish(criticalActivity, app.allCalendars.addWorkingDays(cal, 0, 3));
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), criticalActivity);
    // face 1 left unlinked.
    app.scheduleComputeCriticalPath();
    app.Select3D.faceSelection = new int[]{ 0, 1 };

    int remaining = app.scheduleFilterNonCriticalFromSelection();

    assertEquals(1, remaining);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
  }

  // ================= Select All Critical / Filter Non-Critical From
  // Selection - a complex network =========================================
  // Every selectCritical_*/filterNonCriticalFromSelection_* test above
  // links a face/solid/group directly to a plain 2- or 3-Activity
  // fixture. This exercises both commands against the SAME
  // diverge-then-reconverge
  // diamond ScheduleTest.java's own
  // computeCriticalPath_diamondNetwork_divergeThenReconverge... test
  // covers at the algorithm level - checking the selection commands
  // built on top of computeCriticalPath() read a genuinely multi-hop,
  // multi-branch result correctly, not just a trivial one-join network.

  @Test
  void selectAllCriticalFaces_andFilterNonCriticalFromSelection_agreeWithEachOtherOnADiamondNetwork () {
    app.allFaces.makeEmpty(5);
    int c = app.scheduleCreateCalendar();

    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 2));

    int longBranch = app.allActivities.create("LongBranch", -1);
    app.allActivities.setScheduleStart(longBranch, 2000);
    app.allActivities.setScheduleFinish(longBranch, app.allCalendars.addWorkingDays(c, 2000, 5));

    int shortBranch = app.allActivities.create("ShortBranch", -1);
    app.allActivities.setScheduleStart(shortBranch, 3000);
    app.allActivities.setScheduleFinish(shortBranch, app.allCalendars.addWorkingDays(c, 3000, 2));

    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 4000);
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(c, 4000, 1));

    app.allLinks.create(a, longBranch, "FS", 0);
    app.allLinks.create(a, shortBranch, "FS", 0);
    app.allLinks.create(longBranch, join, "FS", 0);
    app.allLinks.create(shortBranch, join, "FS", 0);

    // face 0 -> A (critical), face 1 -> longBranch (critical), face 2 ->
    // shortBranch (NOT critical - carries the diamond's own slack),
    // face 3 -> join (critical), face 4 left entirely unlinked.
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), a);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), longBranch);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 2), shortBranch);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 3), join);
    app.scheduleComputeCriticalPath();
    assertFalse(app.UI_rollout.criticalPathResult.hasCycle);

    int selectAllCount = app.scheduleSelectAllCriticalFaces();

    assertEquals(3, selectAllCount);
    assertArrayEquals(new int[]{ 0, 1, 3 }, app.Select3D.faceSelection); // shortBranch (2) and the unlinked face (4) excluded

    // Filter Non-Critical From Selection, starting from a selection that includes EVERY
    // face (critical or not, linked or not), must land on the exact
    // same set Select All Critical just replaced it with.
    app.Select3D.faceSelection = new int[]{ 0, 1, 2, 3, 4 };

    int filterCount = app.filterNonCriticalFromCurrentSelection();

    assertEquals(3, filterCount);
    assertArrayEquals(new int[]{ 0, 1, 3 }, app.Select3D.faceSelection);
  }

  // ================= scheduleSelectImmediateSuccessors/scheduleSelectAllSuccessors
  // (scheduleMenuActions.pde) ================================================
  // Rooted at UI_rollout.currentActivityIndex, same single-Activity
  // source Put Activity On Hold/Resume Activity/Link Current Selection
  // all already use, and - unlike every selectXEntitiesOfCategory()
  // above - replace the selection across EVERY category at once rather
  // than one named category.

  @Test
  void selectImmediateSuccessors_noOpWhenNoActivityIsSelected () {
    app.allFaces.makeEmpty(1);
    app.Select3D.faceSelection = new int[]{ 0 }; // some pre-existing selection
    app.UI_rollout.currentActivityIndex = -1;

    int count = app.scheduleSelectImmediateSuccessors();

    assertEquals(0, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection); // left untouched - never even attempted
  }

  @Test
  void selectImmediateSuccessors_replacesTheWholeSelectionAcrossCategories_withOnlyTheDirectSuccessors () {
    app.allFaces.makeEmpty(2);
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int current = app.allActivities.create("Current", -1);
    int immediate = app.allActivities.create("Immediate", -1);
    int transitive = app.allActivities.create("Transitive", -1); // two hops away - NOT an immediate successor
    app.allLinks.create(current, immediate, "FS", 0);
    app.allLinks.create(immediate, transitive, "FS", 0);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), current); // the current Activity's own link - never selected
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), immediate);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), transitive); // not selected - too far for "Immediate"

    app.UI_rollout.currentActivityIndex = current;
    app.Select3D.faceSelection = new int[]{ 0 }; // some unrelated pre-existing selection, must be fully replaced

    int count = app.scheduleSelectImmediateSuccessors();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection); // face 0 (current itself) dropped, face 1 (immediate) kept
    assertArrayEquals(new int[0], app.Select3D.solidSelection); // transitive's own solid never pulled in by "Immediate"
  }

  @Test
  void selectAllSuccessors_walksTheFullTransitiveClosureAcrossCategories () {
    app.allFaces.makeEmpty(1);
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int current = app.allActivities.create("Current", -1);
    int immediate = app.allActivities.create("Immediate", -1);
    int transitive = app.allActivities.create("Transitive", -1);
    app.allLinks.create(current, immediate, "FS", 0);
    app.allLinks.create(immediate, transitive, "FS", 0);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), immediate);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), transitive); // two hops away - still included by "All"

    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllSuccessors();

    assertEquals(2, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllSuccessors_linkedGroupCascadesItsOwnSuccessorMembershipToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int current = app.allActivities.create("Current", -1);
    int successor = app.allActivities.create("Successor", -1);
    app.allLinks.create(current, successor, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), successor);
    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllSuccessors();

    // The Group itself is also directly linked to the successor, so it
    // is selected in its own right too, on top of the 3 faces its own
    // cascade pulls in - 4 total, same "the Group is a selectable
    // target too, not just a cascade source" shape every other
    // cross-category command here already has.
    assertEquals(4, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void selectAllSuccessors_onACycleBackToTheCurrentActivity_neverSelectsItsOwnLinkedEntities () {
    app.allFaces.makeEmpty(2);
    int current = app.allActivities.create("Current", -1);
    int other = app.allActivities.create("Other", -1);
    app.allLinks.create(current, other, "FS", 0);
    app.allLinks.create(other, current, "FS", 0); // cycle back to Current

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), current);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), other);
    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllSuccessors(); // must terminate, not loop forever on the cycle

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection); // face 0 (Current's own link) never included
  }

  // ================= scheduleSelectImmediatePredecessors/scheduleSelectAllPredecessors
  // (scheduleMenuActions.pde) - exact mirror of the Successors tests above,
  // walking the Links graph backward instead of forward ====================

  @Test
  void selectImmediatePredecessors_noOpWhenNoActivityIsSelected () {
    app.allFaces.makeEmpty(1);
    app.Select3D.faceSelection = new int[]{ 0 }; // some pre-existing selection
    app.UI_rollout.currentActivityIndex = -1;

    int count = app.scheduleSelectImmediatePredecessors();

    assertEquals(0, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection); // left untouched - never even attempted
  }

  @Test
  void selectImmediatePredecessors_replacesTheWholeSelectionAcrossCategories_withOnlyTheDirectPredecessors () {
    app.allFaces.makeEmpty(2);
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int transitive = app.allActivities.create("Transitive", -1); // two hops away - NOT an immediate predecessor
    int immediate = app.allActivities.create("Immediate", -1);
    int current = app.allActivities.create("Current", -1);
    app.allLinks.create(transitive, immediate, "FS", 0);
    app.allLinks.create(immediate, current, "FS", 0);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), current); // the current Activity's own link - never selected
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), immediate);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), transitive); // not selected - too far for "Immediate"

    app.UI_rollout.currentActivityIndex = current;
    app.Select3D.faceSelection = new int[]{ 0 }; // some unrelated pre-existing selection, must be fully replaced

    int count = app.scheduleSelectImmediatePredecessors();

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection); // face 0 (current itself) dropped, face 1 (immediate) kept
    assertArrayEquals(new int[0], app.Select3D.solidSelection); // transitive's own solid never pulled in by "Immediate"
  }

  @Test
  void selectAllPredecessors_walksTheFullTransitiveClosureAcrossCategories () {
    app.allFaces.makeEmpty(1);
    app.allSolids.create(0, 0, 0, 4, 1, 1, 1, 1, 1, 0, 0, 0, 0);
    int transitive = app.allActivities.create("Transitive", -1);
    int immediate = app.allActivities.create("Immediate", -1);
    int current = app.allActivities.create("Current", -1);
    app.allLinks.create(transitive, immediate, "FS", 0);
    app.allLinks.create(immediate, current, "FS", 0);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), immediate);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("solid", 0), transitive); // two hops away - still included by "All"

    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllPredecessors();

    assertEquals(2, count);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.faceSelection);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.solidSelection);
  }

  @Test
  void selectAllPredecessors_linkedGroupCascadesItsOwnPredecessorMembershipToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 2);
    int predecessor = app.allActivities.create("Predecessor", -1);
    int current = app.allActivities.create("Current", -1);
    app.allLinks.create(predecessor, current, "FS", 0);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), predecessor);
    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllPredecessors();

    // The Group itself is also directly linked to the predecessor, so it
    // is selected in its own right too, on top of the 3 faces its own
    // cascade pulls in - 4 total, same shape the Successors test above
    // already established.
    assertEquals(4, count);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.Select3D.faceSelection);
    assertArrayEquals(new int[]{ 0 }, app.Select3D.groupSelection);
  }

  @Test
  void selectAllPredecessors_onACycleBackToTheCurrentActivity_neverSelectsItsOwnLinkedEntities () {
    app.allFaces.makeEmpty(2);
    int current = app.allActivities.create("Current", -1);
    int other = app.allActivities.create("Other", -1);
    app.allLinks.create(current, other, "FS", 0);
    app.allLinks.create(other, current, "FS", 0); // cycle back to Current

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), current);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 1), other);
    app.UI_rollout.currentActivityIndex = current;

    int count = app.scheduleSelectAllPredecessors(); // must terminate, not loop forever on the cycle

    assertEquals(1, count);
    assertArrayEquals(new int[]{ 1 }, app.Select3D.faceSelection); // face 0 (Current's own link) never included
  }
}

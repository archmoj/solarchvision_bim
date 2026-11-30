import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// PARENT_SCHEDULE/CHILD_SCHEDULE_GANTT (uiRollout.pde) - the Gantt
// chart tab. Its own draw method isn't JUnit-reachable (no canvas under
// this harness, same as ScheduleExplorerTest.java's own comment), but
// all of its actual data/axis-math logic lives in scheduleGantt.pde's
// pure functions, which is what's covered here.
class GanttTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  // buildGanttRows() -------------------------------------------------

  @Test
  void buildGanttRows_emptySchedule_producesNoRows () {
    assertEquals(0, app.buildGanttRows().size());
  }

  @Test
  void buildGanttRows_collapsedWbsNodeInExplorerSense_isStillFullyExpandedHere () {
    int site = app.allWbsNodes.create("1", "Site Work", -1);
    app.allWbsNodes.create("1.1", "Excavation", site);
    app.allActivities.create("Pour Footings", site);

    // buildScheduleExplorerRows() with an empty expandedKeys set would
    // show only the one root "wbs" row - buildGanttRows() must show
    // everything regardless, since a Gantt chart has no collapse state.
    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildGanttRows();

    assertEquals(3, rows.size()); // site (wbs), Excavation (wbs), Pour Footings (activity)
    assertEquals("wbs", rows.get(0).kind);
    assertEquals("wbs", rows.get(1).kind);
    assertEquals("activity", rows.get(2).kind);
  }

  @Test
  void buildGanttRows_deletedActivity_isExcluded () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.markDeleted(a);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildGanttRows();

    assertEquals(0, rows.size()); // "No WBS" bucket only appears when non-empty
  }

  // ganttDateRangeDays() ----------------------------------------------

  @Test
  void ganttDateRangeDays_noActivities_isNull () {
    assertNull(app.ganttDateRangeDays());
  }

  @Test
  void ganttDateRangeDays_noDatesSetOnAnyActivity_isNull () {
    app.allActivities.create("Pour Footings", -1);
    assertNull(app.ganttDateRangeDays());
  }

  @Test
  void ganttDateRangeDays_deletedActivity_isIgnored () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.allActivities.markDeleted(a);

    assertNull(app.ganttDateRangeDays());
  }

  @Test
  void ganttDateRangeDays_spansScheduleStartToFinish () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);

    float[] range = app.ganttDateRangeDays();
    assertEquals(10, range[0], 0.001);
    assertEquals(20, range[1], 0.001);
  }

  @Test
  void ganttDateRangeDays_widensToIncludeABaselineOutsideTheLiveRange () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);
    app.allActivities.setBaseline1Start(a, 0); // left as "not set" (0/0 pair) - should NOT widen the range on its own
    app.allActivities.setBaseline2Start(a, 25);
    app.allActivities.setBaseline2Finish(a, 40); // slipped later than the live schedule

    float[] range = app.ganttDateRangeDays();
    assertEquals(10, range[0], 0.001);
    assertEquals(40, range[1], 0.001);
  }

  @Test
  void ganttDateRangeDays_milestoneSingleDay_stillProducesANonZeroSpan () {
    int a = app.allActivities.create("Permit Approved", -1);
    app.allActivities.setScheduleStart(a, 15);
    app.allActivities.setScheduleFinish(a, 15);

    float[] range = app.ganttDateRangeDays();
    assertEquals(15, range[0], 0.001);
    assertTrue(range[1] > range[0]); // widened by 1 day so the axis isn't zero-width
  }

  @Test
  void ganttDateRangeDays_twoActivities_takesTheirOuterBounds () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 10);
    app.allActivities.setScheduleFinish(a, 20);

    int b = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setScheduleStart(b, 18);
    app.allActivities.setScheduleFinish(b, 50);

    float[] range = app.ganttDateRangeDays();
    assertEquals(10, range[0], 0.001);
    assertEquals(50, range[1], 0.001);
  }

  // ganttXFraction() ---------------------------------------------------

  @Test
  void ganttXFraction_atEitherEnd_isZeroOrOne () {
    float[] range = { 10, 20 };
    assertEquals(0, app.ganttXFraction(10, range), 0.0001);
    assertEquals(1, app.ganttXFraction(20, range), 0.0001);
  }

  @Test
  void ganttXFraction_atMidpoint_isOneHalf () {
    float[] range = { 10, 20 };
    assertEquals(0.5, app.ganttXFraction(15, range), 0.0001);
  }

  @Test
  void ganttXFraction_outsideRange_isClamped () {
    float[] range = { 10, 20 };
    assertEquals(0, app.ganttXFraction(0, range), 0.0001);
    assertEquals(1, app.ganttXFraction(1000, range), 0.0001);
  }

  @Test
  void ganttXFraction_zeroWidthRange_doesNotDivideByZero () {
    float[] range = { 10, 10 };
    assertEquals(0, app.ganttXFraction(10, range), 0.0001);
  }

  // ganttOverallocatedDaysFlat() ---------------------------------------

  @Test
  void ganttOverallocatedDaysFlat_nullResult_isEmpty () {
    assertEquals(0, app.ganttOverallocatedDaysFlat(null).size());
  }

  @Test
  void ganttOverallocatedDaysFlat_mergesAndSortsAcrossResourcesWithoutDuplicates () {
    solarchvision_bim.ResourceOverallocationResult result = app.new ResourceOverallocationResult();
    result.numResources = 2;
    result.overallocated = new boolean[]{ true, true };
    result.peakDemand = new float[]{ 2, 2 };
    result.overallocatedDays = new java.util.ArrayList<java.util.ArrayList<Integer>>();

    java.util.ArrayList<Integer> r0Days = new java.util.ArrayList<Integer>();
    r0Days.add(12);
    r0Days.add(13);
    result.overallocatedDays.add(r0Days);

    java.util.ArrayList<Integer> r1Days = new java.util.ArrayList<Integer>();
    r1Days.add(13); // overlaps with resource 0's own day 13 - should not duplicate
    r1Days.add(5);
    result.overallocatedDays.add(r1Days);

    java.util.ArrayList<Integer> flat = app.ganttOverallocatedDaysFlat(result);

    assertEquals(3, flat.size());
    assertEquals(5, (int) flat.get(0));
    assertEquals(12, (int) flat.get(1));
    assertEquals(13, (int) flat.get(2));
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// PARENT_SCHEDULE/CHILD_SCHEDULE_ACTIVITIES (uiRollout.pde) - Phase A
// (read-only tree) of the Activities-picker plan. Its own draw method
// isn't JUnit-reachable (no canvas under this harness, same as
// SceneExplorerTest.java's own comment), but all of its actual data
// logic lives in buildScheduleExplorerRows() (scheduleExplorer.pde),
// which is what's covered here.
class ScheduleExplorerTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
  }

  private java.util.HashSet<String> noExpansion () {
    return new java.util.HashSet<String>();
  }

  @Test
  void emptySchedule_producesNoRows () {
    assertEquals(0, app.buildScheduleExplorerRows(noExpansion()).size());
  }

  @Test
  void collapsedWbsNode_showsOnlyItsOwnRow () {
    app.allWbsNodes.create("1", "Site Work", -1);
    app.allActivities.create("Pour Footings", 0);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(noExpansion());

    assertEquals(1, rows.size());
    assertEquals("wbs", rows.get(0).kind);
    assertEquals(0, rows.get(0).depth);
    assertTrue(rows.get(0).hasToggle);
    assertFalse(rows.get(0).expanded);
  }

  @Test
  void expandedWbsNode_showsChildWbsThenOwnActivities () {
    int site = app.allWbsNodes.create("1", "Site Work", -1);
    int exc = app.allWbsNodes.create("1.1", "Excavation", site);
    app.allActivities.create("Pour Footings", site);

    java.util.HashSet<String> expanded = noExpansion();
    expanded.add("wbs:" + site);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(expanded);

    // site (depth 0), then its child wbs "Excavation" (depth 1), then
    // its own Activity "Pour Footings" (depth 1) - children before
    // activities, per scheduleExplorerAppendWbsRow()'s own order.
    assertEquals(3, rows.size());
    assertEquals("wbs", rows.get(0).kind);
    assertEquals(site, rows.get(0).index);
    assertEquals("wbs", rows.get(1).kind);
    assertEquals(exc, rows.get(1).index);
    assertEquals(1, rows.get(1).depth);
    assertEquals("activity", rows.get(2).kind);
    assertEquals(1, rows.get(2).depth);
  }

  @Test
  void activityLabel_showsNameAndCompletionPercent () {
    app.allWbsNodes.create("1", "Site Work", -1);
    int a = app.allActivities.create("Pour Footings", 0);
    app.allActivities.setCompletion(a, 0.42f);

    java.util.HashSet<String> expanded = noExpansion();
    expanded.add("wbs:0");

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(expanded);

    assertEquals("Pour Footings (42%)", rows.get(1).label);
  }

  @Test
  void deletedActivity_isLeftOutOfTheTree () {
    app.allWbsNodes.create("1", "Site Work", -1);
    int a = app.allActivities.create("Pour Footings", 0);
    app.allActivities.markDeleted(a);

    java.util.HashSet<String> expanded = noExpansion();
    expanded.add("wbs:0");

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(expanded);

    assertEquals(1, rows.size()); // just the WBS header - no Activity row
  }

  @Test
  void unassignedActivity_landsInNoWbsBucket () {
    app.allActivities.create("Pour Footings", -1);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(noExpansion());

    assertEquals(2, rows.size());
    assertEquals("bucket", rows.get(0).kind);
    assertEquals("No WBS", rows.get(0).label);
    assertEquals("activity", rows.get(1).kind);
  }

  @Test
  void danglingWbsNodeIndex_landsInNoWbsBucketToo () {
    // An Activity whose own wbsNodeIndex points past the end of
    // allWbsNodes (e.g. left behind by WbsNodes having no delete/purge
    // of its own yet - wbsNodes.pde's own header comment) is treated
    // the same as a genuine -1, not silently hidden.
    app.allActivities.create("Pour Footings", 5);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(noExpansion());

    assertEquals("bucket", rows.get(0).kind);
    assertEquals(1, rows.size() - 1);
  }

  @Test
  void noWbsBucket_isOmittedWhenEveryActivityIsAssigned () {
    app.allWbsNodes.create("1", "Site Work", -1);
    app.allActivities.create("Pour Footings", 0);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(noExpansion());

    for (solarchvision_bim.ScheduleExplorerRow row : rows) {
      assertNotEquals("bucket", row.kind);
    }
  }

  @Test
  void nodeWithOutOfRangeParent_isTreatedAsARoot () {
    // ParentObjectId pointing at nothing this file ever defined -
    // importP6xml.pde's own "parentIndex not found" fallback already
    // leaves this at -1, but a hand-crafted/corrupt case (parentIndex
    // set to some other out-of-range value directly) must not simply
    // vanish from the tree either.
    app.allWbsNodes.create("1.1", "Excavation", 999);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(noExpansion());

    assertEquals(1, rows.size());
    assertEquals(0, rows.get(0).depth); // shown as its own root, not dropped
  }

  @Test
  void cyclicParentChain_stillRendersBothNodesOnce () {
    // A.parent = B, B.parent = A - neither ever has parentIndex == -1,
    // so the ordinary root-finding pass finds neither; the "everShown"
    // safety sweep (scheduleExplorerAppendWbsRow()'s own comment) must
    // still give each its own row rather than silently dropping both,
    // and - just as importantly - must not infinite-loop.
    int a = app.allWbsNodes.create("A", "A", -1);
    int b = app.allWbsNodes.create("B", "B", a);
    app.allWbsNodes.setParentIndex(a, b); // close the cycle

    java.util.HashSet<String> expanded = noExpansion();
    expanded.add("wbs:" + a);
    expanded.add("wbs:" + b);

    java.util.ArrayList<solarchvision_bim.ScheduleExplorerRow> rows = app.buildScheduleExplorerRows(expanded);

    long wbsRowCount = rows.stream().filter(r -> r.kind.equals("wbs")).count();
    assertEquals(2, wbsRowCount);
  }
}

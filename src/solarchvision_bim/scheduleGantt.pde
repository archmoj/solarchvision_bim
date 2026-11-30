// Gantt chart (PARENT_SCHEDULE/CHILD_SCHEDULE_GANTT, uiRollout.pde) - a
// project-wide, read-only timeline view over every non-deleted
// Activity, grouped by WBS exactly like the Activities tab's own tree
// (scheduleExplorer.pde), but drawn as one shared date axis with a bar
// per Activity instead of a nested, collapsible list. Same split this
// file's own sibling pure-data files (criticalPath.pde, resources.pde,
// scheduleExplorer.pde) already follow: pure data-prep lives here,
// testable directly (GanttTest.java), with no Processing drawing calls
// at all; the actual rect()/line()/text() drawing lives in
// uiRollout.pde's own drawScheduleGanttTab(), which just walks whatever
// this file returns.
//
// Never saved to the project file and nothing here mutates anything -
// same "read-only, recomputed fresh every draw" shape Critical Path's
// own drawScheduleCriticalPathTab() already has, except there's no
// explicit "Compute" trigger needed here: unlike Critical Path (an O(V+E)
// topological sort worth gating behind a button) or Resource
// Overallocation (an O(days * assignments) sweep), a Gantt chart is just
// a straight read of each Activity's own already-stored fields, cheap
// enough to recompute every frame the same way the Activities tab's own
// tree already does.

// The whole row list, fully expanded (every WBS node and every
// non-deleted Activity shown) - unlike the Activities tab's own
// collapsible tree, a Gantt chart's whole point is to show every
// Activity against one shared timeline at once, so there is no collapse
// state to respect here. Reuses buildScheduleExplorerRows() itself
// (scheduleExplorer.pde) rather than re-implementing the same WBS-walk,
// cycle-guard and "No WBS" bucket logic a second time - just feeds it a
// synthetic "every WBS node is expanded" key set instead of whatever the
// Activities tab's own real expand/collapse state (scheduleExplorerExpandedKeys,
// uiRollout.pde) currently holds.
ArrayList<ScheduleExplorerRow> buildGanttRows () {
  java.util.HashSet<String> allExpanded = new java.util.HashSet<String>();
  for (int i = 0; i < allWbsNodes.num; i++) allExpanded.add("wbs:" + i);
  return buildScheduleExplorerRows(allExpanded);
}

// [minDay, maxDay] across every non-deleted Activity's own
// scheduleStart/scheduleFinish AND both baseline slots - a baseline bar
// lying outside the live schedule's own range (e.g. the project has
// slipped later than originally planned) still has to fit on the axis
// rather than being silently clipped, so all three pairs feed the same
// range. Each pair uses the exact "0 on both ends means not set"
// convention resources.pde's own computeResourceOverallocation() (and
// this class's own header comment) already establishes - a single 0
// (only Start or only Finish, not both) is still a real date, same as
// everywhere else in this codebase; a milestone Activity (Start ==
// Finish, both non-zero) is a legitimate single-day pair too.
// Returns null when no Activity has any date set at all - the "nothing
// to show yet" case drawScheduleGanttTab() turns into its own message,
// the same shape computeCriticalPath()'s own empty/hasCycle cases
// already get turned into messages by drawScheduleCriticalPathTab().
float[] ganttDateRangeDays () {
  boolean any = false;
  float minDay = 0, maxDay = 0;

  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;

    float[][] pairs = {
      { allActivities.getScheduleStart(a), allActivities.getScheduleFinish(a) },
      { allActivities.getBaseline1Start(a), allActivities.getBaseline1Finish(a) },
      { allActivities.getBaseline2Start(a), allActivities.getBaseline2Finish(a) }
    };

    for (float[] p : pairs) {
      if (p[0] == 0 && p[1] == 0) continue; // "not set" - see this function's own header comment

      float lo = min(p[0], p[1]);
      float hi = max(p[0], p[1]);
      if (!any) {
        minDay = lo;
        maxDay = hi;
        any = true;
      } else {
        minDay = min(minDay, lo);
        maxDay = max(maxDay, hi);
      }
    }
  }

  if (!any) return null;
  if (maxDay <= minDay) maxDay = minDay + 1; // avoid a zero-width axis for a single-day/single-milestone project
  return new float[]{ minDay, maxDay };
}

// Maps a day-count to a 0..1 fraction of the way across [range[0],
// range[1]] - the one piece of axis math shared by every bar, baseline
// bar, dependency-arrow endpoint and overallocation tick
// drawScheduleGanttTab() draws, kept here so it's covered by the same
// tests as the range computation above rather than hand-verified only
// visually. Clamped to 0..1 so a date that - despite ganttDateRangeDays()'s
// own best effort - still falls outside the axis (can't currently
// happen given how that range is built, but a future caller passing its
// own narrower range should degrade to "pinned at the edge" rather than
// draw off-panel) never produces a wild x position.
float ganttXFraction (float day, float[] range) {
  float span = range[1] - range[0];
  if (span <= 0) return 0;
  return constrain((day - range[0]) / span, 0, 1);
}

// Every day, across every Resource, that computeResourceOverallocation()'s
// own result flagged as overallocated - deduplicated and sorted, so
// drawScheduleGanttTab() can draw one axis tick per overallocated day
// rather than one per (day, Resource) pair (a day two Resources are both
// overallocated on would otherwise draw twice, overlapping). null result
// (not yet computed this session, same as Critical Path's own
// criticalPathResult) yields an empty list, not an error - the axis
// simply draws no overallocation ticks until someone runs Check Resource
// Overallocation, the same "nothing to show yet, not broken" shape as
// this file's own ganttDateRangeDays() returning null.
ArrayList<Integer> ganttOverallocatedDaysFlat (ResourceOverallocationResult result) {
  java.util.TreeSet<Integer> days = new java.util.TreeSet<Integer>();
  if (result != null) {
    for (ArrayList<Integer> perResource : result.overallocatedDays) {
      for (int d : perResource) days.add(d);
    }
  }
  return new ArrayList<Integer>(days);
}

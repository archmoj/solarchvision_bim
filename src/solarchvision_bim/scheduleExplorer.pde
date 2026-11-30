// Schedule Explorer (PARENT_SCHEDULE/CHILD_SCHEDULE_ACTIVITIES,
// uiRollout.pde) - a read tree over the WBS hierarchy (wbsNodes.pde)
// with each WBS node's own Activities (activities.pde) nested under it,
// plus a "No WBS" bucket for any Activity with no (or no longer valid)
// wbsNodeIndex. Same split as sceneExplorer.pde's own buildSceneExplorerRows():
// this file is pure data - no drawing, no mouse/keyboard state, directly
// testable (ScheduleExplorerTest.java) - uiRollout.pde's own
// drawScheduleActivitiesTab() just walks whatever this returns and draws
// each row, reusing drawSceneExplorerRow() itself (that widget has no
// Scene3D-specific logic in it at all - a label, an optional expand
// toggle, and a highlight color keyed off a plain 0/1/2 state - so it's
// reused here unmodified rather than duplicated).
//
// A WBS node's own expand toggle reveals BOTH its child WBS nodes and
// its own Activities at once, in that order - there is no separate
// "N Activities" count-row the way Scene Explorer's own category rows
// work, since a WBS node (unlike "Faces"/"Polylines"/...) is not itself
// a category spanning several different child kinds, just the one.
//
// v1 scope (Phase A of the Activities-picker plan): read-only - a row
// click selects it (becomes "current"), nothing here edits a WBS node's
// or Activity's own fields or creates/deletes anything. Editing
// (Phase B) and create/tombstone/purge (Phase C) build on top of this
// same tree, unchanged.

// Every non-deleted Activity is either "wbs" (kind="activity", under a
// real WBS node) or ends up in the "No WBS" bucket (kind="bucket") -
// tombstoned Activities (Activities.isDeleted()) are left out of the
// tree entirely, the same way a purged one already would be; nothing
// here shows a deleted-but-not-yet-purged count (that's Phase C's own
// concern, once there's a Purge action for it to sit next to).
class ScheduleExplorerRow {
  String label;
  int depth;
  String kind; // "wbs", "activity", or "bucket" (the "No WBS" header - not itself a real WbsNodes/Activities entry)
  int index;   // meaningful only when kind is "wbs" or "activity"; -1 for "bucket"
  boolean hasToggle;
  String expandKey;
  boolean expanded;

  ScheduleExplorerRow (String label, int depth, String kind, int index, boolean hasToggle, String expandKey, boolean expanded) {
    this.label = label;
    this.depth = depth;
    this.kind = kind;
    this.index = index;
    this.hasToggle = hasToggle;
    this.expandKey = expandKey;
    this.expanded = expanded;
  }
}

// "<code> <name>" when a code is set (WBS elements are conventionally
// identified by their own short code - importP6xml.pde's own WBS Code
// field, same convention), falling back to the bare name when there's
// no code at all (every WBS node created by hand through a future
// "New WBS" action, before this app has its own code-numbering scheme
// of its own).
String scheduleExplorerWbsLabel (int wbsIndex) {
  String code = allWbsNodes.getCode(wbsIndex);
  String name = allWbsNodes.getName(wbsIndex);
  return (code.length() > 0) ? (code + " " + name) : name;
}

// "<name> (<completion>%)" - the one field worth showing at a glance in
// the tree itself (everything else - status, dates - belongs in the
// Selected Activity detail panel, Phase B); 0% is still shown rather
// than omitted, since "no progress yet" is itself useful at-a-glance
// information, not a default to hide.
String scheduleExplorerActivityLabel (int activityIndex) {
  int percent = round(allActivities.getCompletion(activityIndex) * 100);
  return allActivities.getName(activityIndex) + " (" + percent + "%)";
}

// Recursively appends wbsIndex's own row, then - only while expanded -
// every child WBS node (by Scene3D array order; no reordering support
// yet, same v1 scope as every other new-this-session piece) followed by
// every Activity whose own wbsNodeIndex is wbsIndex.
//
// visiting guards against a cyclic parentIndex chain (A's parent is B,
// B's parent is A) - nothing currently in WbsNodes.pde/importP6xml.pde
// prevents one from being created (a corrupt import, or extraParams
// edited by hand through the console), and an unguarded recursion over
// one would never terminate. A node already on the current path is
// simply not descended into again - it still gets its own row once, at
// whichever depth first reached it, same tolerant "don't crash on bad
// data" spirit as p6xmlParseDateToDays()'s own catch-and-default.
//
// everShown is separate from visiting (which only tracks the CURRENT
// recursion path, and is emptied again as each path unwinds): it
// accumulates every WBS index this call has rendered a row for at all,
// across the whole tree, so buildScheduleExplorerRows() below can tell
// which nodes a pure cycle (every node's own parentIndex valid, but
// forming a loop with no node left at parentIndex==-1 for its own
// root-finding pass to ever reach) left completely unrendered, and give
// each of those its own synthetic-root row instead of silently
// dropping that whole subtree from the explorer.
void scheduleExplorerAppendWbsRow (
  ArrayList<ScheduleExplorerRow> rows, int wbsIndex, int depth,
  java.util.HashSet<String> expandedKeys, java.util.HashSet<Integer> visiting, java.util.HashSet<Integer> everShown
) {
  if (visiting.contains(wbsIndex)) return;
  visiting.add(wbsIndex);
  everShown.add(wbsIndex);

  String expandKey = "wbs:" + wbsIndex;
  boolean expanded = expandedKeys.contains(expandKey);
  rows.add(new ScheduleExplorerRow(scheduleExplorerWbsLabel(wbsIndex), depth, "wbs", wbsIndex, true, expandKey, expanded));

  if (expanded) {
    for (int i = 0; i < allWbsNodes.num; i++) {
      if (allWbsNodes.getParentIndex(i) == wbsIndex) {
        scheduleExplorerAppendWbsRow(rows, i, depth + 1, expandedKeys, visiting, everShown);
      }
    }
    for (int a = 0; a < allActivities.num; a++) {
      if (allActivities.isDeleted(a)) continue;
      if (allActivities.getWbsNodeIndex(a) == wbsIndex) {
        rows.add(new ScheduleExplorerRow(scheduleExplorerActivityLabel(a), depth + 1, "activity", a, false, null, false));
      }
    }
  }

  visiting.remove(wbsIndex); // leaving this path - a sibling subtree may legitimately re-reach wbsIndex's own ancestors
}

// true when wbsIndex is a real, in-range, already-created WBS node -
// shared by this file's own root-finding loop (below) and by whatever
// a future "WBS" dropdown (Phase B/C) uses to validate a chosen parent,
// so a dangling/out-of-range wbsNodeIndex (the only way an Activity
// should ever end up in the "No WBS" bucket, below, besides a
// genuine -1) is recognized consistently in one place.
boolean scheduleExplorerIsValidWbsIndex (int wbsIndex) {
  return wbsIndex >= 0 && wbsIndex < allWbsNodes.num;
}

// The whole tree, top to bottom: every root WBS node (parentIndex == -1,
// OR an out-of-range parentIndex - scheduleExplorerIsValidWbsIndex()
// above - treated the same way rather than silently dropping that
// node from the tree entirely), each with its own nested subtree, then
// any WBS node a pure parentIndex cycle left completely unreached by
// that first pass (scheduleExplorerAppendWbsRow()'s own "everShown"
// comment explains why), each given its own synthetic-root row the
// same way, then a "No WBS" bucket (only shown when non-empty, same
// showEvenIfEmpty=false convention as Scene Explorer's own "Ungrouped")
// for every non-deleted Activity whose own wbsNodeIndex isn't a valid
// WBS node.
ArrayList<ScheduleExplorerRow> buildScheduleExplorerRows (java.util.HashSet<String> expandedKeys) {
  ArrayList<ScheduleExplorerRow> rows = new ArrayList<ScheduleExplorerRow>();
  java.util.HashSet<Integer> visiting = new java.util.HashSet<Integer>();
  java.util.HashSet<Integer> everShown = new java.util.HashSet<Integer>();

  for (int i = 0; i < allWbsNodes.num; i++) {
    int parent = allWbsNodes.getParentIndex(i);
    if (parent == -1 || !scheduleExplorerIsValidWbsIndex(parent)) {
      scheduleExplorerAppendWbsRow(rows, i, 0, expandedKeys, visiting, everShown);
    }
  }
  for (int i = 0; i < allWbsNodes.num; i++) {
    if (!everShown.contains(i)) {
      scheduleExplorerAppendWbsRow(rows, i, 0, expandedKeys, visiting, everShown);
    }
  }

  ArrayList<Integer> unassigned = new ArrayList<Integer>();
  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;
    if (!scheduleExplorerIsValidWbsIndex(allActivities.getWbsNodeIndex(a))) {
      unassigned.add(a);
    }
  }
  if (unassigned.size() > 0) {
    rows.add(new ScheduleExplorerRow("No WBS", 0, "bucket", -1, false, null, false));
    for (int a : unassigned) {
      rows.add(new ScheduleExplorerRow(scheduleExplorerActivityLabel(a), 1, "activity", a, false, null, false));
    }
  }

  return rows;
}

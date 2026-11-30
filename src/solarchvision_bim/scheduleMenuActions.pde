// Shared one-shot Schedule actions - used by BOTH the Schedule rollout
// tab's own buttons (uiRollout.pde's own drawScheduleActivitiesTab()/
// drawScheduleSelectedActivityTab()) and the top menu bar's new
// "Schedule" tab (uiMenuBar.pde/actions.pde), so the two entry points
// can never drift out of sync with each other - each function here is
// exactly the logic that used to live inline in uiRollout.pde's own
// click handlers, moved out rather than rewritten, with uiRollout.pde's
// own handlers now calling these instead of duplicating them.
//
// Each operates on UI_rollout's own "currently selected" Activity/WBS
// pointers (currentActivityIndex/currentWbsNodeIndex/
// currentScheduleSelectionKind) - the same implicit-selection model
// Edit's own "Clone Selection (Identical)" menu item already uses for
// Select3D's current selection, rather than taking an explicit argument
// no menu item has any way to supply.
//
// A rollout button simply doesn't draw itself when its own guard fails
// (e.g. "New Child WBS" only appears once some WBS node is selected); a
// menu item has no "hide" equivalent, so each guard below instead prints
// a short displayDirective() explaining why nothing happened - the same
// feedback shape undoScheduleChange()/redoScheduleChange()
// (undoRedoSchedule.pde) already use at their own history-boundary
// no-op.
//
// NOT HERE - stay rollout-only (uiRollout.pde): WBS reparenting, Link
// creation/removal, and Activity/WBS field editing (Name/Status/
// Completion/dates/Code) - each needs either a second, separately-chosen
// target or free-text/numeric entry mid-action, which nothing in the top
// menu bar supports (no existing menu item works that way either).

void scheduleCreateRootWbs () {
  int created = allWbsNodes.create("", "New WBS", -1);
  UI_rollout.currentWbsNodeIndex = created;
  UI_rollout.currentScheduleSelectionKind = "wbs";
  UI_rollout.revise();
}

void scheduleCreateChildWbsUnderCurrent () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num;
  if (!hasCurrentWbs) {
    displayDirective("New Child WBS: select a WBS node first.");
    return;
  }

  int created = allWbsNodes.create("", "New WBS", UI_rollout.currentWbsNodeIndex);
  UI_rollout.scheduleExplorerExpandedKeys.add("wbs:" + UI_rollout.currentWbsNodeIndex); // reveal the new child immediately, same reasoning as the "No WBS" bucket being auto-shown once non-empty
  UI_rollout.currentWbsNodeIndex = created;
  UI_rollout.currentScheduleSelectionKind = "wbs";
  UI_rollout.revise();
}

void scheduleCreateActivityUnderCurrentSelection () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num;
  int wbsForNewActivity = (UI_rollout.currentScheduleSelectionKind.equals("wbs") && hasCurrentWbs) ? UI_rollout.currentWbsNodeIndex : -1;

  int created = allActivities.create("New Activity", wbsForNewActivity);
  if (wbsForNewActivity >= 0) UI_rollout.scheduleExplorerExpandedKeys.add("wbs:" + wbsForNewActivity);
  UI_rollout.currentActivityIndex = created;
  UI_rollout.currentScheduleSelectionKind = "activity";
  UI_rollout.revise();
}

// Tombstone-delete (Activities.markDeleted(), activities.pde) - NOT
// Purge, see schedulePurgeDeletedActivities() below for that. Resets
// currentActivityIndex/currentScheduleSelectionKind afterward since n no
// longer appears anywhere the Schedule tab's own tree would let a person
// click back onto it.
void scheduleDeleteCurrentActivity () {
  int n = UI_rollout.currentActivityIndex;
  if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
    displayDirective("Delete Activity: select an Activity first.");
    return;
  }

  allActivities.markDeleted(n); // wraps its own begin/endScheduleChange() (activities.pde)
  UI_rollout.currentActivityIndex = -1;
  UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.revise();
}

// Promotes n's own child WbsNodes and any directly-assigned Activities
// up to n's own former parent rather than cascading the delete downward
// (wbsNodes.pde's own removeAt() header comment).
void scheduleDeleteCurrentWbs () {
  int n = UI_rollout.currentWbsNodeIndex;
  if (n < 0 || n >= allWbsNodes.num) {
    displayDirective("Delete WBS: select a WBS node first.");
    return;
  }

  allWbsNodes.removeAt(n); // wraps its own begin/endScheduleChange() (wbsNodes.pde)
  UI_rollout.currentWbsNodeIndex = -1;
  UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.scheduleReparentingWbs = false;
  UI_rollout.revise();
}

// The explicit, user-triggered action the "Manual purge" decision called
// for (activities.pde's own header comment on why tombstone+purge is
// deliberately two separate steps, the second never automatic). No
// confirmation dialog - purgeDeleted() already wraps its own write in
// beginScheduleChange()/endScheduleChange(), so Ctrl+Z undoes a purge
// the same as any other Schedule edit, immediately after - same
// established convention as every other destructive action in this app.
void schedulePurgeDeletedActivities () {
  int deletedCount = 0;
  for (int a = 0; a < allActivities.num; a++) if (allActivities.isDeleted(a)) deletedCount++;
  if (deletedCount == 0) {
    displayDirective("Purge Deleted Activities: nothing to purge.");
    return;
  }

  allActivities.purgeDeleted();
  // Every surviving Activity's own index may have shifted (purgeDeleted()'s
  // own compaction) - WbsNodes is untouched by it, so only the Activity-
  // side pointer needs clearing here.
  UI_rollout.currentActivityIndex = -1;
  if (UI_rollout.currentScheduleSelectionKind.equals("activity")) UI_rollout.currentScheduleSelectionKind = "";
  UI_rollout.revise();
}

// Undo/Redo pipeline for the Schedule (WbsNodes/Activities/Links -
// wbsNodes.pde/activities.pde/links.pde) - same two-piece shape as
// undoRedoScene3D.pde (a chronological list, scheduleHistory[0..n], plus
// a scheduleHistoryIndex marking which entry is the current live state),
// but an entirely separate, independently-stepped history: undoing a
// model change never moves the schedule, and undoing a schedule change
// never touches the model, same independence undoRedoStation.pde/
// undoRedoViewport2D.pde/undoRedoViewport3D.pde already have from
// Scene3D and from each other.
//
// WHY A SEPARATE HISTORY RATHER THAN FOLDING INTO Scene3DSnapshot:
// settled in discussion before this file was written - editing an
// Activity's own dates/completion/status doesn't touch geometry, and a
// user stepping through "undo my last few schedule edits" shouldn't
// also have to step back through unrelated geometry edits interleaved
// in the same stack (or vice versa) - the same argument that already
// justified Viewport2D/Station getting their own separate histories
// instead of living inside Scene3DSnapshot too.
//
// WHY THIS FILE FOLLOWS undoRedoScene3D.pde'S PATTERN, NOT
// undoRedoStation.pde'S: unlike STATION (mutated inline from a dozen-
// plus scattered call sites with no pre-edit boundary of its own, hence
// that file's per-frame polling/diffing approach), WbsNodes/Activities/
// Links are brand new classes whose every mutation site already wraps
// itself in beginScheduleChange()/endScheduleChange() (globalFunctions.pde)
// by construction - a real pre-edit boundary, the same thing
// beginScene3DChange() gives Scene3D. So this file uses that boundary
// directly, the same way undoRedoScene3D.pde does, rather than polling.
//
// STORAGE: reuses buildOrReuseSubtree()/Scene3DSubtreeWriter
// (undoRedoScene3D.pde) as-is - that helper and interface are already
// class-agnostic (any `to_XML(XML)` method reference matches), so
// WbsNodes/Activities/Links need no interface or dedup logic of their
// own. Same subtree-sharing behavior as Scene3D's own history: an entry
// whose state didn't actually change since the one it's superseding
// reuses that same XML object rather than paying for a duplicate.

final int MAX_UNDO_SCHEDULE = 50; // a Schedule snapshot is four small per-record XML trees, not a scene graph with vertex-heavy geometry - comfortably affords the same depth undoRedoStation.pde's/undoRedoViewport2D.pde's own MAX_UNDO_STATION/MAX_UNDO_VIEWPORT2D already use

class ScheduleSnapshot {
  XML wbsNodes;
  XML activities;
  XML links;
  XML resourceAssignments; // resources.pde's own header comment on why ResourceAssignments (unlike Resources itself) lives inside this snapshot, same as Links
}

ArrayList<ScheduleSnapshot> scheduleHistory = new ArrayList<ScheduleSnapshot>();
int scheduleHistoryIndex = -1; // -1 until seedScheduleHistory() runs once at startup

// Guards beginUndoableScheduleEdit()/commitUndoableScheduleEdit() against
// firing while a restore is already in progress - same reason
// isRestoringScene3DSnapshot exists (undoRedoScene3D.pde's own comment):
// each class's own from_XML() calls makeEmpty() first, which itself
// calls beginScheduleChange()/endScheduleChange(), so a restore alone
// would otherwise fire several begin/end pairs against a still-partially-
// restored state and stomp on scheduleHistoryIndex along the way.
boolean isRestoringScheduleSnapshot = false;

ScheduleSnapshot buildScheduleSnapshot () {

  ScheduleSnapshot previous = ((scheduleHistory != null) && (scheduleHistoryIndex >= 0) && (scheduleHistoryIndex < scheduleHistory.size()))
    ? scheduleHistory.get(scheduleHistoryIndex)
    : null;

  ScheduleSnapshot snapshot = new ScheduleSnapshot();

  snapshot.wbsNodes = buildOrReuseSubtree(allWbsNodes::to_XML, (previous == null) ? null : previous.wbsNodes);
  snapshot.activities = buildOrReuseSubtree(allActivities::to_XML, (previous == null) ? null : previous.activities);
  snapshot.links = buildOrReuseSubtree(allLinks::to_XML, (previous == null) ? null : previous.links);
  snapshot.resourceAssignments = buildOrReuseSubtree(allResourceAssignments::to_XML, (previous == null) ? null : previous.resourceAssignments);

  return snapshot;
}

// The one baseline entry that isn't "state after an edit" - same role
// seedScene3DHistory() plays for its own history. Called once from
// drawInitialFrames.pde, right alongside the other three seed*History()
// calls, and again whenever Open/Fetch replace the Schedule's own state
// wholesale (loadProject.pde's load_project(), via parse_XML_variables()'s
// own allWbsNodes/allActivities/allLinks.from_XML() calls) - a different
// project means a different schedule, so this history needs to start
// fresh from exactly that state too.
void seedScheduleHistory () {
  if (scheduleHistory == null) scheduleHistory = new ArrayList<ScheduleSnapshot>(); // see beginUndoableScene3DEdit()'s own comment (undoRedoScene3D.pde) on the same null-before-init race
  scheduleHistory.clear();
  scheduleHistory.add(buildScheduleSnapshot());
  scheduleHistoryIndex = 0;
}

void beginUndoableScheduleEdit () {
  if (isRestoringScheduleSnapshot) return;
  if ((scheduleHistory == null) || (scheduleHistoryIndex < 0)) return;

  scheduleHistory.set(scheduleHistoryIndex, buildScheduleSnapshot());
}

void commitUndoableScheduleEdit () {
  if (isRestoringScheduleSnapshot) return;
  if ((scheduleHistory == null) || (scheduleHistoryIndex < 0)) return;

  while (scheduleHistory.size() > scheduleHistoryIndex + 1) {
    scheduleHistory.remove(scheduleHistory.size() - 1);
  }

  scheduleHistory.add(buildScheduleSnapshot());
  scheduleHistoryIndex = scheduleHistory.size() - 1;

  while (scheduleHistory.size() > MAX_UNDO_SCHEDULE) {
    scheduleHistory.remove(0);
    scheduleHistoryIndex -= 1;
  }
}

void undoScheduleChange () {
  if (scheduleHistoryIndex <= 0) {
    displayDirective("Undo: no schedule change to undo.");
    return;
  }

  scheduleHistoryIndex -= 1;
  restoreProjectScheduleSnapshot(scheduleHistory.get(scheduleHistoryIndex));
}

void redoScheduleChange () {
  if (scheduleHistoryIndex >= scheduleHistory.size() - 1) {
    displayDirective("Redo: no schedule change to redo.");
    return;
  }

  scheduleHistoryIndex += 1;
  restoreProjectScheduleSnapshot(scheduleHistory.get(scheduleHistoryIndex));
}

// Same "hand each field to its matching class's own from_XML()
// directly, no rewrapping needed" shape as restoreScene3DSnapshot()
// (undoRedoScene3D.pde) - see that function's own comment.
void restoreScheduleSnapshot (ScheduleSnapshot snapshot) {
  allWbsNodes.from_XML(snapshot.wbsNodes);
  allActivities.from_XML(snapshot.activities); // before Links, same "referenced class first" ordering Groups follows relative to Faces/Polylines/...
  allLinks.from_XML(snapshot.links);
  allResourceAssignments.from_XML(snapshot.resourceAssignments); // after Activities, same reason - resourceAssignments reference an Activity by index
}

// try/finally so isRestoringScheduleSnapshot can't get stuck true and
// silently disable all future schedule undo/redo recording if
// something throws partway through a restore - same reason
// restoreProjectStationSnapshot() (undoRedoStation.pde) uses the same
// shape.
void restoreProjectScheduleSnapshot (ScheduleSnapshot snapshot) {
  isRestoringScheduleSnapshot = true;
  try {
    restoreScheduleSnapshot(snapshot);
  } finally {
    isRestoringScheduleSnapshot = false;
  }
}

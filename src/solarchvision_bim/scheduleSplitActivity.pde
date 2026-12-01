// "Split Activity" - one command, two different behaviors depending on
// whether the currently-selected Activity is On Hold
// (Activities.isCurrentlyOnHold(), activities.pde) - settled at length
// in discussion before this file was written, key decisions recorded
// here so a later reader doesn't have to re-derive them:
//
// - On Hold -> scheduleSplitOnHoldActivityIntoCompletedAndRemaining():
//   splits off the historical, already-finished portion into a new
//   "Completed" Activity, and leaves the ORIGINAL Activity as the
//   remaining, still-On-Hold piece - its own suspendDate/resumeDate are
//   left completely untouched (it was already on hold; it still is),
//   so the existing, unmodified scheduleResumeActivity()
//   ("Resume Activity") is exactly what later closes out THIS piece
//   and pushes its own finish out by the held days, same as it always
//   has. No gap/n input at all here - the cut point is simply the
//   Activity's own suspendDate (the instant it stopped being worked),
//   which already IS the boundary between "done" and "not done yet".
// - Not On Hold -> scheduleSplitActivityIntoSequentialPieces(): the
//   general-purpose version - n pieces (2..16) chained FS end-to-end,
//   a single shared gap (lag) between every consecutive pair, sized by
//   equal division of the remaining duration
//   ((totalDuration - (n-1)*gap) / n per piece, any rounding remainder
//   absorbed into the very last piece so it still lands exactly on the
//   original's own Planned Finish).
// - Both branches share the same "keep one piece as the ORIGINAL
//   Activity, spin off the rest as new Activities" philosophy
//   scheduleParallelizeActivity.pde's own Pre already established -
//   zero repointing for anything pointing at whichever end stays with
//   the original ID. They differ only in WHICH end that is: the
//   sequential branch keeps the original as the EARLIEST piece (Piece
//   1), while the On Hold branch keeps it as the LATEST piece (the
//   remaining, not-yet-done work) - because that's the piece
//   "Resume Activity" needs to keep finding at the same index/hold
//   state, not the historical leftover.
// - Any pre-existing Link where the original Activity was the
//   PREDECESSOR (fromActivity==a) is re-pointed onto the new LAST
//   piece in the sequential branch - same reasoning as
//   scheduleParallelizeActivity.pde's own Post repoint. The On Hold
//   branch needs NO repointing at all: the original Activity (now the
//   remaining piece) is still the one that ultimately finishes the
//   whole thing, its OWN finish date doesn't change here, only its
//   start moves later - a Link only ever constrains a MINIMUM start
//   (predecessor finish <= successor start), so a later start can only
//   ever be MORE comfortably satisfied, never violated.
// - Resource Assignments: duplicated onto every new piece in both
//   branches (the new Completed piece in the On Hold branch; pieces
//   2..n in the sequential branch) - the original keeps its own,
//   untouched, same precedent as scheduleParallelizeActivity.pde.
// - WBS wrapping is optional (wrapInWbs) in both branches, same shape:
//   one new WbsNode as a CHILD of whatever WbsNode the original
//   Activity already belonged to, every piece reparented under it.

void scheduleSplitActivity (int n, float gap, boolean wrapInWbs) {
  int a = UI_rollout.currentActivityIndex;
  if (a < 0 || a >= allActivities.num || allActivities.isDeleted(a)) {
    printError("Split Activity: select an Activity first.");
    return;
  }

  if (allActivities.isCurrentlyOnHold(a)) {
    scheduleSplitOnHoldActivityIntoCompletedAndRemaining(a, wrapInWbs);
  } else {
    scheduleSplitActivityIntoSequentialPieces(a, n, gap, wrapInWbs);
  }
}

// On Hold branch - see this file's own header comment.
void scheduleSplitOnHoldActivityIntoCompletedAndRemaining (int a, boolean wrapInWbs) {
  float origStart = allActivities.getScheduleStart(a);
  float suspend = allActivities.getSuspendDate(a);

  if (suspend <= origStart) {
    printError("Split Activity: this Activity hadn't started yet when it went on hold - there's no completed portion to split off.");
    return;
  }

  String origName = allActivities.getName(a);
  int origWbs = allActivities.getWbsNodeIndex(a);
  float origActualStart = allActivities.getActualStart(a);

  java.util.ArrayList<Integer> origResourceIndices = new java.util.ArrayList<Integer>();
  java.util.ArrayList<Float> origResourceUnits = new java.util.ArrayList<Float>();
  for (int r = 0; r < allResourceAssignments.num; r++) {
    if (allResourceAssignments.getActivityIndex(r) == a) {
      origResourceIndices.add(allResourceAssignments.getResourceIndex(r));
      origResourceUnits.add(allResourceAssignments.getUnits(r));
    }
  }

  beginScheduleChange();

  int groupWbs = origWbs;
  if (wrapInWbs) {
    groupWbs = allWbsNodes.create("", origName + " (Split)", origWbs);
  }

  // The new "Completed" piece - the historical, already-finished
  // portion, carved out of [origStart, suspend].
  int completed = allActivities.create(origName + " (Completed)", groupWbs);
  allActivities.setScheduleStart(completed, origStart);
  allActivities.setScheduleFinish(completed, suspend);
  allActivities.setActualStart(completed, origActualStart != 0 ? origActualStart : origStart);
  allActivities.setActualFinish(completed, suspend);
  allActivities.setCompletion(completed, 1); // completion is a 0..1 fraction (activities.pde's own setCompletion()), not 0..100
  for (int ri = 0; ri < origResourceIndices.size(); ri++) {
    allResourceAssignments.create(completed, origResourceIndices.get(ri), origResourceUnits.get(ri));
  }

  // The original Activity becomes the remaining piece - still On Hold,
  // own suspendDate/resumeDate left exactly as they already were. Only
  // its own start moves forward to where the completed work left off.
  allActivities.setScheduleStart(a, suspend);
  if (wrapInWbs) allActivities.setWbsNodeIndex(a, groupWbs);

  allLinks.create(completed, a, "FS", 0);

  endScheduleChange();
  UI_rollout.revise();
}

// Not On Hold branch - see this file's own header comment.
void scheduleSplitActivityIntoSequentialPieces (int a, int n, float gap, boolean wrapInWbs) {
  if (n < 2 || n > 16) {
    printError("Split Activity: number of pieces must be between 2 and 16.");
    return;
  }
  if (gap < 0) {
    printError("Split Activity: gap can't be negative.");
    return;
  }

  float origStart = allActivities.getScheduleStart(a);
  float origFinish = allActivities.getScheduleFinish(a);
  float totalDuration = origFinish - origStart;
  if (totalDuration <= 0) {
    printError("Split Activity: this Activity needs a positive Planned Start/Finish range before it can be split - set both dates first.");
    return;
  }

  float pieceDuration = (totalDuration - (n - 1) * gap) / n;
  if (pieceDuration <= 0) {
    printError("Split Activity: the gap is too large for " + n + " pieces across this Activity's own duration - shorten the gap or use fewer pieces.");
    return;
  }

  String origName = allActivities.getName(a);
  int origWbs = allActivities.getWbsNodeIndex(a);

  java.util.ArrayList<Integer> origResourceIndices = new java.util.ArrayList<Integer>();
  java.util.ArrayList<Float> origResourceUnits = new java.util.ArrayList<Float>();
  for (int r = 0; r < allResourceAssignments.num; r++) {
    if (allResourceAssignments.getActivityIndex(r) == a) {
      origResourceIndices.add(allResourceAssignments.getResourceIndex(r));
      origResourceUnits.add(allResourceAssignments.getUnits(r));
    }
  }
  int preExistingLinkCount = allLinks.num;

  beginScheduleChange();

  // Re-point every PRE-EXISTING Link where the original was the
  // predecessor (fromActivity==a) onto the LAST piece - same reasoning
  // as scheduleParallelizeActivity.pde's own Post repoint. The last
  // piece's own eventual index is allActivities.num + (n - 2): n - 1
  // brand-new Activities get created below (pieces 2..n), so the last
  // of them lands at allActivities.num + (n - 1) - 1.
  int lastPieceIndexToBe = allActivities.num + (n - 2);
  for (int l = 0; l < preExistingLinkCount; l++) {
    if (allLinks.getFromActivity(l) == a) {
      allLinks.setFromActivity(l, lastPieceIndexToBe);
    }
  }

  int groupWbs = origWbs;
  if (wrapInWbs) {
    groupWbs = allWbsNodes.create("", origName + " (Split)", origWbs);
  }

  // Piece 1 - the original Activity, shrunk in place.
  allActivities.setScheduleFinish(a, origStart + pieceDuration);
  if (wrapInWbs) allActivities.setWbsNodeIndex(a, groupWbs);

  int previousPiece = a;
  float previousFinish = origStart + pieceDuration;
  int lastPiece = a;
  for (int i = 2; i <= n; i++) {
    float pieceStart = previousFinish + gap;
    // The very last piece lands exactly on the original's own Planned
    // Finish, rather than previousFinish + pieceDuration again, so
    // float rounding across n divisions never leaves a tiny gap short
    // of (or past) where the whole thing is supposed to end.
    float pieceFinish = (i == n) ? origFinish : pieceStart + pieceDuration;

    int p = allActivities.create(origName + " (" + i + ")", groupWbs);
    allActivities.setScheduleStart(p, pieceStart);
    allActivities.setScheduleFinish(p, pieceFinish);
    for (int ri = 0; ri < origResourceIndices.size(); ri++) {
      allResourceAssignments.create(p, origResourceIndices.get(ri), origResourceUnits.get(ri));
    }
    allLinks.create(previousPiece, p, "FS", gap);

    previousPiece = p;
    previousFinish = pieceFinish;
    lastPiece = p;
  }

  if (lastPiece != lastPieceIndexToBe) {
    // Defensive - should be unreachable given the accounting above, but
    // an index mismatch here would silently misdirect every re-pointed
    // Link onto the wrong Activity, which is worse than a loud failure.
    printError("Split Activity: internal error - the last piece landed at a different index than expected; undo and try again.");
  }

  endScheduleChange();
  UI_rollout.revise();
}

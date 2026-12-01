// "Parallelize Activity (Fork/Join)" - turns one Activity into a pre step, n
// Activities that run in PARALLEL, and a post step that merges them
// back together, modeled on the same fork/join shape
// shadeViewport3D.pde's own parallel-chunk-then-sequential-verify pass
// already uses (and the same shape a CI pipeline's setup -> parallel
// job matrix -> teardown steps use). Confirmed at length in discussion
// before this file was written - key decisions, so a later reader
// doesn't have to re-derive them:
//
// - Pre = the ORIGINAL Activity, shrunk in place (same index, same
//   persistentId), NOT a brand-new Activity. This was deliberately
//   chosen over "tombstone the original and migrate everything onto
//   new child Activities" (the earlier, 2-piece sequential-split design
//   this evolved from): every existing Link whose toActivity is this
//   Activity (a predecessor gating its own START) and every linked
//   scene object (Faces/Polylines/Solids/Model1Ds/Model2Ds, via
//   linkedActivityIndexForTarget() - hoverOnLinkedObjects.pde/
//   scheduleMenuActions.pde) stays valid with ZERO repointing, since
//   Pre's own START never moves - only its FINISH shrinks.
// - Pre/Post overhead is ADDED ON TOP of the original's own duration,
//   not carved out of it (settled in discussion: "Do we add pre post
//   fork overheads on top of activity when parallelizing?" -> "It
//   should be added on top"). Concretely: the n parallel pieces keep
//   the ORIGINAL Activity's full, un-shrunk duration (origFinish -
//   origStart) as their own window - Pre's duration is additional time
//   BEFORE that window starts, and Post's duration is additional time
//   AFTER it ends. origStart never moves, but the overall finish (Post's
//   own finish) lands LATER than the original Activity's own origFinish
//   by exactly preDuration + postDuration. This is the opposite of an
//   earlier "carve-out" implementation that sized Pre/Post as slices OF
//   the original's existing span, which left the overall finish
//   unchanged but shrank the parallel pieces' own window - rejected
//   because real fork/join overhead (CI setup/teardown, render
//   pre/post-passes) takes real additional wall-clock, it doesn't eat
//   into the job's own budget.
// - n new Activities run in parallel, each FS from Pre (lag 0). Each
//   defaults to spanning the ENTIRE original Activity's own duration
//   (origFinish - origStart) rather than guessing an uneven split -
//   Post's own converging FS links (below) already wait for whichever
//   one actually finishes last, so there's no need to pre-divide the
//   window; the user can freely shrink/lengthen any individual piece
//   afterward with the ordinary date Spinners (drawScheduleSelectedActivityTab()).
// - Post = one new Activity, with ONE converging FS predecessor link
//   per parallel piece (a true merge/join, not a chain) - the existing
//   Critical Path forward pass (criticalPath.pde) already takes the
//   max of every predecessor's own early-finish+lag, so "wait for
//   whichever parallel piece finishes last" falls out for free, no new
//   scheduling logic needed anywhere else.
// - Any PRE-EXISTING Link that treated the original Activity as a
//   PREDECESSOR (fromActivity == a) is re-pointed onto Post instead -
//   Pre no longer represents when the work is truly finished, Post
//   does. A pre-existing Link where the original was the SUCCESSOR
//   (toActivity == a) is left alone: Pre still starts exactly where the
//   original did, so that's still exactly right.
// - Resource Assignments: the original Activity's own assignments are
//   copied onto every new piece (all n parallel pieces AND Post) as a
//   starting point - Pre keeps its own, untouched. Nothing can guess
//   how work actually splits across n unknown parallel branches, so
//   this is deliberately a copy to edit down, not an attempt to divide
//   units automatically.
// - WBS wrapping is optional (wrapInWbs) - when on, a single new WbsNode
//   is created as a CHILD of whatever WbsNode the original Activity
//   already belonged to (one level deeper, not replacing its position),
//   and Pre + every new piece are reparented under it. Cheap to do
//   either way specifically because Pre keeps its own index - there is
//   no tombstoning or Link-migration cost either way, only this one
//   wbsNodeIndex reassignment.
// - Completion/Status are deliberately left alone rather than guessed:
//   Pre keeps whatever Completion the original Activity already had
//   (now describing progress against a SHORTER window than before -
//   a known, accepted simplification, not something this command tries
//   to rescale), and every new piece defaults to 0% the same way
//   scheduleCreateActivityUnderCurrentSelection()'s own "New Activity"
//   already does (Activities.create()'s own default).

void scheduleParallelizeActivityForkJoin (int n, float prePercent, float postPercent, boolean wrapInWbs) {
  int a = UI_rollout.currentActivityIndex;
  if (a < 0 || a >= allActivities.num || allActivities.isDeleted(a)) {
    printError("Parallelize Activity: select an Activity first.");
    return;
  }
  if (n < 2 || n > 16) {
    printError("Parallelize Activity: number of parallel pieces must be between 2 and 16.");
    return;
  }
  if (prePercent < 0 || postPercent < 0) {
    printError("Parallelize Activity: Start % and Finish % must each be 0 or more.");
    return;
  }

  float origStart = allActivities.getScheduleStart(a);
  float origFinish = allActivities.getScheduleFinish(a);
  float totalDuration = origFinish - origStart;
  if (totalDuration <= 0) {
    printError("Parallelize Activity: this Activity needs a positive Planned Start/Finish range before it can be split - set both dates first.");
    return;
  }

  String origName = allActivities.getName(a);
  int origWbs = allActivities.getWbsNodeIndex(a);

  float preDuration = totalDuration * prePercent / 100.0;
  float postDuration = totalDuration * postPercent / 100.0;
  // Added on top, not carved out: the parallel pieces keep the ORIGINAL
  // Activity's own full, un-shrunk duration - see this file's header
  // comment. Always > 0 here, since totalDuration already was (checked
  // above), independently of prePercent/postPercent.
  float middleDuration = totalDuration;
  float middleStart = origStart + preDuration;
  float middleFinish = middleStart + middleDuration;

  // Snapshot the original Activity's own Resource Assignments (to copy
  // onto every new piece) and the CURRENT Link count (so the "re-point
  // every pre-existing successor Link" step below, keyed off this
  // snapshot, can never also catch the brand-new Pre->parallel/
  // parallel->Post Links this same command is about to create) - both
  // BEFORE any write below.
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

  // Re-point every PRE-EXISTING Link where the original Activity was
  // the predecessor (fromActivity==a) onto Post - see this file's own
  // header comment on why. Post doesn't exist yet at this point in the
  // function; its eventual index is exactly allActivities.num right now
  // (n parallel pieces get created first, so Post will land at
  // allActivities.num + n - computed up front so this loop can use it
  // immediately instead of coming back to patch these Links again
  // after Post is actually created).
  int postIndexToBe = allActivities.num + n;
  for (int l = 0; l < preExistingLinkCount; l++) {
    if (allLinks.getFromActivity(l) == a) {
      allLinks.setFromActivity(l, postIndexToBe);
    }
  }

  int groupWbs = origWbs;
  if (wrapInWbs) {
    groupWbs = allWbsNodes.create("", origName + " (Parallelize)", origWbs);
  }

  // Pre - the original Activity, shrunk in place.
  allActivities.setScheduleFinish(a, middleStart);
  if (wrapInWbs) allActivities.setWbsNodeIndex(a, groupWbs);

  // n parallel pieces.
  int[] parallelIndices = new int[n];
  for (int i = 0; i < n; i++) {
    int p = allActivities.create(origName + " (Parallel " + (i + 1) + ")", groupWbs);
    allActivities.setScheduleStart(p, middleStart);
    allActivities.setScheduleFinish(p, middleFinish);
    for (int ri = 0; ri < origResourceIndices.size(); ri++) {
      allResourceAssignments.create(p, origResourceIndices.get(ri), origResourceUnits.get(ri));
    }
    allLinks.create(a, p, "FS", 0);
    parallelIndices[i] = p;
  }

  // Post - the merge/join point. Its own index must land exactly at
  // postIndexToBe (computed above, before the n parallel pieces were
  // created) for the re-pointed pre-existing Links above to now be
  // correct - true as long as nothing between that computation and this
  // allActivities.create() call creates any OTHER Activity in between
  // (it doesn't: only the n parallel pieces, exactly accounted for).
  int post = allActivities.create(origName + " (Post)", groupWbs);
  if (post != postIndexToBe) {
    // Defensive - should be unreachable given the accounting above, but
    // an index mismatch here would silently misdirect every re-pointed
    // Link onto the wrong Activity, which is worse than a loud failure.
    printError("Parallelize Activity: internal error - Post landed at a different index than expected; undo and try again.");
    endScheduleChange();
    return;
  }
  allActivities.setScheduleStart(post, middleFinish);
  allActivities.setScheduleFinish(post, middleFinish + postDuration); // added on top - lands LATER than origFinish by preDuration+postDuration, not pinned to it
  for (int ri = 0; ri < origResourceIndices.size(); ri++) {
    allResourceAssignments.create(post, origResourceIndices.get(ri), origResourceUnits.get(ri));
  }
  for (int i = 0; i < n; i++) {
    allLinks.create(parallelIndices[i], post, "FS", 0);
  }

  endScheduleChange();
  UI_rollout.revise();
}

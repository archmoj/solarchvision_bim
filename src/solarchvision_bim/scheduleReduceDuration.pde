// "Attempt Write Reduce Duration Candidates From Selected WBS" / "Attempt
// Revise Schedule From Candidate": the first "Reduce X" strategy family
// discussed when Auto Schedule was renamed to Draft Schedule - Draft
// Schedule is honestly mechanical (one formula, no search); this one
// actually searches for a better schedule and is named accordingly.
// "Reduce", not "Minimize" - settled in discussion: minimize implies
// driving toward zero, which isn't a real possibility here.
//
// SCOPE, SETTLED IN DISCUSSION:
//  - Operates on a selection of ACTIVITIES in the schedule network
//    itself (via the currently selected WBS node's own subtree), not
//    on Faces/Polylines - this generalizes to every Activity, whether
//    or not it's linked to any geometry at all.
//  - The only free variable the search varies is WHICH ALREADY-
//    SCHEDULED-TOGETHER Activity goes first when two Activities with
//    no Link between them compete for the same Resource (resources.pde) -
//    Links (precedence) and every Activity's own existing duration
//    (its own calendar-aware working-day span, same definition
//    criticalPath.pde's own computeCriticalPath() already uses) are
//    both held fixed. This is NOT resource-constrained date leveling
//    happening automatically - see the next paragraph.
//  - Resources' own header comment (resources.pde) deliberately scoped
//    that class to "overallocation DETECTION ONLY... never moves an
//    Activity's own dates". This feature doesn't violate that: nothing
//    below ever writes to allActivities. computeReduceDurationCandidates()
//    only ever returns candidate dates in memory, and
//    scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs() only
//    ever writes them to a disk file. The one function that writes to
//    allActivities - scheduleAttemptReviseScheduleFromCandidateFile() -
//    is a separate, later, explicitly user-triggered action (open a
//    file, pick it), not something this search does on its own.
//  - EXTERNAL LINKS (one endpoint inside the selected subtree, the
//    other outside it): the outside Activity's own dates are a fixed
//    boundary, read directly from its own live scheduleStart/
//    scheduleFinish, never computed or moved. Only an external
//    PREDECESSOR is actually enforced as a floor on its in-subtree
//    successor's own earliest start; an external SUCCESSOR relationship
//    is not checked by the search itself - safe to leave unchecked
//    only because nothing is written to the live project until a
//    person explicitly reviews and applies one candidate file (the
//    next action, above), so a candidate that would conflict with an
//    external successor is still safe to generate; reviewing that is
//    on whoever chooses to apply it.
//
// "ATTEMPT" ON BOTH COMMAND NAMES - settled in discussion, and
// deliberately NOT applied to any other command in this codebase likewise
// named "...From Selected X": every other such command only ever no-ops
// for a reason entirely within the caller's own control (nothing
// selected, a rate left at 0) - the same category of outcome Auto
// Link.../Draft Schedule... already have, neither of which carries
// "Attempt". These two are different: a correctly-invoked Write can
// still come back with nothing because the selected subtree genuinely
// has no Resource contention worth resequencing, and a correctly-
// invoked Revise can fail because the live schedule drifted out from
// under a file written earlier (an Activity since deleted, since
// rescheduled) - neither failure means the person did anything wrong.
//
// ALGORITHM: a classic multi-priority-rule Serial Schedule Generation
// Scheme (SSGS) - one of the standard heuristics for the resource-
// constrained project scheduling problem (RCPSP, NP-hard in general;
// exhaustively searching every ordering is not attempted - SSGS with a
// handful of different priority rules is the "test various paths"
// approach, not a brute-force one). For each rule, Activities are
// placed one at a time (always the highest-priority Activity whose own
// in-subtree predecessors are already placed), each as early as its
// own precedence predecessors and already-placed Resource demand
// allow, exactly mirroring computeCriticalPath()'s own per-Link
// Early Start formula (SS/FF/SF/else-FS) and the exact same "occupancy
// is [scheduleStart, scheduleFinish] inclusive, filtered by
// isWorkingDay()" convention computeResourceOverallocation() already
// uses (resources.pde) - so this reads as the same family of
// computation the rest of Schedule already has, not a new one.

// Every WBS node index in wbsNodeIndex's own subtree, that node itself
// included - a plain BFS over WbsNodes.parentIndex (wbsNodes.pde),
// since nothing in this codebase already collects a WBS subtree (every
// existing WBS-aware command only ever reads ONE currently-selected
// node, never its descendants).
ArrayList<Integer> wbsSubtreeNodeIndexes (int wbsNodeIndex) {
  ArrayList<Integer> found = new ArrayList<Integer>();
  if (wbsNodeIndex < 0 || wbsNodeIndex >= allWbsNodes.num) return found;

  found.add(wbsNodeIndex);
  java.util.ArrayDeque<Integer> queue = new java.util.ArrayDeque<Integer>();
  queue.add(wbsNodeIndex);

  while (!queue.isEmpty()) {
    int w = queue.poll();
    for (int n = 0; n < allWbsNodes.num; n++) {
      if (allWbsNodes.getParentIndex(n) == w) {
        found.add(n);
        queue.add(n);
      }
    }
  }
  return found;
}

// Every non-deleted Activity whose own wbsNodeIndex is wbsNodeIndex
// itself or anywhere in its subtree (wbsSubtreeNodeIndexes() above) -
// "a selection of Activities on the network", picking the WBS node's
// whole subtree as that selection (settled in discussion).
ArrayList<Integer> activitiesUnderWbsSubtree (int wbsNodeIndex) {
  ArrayList<Integer> result = new ArrayList<Integer>();
  ArrayList<Integer> wbsSet = wbsSubtreeNodeIndexes(wbsNodeIndex);
  if (wbsSet.isEmpty()) return result;

  for (int a = 0; a < allActivities.num; a++) {
    if (allActivities.isDeleted(a)) continue;
    if (wbsSet.contains(allActivities.getWbsNodeIndex(a))) result.add(a);
  }
  return result;
}

// Sum of ResourceAssignments.units (resources.pde) across every
// Resource Activity a consumes - the "Most Resource-Hungry First"
// priority rule's own sort key below.
float totalResourceUnitsForActivity (int a) {
  float total = 0;
  for (int asg = 0; asg < allResourceAssignments.num; asg++) {
    if (allResourceAssignments.getActivityIndex(asg) == a) total += allResourceAssignments.getUnits(asg);
  }
  return total;
}

// One completed (or attempted) SSGS pass's own result - strategyName is
// the priority rule that produced it, makespan is the max finish across
// every Activity it placed, datesByActivity is Activity index ->
// [start, finish], in PLACEMENT order (a LinkedHashMap, not a plain
// HashMap, purely so a test iterating it sees a deterministic order -
// nothing below actually depends on that order).
class ReduceDurationCandidate {
  String strategyName;
  float makespan;
  java.util.LinkedHashMap<Integer, float[]> datesByActivity = new java.util.LinkedHashMap<Integer, float[]>();
}

// One SSGS pass over subtree, breaking ties among eligible Activities
// by ruleName. Links are read globally (not restricted to subtree) -
// an in-subtree Activity's own predecessor/successor Links are
// followed exactly as stored; a predecessor outside subtree is simply
// never found "already placed" in datesByActivity, so its own live
// scheduleStart/scheduleFinish is read directly instead (the "external
// Activity's own dates are a fixed boundary" rule, this file's own
// header comment above) - no separate bookkeeping needed for that
// distinction, it falls out of datesByActivity.containsKey() naturally.
//
// Returns null if subtree's own INTERNAL Links (both endpoints inside
// subtree) contain a cycle - same defensive "no partial result" stance
// computeCriticalPath() already takes for a cyclic network
// (criticalPath.pde's own header comment) - a cyclic selection has no
// valid SSGS pass to run at all, for any rule.
ReduceDurationCandidate runReduceDurationScheduleGenerationScheme (ArrayList<Integer> subtree, String ruleName) {

  java.util.HashSet<Integer> subtreeSet = new java.util.HashSet<Integer>(subtree);

  // Fixed duration per Activity - exactly computeCriticalPath()'s own
  // "working days between its own current start/finish" (criticalPath.pde),
  // never recomputed from area/length the way Draft Schedule does -
  // this command only ever re-times Activities, never re-sizes them.
  java.util.HashMap<Integer, Integer> duration = new java.util.HashMap<Integer, Integer>();
  // Internal predecessors only (both endpoints in subtree) - the
  // eligibility gate below; an external predecessor never gates
  // anything, it's already "known" (its own live dates, read on demand).
  java.util.HashMap<Integer, java.util.ArrayList<Integer>> internalPredsOf = new java.util.HashMap<Integer, java.util.ArrayList<Integer>>();

  for (int a : subtree) {
    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);
    int ss = (int) allActivities.getScheduleStart(a);
    int sf = (int) allActivities.getScheduleFinish(a);
    duration.put(a, max(0, allCalendars.workingDaysBetween(calendarIndex, ss, sf)));
    internalPredsOf.put(a, new java.util.ArrayList<Integer>());
  }
  for (int l = 0; l < allLinks.num; l++) {
    // Not named `from`/`to` - a newer Processing preprocessor's
    // grammar treats those bare words as reserved tokens outside a
    // plain identifier position; see scheduleLinking.pde's own header
    // note on the same fix applied there.
    int fromAct = allLinks.getFromActivity(l);
    int toAct = allLinks.getToActivity(l);
    if (subtreeSet.contains(fromAct) && subtreeSet.contains(toAct)) internalPredsOf.get(toAct).add(fromAct);
  }

  ReduceDurationCandidate result = new ReduceDurationCandidate();
  result.strategyName = ruleName;

  java.util.HashSet<Integer> scheduled = new java.util.HashSet<Integer>();
  java.util.ArrayList<Integer> remaining = new java.util.ArrayList<Integer>(subtree);
  // resourceIndex -> day -> units already committed by Activities this
  // pass has already placed - only within-subtree demand is levelled;
  // an outside Activity sharing the same Resource is out of scope for
  // this command (resources.pde's own project-wide
  // computeResourceOverallocation() is still the place that reports
  // that), same reasoning this file's own header comment gives for why
  // only a selected subtree is ever touched at all.
  java.util.HashMap<Integer, java.util.HashMap<Integer, Float>> resourceUsageByDay = new java.util.HashMap<Integer, java.util.HashMap<Integer, Float>>();

  int guardOuter = 0;
  while (!remaining.isEmpty() && guardOuter < 100000) {
    guardOuter++;

    java.util.ArrayList<Integer> eligible = new java.util.ArrayList<Integer>();
    for (int a : remaining) {
      boolean ready = true;
      for (int p : internalPredsOf.get(a)) { if (!scheduled.contains(p)) { ready = false; break; } }
      if (ready) eligible.add(a);
    }
    if (eligible.isEmpty()) return null; // cycle among subtree's own internal Links - no valid pass (this function's own header comment)

    int chosen = eligible.get(0);
    for (int a : eligible) {
      if (reduceDurationPriorityBeats(a, chosen, ruleName, duration)) chosen = a;
    }

    // Early Start from every predecessor Link into `chosen` - SS/FF/SF/
    // else-FS, exactly computeCriticalPath()'s own forward-pass formula
    // (criticalPath.pde), just reading each predecessor's own EARLY
    // dates from datesByActivity when it's an already-placed subtree
    // Activity, or its own live stored dates otherwise (external, or -
    // can't happen, guarded above - a not-yet-placed subtree Activity).
    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(chosen);
    float proposedES;
    boolean hasAnyPred = false;
    boolean hasESConstraint = false;
    boolean hasEFConstraint = false;
    float esConstraint = 0;
    float efConstraint = 0;

    for (int l = 0; l < allLinks.num; l++) {
      if (allLinks.getToActivity(l) != chosen) continue;
      int p = allLinks.getFromActivity(l);
      if (p < 0 || p >= allActivities.num || allActivities.isDeleted(p)) continue;
      hasAnyPred = true;

      float predES;
      float predEF;
      if (result.datesByActivity.containsKey(p)) {
        float[] d = result.datesByActivity.get(p);
        predES = d[0];
        predEF = d[1];
      } else {
        predES = allActivities.getScheduleStart(p);
        predEF = allActivities.getScheduleFinish(p);
      }

      String type = allLinks.getType(l);
      float lag = allLinks.getLag(l);

      if (type.equals("SS")) {
        float candidate = predES + lag;
        esConstraint = hasESConstraint ? max(esConstraint, candidate) : candidate;
        hasESConstraint = true;
      } else if (type.equals("FF")) {
        float candidate = predEF + lag;
        efConstraint = hasEFConstraint ? max(efConstraint, candidate) : candidate;
        hasEFConstraint = true;
      } else if (type.equals("SF")) {
        float candidate = predES + lag;
        efConstraint = hasEFConstraint ? max(efConstraint, candidate) : candidate;
        hasEFConstraint = true;
      } else {
        float candidate = predEF + lag;
        esConstraint = hasESConstraint ? max(esConstraint, candidate) : candidate;
        hasESConstraint = true;
      }
    }

    if (!hasAnyPred) {
      proposedES = allActivities.getScheduleStart(chosen); // network "start" node - same anchor computeCriticalPath() uses
    } else {
      float esFromES = hasESConstraint ? esConstraint : Float.NEGATIVE_INFINITY;
      float esFromEF = hasEFConstraint ? allCalendars.subtractWorkingDays(calendarIndex, (int) efConstraint, duration.get(chosen)) : Float.NEGATIVE_INFINITY;
      proposedES = max(esFromES, esFromEF);
    }

    int candidateStart = allCalendars.snapForwardToWorkingDay(calendarIndex, (int) proposedES);

    // Bump candidateStart forward, one working day at a time, until
    // every Resource `chosen` demands has spare capacity on every one
    // of its own working days in [candidateStart, candidateFinish] -
    // same inclusive-range/isWorkingDay-filtered occupancy convention
    // computeResourceOverallocation() already uses (resources.pde).
    int guardInner = 0;
    while (guardInner < 20000) {
      guardInner++;
      int candidateFinish = allCalendars.addWorkingDays(calendarIndex, candidateStart, duration.get(chosen));

      boolean feasible = true;
      for (int asg = 0; asg < allResourceAssignments.num; asg++) {
        if (allResourceAssignments.getActivityIndex(asg) != chosen) continue;
        int r = allResourceAssignments.getResourceIndex(asg);
        float units = allResourceAssignments.getUnits(asg);
        float maxAvail = allResources.getMaxAvailability(r);
        java.util.HashMap<Integer, Float> usageForR = resourceUsageByDay.get(r);

        for (int day = candidateStart; day <= candidateFinish; day++) {
          if (!allCalendars.isWorkingDay(calendarIndex, day)) continue;
          float used = (usageForR == null || !usageForR.containsKey(day)) ? 0 : usageForR.get(day);
          if (used + units > maxAvail) { feasible = false; break; }
        }
        if (!feasible) break;
      }

      if (feasible) break;
      candidateStart = allCalendars.snapForwardToWorkingDay(calendarIndex, candidateStart + 1);
    }

    int candidateFinish = allCalendars.addWorkingDays(calendarIndex, candidateStart, duration.get(chosen));

    for (int asg = 0; asg < allResourceAssignments.num; asg++) {
      if (allResourceAssignments.getActivityIndex(asg) != chosen) continue;
      int r = allResourceAssignments.getResourceIndex(asg);
      float units = allResourceAssignments.getUnits(asg);
      java.util.HashMap<Integer, Float> usageForR = resourceUsageByDay.get(r);
      if (usageForR == null) { usageForR = new java.util.HashMap<Integer, Float>(); resourceUsageByDay.put(r, usageForR); }
      for (int day = candidateStart; day <= candidateFinish; day++) {
        if (!allCalendars.isWorkingDay(calendarIndex, day)) continue;
        float used = usageForR.containsKey(day) ? usageForR.get(day) : 0;
        usageForR.put(day, used + units);
      }
    }

    result.datesByActivity.put(chosen, new float[]{ candidateStart, candidateFinish });
    scheduled.add(chosen);
    remaining.remove(Integer.valueOf(chosen));
  }

  float makespan = 0;
  boolean any = false;
  for (float[] d : result.datesByActivity.values()) {
    if (!any || d[1] > makespan) makespan = d[1];
    any = true;
  }
  result.makespan = makespan;
  return result;
}

// True if Activity a should be scheduled before Activity b under
// ruleName - a plain comparator, broken out of
// runReduceDurationScheduleGenerationScheme() above purely for
// readability. Ties always favor the lower Activity index, for the
// same determinism reason clusterEntitiesBySharedVertex()'s own BFS
// visits its start indices in order (scheduleMenuActions.pde) - this
// function being deterministic is exactly what makes a candidate
// reproducible/testable at all.
boolean reduceDurationPriorityBeats (int a, int b, String ruleName, java.util.HashMap<Integer, Integer> duration) {
  float scoreA;
  float scoreB;
  boolean higherWins;

  if (ruleName.equals("Longest Duration First")) {
    scoreA = duration.get(a); scoreB = duration.get(b); higherWins = true;
  } else if (ruleName.equals("Shortest Duration First")) {
    scoreA = duration.get(a); scoreB = duration.get(b); higherWins = false;
  } else if (ruleName.equals("Most Resource-Hungry First")) {
    scoreA = totalResourceUnitsForActivity(a); scoreB = totalResourceUnitsForActivity(b); higherWins = true;
  } else { // "Earliest Currently Scheduled First"
    scoreA = allActivities.getScheduleStart(a); scoreB = allActivities.getScheduleStart(b); higherWins = false;
  }

  if (scoreA == scoreB) return a < b;
  return higherWins ? (scoreA > scoreB) : (scoreA < scoreB);
}

// The 4 priority rules this command tries - "test various paths" from
// this file's own header comment, each one a different, principled way
// to break a resource-contention tie, not an exhaustive search of
// every ordering (which is exactly what SSGS avoids needing).
String[] REDUCE_DURATION_PRIORITY_RULES = {
  "Longest Duration First",
  "Shortest Duration First",
  "Most Resource-Hungry First",
  "Earliest Currently Scheduled First"
};

// Runs every priority rule above over wbsNodeIndex's own subtree,
// drops any candidate that fails (cycle) or doesn't actually improve on
// the subtree's own CURRENT makespan (this command only ever proposes
// something strictly better - a tying or worse candidate is exactly as
// useless as the schedule already in place), de-duplicates identical
// resulting schedules (several rules commonly agree when there's little
// or no contention to resolve), and returns what's left sorted by
// makespan ascending (rank 1 = earliest finish).
ArrayList<ReduceDurationCandidate> computeReduceDurationCandidates (int wbsNodeIndex) {
  ArrayList<ReduceDurationCandidate> result = new ArrayList<ReduceDurationCandidate>();

  ArrayList<Integer> subtree = activitiesUnderWbsSubtree(wbsNodeIndex);
  if (subtree.isEmpty()) return result;

  float currentMakespan = 0;
  boolean any = false;
  for (int a : subtree) {
    float sf = allActivities.getScheduleFinish(a);
    if (!any || sf > currentMakespan) currentMakespan = sf;
    any = true;
  }

  ArrayList<ReduceDurationCandidate> improving = new ArrayList<ReduceDurationCandidate>();
  for (String rule : REDUCE_DURATION_PRIORITY_RULES) {
    ReduceDurationCandidate c = runReduceDurationScheduleGenerationScheme(subtree, rule);
    if (c == null) continue; // cyclic internal Links - this rule can't produce a pass at all
    if (c.makespan >= currentMakespan) continue; // not an improvement - not worth proposing
    improving.add(c);
  }

  // De-duplicate: two candidates with identical dates for every
  // Activity are the same schedule under a different name.
  ArrayList<ReduceDurationCandidate> deduped = new ArrayList<ReduceDurationCandidate>();
  for (ReduceDurationCandidate c : improving) {
    boolean isDuplicate = false;
    for (ReduceDurationCandidate already : deduped) {
      if (reduceDurationCandidatesHaveIdenticalDates(c, already)) { isDuplicate = true; break; }
    }
    if (!isDuplicate) deduped.add(c);
  }

  // Stable sort by makespan ascending - java.util.Collections.sort() is
  // guaranteed stable, so candidates already tied on makespan keep
  // REDUCE_DURATION_PRIORITY_RULES' own order, same determinism
  // reasoning reduceDurationPriorityBeats() above already relies on.
  java.util.Collections.sort(deduped, (x, y) -> Float.compare(x.makespan, y.makespan));

  return deduped;
}

boolean reduceDurationCandidatesHaveIdenticalDates (ReduceDurationCandidate a, ReduceDurationCandidate b) {
  if (a.datesByActivity.size() != b.datesByActivity.size()) return false;
  for (java.util.Map.Entry<Integer, float[]> e : a.datesByActivity.entrySet()) {
    float[] other = b.datesByActivity.get(e.getKey());
    if (other == null) return false;
    if (e.getValue()[0] != other[0] || e.getValue()[1] != other[1]) return false;
  }
  return true;
}

// "Attempt Write Reduce Duration Candidates From Selected WBS" - the
// command itself. Writes one XML file per surviving candidate from
// computeReduceDurationCandidates() into Folder_Project, named
// "<ProjectName>_ReduceDuration_<WbsNodeName>_Rank<N>.xml" (rank 1 =
// earliest finish) - never touches allActivities (this file's own
// header comment on why). Returns how many files were written; 0 (with
// a message, not necessarily an error - "Attempt" means this is a real,
// expected outcome, this file's own header comment) if no WBS is
// currently selected, the selected subtree has no Activities, or no
// candidate actually improves on the current schedule.
int scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num && UI_rollout.currentScheduleSelectionKind.equals("wbs");
  if (!hasCurrentWbs) {
    printError("Attempt Write Reduce Duration Candidates From Selected WBS: select a WBS node first.");
    return 0;
  }

  int wbsNodeIndex = UI_rollout.currentWbsNodeIndex;
  ArrayList<Integer> subtree = activitiesUnderWbsSubtree(wbsNodeIndex);
  if (subtree.isEmpty()) {
    printError("Attempt Write Reduce Duration Candidates From Selected WBS: the selected WBS node has no Activities under it.");
    return 0;
  }

  ArrayList<ReduceDurationCandidate> candidates = computeReduceDurationCandidates(wbsNodeIndex);
  if (candidates.isEmpty()) {
    printError("Attempt Write Reduce Duration Candidates From Selected WBS: no improving candidate found - nothing to resequence, or the current schedule is already as early as these strategies can make it.");
    return 0;
  }

  String wbsName = allWbsNodes.getName(wbsNodeIndex);
  String safeWbsName = wbsName.replaceAll("[^a-zA-Z0-9_-]", "_");
  if (safeWbsName.length() == 0) safeWbsName = "WBS" + wbsNodeIndex;

  int written = 0;
  for (int rank = 1; rank <= candidates.size(); rank++) {
    ReduceDurationCandidate c = candidates.get(rank - 1);
    String filename = Folder_Project + "/" + ProjectName + "_ReduceDuration_" + safeWbsName + "_Rank" + rank + ".xml";
    writeReduceDurationCandidateXML(filename, wbsName, c);
    println("Attempt Write Reduce Duration Candidates From Selected WBS: wrote Rank " + rank + " (" + c.strategyName + ", finish day " + activityNameNumberDot(c.makespan, 0, 0) + ") to " + filename);
    written++;
  }

  return written;
}

void writeReduceDurationCandidateXML (String filename, String wbsName, ReduceDurationCandidate c) {
  XML root = new XML("ReduceDurationCandidate");
  XML_setString(root, "wbsNodeName", wbsName);
  XML_setString(root, "strategy", c.strategyName);
  XML_setFloat(root, "makespan", c.makespan);

  XML items = root.addChild("items");
  XML_setInt(items, "ni", c.datesByActivity.size());
  for (java.util.Map.Entry<Integer, float[]> e : c.datesByActivity.entrySet()) {
    XML item = items.addChild("item");
    XML_setString(item, "activityPersistentId", allActivities.getPersistentId(e.getKey()));
    XML_setFloat(item, "scheduleStart", e.getValue()[0]);
    XML_setFloat(item, "scheduleFinish", e.getValue()[1]);
  }

  saveXML(root, filename);
}

// "Attempt Revise Schedule From Candidate" - the one action in this
// whole feature that actually writes to allActivities (this file's own
// header comment on why that's deliberate). Reads filename (one of the
// XML files scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs()
// wrote), looks each item's own activityPersistentId up via
// Activities.findByPersistentId() (activities.pde - exactly the stable,
// cross-session identity that class exists for) rather than by array
// index, so this stays safe even if Activities were created/purged in
// between. Any persistentId no longer found (Activity since deleted) is
// silently skipped, not an error on its own - only reported if NOTHING
// in the file could be applied at all, the actual "Attempt" failure
// case this command's own name warns about. One
// beginScheduleChange()/endScheduleChange() pair for the whole file,
// same undo-granularity Draft Schedule's own apply step already uses.
// Returns how many Activities were actually revised.
int scheduleAttemptReviseScheduleFromCandidateFile (String filename) {
  XML root;
  try {
    root = loadXML(filename);
  } catch (Exception ex) {
    printError("Attempt Revise Schedule From Candidate: could not read " + filename + " - " + ex.getMessage());
    return 0;
  }
  if (root == null) {
    printError("Attempt Revise Schedule From Candidate: could not read " + filename + ".");
    return 0;
  }

  XML items = root.getChild("items");
  if (items == null) {
    printError("Attempt Revise Schedule From Candidate: " + filename + " isn't a Reduce Duration candidate file.");
    return 0;
  }

  XML[] children = items.getChildren("item");

  java.util.ArrayList<Integer> foundActivities = new java.util.ArrayList<Integer>();
  java.util.ArrayList<float[]> foundDates = new java.util.ArrayList<float[]>();
  int skipped = 0;

  for (XML item : children) {
    String id = XML_getString(item, "activityPersistentId", "");
    int a = allActivities.findByPersistentId(id);
    if (a < 0) { skipped++; continue; }
    float start = XML_getFloat(item, "scheduleStart", 0);
    float finish = XML_getFloat(item, "scheduleFinish", 0);
    foundActivities.add(a);
    foundDates.add(new float[]{ start, finish });
  }

  if (foundActivities.isEmpty()) {
    printError("Attempt Revise Schedule From Candidate: none of this candidate's Activities could be found in the current project - the schedule may have changed since it was written.");
    return 0;
  }

  beginScheduleChange();
  for (int i = 0; i < foundActivities.size(); i++) {
    int a = foundActivities.get(i);
    float[] d = foundDates.get(i);
    allActivities.setScheduleStart(a, d[0]);
    allActivities.setScheduleFinish(a, d[1]);
  }
  endScheduleChange();
  UI_rollout.revise();

  if (skipped > 0) {
    println("Attempt Revise Schedule From Candidate: revised " + foundActivities.size() + " Activities (" + skipped + " skipped - no longer in this project).");
  }

  return foundActivities.size();
}

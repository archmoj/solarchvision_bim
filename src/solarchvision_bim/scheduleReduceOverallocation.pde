// "Attempt Write Reduce Overallocation Candidates From Selected WBS" -
// the second "Reduce X" strategy family (scheduleReduceDuration.pde's
// own header comment on the first one, Reduce Duration), sharing that
// same file's "Attempt Revise Schedule From Candidate" apply step
// (scheduleReduceDuration.pde) rather than a second one of its own -
// see this file's own writeReduceOverallocationCandidateXML() below for
// why that's safe: the candidate file format is identical, just with a
// different root tag and score field.
//
// WHY THIS EXISTS, SETTLED IN DISCUSSION: Reduce Duration's own header
// comment flags a real, explicit gap - "only within-subtree [Resource]
// demand is levelled; an outside Activity sharing the same Resource is
// out of scope for this command". A Reduce Duration candidate can still
// leave (or even worsen) overallocation against an Activity outside the
// selected subtree, because its own search only ever optimizes for
// makespan, never checks against anything computeResourceOverallocation()
// would actually flag project-wide. This command is that other half -
// same SSGS search machinery, same 4 priority rules
// (REDUCE_DURATION_PRIORITY_RULES, reduceDurationPriorityBeats() -
// reused directly, not duplicated), but:
//  - its own feasibility/placement step treats EXTERNAL Activities'
//    (outside the selected subtree) own live Resource demand as a fixed
//    floor alongside the subtree's own already-placed demand, so the
//    search actively avoids conflicting with outside work wherever
//    precedence still allows it to - closing Reduce Duration's own
//    flagged gap;
//  - and its own candidate SCORE is never makespan - it's
//    computeResourceOverallocationWithDateOverrides() (resources.pde)'s
//    own project-wide total overallocated-(Resource,day) count, with
//    the subtree's own Activities swapped to this candidate's dates and
//    every other Activity left exactly where it lives. A candidate is
//    only kept if that TOTAL is strictly lower than the subtree's own
//    CURRENT total (computed the same way, with no overrides at all) -
//    a candidate that shortens the subtree's own makespan but doesn't
//    actually relieve any overallocation is exactly as useless here as
//    a non-improving candidate is to Reduce Duration.
//
// Everything else - WBS subtree selection (activitiesUnderWbsSubtree()),
// fixed Links/durations, the "Attempt" naming reasoning, writing only to
// disk (never allActivities) until a person explicitly runs "Attempt
// Revise Schedule From Candidate" - is exactly scheduleReduceDuration.pde's
// own design, unchanged; see that file's own header comment for the
// full reasoning this one doesn't repeat.

// One completed SSGS pass under this command's own objective -
// deliberately NOT named/shaped identically to ReduceDurationCandidate
// (scheduleReduceDuration.pde): datesByActivity is the same shape, but
// the score field here is totalOverallocatedDays (lower is better),
// never makespan - this command doesn't care how early the subtree
// finishes, only how much project-wide overallocation its own
// candidate dates leave behind.
class ReduceOverallocationCandidate {
  String strategyName;
  int totalOverallocatedDays;
  java.util.LinkedHashMap<Integer, float[]> datesByActivity = new java.util.LinkedHashMap<Integer, float[]>();
}

// Sum of overallocatedDays[r].size() across every Resource - the one
// scalar score this whole command optimizes for, computed by the exact
// same sweep computeResourceOverallocation() (resources.pde) already
// uses to report conflicts to a person, with overrideDatesByActivity
// (possibly null, for "the live project exactly as it stands") passed
// straight through.
int totalOverallocatedDaysWithDateOverrides (java.util.Map<Integer, float[]> overrideDatesByActivity) {
  ResourceOverallocationResult result = computeResourceOverallocationWithDateOverrides(overrideDatesByActivity);
  int total = 0;
  for (int r = 0; r < result.numResources; r++) total += result.overallocatedDays.get(r).size();
  return total;
}

// One SSGS pass over subtree under ruleName - identical in every
// respect to runReduceDurationScheduleGenerationScheme()
// (scheduleReduceDuration.pde: same fixed per-Activity duration, same
// internal-Links-only eligibility gate, same per-Link Early Start
// formula, same cycle-detection null return) EXCEPT the Resource-
// capacity feasibility check in the "bump candidateStart forward" loop
// below, which now also enforces EXTERNAL Activities' own live demand
// (externalUsageByDay, built once up front - fixed background load,
// never recomputed as the pass places subtree Activities, since
// nothing outside the subtree ever moves) as a floor alongside the
// subtree's own already-placed demand (resourceUsageByDay, same as
// Reduce Duration's own). This is this command's entire reason to
// exist over just calling the Reduce Duration pass directly - see this
// file's own header comment.
ReduceOverallocationCandidate runReduceOverallocationScheduleGenerationScheme (ArrayList<Integer> subtree, String ruleName) {

  java.util.HashSet<Integer> subtreeSet = new java.util.HashSet<Integer>(subtree);

  java.util.HashMap<Integer, Integer> duration = new java.util.HashMap<Integer, Integer>();
  java.util.HashMap<Integer, java.util.ArrayList<Integer>> internalPredsOf = new java.util.HashMap<Integer, java.util.ArrayList<Integer>>();

  for (int a : subtree) {
    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);
    int ss = (int) allActivities.getScheduleStart(a);
    int sf = (int) allActivities.getScheduleFinish(a);
    duration.put(a, max(0, allCalendars.workingDaysBetween(calendarIndex, ss, sf)));
    internalPredsOf.put(a, new java.util.ArrayList<Integer>());
  }
  for (int l = 0; l < allLinks.num; l++) {
    int fromAct = allLinks.getFromActivity(l);
    int toAct = allLinks.getToActivity(l);
    if (subtreeSet.contains(fromAct) && subtreeSet.contains(toAct)) internalPredsOf.get(toAct).add(fromAct);
  }

  // EXTERNAL Resource demand, fixed for this whole pass - every
  // ResourceAssignment whose own Activity is NOT in the subtree, read
  // from that Activity's own live stored dates (never a candidate -
  // nothing outside the subtree is ever moved by this search, exactly
  // the same "external Activity's own dates are a fixed boundary" rule
  // scheduleReduceDuration.pde's own header comment already establishes
  // for external Link endpoints). Built once, up front, rather than
  // inside the placement loop below, since it never changes pass-to-pass.
  java.util.HashMap<Integer, java.util.HashMap<Integer, Float>> externalUsageByDay = new java.util.HashMap<Integer, java.util.HashMap<Integer, Float>>();
  for (int asg = 0; asg < allResourceAssignments.num; asg++) {
    int a = allResourceAssignments.getActivityIndex(asg);
    if (a < 0 || a >= allActivities.num || allActivities.isDeleted(a)) continue;
    if (subtreeSet.contains(a)) continue; // in-subtree demand is this pass's own resourceUsageByDay below, not this fixed one

    int ss = (int) allActivities.getScheduleStart(a);
    int sf = (int) allActivities.getScheduleFinish(a);
    if (ss == 0 && sf == 0) continue; // not set - same sentinel every other date field here uses

    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);
    int r = allResourceAssignments.getResourceIndex(asg);
    float units = allResourceAssignments.getUnits(asg);
    java.util.HashMap<Integer, Float> usageForR = externalUsageByDay.get(r);
    if (usageForR == null) { usageForR = new java.util.HashMap<Integer, Float>(); externalUsageByDay.put(r, usageForR); }

    for (int day = ss; day <= sf; day++) {
      if (!allCalendars.isWorkingDay(calendarIndex, day)) continue;
      float used = usageForR.containsKey(day) ? usageForR.get(day) : 0;
      usageForR.put(day, used + units);
    }
  }

  ReduceOverallocationCandidate result = new ReduceOverallocationCandidate();
  result.strategyName = ruleName;

  java.util.HashSet<Integer> scheduled = new java.util.HashSet<Integer>();
  java.util.ArrayList<Integer> remaining = new java.util.ArrayList<Integer>(subtree);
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
    if (eligible.isEmpty()) return null; // cycle among subtree's own internal Links

    int chosen = eligible.get(0);
    for (int a : eligible) {
      // reduceDurationPriorityBeats() (scheduleReduceDuration.pde) -
      // same 4 named rules, reused directly rather than duplicated;
      // its own signature takes only ruleName + the duration map, it
      // has no Reduce-Duration-specific state baked in.
      if (reduceDurationPriorityBeats(a, chosen, ruleName, duration)) chosen = a;
    }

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
      proposedES = allActivities.getScheduleStart(chosen);
    } else {
      float esFromES = hasESConstraint ? esConstraint : Float.NEGATIVE_INFINITY;
      float esFromEF = hasEFConstraint ? allCalendars.subtractWorkingDays(calendarIndex, (int) efConstraint, duration.get(chosen)) : Float.NEGATIVE_INFINITY;
      proposedES = max(esFromES, esFromEF);
    }

    int candidateStart = allCalendars.snapForwardToWorkingDay(calendarIndex, (int) proposedES);

    // Same "bump forward one working day at a time until feasible" loop
    // as Reduce Duration's own, except feasible now also requires spare
    // capacity against externalUsageByDay (the fixed floor built above),
    // not just this pass's own in-subtree resourceUsageByDay - this is
    // the one substantive algorithmic difference this whole file exists
    // for (this file's own header comment).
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
        java.util.HashMap<Integer, Float> externalForR = externalUsageByDay.get(r);

        for (int day = candidateStart; day <= candidateFinish; day++) {
          if (!allCalendars.isWorkingDay(calendarIndex, day)) continue;
          float usedBySubtree = (usageForR == null || !usageForR.containsKey(day)) ? 0 : usageForR.get(day);
          float usedByExternal = (externalForR == null || !externalForR.containsKey(day)) ? 0 : externalForR.get(day);
          if (usedBySubtree + usedByExternal + units > maxAvail) { feasible = false; break; }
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

  java.util.HashMap<Integer, float[]> overrideDatesByActivity = new java.util.HashMap<Integer, float[]>();
  for (java.util.Map.Entry<Integer, float[]> e : result.datesByActivity.entrySet()) overrideDatesByActivity.put(e.getKey(), e.getValue());
  result.totalOverallocatedDays = totalOverallocatedDaysWithDateOverrides(overrideDatesByActivity);

  return result;
}

boolean reduceOverallocationCandidatesHaveIdenticalDates (ReduceOverallocationCandidate a, ReduceOverallocationCandidate b) {
  if (a.datesByActivity.size() != b.datesByActivity.size()) return false;
  for (java.util.Map.Entry<Integer, float[]> e : a.datesByActivity.entrySet()) {
    float[] other = b.datesByActivity.get(e.getKey());
    if (other == null) return false;
    if (e.getValue()[0] != other[0] || e.getValue()[1] != other[1]) return false;
  }
  return true;
}

// Runs every REDUCE_DURATION_PRIORITY_RULES rule (scheduleReduceDuration.pde -
// same 4 named strategies, reused directly) over wbsNodeIndex's own
// subtree, drops any candidate that fails (cycle) or doesn't actually
// improve on the subtree's own CURRENT total overallocated-day count
// (computed the same way, with no date overrides at all - "the live
// project exactly as it stands"), de-duplicates identical resulting
// schedules, and returns what's left sorted by totalOverallocatedDays
// ascending (rank 1 = fewest conflicts left).
ArrayList<ReduceOverallocationCandidate> computeReduceOverallocationCandidates (int wbsNodeIndex) {
  ArrayList<ReduceOverallocationCandidate> result = new ArrayList<ReduceOverallocationCandidate>();

  ArrayList<Integer> subtree = activitiesUnderWbsSubtree(wbsNodeIndex);
  if (subtree.isEmpty()) return result;

  int currentTotalOverallocatedDays = totalOverallocatedDaysWithDateOverrides(null);

  ArrayList<ReduceOverallocationCandidate> improving = new ArrayList<ReduceOverallocationCandidate>();
  for (String rule : REDUCE_DURATION_PRIORITY_RULES) {
    ReduceOverallocationCandidate c = runReduceOverallocationScheduleGenerationScheme(subtree, rule);
    if (c == null) continue; // cyclic internal Links - this rule can't produce a pass at all
    if (c.totalOverallocatedDays >= currentTotalOverallocatedDays) continue; // not an improvement
    improving.add(c);
  }

  ArrayList<ReduceOverallocationCandidate> deduped = new ArrayList<ReduceOverallocationCandidate>();
  for (ReduceOverallocationCandidate c : improving) {
    boolean isDuplicate = false;
    for (ReduceOverallocationCandidate already : deduped) {
      if (reduceOverallocationCandidatesHaveIdenticalDates(c, already)) { isDuplicate = true; break; }
    }
    if (!isDuplicate) deduped.add(c);
  }

  java.util.Collections.sort(deduped, (x, y) -> Integer.compare(x.totalOverallocatedDays, y.totalOverallocatedDays));

  return deduped;
}

// "Attempt Write Reduce Overallocation Candidates From Selected WBS" -
// the command itself. Same shape as
// scheduleAttemptWriteReduceDurationCandidatesFromSelectedWbs()
// (scheduleReduceDuration.pde): writes one XML file per surviving
// candidate into Folder_Project, named "<ProjectName>_ReduceOverallocation_
// <WbsNodeName>_Rank<N>.xml" (rank 1 = fewest conflicts left), never
// touches allActivities. Returns how many files were written; 0 (with a
// message, not necessarily an error - same "Attempt" reasoning
// scheduleReduceDuration.pde's own header comment gives) if no WBS is
// currently selected, the selected subtree has no Activities, or no
// candidate actually improves on the current total.
int scheduleAttemptWriteReduceOverallocationCandidatesFromSelectedWbs () {
  boolean hasCurrentWbs = UI_rollout.currentWbsNodeIndex >= 0 && UI_rollout.currentWbsNodeIndex < allWbsNodes.num && UI_rollout.currentScheduleSelectionKind.equals("wbs");
  if (!hasCurrentWbs) {
    printError("Attempt Write Reduce Overallocation Candidates From Selected WBS: select a WBS node first.");
    return 0;
  }

  int wbsNodeIndex = UI_rollout.currentWbsNodeIndex;
  ArrayList<Integer> subtree = activitiesUnderWbsSubtree(wbsNodeIndex);
  if (subtree.isEmpty()) {
    printError("Attempt Write Reduce Overallocation Candidates From Selected WBS: the selected WBS node has no Activities under it.");
    return 0;
  }

  ArrayList<ReduceOverallocationCandidate> candidates = computeReduceOverallocationCandidates(wbsNodeIndex);
  if (candidates.isEmpty()) {
    printError("Attempt Write Reduce Overallocation Candidates From Selected WBS: no improving candidate found - nothing to resequence, or the current schedule is already as conflict-free as these strategies can make it.");
    return 0;
  }

  String wbsName = allWbsNodes.getName(wbsNodeIndex);
  String safeWbsName = wbsName.replaceAll("[^a-zA-Z0-9_-]", "_");
  if (safeWbsName.length() == 0) safeWbsName = "WBS" + wbsNodeIndex;

  int written = 0;
  for (int rank = 1; rank <= candidates.size(); rank++) {
    ReduceOverallocationCandidate c = candidates.get(rank - 1);
    String filename = Folder_Project + "/" + ProjectName + "_ReduceOverallocation_" + safeWbsName + "_Rank" + rank + ".xml";
    writeReduceOverallocationCandidateXML(filename, wbsName, c);
    println("Attempt Write Reduce Overallocation Candidates From Selected WBS: wrote Rank " + rank + " (" + c.strategyName + ", " + c.totalOverallocatedDays + " overallocated resource-day(s) remaining) to " + filename);
    written++;
  }

  return written;
}

// Same <items>/<item> schema scheduleReduceDuration.pde's own
// writeReduceDurationCandidateXML() writes (activityPersistentId/
// scheduleStart/scheduleFinish per item) - deliberately identical, so
// "Attempt Revise Schedule From Candidate" (scheduleReduceDuration.pde)
// can apply either kind of candidate file without any change of its
// own: it only ever reads the <items> child, never the root tag's own
// name. Only the root tag itself and its own score field differ
// (strategy/totalOverallocatedDays here vs strategy/makespan there),
// and neither of those is read by the Revise step at all - they're
// purely for a person opening the file to understand what they're
// looking at.
void writeReduceOverallocationCandidateXML (String filename, String wbsName, ReduceOverallocationCandidate c) {
  XML root = new XML("ReduceOverallocationCandidate");
  XML_setString(root, "wbsNodeName", wbsName);
  XML_setString(root, "strategy", c.strategyName);
  XML_setInt(root, "totalOverallocatedDays", c.totalOverallocatedDays);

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

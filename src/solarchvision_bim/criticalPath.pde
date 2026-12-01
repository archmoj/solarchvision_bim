// Critical Path: step 2 of "Calendars -> Critical Path -> Resource
// Overallocation" (design discussion before this was built, following
// Calendars - calendars.pde). A non-mutating, one-shot forward/backward
// CPM (Critical Path Method) pass over Activities/Links
// (activities.pde/links.pde), calendar-aware via Calendars'
// isWorkingDay()/addWorkingDays()/workingDaysBetween()/
// subtractWorkingDays()/snapForwardToWorkingDay()/
// snapBackwardToWorkingDay() (calendars.pde) - this is those methods'
// own first real caller (addWorkingDays()/workingDaysBetween() existed
// already but had no production caller until now; subtractWorkingDays()/
// the two snap*ToWorkingDay() methods were added alongside this file
// specifically for it).
//
// NON-MUTATING, BY DESIGN (settled in discussion before this was
// built): computeCriticalPath() below never writes to allActivities or
// allLinks - it only READS scheduleStart/scheduleFinish/calendarIndex
// and Links' fromActivity/toActivity/type/lag, and returns a brand-new
// CriticalPathResult holding Early/Late Start/Finish, Total Float and a
// Critical flag per Activity. It does NOT reschedule anything the way
// P6's own "Reschedule" would (pushing remaining work against the
// network) - this app's own scheduleReschedule() (scheduleMenuActions.pde)
// already owns that distinction for completion, and dates stay exactly
// what a person set them to either way.
//
// ONE-SHOT, NOT LIVE (also settled in discussion): nothing calls
// computeCriticalPath() automatically. scheduleComputeCriticalPath()
// (scheduleMenuActions.pde) is the one explicit trigger - the rollout's
// own "Compute Critical Path" button (uiRollout.pde) and the matching
// menu/console action (uiMenuBar.pde/actions.pde). The result is held
// transiently on UI_rollout.criticalPathResult, cleared (not
// recomputed) by any later Schedule edit (endScheduleChange(),
// globalFunctions.pde) or Calendar edit (scheduleMenuActions.pde's own
// Calendar action functions) - never saved to the project file, same
// "recompute on demand" persistence choice settled in discussion.
//
// WHAT "EARLY START" MEANS HERE, SPECIFICALLY: this app has no separate
// "project start date" or per-Activity "duration" field of its own -
// Activities store scheduleStart/scheduleFinish directly (activities.pde),
// and a duration is only ever the calendar-aware working-day span
// between them (allCalendars.workingDaysBetween()). So rather than
// inventing a project-wide anchor date, every Activity with NO
// predecessor Link (a network "start" node) anchors its own Early Start
// at its own stored scheduleStart - the plan's actual starting point(s) -
// and every other Activity's Early Start is derived purely from its
// predecessors' own computed Early dates plus the connecting Link's own
// type/lag, exactly as classical CPM derives it, ignoring that
// Activity's own stored scheduleStart entirely. The gap between a
// downstream Activity's STORED scheduleStart and its COMPUTED Early
// Start is exactly the point of running this at all - it is what
// surfaces slack a person built into the plan by hand versus slack the
// network itself allows.
//
// LAG IS PLAIN CALENDAR DAYS, NOT WORKING DAYS (Links' own header
// comment, links.pde): a Link's lag is added/subtracted as a flat day
// offset against a predecessor's/successor's own computed date, exactly
// the same unit scheduleStart/scheduleFinish already use. Only the
// DURATION step (Early Finish from Early Start, Late Start from Late
// Finish) walks the calendar day-by-day; a lag never does. Whatever
// raw day a lag computation lands on is then snapped onto this
// Activity's own nearest working day (snapForwardToWorkingDay() in the
// forward pass, snapBackwardToWorkingDay() in the backward pass) before
// being used as this Activity's own Early/Late anchor - a predecessor
// finishing on a Friday with a 1-day FS lag lands on Saturday, which
// snaps forward to Monday for an Activity on a Mon-Fri calendar.
//
// CYCLE GUARD: a Link graph with a cycle (A -> B -> A, however many
// hops) has no valid topological order and therefore no valid CPM pass
// at all - computeCriticalPath() detects this via a standard Kahn's-
// algorithm topological sort (counting in-degree, peeling off zero-
// in-degree Activities one at a time) and, if any Activity never gets
// peeled off, bails out entirely rather than guessing: the returned
// CriticalPathResult has hasCycle = true and cycleActivities listing
// every Activity still stuck with incoming edges, and every Early/Late/
// Float field is left at its own default (0/false) for every Activity -
// no partial result for the acyclic portion, so a person never sees a
// subset of real numbers next to a subset of silent zeros with no way
// to tell which is which.
//
// DELETED ACTIVITIES: excluded from the graph entirely (same "skip
// tombstoned entries" discipline scheduleSetBaseline1()/
// scheduleReschedule()/scheduleSetBaseline2() already apply, scheduleMenuActions.pde) -
// neither a source nor a target of any edge this pass considers, and
// left at CriticalPathResult's own all-zero/false default.

// One Activity-index-aligned snapshot of a completed (or attempted)
// Critical Path pass - "snapshot" because every array here is sized to
// allActivities.num exactly as it stood at the moment computeCriticalPath()
// ran; a later structural change (an Activity created/purged) makes
// every index in an old CriticalPathResult potentially refer to the
// wrong Activity, which is exactly why UI_rollout.invalidateCriticalPathResult()
// (globalFunctions.pde's own endScheduleChange()) discards the whole
// object outright rather than trying to patch it in place.
class CriticalPathResult {

  boolean hasCycle = false;
  java.util.ArrayList<Integer> cycleActivities = new java.util.ArrayList<Integer>();

  int num; // == allActivities.num at computation time; every array below has exactly this length
  float[] earlyStart;
  float[] earlyFinish;
  float[] lateStart;
  float[] lateFinish;
  float[] totalFloat; // lateStart - earlyStart, in plain calendar days - same unit Links' own lag already uses (this class's own header comment)
  boolean[] critical; // totalFloat <= 0, and never true for a deleted Activity or (when hasCycle) for any Activity at all
  float projectFinish; // max earlyFinish across every non-deleted Activity; 0 if there are none
}

// The algorithm itself - a pure function of allActivities/allLinks/
// allCalendars (no side effects, no UI_rollout write), so it's directly
// unit-testable without going through the rollout at all.
// scheduleComputeCriticalPath() (scheduleMenuActions.pde) is the thin
// action wrapper that calls this and stores the result.
CriticalPathResult computeCriticalPath () {

  CriticalPathResult result = new CriticalPathResult();
  int num = allActivities.num;
  result.num = num;
  result.earlyStart = new float[num];
  result.earlyFinish = new float[num];
  result.lateStart = new float[num];
  result.lateFinish = new float[num];
  result.totalFloat = new float[num];
  result.critical = new boolean[num];

  boolean[] active = new boolean[num];
  for (int a = 0; a < num; a++) active[a] = !allActivities.isDeleted(a);

  // Adjacency as per-Activity lists of LINK indices (not Activity
  // indices directly) - the forward/backward passes below need each
  // Link's own type/lag alongside its endpoints, not just connectivity.
  java.util.ArrayList<java.util.ArrayList<Integer>> incomingLinks = new java.util.ArrayList<java.util.ArrayList<Integer>>();
  java.util.ArrayList<java.util.ArrayList<Integer>> outgoingLinks = new java.util.ArrayList<java.util.ArrayList<Integer>>();
  for (int a = 0; a < num; a++) {
    incomingLinks.add(new java.util.ArrayList<Integer>());
    outgoingLinks.add(new java.util.ArrayList<Integer>());
  }

  int[] indegree = new int[num];
  for (int l = 0; l < allLinks.num; l++) {
    // Not named `from` - a newer Processing preprocessor's grammar
    // treats a bare `from` (and `to`) as a reserved token outside a
    // plain identifier position; see scheduleLinking.pde's own header
    // note on the same fix applied there.
    int fromAct = allLinks.getFromActivity(l);
    int dest = allLinks.getToActivity(l);
    // Defensive only - Links.removeLinksTouchingActivity() (links.pde)
    // already keeps every live Link's endpoints pointing at non-deleted,
    // in-range Activities, same reasoning every other defensive
    // range/deleted check in this codebase already gives for a Links
    // entry it reads.
    if (fromAct < 0 || fromAct >= num || dest < 0 || dest >= num) continue;
    if (!active[fromAct] || !active[dest]) continue;

    outgoingLinks.get(fromAct).add(l);
    incomingLinks.get(dest).add(l);
    indegree[dest]++;
  }

  // Kahn's algorithm - peel off every zero-in-degree active Activity,
  // decrementing its successors' own in-degree as it goes, same
  // standard topological-sort shape this class's own header comment
  // describes. activeCount/topoOrder.size() being equal at the end is
  // exactly the "no cycle" check.
  int activeCount = 0;
  for (int a = 0; a < num; a++) if (active[a]) activeCount++;

  java.util.ArrayDeque<Integer> queue = new java.util.ArrayDeque<Integer>();
  for (int a = 0; a < num; a++) if (active[a] && indegree[a] == 0) queue.add(a);

  java.util.ArrayList<Integer> topoOrder = new java.util.ArrayList<Integer>();
  while (!queue.isEmpty()) {
    int a = queue.poll();
    topoOrder.add(a);
    for (int l : outgoingLinks.get(a)) {
      int s = allLinks.getToActivity(l);
      indegree[s]--;
      if (indegree[s] == 0) queue.add(s);
    }
  }

  if (topoOrder.size() < activeCount) {
    result.hasCycle = true;
    for (int a = 0; a < num; a++) {
      if (active[a] && indegree[a] > 0) result.cycleActivities.add(a);
    }
    return result; // no partial numbers - this class's own header comment on why
  }

  // Forward pass - Early Start/Finish, in topological order (every
  // predecessor is guaranteed already computed by the time its
  // successor is reached).
  int[] duration = new int[num]; // cached here, reused unchanged by the backward pass below
  for (int a : topoOrder) {
    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);
    int ss = (int) allActivities.getScheduleStart(a);
    int sf = (int) allActivities.getScheduleFinish(a);
    duration[a] = max(0, allCalendars.workingDaysBetween(calendarIndex, ss, sf));

    float proposedES;
    java.util.ArrayList<Integer> preds = incomingLinks.get(a);
    if (preds.isEmpty()) {
      // A network "start" node - anchor to this Activity's own stored
      // Planned Start (this class's own header comment on why).
      proposedES = ss;
    } else {
      boolean hasESConstraint = false;
      boolean hasEFConstraint = false;
      float esConstraint = 0;
      float efConstraint = 0;
      for (int l : preds) {
        int p = allLinks.getFromActivity(l);
        String type = allLinks.getType(l);
        float lag = allLinks.getLag(l);
        float predES = result.earlyStart[p];
        float predEF = result.earlyFinish[p];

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
          // "FS", and the fallback for any unrecognized type - same
          // "fail toward the common relationship kind" stance this
          // codebase already takes elsewhere for an out-of-range/
          // malformed field (e.g. Calendars.isWorkingDay()'s own
          // out-of-range Calendar index falling back to the default
          // mask, calendars.pde).
          float candidate = predEF + lag;
          esConstraint = hasESConstraint ? max(esConstraint, candidate) : candidate;
          hasESConstraint = true;
        }
      }

      float esFromES = hasESConstraint ? esConstraint : Float.NEGATIVE_INFINITY;
      float esFromEF = hasEFConstraint ? allCalendars.subtractWorkingDays(calendarIndex, (int) efConstraint, duration[a]) : Float.NEGATIVE_INFINITY;
      proposedES = max(esFromES, esFromEF);
    }

    proposedES = allCalendars.snapForwardToWorkingDay(calendarIndex, (int) proposedES);
    result.earlyStart[a] = proposedES;
    result.earlyFinish[a] = allCalendars.addWorkingDays(calendarIndex, (int) proposedES, duration[a]);
  }

  result.projectFinish = 0;
  boolean anyActive = false;
  for (int a = 0; a < num; a++) {
    if (!active[a]) continue;
    if (!anyActive || result.earlyFinish[a] > result.projectFinish) result.projectFinish = result.earlyFinish[a];
    anyActive = true;
  }

  // Backward pass - Late Start/Finish, in REVERSE topological order
  // (every successor is guaranteed already computed by the time its
  // predecessor is reached, since topoOrder lists predecessors before
  // their own successors).
  for (int i = topoOrder.size() - 1; i >= 0; i--) {
    int a = topoOrder.get(i);
    int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);

    float proposedLF;
    java.util.ArrayList<Integer> succs = outgoingLinks.get(a);
    if (succs.isEmpty()) {
      // A network "end" node - same standard CPM convention this
      // class's own header comment on duration/anchoring follows: with
      // no external required-finish date of its own, it's allowed to
      // run right up to the project's own computed finish.
      proposedLF = result.projectFinish;
    } else {
      boolean hasLFConstraint = false;
      boolean hasLSConstraint = false;
      float lfConstraint = 0;
      float lsConstraint = 0;
      for (int l : succs) {
        int s = allLinks.getToActivity(l);
        String type = allLinks.getType(l);
        float lag = allLinks.getLag(l);
        float succLS = result.lateStart[s];
        float succLF = result.lateFinish[s];

        if (type.equals("SS")) {
          float candidate = succLS - lag;
          lsConstraint = hasLSConstraint ? min(lsConstraint, candidate) : candidate;
          hasLSConstraint = true;
        } else if (type.equals("FF")) {
          float candidate = succLF - lag;
          lfConstraint = hasLFConstraint ? min(lfConstraint, candidate) : candidate;
          hasLFConstraint = true;
        } else if (type.equals("SF")) {
          float candidate = succLF - lag;
          lsConstraint = hasLSConstraint ? min(lsConstraint, candidate) : candidate;
          hasLSConstraint = true;
        } else {
          // "FS" fallback - mirrors the forward pass's own else branch.
          float candidate = succLS - lag;
          lfConstraint = hasLFConstraint ? min(lfConstraint, candidate) : candidate;
          hasLFConstraint = true;
        }
      }

      float lfFromLF = hasLFConstraint ? lfConstraint : Float.POSITIVE_INFINITY;
      float lfFromLS = hasLSConstraint ? allCalendars.addWorkingDays(calendarIndex, (int) lsConstraint, duration[a]) : Float.POSITIVE_INFINITY;
      proposedLF = min(lfFromLF, lfFromLS);
    }

    proposedLF = allCalendars.snapBackwardToWorkingDay(calendarIndex, (int) proposedLF);
    result.lateFinish[a] = proposedLF;
    result.lateStart[a] = allCalendars.subtractWorkingDays(calendarIndex, (int) proposedLF, duration[a]);
    result.totalFloat[a] = result.lateStart[a] - result.earlyStart[a];
    result.critical[a] = result.totalFloat[a] <= 0;
  }

  return result;
}

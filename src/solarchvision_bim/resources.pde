// Resources: step 3 of "Calendars -> Critical Path -> Resource
// Overallocation" (design discussion before this was built, following
// Calendars - calendars.pde - and Critical Path - criticalPath.pde).
// Scope settled explicitly in discussion: OVERALLOCATION DETECTION
// ONLY, not resource-constrained date leveling - this never moves an
// Activity's own dates (same "never moves dates" invariant Critical
// Path's own header comment already holds to), it only reports which
// Resources are asked to do more, on some day, than they can supply.
//
// TWO CLASSES, SAME SPLIT Calendars/Activities.calendarIndex ALREADY
// ESTABLISHES: Resources itself (this file) is master data - a named
// Resource with a maximum daily availability, nothing else - the same
// "first pass, create/edit only, no delete" shape Calendars started
// from (that class's own header comment) and, for the same reason,
// kept OUTSIDE the Schedule undo-history snapshot (undoRedoSchedule.pde's
// own buildScheduleSnapshot() only ever captures WbsNodes/Activities/
// Links/ResourceAssignments - never Calendars or Resources). Which
// Activities actually consume a Resource, and how much, is a separate
// relationship - ResourceAssignments, below - that cross-references
// Activities by index exactly the way Links does (links.pde's own
// header comment on why that idiom is safe), so unlike Resources
// itself, ResourceAssignments DOES live inside the Schedule undo
// history and DOES need Activities.purgeDeleted()'s own index-compaction
// treatment (removeAssignmentsTouchingActivity()/reindexActivities()
// below, called from activities.pde the same way allLinks's own
// matching pair already is).
//
// NO PER-RESOURCE CALENDAR: settled in discussion before this was
// built - a Resource is checked for demand against each of ITS
// ASSIGNED ACTIVITIES' OWN effective calendar (Calendars.
// effectiveCalendarIndexForActivity(), calendars.pde), not some
// separate calendar of the Resource's own. A Resource demanded by two
// Activities on two different calendars is simply checked on each
// Activity's own working days - there's no single "the Resource's
// calendar" to reconcile them against.
class Resources {

  final static String CLASS_STAMP = "resource";

  Resources () { // constructor
    makeEmpty(0);
  }

  int num;

  String[] name;
  float[] maxAvailability; // units available on any one working day - e.g. "3" for a 3-person crew; no unit enforced beyond "whatever ResourceAssignments.units below is measured in"

  void makeEmpty (int n) {
    this.num = n;
    this.name = new String[n];
    this.maxAvailability = new float[n];
    java.util.Arrays.fill(this.name, "");
    java.util.Arrays.fill(this.maxAvailability, 1);
  }

  int create (String name) {
    this.name = (String[]) append(this.name, name);
    this.maxAvailability = append(this.maxAvailability, 1);
    this.num += 1;
    return this.num - 1;
  }

  String getName (int n) { return this.name[n]; }
  float getMaxAvailability (int n) { return this.maxAvailability[n]; }

  void setName (int n, String v) { this.name[n] = v; }

  // No clamp-on-write - unlike Completion/Phase Ratio's own 0..1 range,
  // there's no universal upper bound on how many units of a Resource
  // might exist; a negative value is nonsensical but harmless (every
  // real Activity demand compares as > it trivially), so this is left
  // for a person to simply not type, same stance this codebase already
  // takes on fields with no natural ceiling (e.g. Links' own lag).
  void setMaxAvailability (int n, float v) { this.maxAvailability[n] = v; }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setString(child, "name", this.name[i]);
      XML_setFloat(child, "maxAvailability", this.maxAvailability[i]);
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      this.name[i] = XML_getString(children[i], "name", "");
      this.maxAvailability[i] = XML_getFloat(children[i], "maxAvailability", 1);
    }
  }
}

// ResourceAssignments: the many-to-many "this Activity consumes this
// many units of this Resource" relationship - same flat-array/
// index-into-two-other-classes idiom Links already uses for Activity
// pairs (links.pde's own header comment), applied here to one Activity
// and one Resource per entry instead of two Activities. Lives inside
// the Schedule undo-history snapshot (this class's own header comment
// above) - every mutation site below wraps itself in
// beginScheduleChange()/endScheduleChange(), same discipline Links'
// own mutators already follow.
class ResourceAssignments {

  final static String CLASS_STAMP = "resourceAssignment";

  ResourceAssignments () { // constructor
    makeEmpty(0);
  }

  int num;

  int[] activityIndex; // index into allActivities
  int[] resourceIndex; // index into allResources
  float[] units; // how many units of that Resource this Activity consumes on each of its own working days

  void makeEmpty (int n) {
    beginScheduleChange();

    this.num = n;
    this.activityIndex = new int[n];
    this.resourceIndex = new int[n];
    this.units = new float[n];
    java.util.Arrays.fill(this.units, 1);

    endScheduleChange();
  }

  int create (int activityIndex, int resourceIndex, float units) {
    beginScheduleChange();

    this.activityIndex = append(this.activityIndex, activityIndex);
    this.resourceIndex = append(this.resourceIndex, resourceIndex);
    this.units = append(this.units, units);
    this.num += 1;

    endScheduleChange();
    return this.num - 1;
  }

  int getActivityIndex (int n) { return this.activityIndex[n]; }
  int getResourceIndex (int n) { return this.resourceIndex[n]; }
  float getUnits (int n) { return this.units[n]; }

  void setUnits (int n, float v) { this.units[n] = v; }

  // General-purpose single-assignment removal - the rollout UI's own
  // "Remove" affordance on an assignment row. Same shape Links.removeAt()
  // already uses (links.pde).
  void removeAt (int n) {
    if (n < 0 || n >= this.num) return;

    beginScheduleChange();

    int survivingCount = this.num - 1;
    int[] newActivityIndex = new int[survivingCount];
    int[] newResourceIndex = new int[survivingCount];
    float[] newUnits = new float[survivingCount];

    int w = 0;
    for (int i = 0; i < this.num; i++) {
      if (i == n) continue;
      newActivityIndex[w] = this.activityIndex[i];
      newResourceIndex[w] = this.resourceIndex[i];
      newUnits[w] = this.units[i];
      w++;
    }

    this.num = survivingCount;
    this.activityIndex = newActivityIndex;
    this.resourceIndex = newResourceIndex;
    this.units = newUnits;

    endScheduleChange();
  }

  // Called only from Activities.purgeDeleted() (activities.pde), before
  // it compacts its own array - drops every assignment whose
  // activityIndex currently points at a tombstoned (not-yet-compacted)
  // Activity. Same two-step shape as Links.removeLinksTouchingActivity()/
  // reindexActivities() (links.pde's own header comment on why): this
  // step needs Activities' own still-full-length isDeleted(), before any
  // index has shifted.
  void removeAssignmentsTouchingActivity (Activities activities) {
    beginScheduleChange();

    int survivingCount = 0;
    for (int i = 0; i < this.num; i++) if (!activities.isDeleted(this.activityIndex[i])) survivingCount++;

    if (survivingCount < this.num) {
      int[] newActivityIndex = new int[survivingCount];
      int[] newResourceIndex = new int[survivingCount];
      float[] newUnits = new float[survivingCount];

      int w = 0;
      for (int i = 0; i < this.num; i++) {
        if (activities.isDeleted(this.activityIndex[i])) continue;
        newActivityIndex[w] = this.activityIndex[i];
        newResourceIndex[w] = this.resourceIndex[i];
        newUnits[w] = this.units[i];
        w++;
      }

      this.num = survivingCount;
      this.activityIndex = newActivityIndex;
      this.resourceIndex = newResourceIndex;
      this.units = newUnits;
    }

    endScheduleChange();
  }

  // Called only from Activities.purgeDeleted(), right after it has
  // built its own oldToNew[] remap and right before it adopts its newly
  // compacted arrays - same moment Links.reindexActivities() is called,
  // same reasoning (links.pde's own header comment). Only activityIndex
  // needs remapping here; resourceIndex refers into allResources, which
  // Activities.purgeDeleted() never touches.
  void reindexActivities (int[] oldToNew) {
    beginScheduleChange();

    for (int i = 0; i < this.num; i++) {
      int newActivity = (this.activityIndex[i] >= 0 && this.activityIndex[i] < oldToNew.length) ? oldToNew[this.activityIndex[i]] : -1;
      if (newActivity >= 0) this.activityIndex[i] = newActivity;
    }

    endScheduleChange();
  }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setInt(child, "activityIndex", this.activityIndex[i]);
      XML_setInt(child, "resourceIndex", this.resourceIndex[i]);
      XML_setFloat(child, "units", this.units[i]);
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      this.activityIndex[i] = XML_getInt(children[i], "activityIndex", -1);
      this.resourceIndex[i] = XML_getInt(children[i], "resourceIndex", -1);
      this.units[i] = XML_getFloat(children[i], "units", 1);
    }
  }
}

// One Resource-index-aligned snapshot of a completed Resource
// Overallocation check - same "snapshot, sized at computation time"
// shape CriticalPathResult (criticalPath.pde) already uses, and
// invalidated by UI_rollout.invalidateResourceOverallocationResult()
// the same way (every top-level Schedule edit via endScheduleChange(),
// every Resource/Calendar edit via its own action function) for the
// same reason: a later structural change can make an index here refer
// to the wrong Resource.
class ResourceOverallocationResult {
  int numResources; // == allResources.num at computation time
  boolean[] overallocated; // per Resource - true if ANY day in its own assigned Activities' date range exceeds maxAvailability
  float[] peakDemand; // per Resource - the single highest day's demand found, whether or not it was over the max
  java.util.ArrayList<java.util.ArrayList<Integer>> overallocatedDays; // per Resource - every day-count where demand > maxAvailability, in ascending order
}

// The algorithm itself - a pure function of allResources/
// allResourceAssignments/allActivities/allCalendars (no side effects,
// no UI_rollout write), same split computeCriticalPath() (criticalPath.pde)
// already establishes between the pure computation and its own thin
// scheduleXxx() action wrapper (scheduleMenuActions.pde).
//
// OCCUPANCY RANGE: an Activity is treated as demanding its assigned
// Resources on every one of ITS OWN working days (Calendars.isWorkingDay(),
// via effectiveCalendarIndexForActivity()) from scheduleStart through
// scheduleFinish INCLUSIVE of both ends - deliberately not the
// workingDaysBetween()/addWorkingDays() pair's own "duration" convention
// (which counts days strictly after start), since that pair exists to
// be mutual inverses for stepping a single endpoint, not to define
// which calendar dates an Activity actually occupies. A milestone
// (scheduleStart == scheduleFinish) demands its Resources on exactly
// that one day.
//
// COMPLEXITY: O(Resources x day-range x Assignments) - a plain nested
// day-by-day sweep, not an interval-tree or any other asymptotically
// cleverer structure. Same "a one-shot sweep, not a hot path" stance
// computeCriticalPath() already takes - resource-constrained LEVELING
// (iteratively moving dates to resolve overallocation) is exactly the
// scope discussion before this was built explicitly chose NOT to build
// (this file's own header comment), so there's no loop-the-whole-thing-
// repeatedly cost to worry about here, only ever a single pass.
ResourceOverallocationResult computeResourceOverallocation () {
  return computeResourceOverallocationWithDateOverrides(null);
}

// Reads Activity a's own [scheduleStart, scheduleFinish] as a 2-float
// array - overrideDatesByActivity's own entry for a when one exists,
// its own live stored dates otherwise. Broken out purely so
// computeResourceOverallocationWithDateOverrides() below doesn't repeat
// this same null-check/containsKey dance at both of its own call sites
// (the date-range pass and the day-by-day demand pass).
float[] effectiveDatesForOverallocation (int a, java.util.Map<Integer, float[]> overrideDatesByActivity) {
  if (overrideDatesByActivity != null && overrideDatesByActivity.containsKey(a)) return overrideDatesByActivity.get(a);
  return new float[]{ allActivities.getScheduleStart(a), allActivities.getScheduleFinish(a) };
}

// Same algorithm as computeResourceOverallocation() above (that method's
// own header comment covers the occupancy-range/complexity reasoning in
// full - nothing below changes either), except every date read is routed
// through effectiveDatesForOverallocation() just above: when
// overrideDatesByActivity is non-null and has an entry for a given
// Activity, THAT candidate [start, finish] is used in place of its own
// live stored dates; every Activity with no entry in the map (every
// Activity at all, when overrideDatesByActivity is null) is read exactly
// as before. overrideDatesByActivity == null is byte-for-byte the
// original algorithm - computeResourceOverallocation() above is just
// that call, kept as its own zero-arg entry point so every existing
// caller is untouched.
//
// This is scheduleReduceOverallocation.pde's own hook: it scores "what
// would project-wide overallocation look like if these specific
// (in-subtree) Activities moved to these candidate dates, with every
// Activity OUTSIDE the subtree left exactly where it already lives" -
// reusing this exact sweep rather than a second, parallel one, so the
// two features can never silently drift onto two different definitions
// of "overallocated".
ResourceOverallocationResult computeResourceOverallocationWithDateOverrides (java.util.Map<Integer, float[]> overrideDatesByActivity) {

  ResourceOverallocationResult result = new ResourceOverallocationResult();
  int numResources = allResources.num;
  result.numResources = numResources;
  result.overallocated = new boolean[numResources];
  result.peakDemand = new float[numResources];
  result.overallocatedDays = new java.util.ArrayList<java.util.ArrayList<Integer>>();
  for (int r = 0; r < numResources; r++) result.overallocatedDays.add(new java.util.ArrayList<Integer>());

  for (int r = 0; r < numResources; r++) {

    // First pass: this Resource's own assigned-Activities date range -
    // skips an assignment whose own Activity is deleted, out of range,
    // or has no real dates set at all (scheduleStart == scheduleFinish
    // == 0, this codebase's own "not set" sentinel for every date
    // field, activities.pde's own header comment) - nothing to check
    // against for that assignment.
    boolean any = false;
    int minDay = 0;
    int maxDay = 0;
    for (int asg = 0; asg < allResourceAssignments.num; asg++) {
      if (allResourceAssignments.getResourceIndex(asg) != r) continue;
      int a = allResourceAssignments.getActivityIndex(asg);
      if (a < 0 || a >= allActivities.num || allActivities.isDeleted(a)) continue;
      float[] effectiveDates = effectiveDatesForOverallocation(a, overrideDatesByActivity);
      int ss = (int) effectiveDates[0];
      int sf = (int) effectiveDates[1];
      if (ss == 0 && sf == 0) continue;

      if (!any || ss < minDay) minDay = ss;
      if (!any || sf > maxDay) maxDay = sf;
      any = true;
    }
    if (!any) continue; // nothing assigned, or nothing with real dates - this Resource can't be overallocated

    float max = allResources.getMaxAvailability(r);

    // Second pass: day-by-day demand across that range.
    for (int day = minDay; day <= maxDay; day++) {
      float demand = 0;
      for (int asg = 0; asg < allResourceAssignments.num; asg++) {
        if (allResourceAssignments.getResourceIndex(asg) != r) continue;
        int a = allResourceAssignments.getActivityIndex(asg);
        if (a < 0 || a >= allActivities.num || allActivities.isDeleted(a)) continue;
        float[] effectiveDates = effectiveDatesForOverallocation(a, overrideDatesByActivity);
        int ss = (int) effectiveDates[0];
        int sf = (int) effectiveDates[1];
        if (ss == 0 && sf == 0) continue;
        if (day < ss || day > sf) continue; // outside this Activity's own occupancy range (this method's own header comment)

        int calendarIndex = allCalendars.effectiveCalendarIndexForActivity(a);
        if (!allCalendars.isWorkingDay(calendarIndex, day)) continue; // not one of this Activity's own working days

        demand += allResourceAssignments.getUnits(asg);
      }

      if (demand > result.peakDemand[r]) result.peakDemand[r] = demand;
      if (demand > max) {
        result.overallocated[r] = true;
        result.overallocatedDays.get(r).add(day);
      }
    }
  }

  return result;
}

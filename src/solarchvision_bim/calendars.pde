// Calendars: named working-calendar definitions (a working-days-of-week
// pattern plus a holiday/non-working exception list), the first of the
// three "Calendars -> Critical Path -> Resource Overallocation" steps
// settled in discussion before this was built. The eventual Critical
// Path forward/backward pass (not built yet) is the one that actually
// consumes isWorkingDay()/addWorkingDays()/workingDaysBetween() below,
// stepping Early/Late dates through real working days instead of raw
// calendar-day arithmetic.
//
// Same flat-array/CLASS_STAMP/to_XML/from_XML shape as WbsNodes
// (wbsNodes.pde). Deliberately NOT given WbsNodes' later
// reparent()/removeAt() treatment - this first pass is create/read/
// edit only, no delete, same "first pass" stance WbsNodes itself
// started from (see that file's own header comment) - deleting a
// Calendar an Activity (or, later, Resources) still references would
// need the same oldToNew remap purgeDeleted()/removeAt() already do
// elsewhere, and nothing forces that choice yet.
//
// Global vs. per-Activity (the design question settled before this was
// built): BOTH. allDefaultCalendarIndex (globalVariables.pde) names
// the project's own default Calendar; each Activity may independently
// override it via its own calendarIndex field (activities.pde), -1
// meaning "use the project default" there. effectiveCalendarIndexForActivity()
// below is the one place that fallback is resolved - every future
// caller (critical path, eventually resource overallocation) should
// go through it rather than reading Activities.calendarIndex directly,
// so the fallback logic lives in exactly one place.
//
// Working-days-of-week pattern: a 7-bit mask, bit i set means weekday
// i is a working day. Weekday indexing (dayOfWeek() below) is 0=Sunday
// .. 6=Saturday - the simplest one to derive from Activities' own
// day-count epoch (1970-01-01, a Thursday) via a plain "% 7", not
// chosen for any calendar-standard reason (ISO uses Monday=1). Default
// mask (DEFAULT_WORKING_DAYS_MASK) is Monday-Friday.
//
// Exceptions: a day-count is "non-working" if present in a Calendar's
// own exception set, REGARDLESS of its weekday - one-directional
// (holidays only: "this day is NOT a working day even though its
// weekday normally would be"), not the opposite ("this day IS working
// even though its weekday normally wouldn't be", e.g. a Saturday the
// office works to catch up). P6 supports both; this first pass only
// needed the common case. Lifting the asymmetry later would just mean
// a second set, checked before the mask instead of after.
class Calendars {

  final static String CLASS_STAMP = "calendar";
  final static int DEFAULT_WORKING_DAYS_MASK = 0b0111110; // Mon-Fri: bits 1..5 set, Sun (bit 0) and Sat (bit 6) clear

  // Iteration cap for addWorkingDays()/subtractWorkingDays()/
  // snapForwardToWorkingDay()/snapBackwardToWorkingDay() below - a
  // Calendar whose workingDaysMask is 0 (every weekday toggled off, a
  // person can reach this through the rollout's own checkboxes) has no
  // working day at all, which would otherwise spin those methods'
  // day-by-day loops forever. 100 years of calendar days is comfortably
  // past any real project's own duration, so hitting this cap only ever
  // happens against exactly that degenerate all-days-off calendar - at
  // which point these methods give up and return their own input
  // unchanged (same "fail toward not crashing" stance isWorkingDay()
  // above already takes for an out-of-range Calendar index) rather than
  // hang whatever one-shot sweep (critical path, criticalPath.pde) was
  // mid-pass over every Activity.
  final static int MAX_CALENDAR_STEP_DAYS = 36600;

  Calendars () { // constructor
    makeEmpty(0);
  }

  int num;

  String[] name;
  int[] workingDaysMask; // 7-bit mask, see this class's own header comment

  // One HashSet<Integer> of non-working day-counts per Calendar - the
  // one field here that isn't a plain fixed-width parallel array, since
  // the number of exceptions per Calendar is inherently variable-length
  // (unlike every other field in this codebase). A HashSet, not an
  // ArrayList, so isWorkingDay() below - the hot path, called once per
  // day stepped through by every future critical-path pass - is O(1)
  // rather than a linear scan.
  java.util.HashSet<Integer>[] exceptionDays;

  void makeEmpty (int n) {
    this.num = n;
    this.name = new String[n];
    this.workingDaysMask = new int[n];
    java.util.Arrays.fill(this.name, "");
    java.util.Arrays.fill(this.workingDaysMask, DEFAULT_WORKING_DAYS_MASK);

    this.exceptionDays = new java.util.HashSet[n];
    for (int i = 0; i < n; i++) this.exceptionDays[i] = new java.util.HashSet<Integer>();
  }

  int create (String name) {
    this.name = (String[]) append(this.name, name);
    this.workingDaysMask = append(this.workingDaysMask, DEFAULT_WORKING_DAYS_MASK);

    // append()/concat() have no generic-array overload (same reason
    // Activities.create() grows its own boolean[] deleted by hand,
    // activities.pde) - grown here by hand too.
    java.util.HashSet<Integer>[] newExceptionDays = new java.util.HashSet[this.exceptionDays.length + 1];
    arrayCopy(this.exceptionDays, newExceptionDays, this.exceptionDays.length);
    newExceptionDays[this.exceptionDays.length] = new java.util.HashSet<Integer>();
    this.exceptionDays = newExceptionDays;

    this.num += 1;
    return this.num - 1;
  }

  String getName (int n) { return this.name[n]; }
  int getWorkingDaysMask (int n) { return this.workingDaysMask[n]; }
  int getExceptionDayCount (int n) { return this.exceptionDays[n].size(); }

  void setName (int n, String v) { this.name[n] = v; }

  // Masked to the low 7 bits on write - bits above that have no
  // meaning (only 7 weekdays exist) and would otherwise round-trip
  // silently through to_XML/from_XML as noise a hand-edited save file
  // could introduce.
  void setWorkingDaysMask (int n, int v) { this.workingDaysMask[n] = v & 0x7F; }

  // Flips a single weekday bit - the shape the rollout's own per-day
  // checkboxes actually need, rather than requiring a caller to
  // reconstruct the whole 7-bit mask for a one-day change.
  void toggleWorkingDay (int n, int dayOfWeek) {
    this.workingDaysMask[n] = this.workingDaysMask[n] ^ (1 << dayOfWeek);
  }

  void addExceptionDay (int n, int days) { this.exceptionDays[n].add(days); }
  void removeExceptionDay (int n, int days) { this.exceptionDays[n].remove(days); }
  boolean isExceptionDay (int n, int days) { return this.exceptionDays[n].contains(days); }

  // Returns a copy, not the live set - same defensive reason every
  // other collection-returning getter in this codebase hands back a
  // copy rather than its own internal backing store (so a caller can't
  // mutate this Calendar's own exceptions by surprise via the returned
  // reference).
  java.util.ArrayList<Integer> getExceptionDaysSorted (int n) {
    java.util.ArrayList<Integer> sorted = new java.util.ArrayList<Integer>(this.exceptionDays[n]);
    java.util.Collections.sort(sorted);
    return sorted;
  }

  // Day-of-week, 0=Sunday..6=Saturday - see this class's own header
  // comment for why this indexing. 1970-01-01 (day 0, activities.pde's
  // own epoch) was a Thursday (weekday 4); Java's % can return a
  // negative result for a negative dividend (dates before the epoch),
  // so this folds that back into [0, 6] rather than relying on % alone.
  int dayOfWeek (int days) {
    int w = (days + 4) % 7;
    return (w < 0) ? w + 7 : w;
  }

  // Whether `days` is a working day on Calendar n - the weekday mask
  // first, then the exception set overrides a mask-working day to
  // non-working (see this class's own header comment on why only that
  // one direction is supported). An out-of-range n falls back to the
  // DEFAULT mask with no exceptions - "fail toward the common case"
  // the same way every other getter in this codebase reading past its
  // own array does, rather than throwing and taking down whatever
  // one-shot sweep (critical path, eventually resource overallocation)
  // was mid-pass over every Activity. This is also exactly what happens
  // for effectiveCalendarIndexForActivity()'s own -1 ("no calendar
  // exists yet") result, so a project with no Calendars created at all
  // still gets a sensible Monday-Friday default rather than treating
  // every day as working.
  boolean isWorkingDay (int n, int days) {
    int mask = (n >= 0 && n < this.num) ? this.workingDaysMask[n] : DEFAULT_WORKING_DAYS_MASK;
    if (((mask >> dayOfWeek(days)) & 1) == 0) return false;
    if (n >= 0 && n < this.num && this.exceptionDays[n].contains(days)) return false;
    return true;
  }

  // Steps forward from startDays by workingDuration working days on
  // Calendar n, skipping non-working days, returning the resulting
  // day-count - the one primitive the eventual critical-path forward
  // pass actually needs. workingDaysBetween() below is its own
  // inverse. workingDuration <= 0 is a no-op (returns startDays
  // unchanged) - a milestone or bad data, same "treat as a single
  // instant" stance completionFromAsOfDate() (activities.pde) already
  // takes for a zero-duration Activity.
  int addWorkingDays (int n, int startDays, int workingDuration) {
    if (workingDuration <= 0) return startDays;

    int days = startDays;
    int stepped = 0;
    int guard = 0;
    while (stepped < workingDuration && guard < MAX_CALENDAR_STEP_DAYS) {
      days++;
      if (isWorkingDay(n, days)) stepped++;
      guard++;
    }
    return days;
  }

  // Inverse direction of addWorkingDays() above - steps BACKWARD from
  // finishDays by workingDuration working days on Calendar n, returning
  // the resulting day-count. The critical path backward pass
  // (criticalPath.pde) is this method's own first caller: it derives a
  // predecessor's own Late Start from a Late Finish it already has,
  // the same way addWorkingDays() derives an Early Finish from an Early
  // Start going forward. Same workingDuration <= 0 no-op convention as
  // addWorkingDays().
  int subtractWorkingDays (int n, int finishDays, int workingDuration) {
    if (workingDuration <= 0) return finishDays;

    int days = finishDays;
    int stepped = 0;
    int guard = 0;
    while (stepped < workingDuration && guard < MAX_CALENDAR_STEP_DAYS) {
      days--;
      if (isWorkingDay(n, days)) stepped++;
      guard++;
    }
    return days;
  }

  // Rounds days FORWARD to the nearest working day on Calendar n (days
  // itself, if it's already working) - criticalPath.pde's own forward
  // pass uses this after deriving a candidate Early Start from a Link
  // constraint, since a predecessor's own Early Finish + lag can easily
  // land on a weekend/holiday that this Activity's own calendar doesn't
  // work. Bounded by MAX_CALENDAR_STEP_DAYS, same reason addWorkingDays()
  // above now is - falls back to returning days unchanged (not snapped
  // at all) if a working day genuinely can't be found within the cap,
  // rather than hanging.
  int snapForwardToWorkingDay (int n, int days) {
    int d = days;
    int guard = 0;
    while (!isWorkingDay(n, d) && guard < MAX_CALENDAR_STEP_DAYS) {
      d++;
      guard++;
    }
    return isWorkingDay(n, d) ? d : days;
  }

  // Inverse direction of snapForwardToWorkingDay() above - rounds days
  // BACKWARD to the nearest working day on Calendar n. criticalPath.pde's
  // own backward pass uses this the same way the forward pass uses
  // snapForwardToWorkingDay(), after deriving a candidate Late Finish.
  int snapBackwardToWorkingDay (int n, int days) {
    int d = days;
    int guard = 0;
    while (!isWorkingDay(n, d) && guard < MAX_CALENDAR_STEP_DAYS) {
      d--;
      guard++;
    }
    return isWorkingDay(n, d) ? d : days;
  }

  // Inverse of addWorkingDays() above: counts the working days
  // strictly between startDays and finishDays on Calendar n (i.e. how
  // many addWorkingDays() steps it took to get from one to the other).
  // finishDays <= startDays returns 0 rather than a negative count -
  // a caller needing a signed/reversed count is expected to swap its
  // own arguments, same as subtracting two plain day-counts already
  // requires picking an order.
  int workingDaysBetween (int n, int startDays, int finishDays) {
    if (finishDays <= startDays) return 0;

    int count = 0;
    for (int days = startDays + 1; days <= finishDays; days++) {
      if (isWorkingDay(n, days)) count++;
    }
    return count;
  }

  // Resolves which Calendar actually applies to a given Activity - its
  // own calendarIndex (activities.pde) if set, else the project's own
  // default (globalVariables.pde's own allDefaultCalendarIndex) - see
  // this class's own header comment on why this is the one place that
  // fallback happens. Takes the Activity index, not an Activities
  // instance, since allActivities is this file's own one cross-class
  // reference - same direct-global convention wbsNodes.pde's own
  // removeAt() already uses for the same reason.
  int effectiveCalendarIndexForActivity (int activityIndex) {
    int own = allActivities.getCalendarIndex(activityIndex);
    return (own >= 0) ? own : allDefaultCalendarIndex;
  }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setString(child, "name", this.name[i]);
      XML_setInt(child, "workingDaysMask", this.workingDaysMask[i]);

      // Exceptions as a comma-joined list of day-counts, one attribute -
      // the simplest encoding that round-trips a variable-length int
      // set without inventing a repeated-child convention nothing else
      // in this class's own to_XML uses (every other field here is
      // fixed-shape per item).
      StringBuilder sb = new StringBuilder();
      for (int d : this.exceptionDays[i]) {
        if (sb.length() > 0) sb.append(",");
        sb.append(d);
      }
      XML_setString(child, "exceptionDays", sb.toString());
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      this.name[i] = XML_getString(children[i], "name", "");
      this.workingDaysMask[i] = XML_getInt(children[i], "workingDaysMask", DEFAULT_WORKING_DAYS_MASK) & 0x7F;

      String raw = XML_getString(children[i], "exceptionDays", "");
      if (raw.length() > 0) {
        for (String token : raw.split(",")) {
          try {
            this.exceptionDays[i].add(Integer.parseInt(token.trim()));
          }
          catch (Exception ex) {
            // malformed/hand-edited save file - skip the one bad token
            // rather than failing the whole load, same tolerant stance
            // activities.pde's own completion/previousCompletion
            // XML_getFloat fallbacks take.
          }
        }
      }
    }
  }
}

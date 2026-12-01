// Activities: the flat activity list of the project network (P6's own
// split, confirmed at length in discussion before this file existed -
// WBS is the hierarchy, Activities are flat and each just reference a
// WbsNode - see wbsNodes.pde). Scheduling fields here mirror IFC's own
// IfcTaskTime as closely as this app's existing conventions allow:
// ScheduleStart/ScheduleFinish/ActualStart/ActualFinish map directly,
// and completion is IfcTaskTime.Completion (an IfcPositiveRatioMeasure,
// i.e. a plain 0..1 ratio) - same shape Phase Ratio (faces.pde's own
// phaseRatio field) already uses, including the same clamp-on-write
// policy (see setCompletion() below).
//
// Dates are stored as a plain day-count float (days since 1970-01-01,
// proleptic Gregorian - see daysFromYMD()/ymdFromDays() below), not
// TIME.pde's own "date" field: that field is deliberately cyclical
// (day-of-year + hour, wrapping every year, driven by a separate "year"
// int) because it only ever needs to express a sun-position moment
// within one year. A schedule needs the opposite - an absolute point
// that can land anywhere across several years with no wraparound - so
// it gets its own independent representation rather than reusing
// TIME's. A day-count, not a calendar string, so scheduling math
// (duration, "is this date inside that window") is plain float
// arithmetic, same as every other numeric field in this codebase.
//
// TOMBSTONE + MANUAL PURGE, persistentId: this is the one class external
// code will eventually reference from OUTSIDE the Schedule undo history
// (the future object<->Activity link, Faces/Polylines/Solids/Model1Ds/
// Model2Ds on the Scene3D side - not built yet, see this field's own
// comment below). A reference crossing from one independently-stepped
// undo history into another can't safely use this array's own index:
// Scene3D and Schedule undo/redo independently, so an index valid at
// one moment can point at the wrong Activity (or nothing) after either
// history steps on its own. persistentId is a stable identity,
// generated once at create() and never reused or reassigned, that
// survives exactly that - a cross-history reference holds the id, not
// the index, and resolves it by lookup (findByPersistentId() below)
// each time it's needed.
//
// Deleting an Activity therefore can't simply remove it from this
// array and shift every later index down - any live cross-history
// reference (or a same-history Links entry, see purgeDeleted() below)
// would silently end up pointing at the wrong entry. markDeleted()
// instead just flags it dead (deleted[n] = true) and every reader of
// this class is expected to skip deleted entries (ensure any future
// WBS tree/UI/shading consumer checks isDeleted() - same discipline
// extraParams's own "" sentinel already relies on elsewhere). The slot
// only actually goes away, compacting the array and fixing up every
// Links entry that referenced it, when purgeDeleted() is called
// explicitly - a separate, deliberate action, not automatic - which is
// also the only thing that actually invalidates persistentId-based
// references still held from outside.
class Activities {

  final static String CLASS_STAMP = "activity";

  Activities () { // constructor
    makeEmpty(0);
  }

  int num;

  String[] persistentId; // stable identity - see this class's own header comment; never reused
  String[] name;
  int[] wbsNodeIndex; // index into allWbsNodes, -1 = unassigned (same-snapshot reference, safe - see wbsNodes.pde's own header comment)
  String[] status; // free-text, same shape as IfcTask.Status (no enum in IFC either)

  // Day-counts (see this class's own header comment) - 0 (1970-01-01)
  // is this field's own "not set" default, same as every other numeric
  // field in this codebase that doesn't bother with a richer sentinel.
  float[] scheduleStart;
  float[] scheduleFinish;
  float[] actualStart;
  float[] actualFinish;

  // Two independent baseline snapshots - a frozen copy of
  // scheduleStart/scheduleFinish, taken deliberately (scheduleMenuActions.pde's
  // own scheduleSetBaseline1()/scheduleSetBaseline2(), "Set Baseline 1"/
  // "Set Baseline 2") rather than kept in sync automatically, so later
  // edits to the live schedule dates don't silently move the thing
  // they're meant to be compared against - the whole point of a
  // baseline (discussion before this was added: deriving completion
  // from an as-of date against the LIVE schedule dates can't show
  // drift/variance, since those are also the dates a person would
  // naturally adjust as the project goes; a baseline is a fixed
  // reference that doesn't move just because the live plan does). Two
  // slots, not one, generic/unnamed on purpose - "Baseline 1"/
  // "Baseline 2" rather than fixed "original"/"current re-plan"
  // semantics, so whichever future action/report needs "the" baseline
  // takes which one as its own argument (discussion's own resolution:
  // "a person picks, defaulting to Baseline 1"). Same "0 == not set"
  // day-count convention as scheduleStart/scheduleFinish above - an
  // Activity with no baseline captured yet for a given slot just reads
  // back as unset, same as a brand-new Activity's own scheduleStart.
  float[] baseline1Start;
  float[] baseline1Finish;
  float[] baseline2Start;
  float[] baseline2Finish;

  // On Hold / Resume - a single most-recent hold interval, same
  // "deliberate snapshot, not an unbounded history" spirit as the two
  // Baseline slots above (not a full suspend/resume log): suspendDate
  // is the day this Activity was most recently put on hold (0 = never
  // put on hold at all); resumeDate is the day it was most recently
  // taken off hold again (0 = still on hold right now, if suspendDate
  // itself is set, or simply never held). Starting a NEW hold
  // (scheduleMenuActions.pde's own schedulePutActivityOnHold()) resets
  // resumeDate back to 0 and overwrites suspendDate with the new date -
  // same one-slot-gets-overwritten convention previousCompletion above
  // already uses, so an EARLIER hold/resume cycle's own dates don't
  // survive a second cycle. isOnHoldAsOf() (below) is what actually
  // reads these two back as a yes/no verdict for a given as-of date.
  float[] suspendDate;
  float[] resumeDate;

  float[] completion; // IfcTaskTime.Completion - 0..1, clamp-on-write (setCompletion() below)

  // "One step back" - automatically overwritten by scheduleReschedule()
  // (scheduleMenuActions.pde) every time it runs, right before it writes
  // a newly-derived completion: whatever completion held immediately
  // before the most recent reschedule. Unlike the two baseline slots
  // above, this is a single slot and nothing deliberately triggers it -
  // it always reflects "one reschedule ago", not a person-picked
  // snapshot - the distinction settled in discussion before this was
  // added: a Baseline must NOT move just because the live schedule
  // does, while this is meant to always be exactly that, moved every
  // time. Scoped to completion only, matching scheduleReschedule()'s
  // own scope (it never touches dates or Status) - not a full
  // Start/Finish pair like the baselines, since there's nothing else
  // to snapshot yet.
  float[] previousCompletion;

  // Overrides the project's own default Calendar (globalVariables.pde's
  // own allDefaultCalendarIndex, calendars.pde) for just this Activity -
  // -1 (the default, same "not set" convention as wbsNodeIndex's own
  // -1) means "use the project default". Nothing in this class resolves
  // that fallback itself - Calendars.effectiveCalendarIndexForActivity()
  // is the one place that happens, so every caller (the eventual
  // critical-path pass, later resource overallocation) goes through the
  // same fallback logic rather than each re-implementing it.
  int[] calendarIndex;

  boolean[] deleted; // tombstone - see this class's own header comment

  // Opaque, caller-defined JSON metadata, one entry per activity - same
  // convention as every other class's own extraParams.
  String[] extraParams;

  void makeEmpty (int n) {
    beginScheduleChange();

    this.num = n;
    this.persistentId = new String[n];
    this.name = new String[n];
    this.wbsNodeIndex = new int[n];
    this.status = new String[n];
    this.scheduleStart = new float[n];
    this.scheduleFinish = new float[n];
    this.actualStart = new float[n];
    this.actualFinish = new float[n];
    this.baseline1Start = new float[n];
    this.baseline1Finish = new float[n];
    this.baseline2Start = new float[n];
    this.baseline2Finish = new float[n];
    this.suspendDate = new float[n];
    this.resumeDate = new float[n];
    this.previousCompletion = new float[n];
    this.completion = new float[n];
    this.calendarIndex = new int[n];
    this.deleted = new boolean[n];
    java.util.Arrays.fill(this.persistentId, "");
    java.util.Arrays.fill(this.name, "");
    java.util.Arrays.fill(this.wbsNodeIndex, -1);
    java.util.Arrays.fill(this.status, "");
    java.util.Arrays.fill(this.calendarIndex, -1);
    this.extraParams = new String[n];
    java.util.Arrays.fill(this.extraParams, "");

    endScheduleChange();
  }

  // Generates a fresh persistentId - java.util.UUID, not this class's
  // own array index (that's exactly the thing persistentId exists to
  // be independent of - see this class's own header comment).
  String newPersistentId () {
    return java.util.UUID.randomUUID().toString();
  }

  int create (String name, int wbsNodeIndex) {
    beginScheduleChange();

    this.persistentId = (String[]) append(this.persistentId, this.newPersistentId());
    this.name = (String[]) append(this.name, name);
    this.wbsNodeIndex = append(this.wbsNodeIndex, wbsNodeIndex);
    this.status = (String[]) append(this.status, "");
    this.scheduleStart = append(this.scheduleStart, 0);
    this.scheduleFinish = append(this.scheduleFinish, 0);
    this.actualStart = append(this.actualStart, 0);
    this.actualFinish = append(this.actualFinish, 0);
    this.baseline1Start = append(this.baseline1Start, 0);
    this.baseline1Finish = append(this.baseline1Finish, 0);
    this.baseline2Start = append(this.baseline2Start, 0);
    this.baseline2Finish = append(this.baseline2Finish, 0);
    this.suspendDate = append(this.suspendDate, 0);
    this.resumeDate = append(this.resumeDate, 0);
    this.previousCompletion = append(this.previousCompletion, 0);
    this.completion = append(this.completion, 0);
    this.calendarIndex = append(this.calendarIndex, -1);

    // append()/concat() have no boolean[] overload (Processing's own
    // built-ins only cover int[]/float[]/String[]/Object[]) - grown by
    // hand instead.
    boolean[] newDeletedArray = new boolean[this.deleted.length + 1];
    arrayCopy(this.deleted, newDeletedArray, this.deleted.length);
    newDeletedArray[this.deleted.length] = false;
    this.deleted = newDeletedArray;

    this.extraParams = (String[]) append(this.extraParams, "");
    this.num += 1;

    endScheduleChange();
    return this.num - 1;
  }

  String getPersistentId (int n) { return this.persistentId[n]; }
  String getName (int n) { return this.name[n]; }
  int getWbsNodeIndex (int n) { return this.wbsNodeIndex[n]; }
  String getStatus (int n) { return this.status[n]; }
  float getScheduleStart (int n) { return this.scheduleStart[n]; }
  float getScheduleFinish (int n) { return this.scheduleFinish[n]; }
  float getActualStart (int n) { return this.actualStart[n]; }
  float getActualFinish (int n) { return this.actualFinish[n]; }
  float getBaseline1Start (int n) { return this.baseline1Start[n]; }
  float getBaseline1Finish (int n) { return this.baseline1Finish[n]; }
  float getBaseline2Start (int n) { return this.baseline2Start[n]; }
  float getBaseline2Finish (int n) { return this.baseline2Finish[n]; }
  float getSuspendDate (int n) { return this.suspendDate[n]; }
  float getResumeDate (int n) { return this.resumeDate[n]; }
  float getPreviousCompletion (int n) { return this.previousCompletion[n]; }
  float getCompletion (int n) { return this.completion[n]; }
  int getCalendarIndex (int n) { return this.calendarIndex[n]; }
  boolean isDeleted (int n) { return this.deleted[n]; }

  void setName (int n, String v) { this.name[n] = v; }
  void setWbsNodeIndex (int n, int v) { this.wbsNodeIndex[n] = v; }
  void setStatus (int n, String v) { this.status[n] = v; }
  void setScheduleStart (int n, float v) { this.scheduleStart[n] = v; }
  void setScheduleFinish (int n, float v) { this.scheduleFinish[n] = v; }
  void setActualStart (int n, float v) { this.actualStart[n] = v; }
  void setActualFinish (int n, float v) { this.actualFinish[n] = v; }
  void setBaseline1Start (int n, float v) { this.baseline1Start[n] = v; }
  void setBaseline1Finish (int n, float v) { this.baseline1Finish[n] = v; }
  void setBaseline2Start (int n, float v) { this.baseline2Start[n] = v; }
  void setBaseline2Finish (int n, float v) { this.baseline2Finish[n] = v; }
  void setSuspendDate (int n, float v) { this.suspendDate[n] = v; }
  void setResumeDate (int n, float v) { this.resumeDate[n] = v; }

  // "Actively on hold right now" - the live flag
  // schedulePutActivityOnHold()/scheduleResumeActivity()
  // (scheduleMenuActions.pde) guard against double-holding/double-
  // resuming with: a hold has been started (suspendDate set) and never
  // yet closed off (resumeDate still 0). Deliberately NOT asOfDays-
  // aware, unlike isOnHoldAsOf() below - this answers "is it on hold
  // this instant", the same live-state question isDeleted() answers
  // for deletion, not "was it on hold as of some date on the schedule
  // timeline".
  boolean isCurrentlyOnHold (int n) { return this.suspendDate[n] != 0 && this.resumeDate[n] == 0; }

  // Same clamp-on-write policy as setCompletion() just below - always
  // written from an already-clamped completion value in practice
  // (scheduleReschedule()'s own call), but defensive here too, same
  // reasoning as every other clamp-on-write field in this codebase.
  void setPreviousCompletion (int n, float v) { this.previousCompletion[n] = constrain(v, 0, 1); }

  // No range validation against allCalendars.num here, deliberately -
  // same stance setWbsNodeIndex() above already takes (that class's
  // own removeAt() can leave a dangling reference it chooses to leave
  // alone rather than guess a fix for), and this class has no
  // cross-reference back to Calendars to validate against even if it
  // wanted to. scheduleMenuActions.pde's own scheduleSetActivityCalendar()
  // is the one that actually bounds-checks before calling this.
  void setCalendarIndex (int n, int v) { this.calendarIndex[n] = v; }

  // Same clamp-on-write policy as Phase Ratio's own field (faces.pde) -
  // see this class's own header comment.
  void setCompletion (int n, float v) {
    this.completion[n] = constrain(v, 0, 1);
  }

  // Derives what this Activity's own completion "should" be given an
  // as-of date - the ramp settled in design discussion before
  // scheduleReschedule() (scheduleMenuActions.pde, the only caller)
  // existed: prefer Actual dates, falling back to Planned, per
  // endpoint:
  //  - An Activity that has actually finished (actualFinish set) reads
  //    as fully done, 1, regardless of where the as-of date falls -
  //    there's no ramping an Activity that's already over.
  //  - effectiveStart is actualStart if set, else scheduleStart.
  //    effectiveFinish is always scheduleFinish here, since
  //    actualFinish being set already returned above.
  //  - If EITHER effectiveStart or effectiveFinish is still unset (0),
  //    there's nothing solid to ratio against - this returns the
  //    Activity's own CURRENT completion unchanged rather than ramping
  //    against a fabricated 1970-01-01 (day 0, this codebase's "not
  //    set" sentinel for every date field) as if it were a real date.
  //    scheduleReschedule() is expected to treat "same as before" the
  //    same way its own no-op guards elsewhere already do.
  //  - Otherwise: 0 strictly before effectiveStart, 1 at/after
  //    effectiveFinish, a linear ramp between them - with a guard
  //    against effectiveFinish <= effectiveStart (a milestone where
  //    start==finish, or just bad data) treated as a single instant
  //    rather than dividing by zero.
  float completionFromAsOfDate (int n, float asOfDays) {
    if (this.actualFinish[n] != 0) return 1;

    float effectiveStart = (this.actualStart[n] != 0) ? this.actualStart[n] : this.scheduleStart[n];
    float effectiveFinish = this.scheduleFinish[n];

    if (effectiveStart == 0 || effectiveFinish == 0) return this.completion[n];

    // Zero/negative-duration guard goes BEFORE the "before start" check
    // below, not after - a milestone's own effectiveFinish equals its
    // effectiveStart, and reaching that single instant (asOfDays >=
    // effectiveStart) is what "done" means for it; checking "before
    // start" first would catch asOfDays == effectiveStart and return 0
    // even though the milestone's own date has arrived.
    if (effectiveFinish <= effectiveStart) return (asOfDays >= effectiveStart) ? 1 : 0;

    if (asOfDays <= effectiveStart) return 0;
    if (asOfDays >= effectiveFinish) return 1;
    return (asOfDays - effectiveStart) / (effectiveFinish - effectiveStart);
  }

  // "Started but not yet finished, as of asOfDays" - a plain yes/no
  // counterpart to completionFromAsOfDate() just above, for
  // scheduleSelection.pde's own "select in progress X" commands (which need
  // a clean boolean, not a 0..1 ratio to then have to re-interpret).
  // Deliberately NOT "0 < completionFromAsOfDate(n, asOfDays) < 1":
  // that method's own "dates unset -> return the Activity's current,
  // stored completion unchanged" fallback (see its own comment) would
  // make an Activity with no usable start/finish at all look "in progress"
  // the moment its stored completion happens to sit strictly between 0
  // and 1 for some unrelated reason (e.g. typed by hand, or left over
  // from an earlier Reschedule against dates since cleared) - this
  // method instead treats "nothing solid to compare asOfDays against"
  // as a hard "not in progress", full stop, same effectiveStart/
  // effectiveFinish/actualFinish precedence as completionFromAsOfDate()
  // otherwise. A milestone (or any bad data with effectiveFinish <=
  // effectiveStart) is instantaneous - never "in progress" at a single
  // instant, only not-yet-reached (false) or already-reached (also
  // false here - "reached" is "finished", not "in progress").
  boolean isInProgressAsOf (int n, float asOfDays) {
    if (this.actualFinish[n] != 0) return false; // already finished, whatever the as-of date

    float effectiveStart = (this.actualStart[n] != 0) ? this.actualStart[n] : this.scheduleStart[n];
    float effectiveFinish = this.scheduleFinish[n];

    if (effectiveStart == 0 || effectiveFinish == 0) return false; // nothing solid to compare asOfDays against
    if (effectiveFinish <= effectiveStart) return false; // milestone/bad data - instantaneous, never "in progress"

    return (asOfDays > effectiveStart) && (asOfDays < effectiveFinish);
  }

  // "Already finished, as of asOfDays" - isInProgressAsOf()'s own sibling,
  // same effectiveStart/effectiveFinish/actualFinish precedence and the
  // same deliberate "nothing solid to compare asOfDays against -> hard
  // false" stance (see that method's own header comment for why this
  // never falls back to completionFromAsOfDate()'s own stored-completion
  // fallback). actualFinish being set wins outright, same as
  // completionFromAsOfDate() itself. A milestone (effectiveFinish <=
  // effectiveStart) counts as "completed" the instant asOfDays reaches
  // effectiveStart, same >= boundary completionFromAsOfDate() uses for
  // its own milestone step function.
  //
  // isInProgressAsOf()/isCompletedAsOf()/isNotStartedAsOf() (just below)
  // partition every asOfDays into exactly one of the three once
  // effectiveStart/effectiveFinish are both actually set - not started
  // yet, in progress, or finished, with no gap and no overlap - but all
  // three return false together whenever dates aren't solid enough to
  // place asOfDays against at all, rather than three competing guesses.
  boolean isCompletedAsOf (int n, float asOfDays) {
    if (this.actualFinish[n] != 0) return true; // already actually finished, whatever the as-of date

    float effectiveStart = (this.actualStart[n] != 0) ? this.actualStart[n] : this.scheduleStart[n];
    float effectiveFinish = this.scheduleFinish[n];

    if (effectiveStart == 0 || effectiveFinish == 0) return false; // nothing solid to compare asOfDays against
    if (effectiveFinish <= effectiveStart) return asOfDays >= effectiveStart; // milestone - reached or not

    return asOfDays >= effectiveFinish;
  }

  // "Not yet started, as of asOfDays" - isInProgressAsOf()'s other sibling.
  // An Activity that has actually finished (actualFinish set) can never
  // still read as "not started", whatever asOfDays is - same precedence
  // as isCompletedAsOf()/completionFromAsOfDate() above. See
  // isCompletedAsOf()'s own comment just above for the full three-way
  // partition this, isInProgressAsOf(), and isCompletedAsOf() form together.
  boolean isNotStartedAsOf (int n, float asOfDays) {
    if (this.actualFinish[n] != 0) return false; // already finished - can't still be "not started"

    float effectiveStart = (this.actualStart[n] != 0) ? this.actualStart[n] : this.scheduleStart[n];
    float effectiveFinish = this.scheduleFinish[n];

    if (effectiveStart == 0 || effectiveFinish == 0) return false; // nothing solid to compare asOfDays against
    if (effectiveFinish <= effectiveStart) return asOfDays < effectiveStart; // milestone - not yet reached

    return asOfDays <= effectiveStart;
  }

  // "On hold, as of asOfDays" - unlike isInProgressAsOf()/isCompletedAsOf()/
  // isNotStartedAsOf() just above (which derive their verdict purely from
  // Schedule/Actual Start/Finish), this reads the suspendDate/resumeDate
  // pair instead: a hold is an explicit, recorded interval, not
  // something derivable from the other dates alone.
  //  - suspendDate == 0: never put on hold at all - always false.
  //  - resumeDate == 0 (still on hold, not yet resumed): true for any
  //    asOfDays at or after suspendDate - open-ended into the future
  //    until schedulePutActivityOnHold()/scheduleResumeActivity()
  //    (scheduleMenuActions.pde) record a resumeDate.
  //  - Otherwise: a closed historical window, true only for
  //    suspendDate <= asOfDays < resumeDate - scrubbing the as-of date
  //    to a moment during that past hold still reads as "on hold" at
  //    that moment, same as every other *AsOf() method here treating
  //    asOfDays as a point on the schedule timeline rather than "now".
  //    Only the MOST RECENT hold/resume cycle is ever available this
  //    way (this class's own header comment on suspendDate/resumeDate,
  //    just above their declaration, on why).
  //
  // Callers that want the existing In Progress/Completed/Not Started
  // selection commands to exclude an on-hold Activity
  // (scheduleSelection.pde's own selectInProgressEntitiesOfCategory() and
  // siblings) combine this with isInProgressAsOf()/isCompletedAsOf()/
  // isNotStartedAsOf() themselves rather than this method reaching into
  // them, or them into this one - keeps each predicate independently
  // testable, same as the three already were before this one existed.
  boolean isOnHoldAsOf (int n, float asOfDays) {
    if (this.suspendDate[n] == 0) return false;
    if (this.resumeDate[n] == 0) return asOfDays >= this.suspendDate[n];
    return asOfDays >= this.suspendDate[n] && asOfDays < this.resumeDate[n];
  }

  // "Running late, as of asOfDays" - isCompletedAsOf()'s own shadow.
  // isCompletedAsOf() (above) treats "nothing on record says otherwise"
  // as "finished by now" the moment asOfDays reaches effectiveFinish,
  // even with no actualFinish ever recorded - a schedule-projection
  // default, not a claim that the work actually happened. This method
  // is the other half of that same condition: exactly the Activities
  // isCompletedAsOf() is currently taking on faith. Same effectiveStart/
  // effectiveFinish derivation and the same "nothing solid to compare
  // asOfDays against -> hard false" stance as its siblings above.
  //  - actualFinish set: never delayed, whatever asOfDays is - it
  //    actually finished, full stop (mirrors isCompletedAsOf()'s own
  //    actualFinish precedence, just the opposite verdict).
  //  - effectiveStart/effectiveFinish not both set: false - nothing to
  //    judge "late" against.
  //  - milestone (effectiveFinish <= effectiveStart): delayed once
  //    asOfDays reaches effectiveStart and it still isn't actually
  //    finished - same boundary isCompletedAsOf() uses for its own
  //    milestone step function, just read as "overdue" rather than
  //    "done".
  //  - otherwise: delayed once asOfDays reaches effectiveFinish and
  //    actualFinish is still unset.
  //
  // selectCompletedEntitiesOfCategory()/selectDelayedEntitiesOfCategory()
  // (scheduleSelection.pde) AND this with isCompletedAsOf()'s own
  // complement/selection respectively, same "combine the predicates at
  // the selection call site" pattern isOnHoldAsOf()'s own header comment
  // describes - Select All Completed X no longer silently includes an
  // Activity nothing has actually confirmed is done, and Select All
  // Delayed X picks up exactly the ones it dropped.
  boolean isDelayedAsOf (int n, float asOfDays) {
    if (this.actualFinish[n] != 0) return false; // actually finished - never "delayed", whatever asOfDays is

    float effectiveStart = (this.actualStart[n] != 0) ? this.actualStart[n] : this.scheduleStart[n];
    float effectiveFinish = this.scheduleFinish[n];

    if (effectiveStart == 0 || effectiveFinish == 0) return false; // nothing solid to compare asOfDays against
    if (effectiveFinish <= effectiveStart) return asOfDays >= effectiveStart; // milestone - overdue once reached

    return asOfDays >= effectiveFinish;
  }

  // Tombstones, doesn't remove - see this class's own header comment.
  // Safe to call on an already-deleted entry (idempotent).
  void markDeleted (int n) {
    beginScheduleChange();
    this.deleted[n] = true;
    endScheduleChange();
  }

  void unmarkDeleted (int n) {
    beginScheduleChange();
    this.deleted[n] = false;
    endScheduleChange();
  }

  // Linear scan - this class has no separate index/map structure yet
  // (num is expected to stay small enough, per-project, that this is
  // fine; revisit if that stops being true). Returns -1 for "not
  // found", which every caller is expected to treat as "unassigned",
  // never as an error - exactly the graceful-degradation outcome a
  // cross-history reference is supposed to resolve to once its target
  // has actually been purged (see this class's own header comment).
  int findByPersistentId (String id) {
    if (id == null || id.length() == 0) return -1;
    for (int i = 0; i < this.num; i++) {
      if (this.persistentId[i].equals(id)) return i;
    }
    return -1;
  }

  // Compacts out every tombstoned entry, fixing up every Links entry
  // (links.pde) that referenced one of them by index - either end of a
  // removed Link (whichever one pointed at a deleted Activity) is
  // dropped entirely via allLinks.removeLinksTouchingActivity() first,
  // then every surviving Links index above a removed slot is shifted
  // down by however many deleted entries preceded it, same renumbering
  // every Delete3D-style removal elsewhere in this codebase already
  // does for its own index-array references.
  //
  // persistentId-based references (the future Scene3D-side object link)
  // are NOT fixed up here and can't be - that's the whole point of
  // using an id instead of an index for that one relationship (this
  // class's own header comment). A purge is exactly the moment such a
  // reference is meant to start resolving to "not found" permanently,
  // not a moment that needs to preserve it.
  void purgeDeleted () {
    beginScheduleChange();

    int survivingCount = 0;
    for (int i = 0; i < this.num; i++) if (!this.deleted[i]) survivingCount++;

    if (survivingCount < this.num) {

      // oldToNew[i] = this deleted entry's own replacement index once
      // compacted, or -1 if entry i itself didn't survive - exactly
      // what allLinks.reindexActivities() below needs to fix up its
      // own fromActivity/toActivity fields.
      int[] oldToNew = new int[this.num];

      allLinks.removeLinksTouchingActivity(this); // before compacting - needs this class's own (still full-length) isDeleted() to find them
      allResourceAssignments.removeAssignmentsTouchingActivity(this); // same reason, same moment - resources.pde's own header comment

      String[] newPersistentId = new String[survivingCount];
      String[] newName = new String[survivingCount];
      int[] newWbsNodeIndex = new int[survivingCount];
      String[] newStatus = new String[survivingCount];
      float[] newScheduleStart = new float[survivingCount];
      float[] newScheduleFinish = new float[survivingCount];
      float[] newActualStart = new float[survivingCount];
      float[] newActualFinish = new float[survivingCount];
      float[] newBaseline1Start = new float[survivingCount];
      float[] newBaseline1Finish = new float[survivingCount];
      float[] newBaseline2Start = new float[survivingCount];
      float[] newBaseline2Finish = new float[survivingCount];
      float[] newSuspendDate = new float[survivingCount];
      float[] newResumeDate = new float[survivingCount];
      float[] newPreviousCompletion = new float[survivingCount];
      float[] newCompletion = new float[survivingCount];
      int[] newCalendarIndex = new int[survivingCount];
      boolean[] newDeleted = new boolean[survivingCount];
      String[] newExtraParams = new String[survivingCount];

      int w = 0;
      for (int i = 0; i < this.num; i++) {
        if (this.deleted[i]) {
          oldToNew[i] = -1;
          continue;
        }
        oldToNew[i] = w;
        newPersistentId[w] = this.persistentId[i];
        newName[w] = this.name[i];
        newWbsNodeIndex[w] = this.wbsNodeIndex[i];
        newStatus[w] = this.status[i];
        newScheduleStart[w] = this.scheduleStart[i];
        newScheduleFinish[w] = this.scheduleFinish[i];
        newActualStart[w] = this.actualStart[i];
        newActualFinish[w] = this.actualFinish[i];
        newBaseline1Start[w] = this.baseline1Start[i];
        newBaseline1Finish[w] = this.baseline1Finish[i];
        newBaseline2Start[w] = this.baseline2Start[i];
        newBaseline2Finish[w] = this.baseline2Finish[i];
        newSuspendDate[w] = this.suspendDate[i];
        newResumeDate[w] = this.resumeDate[i];
        newPreviousCompletion[w] = this.previousCompletion[i];
        newCompletion[w] = this.completion[i];
        newCalendarIndex[w] = this.calendarIndex[i];
        newDeleted[w] = this.deleted[i];
        newExtraParams[w] = this.extraParams[i];
        w++;
      }

      this.num = survivingCount;
      this.persistentId = newPersistentId;
      this.name = newName;
      this.wbsNodeIndex = newWbsNodeIndex;
      this.status = newStatus;
      this.scheduleStart = newScheduleStart;
      this.scheduleFinish = newScheduleFinish;
      this.actualStart = newActualStart;
      this.actualFinish = newActualFinish;
      this.baseline1Start = newBaseline1Start;
      this.baseline1Finish = newBaseline1Finish;
      this.baseline2Start = newBaseline2Start;
      this.baseline2Finish = newBaseline2Finish;
      this.suspendDate = newSuspendDate;
      this.resumeDate = newResumeDate;
      this.previousCompletion = newPreviousCompletion;
      this.completion = newCompletion;
      this.calendarIndex = newCalendarIndex;
      this.deleted = newDeleted;
      this.extraParams = newExtraParams;

      allLinks.reindexActivities(oldToNew);
      allResourceAssignments.reindexActivities(oldToNew);
    }

    endScheduleChange();
  }

  JSONObject getExtraParamsObject (int n) {
    return extraParamsToJSONObject(this.getExtraParams(n));
  }

  void setExtraParamsObject (int n, JSONObject obj) {
    this.setExtraParams(n, extraParamsFromJSONObject(obj));
  }

  String getExtraParams (int n) {
    if (this.extraParams == null || n < 0 || n >= this.extraParams.length) return "";
    return this.extraParams[n];
  }

  void setExtraParams (int n, String json) {
    this.extraParams[n] = json;
  }

  // days_from_civil / civil_from_days - the standard, widely-used
  // (Howard Hinnant, public domain) proleptic-Gregorian day-count
  // algorithm, correct for any y/m/d without relying on Java's own
  // Calendar/LocalDate (kept dependency-free, same spirit as this
  // codebase's existing TIME.pde doing its own date arithmetic by
  // hand). Returns days since 1970-01-01 (negative for earlier dates).
  // Not static - Processing wraps every sketch class (this one
  // included) as a non-static inner class of the sketch's own main
  // class, which can't itself declare static methods (only static
  // final constants, like CLASS_STAMP above, are allowed) - so this
  // is a plain instance method despite not touching this.* at all.
  int daysFromYMD (int y, int m, int d) {
    y -= (m <= 2) ? 1 : 0;
    long era = (y >= 0 ? y : y - 399) / 400;
    long yoe = y - era * 400; // [0, 399]
    long doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1; // [0, 365]
    long doe = yoe * 365 + yoe / 4 - yoe / 100 + doy; // [0, 146096]
    return (int) (era * 146097 + doe - 719468);
  }

  // Inverse of daysFromYMD() above - out[] = {year, month, day}. Not
  // static, same reason as daysFromYMD() just above.
  void ymdFromDays (int days, int[] out) {
    long z = days + 719468;
    long era = (z >= 0 ? z : z - 146096) / 146097;
    long doe = z - era * 146097; // [0, 146096]
    long yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365; // [0, 399]
    long y = yoe + era * 400;
    long doy = doe - (365 * yoe + yoe / 4 - yoe / 100); // [0, 365]
    long mp = (5 * doy + 2) / 153; // [0, 11]
    long d = doy - (153 * mp + 2) / 5 + 1; // [1, 31]
    long m = mp + (mp < 10 ? 3 : -9); // [1, 12]
    out[0] = (int) (y + (m <= 2 ? 1 : 0));
    out[1] = (int) m;
    out[2] = (int) d;
  }

  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);
    XML_setInt(parent, "ni", this.num);

    for (int i = 0; i < this.num; i++) {
      XML child = parent.addChild("item");
      XML_setInt(child, "id", i);
      XML_setString(child, "persistentId", this.persistentId[i]);
      XML_setString(child, "name", this.name[i]);
      XML_setInt(child, "wbsNodeIndex", this.wbsNodeIndex[i]);
      XML_setString(child, "status", this.status[i]);
      XML_setFloat(child, "scheduleStart", this.scheduleStart[i]);
      XML_setFloat(child, "scheduleFinish", this.scheduleFinish[i]);
      XML_setFloat(child, "actualStart", this.actualStart[i]);
      XML_setFloat(child, "actualFinish", this.actualFinish[i]);
      XML_setFloat(child, "baseline1Start", this.baseline1Start[i]);
      XML_setFloat(child, "baseline1Finish", this.baseline1Finish[i]);
      XML_setFloat(child, "baseline2Start", this.baseline2Start[i]);
      XML_setFloat(child, "baseline2Finish", this.baseline2Finish[i]);
      XML_setFloat(child, "suspendDate", this.suspendDate[i]);
      XML_setFloat(child, "resumeDate", this.resumeDate[i]);
      XML_setFloat(child, "previousCompletion", this.previousCompletion[i]);
      XML_setFloat(child, "completion", this.completion[i]);
      XML_setInt(child, "calendarIndex", this.calendarIndex[i]);
      XML_setBoolean(child, "deleted", this.deleted[i]);
      XML_setString(child, "extraParams", this.getExtraParams(i));
    }
  }

  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    int ni = XML_getInt(parent, "ni");

    this.makeEmpty(ni);

    XML[] children = parent.getChildren("item");
    for (int i = 0; i < ni; i++) {
      // Falls back to a freshly-generated id for a file written before
      // persistentId existed at all, rather than leaving every such
      // Activity with "" (every one of them would then collide at the
      // very first findByPersistentId("") call, which treats "" as "no
      // id given" - see that method's own guard).
      String id = XML_getString(children[i], "persistentId", "");
      this.persistentId[i] = (id.length() > 0) ? id : this.newPersistentId();

      this.name[i] = XML_getString(children[i], "name", "");
      this.wbsNodeIndex[i] = XML_getInt(children[i], "wbsNodeIndex", -1);
      this.status[i] = XML_getString(children[i], "status", "");
      this.scheduleStart[i] = XML_getFloat(children[i], "scheduleStart", 0);
      this.scheduleFinish[i] = XML_getFloat(children[i], "scheduleFinish", 0);
      this.actualStart[i] = XML_getFloat(children[i], "actualStart", 0);
      this.actualFinish[i] = XML_getFloat(children[i], "actualFinish", 0);
      // Absent (a project file saved before baselines existed) reads
      // back as 0, the same "not set" default a brand-new Activity's
      // own scheduleStart already has - no migration needed.
      this.baseline1Start[i] = XML_getFloat(children[i], "baseline1Start", 0);
      this.baseline1Finish[i] = XML_getFloat(children[i], "baseline1Finish", 0);
      this.baseline2Start[i] = XML_getFloat(children[i], "baseline2Start", 0);
      this.baseline2Finish[i] = XML_getFloat(children[i], "baseline2Finish", 0);
      // Absent (a file saved before On Hold/Resume existed) reads back
      // as 0/0 - never put on hold, same "not set" default a brand-new
      // Activity's own suspendDate/resumeDate already have.
      this.suspendDate[i] = XML_getFloat(children[i], "suspendDate", 0);
      this.resumeDate[i] = XML_getFloat(children[i], "resumeDate", 0);
      this.previousCompletion[i] = constrain(XML_getFloat(children[i], "previousCompletion", 0), 0, 1);
      this.completion[i] = constrain(XML_getFloat(children[i], "completion", 0), 0, 1);
      // Absent (a file saved before Calendars existed) reads back as
      // -1, same "not set, use the project default" value a brand-new
      // Activity's own calendarIndex already has.
      this.calendarIndex[i] = XML_getInt(children[i], "calendarIndex", -1);
      this.deleted[i] = XML_getBoolean(children[i], "deleted");
      this.setExtraParams(i, XML_getString(children[i], "extraParams", ""));
    }
  }
}

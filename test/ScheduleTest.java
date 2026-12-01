import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Covers WbsNodes/Activities/Links (wbsNodes.pde/activities.pde/
// links.pde) - the Schedule data model, independent of its own undo
// history (undoRedoSchedule.pde) and of the UI/linking work that comes
// later. Three things get the most attention here because they're the
// least obvious to get right, and were the actual subject of the
// design discussion that produced this file: persistentId staying
// stable and unique, completion's clamp-on-write (same policy as Phase
// Ratio's own field), and purgeDeleted()'s Links reindexing - the one
// place a bug would silently corrupt the project network rather than
// just throw.
class ScheduleTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= WbsNodes ===========================================

  @Test
  void wbsNodes_makeEmpty_startsAtZero () {
    assertEquals(0, app.allWbsNodes.num);
  }

  @Test
  void wbsNodes_create_appendsAndIncrementsNum () {
    int id = app.allWbsNodes.create("1", "Site Work", -1);

    assertEquals(1, app.allWbsNodes.num);
    assertEquals(0, id);
    assertEquals("1", app.allWbsNodes.getCode(id));
    assertEquals("Site Work", app.allWbsNodes.getName(id));
    assertEquals(-1, app.allWbsNodes.getParentIndex(id));
  }

  @Test
  void wbsNodes_create_childReferencesParentByIndex () {
    int parent = app.allWbsNodes.create("1", "Site Work", -1);
    int child = app.allWbsNodes.create("1.1", "Excavation", parent);

    assertEquals(parent, app.allWbsNodes.getParentIndex(child));
  }

  @Test
  void wbsNodes_toXmlFromXml_roundTrips () {
    app.allWbsNodes.create("1", "Site Work", -1);
    app.allWbsNodes.create("1.1", "Excavation", 0);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allWbsNodes.to_XML(xml);

    app.allWbsNodes.makeEmpty(0);
    assertEquals(0, app.allWbsNodes.num);

    app.allWbsNodes.from_XML(xml);

    assertEquals(2, app.allWbsNodes.num);
    assertEquals("1.1", app.allWbsNodes.getCode(1));
    assertEquals(0, app.allWbsNodes.getParentIndex(1));
  }

  // ================= Activities =========================================

  @Test
  void activities_create_generatesANonEmptyUniquePersistentId () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    String idA = app.allActivities.getPersistentId(a);
    String idB = app.allActivities.getPersistentId(b);

    assertNotNull(idA);
    assertTrue(idA.length() > 0);
    assertNotEquals(idA, idB);
  }

  @Test
  void activities_findByPersistentId_resolvesAndMissesCleanly () {
    int a = app.allActivities.create("Pour Footings", -1);
    String id = app.allActivities.getPersistentId(a);

    assertEquals(a, app.allActivities.findByPersistentId(id));
    assertEquals(-1, app.allActivities.findByPersistentId("not-a-real-id"));
    assertEquals(-1, app.allActivities.findByPersistentId(""));
    assertEquals(-1, app.allActivities.findByPersistentId(null));
  }

  @Test
  void activities_setCompletion_clampsToZeroOneSamePolicyAsPhaseRatio () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setCompletion(a, 1.5f);
    assertEquals(1f, app.allActivities.getCompletion(a), 0.0001f);

    app.allActivities.setCompletion(a, -0.3f);
    assertEquals(0f, app.allActivities.getCompletion(a), 0.0001f);

    app.allActivities.setCompletion(a, 0.42f);
    assertEquals(0.42f, app.allActivities.getCompletion(a), 0.0001f);
  }

  @Test
  void activities_markDeleted_tombstonesWithoutRemoving () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    app.allActivities.markDeleted(a);

    // Still present, still resolvable by id - only purgeDeleted() (below)
    // actually removes it.
    assertEquals(2, app.allActivities.num);
    assertTrue(app.allActivities.isDeleted(a));
    assertFalse(app.allActivities.isDeleted(b));
  }

  @Test
  void activities_daysFromYMD_ymdFromDays_roundTrip () {
    int days = app.allActivities.daysFromYMD(2027, 3, 15);
    int[] out = new int[3];
    app.allActivities.ymdFromDays(days, out);

    assertEquals(2027, out[0]);
    assertEquals(3, out[1]);
    assertEquals(15, out[2]);
  }

  @Test
  void activities_daysFromYMD_isMonotonicAcrossAYearBoundary () {
    // The one thing a cyclical day-of-year representation (TIME.pde's
    // own "date" field) explicitly can't give a schedule - see
    // activities.pde's own header comment on why dates are stored this
    // way instead of reusing TIME's.
    int dec31 = app.allActivities.daysFromYMD(2026, 12, 31);
    int jan1 = app.allActivities.daysFromYMD(2027, 1, 1);

    assertEquals(1, jan1 - dec31);
  }

  @Test
  void activities_toXmlFromXml_roundTripsEveryField () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setStatus(a, "In Progress");
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualStart(a, 101);
    app.allActivities.setBaseline1Start(a, 95);
    app.allActivities.setBaseline1Finish(a, 108);
    app.allActivities.setBaseline2Start(a, 98);
    app.allActivities.setBaseline2Finish(a, 112);
    app.allActivities.setSuspendDate(a, 103);
    app.allActivities.setResumeDate(a, 106);
    app.allActivities.setCompletion(a, 0.75f);
    app.allActivities.setPreviousCompletion(a, 0.5f);
    app.allActivities.setCalendarIndex(a, 2);
    String id = app.allActivities.getPersistentId(a);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allActivities.to_XML(xml);

    app.allActivities.makeEmpty(0);
    app.allActivities.from_XML(xml);

    assertEquals(1, app.allActivities.num);
    assertEquals(id, app.allActivities.getPersistentId(0)); // persistentId itself must survive a round trip, not just regenerate
    assertEquals("In Progress", app.allActivities.getStatus(0));
    assertEquals(100f, app.allActivities.getScheduleStart(0), 0.0001f);
    assertEquals(110f, app.allActivities.getScheduleFinish(0), 0.0001f);
    assertEquals(101f, app.allActivities.getActualStart(0), 0.0001f);
    assertEquals(95f, app.allActivities.getBaseline1Start(0), 0.0001f);
    assertEquals(108f, app.allActivities.getBaseline1Finish(0), 0.0001f);
    assertEquals(98f, app.allActivities.getBaseline2Start(0), 0.0001f);
    assertEquals(112f, app.allActivities.getBaseline2Finish(0), 0.0001f);
    assertEquals(103f, app.allActivities.getSuspendDate(0), 0.0001f);
    assertEquals(106f, app.allActivities.getResumeDate(0), 0.0001f);
    assertEquals(0.75f, app.allActivities.getCompletion(0), 0.0001f);
    assertEquals(0.5f, app.allActivities.getPreviousCompletion(0), 0.0001f);
    assertEquals(2, app.allActivities.getCalendarIndex(0));
    assertFalse(app.allActivities.isDeleted(0));
  }

  // ================= Baselines (activities.pde's own baseline1Start/   =
  // ================= baseline1Finish/baseline2Start/baseline2Finish)    =

  @Test
  void activities_baselines_defaultToUnsetOnANewActivity () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertEquals(0f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(0f, app.allActivities.getBaseline2Finish(a), 0.0001f);
    assertEquals(0f, app.allActivities.getSuspendDate(a), 0.0001f);
    assertEquals(0f, app.allActivities.getResumeDate(a), 0.0001f);
    assertFalse(app.allActivities.isCurrentlyOnHold(a));
  }

  @Test
  void activities_baselines_areIndependentOfEachOtherAndOfTheLiveScheduleDates () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    app.allActivities.setBaseline1Start(a, 90);
    app.allActivities.setBaseline1Finish(a, 105);
    app.allActivities.setBaseline2Start(a, 95);
    app.allActivities.setBaseline2Finish(a, 108);

    // Setting one baseline, or moving the live schedule dates afterward,
    // must never move the other baseline or vice versa - the whole
    // point of a frozen snapshot (activities.pde's own header comment).
    app.allActivities.setScheduleStart(a, 200);
    app.allActivities.setScheduleFinish(a, 210);

    assertEquals(90f, app.allActivities.getBaseline1Start(a), 0.0001f);
    assertEquals(105f, app.allActivities.getBaseline1Finish(a), 0.0001f);
    assertEquals(95f, app.allActivities.getBaseline2Start(a), 0.0001f);
    assertEquals(108f, app.allActivities.getBaseline2Finish(a), 0.0001f);
    assertEquals(200f, app.allActivities.getScheduleStart(a), 0.0001f);
    assertEquals(210f, app.allActivities.getScheduleFinish(a), 0.0001f);
  }

  // ================= Calendars (calendars.pde) ===========================

  @Test
  void calendars_makeEmpty_startsAtZero () {
    assertEquals(0, app.allCalendars.num);
  }

  @Test
  void calendars_create_appendsWithDefaultMonFriMask () {
    int c = app.allCalendars.create("Standard");

    assertEquals(1, app.allCalendars.num);
    assertEquals(0, c);
    assertEquals("Standard", app.allCalendars.getName(c));
    assertEquals(solarchvision_bim.Calendars.DEFAULT_WORKING_DAYS_MASK, app.allCalendars.getWorkingDaysMask(c));
    assertEquals(0, app.allCalendars.getExceptionDayCount(c));
  }

  @Test
  void calendars_dayOfWeek_matchesKnownCalendarDates () {
    // 1970-01-01 (day 0, activities.pde's own epoch) was a Thursday;
    // this class's own 0=Sunday..6=Saturday indexing (its own header
    // comment on why) makes that weekday 4.
    assertEquals(4, app.allCalendars.dayOfWeek(0)); // Thu 1970-01-01
    assertEquals(5, app.allCalendars.dayOfWeek(1)); // Fri 1970-01-02
    assertEquals(6, app.allCalendars.dayOfWeek(2)); // Sat 1970-01-03
    assertEquals(0, app.allCalendars.dayOfWeek(3)); // Sun 1970-01-04
    assertEquals(1, app.allCalendars.dayOfWeek(4)); // Mon 1970-01-05
  }

  @Test
  void calendars_dayOfWeek_handlesDatesBeforeTheEpoch () {
    // A negative day-count (before 1970-01-01) must still fold back
    // into [0, 6] - Java's own % can return a negative result for a
    // negative dividend, which dayOfWeek()'s own header comment flags
    // as exactly the case this guards against.
    int dec311969 = app.allActivities.daysFromYMD(1969, 12, 31); // Wednesday, the day before the epoch
    assertEquals(3, app.allCalendars.dayOfWeek(dec311969));
  }

  @Test
  void calendars_isWorkingDay_defaultMaskIsMonFri () {
    int c = app.allCalendars.create("Standard");

    assertTrue(app.allCalendars.isWorkingDay(c, 0)); // Thu
    assertTrue(app.allCalendars.isWorkingDay(c, 1)); // Fri
    assertFalse(app.allCalendars.isWorkingDay(c, 2)); // Sat
    assertFalse(app.allCalendars.isWorkingDay(c, 3)); // Sun
    assertTrue(app.allCalendars.isWorkingDay(c, 4)); // Mon
  }

  @Test
  void calendars_isWorkingDay_exceptionOverridesAWorkingWeekday () {
    int c = app.allCalendars.create("Standard");

    assertTrue(app.allCalendars.isWorkingDay(c, 0)); // Thu, working before the exception
    app.allCalendars.addExceptionDay(c, 0);
    assertFalse(app.allCalendars.isWorkingDay(c, 0)); // holiday now, same weekday

    app.allCalendars.removeExceptionDay(c, 0);
    assertTrue(app.allCalendars.isWorkingDay(c, 0)); // removing it restores the weekday mask's own answer
  }

  @Test
  void calendars_isWorkingDay_exceptionOnAnAlreadyNonWorkingDayChangesNothing () {
    // The one-directional stance this class's own header comment
    // describes - an exception can only ever turn a day OFF, never ON.
    int c = app.allCalendars.create("Standard");
    app.allCalendars.addExceptionDay(c, 2); // Saturday - already non-working via the mask

    assertFalse(app.allCalendars.isWorkingDay(c, 2));
  }

  @Test
  void calendars_isWorkingDay_outOfRangeIndexFallsBackToDefaultMaskWithNoExceptions () {
    // No Calendar created at all - calendars.pde's own header comment
    // on why this must still give a sensible Monday-Friday default
    // rather than treating every day as working.
    assertTrue(app.allCalendars.isWorkingDay(-1, 0)); // Thu
    assertFalse(app.allCalendars.isWorkingDay(-1, 2)); // Sat
    assertFalse(app.allCalendars.isWorkingDay(99, 2)); // Sat, also out of range the other direction
  }

  @Test
  void calendars_toggleWorkingDay_flipsOnlyThatBit () {
    int c = app.allCalendars.create("Standard");
    int before = app.allCalendars.getWorkingDaysMask(c);

    app.allCalendars.toggleWorkingDay(c, 6); // Saturday - normally off
    assertTrue(app.allCalendars.isWorkingDay(c, 2)); // 1970-01-03, a Saturday, now working
    assertEquals(before | (1 << 6), app.allCalendars.getWorkingDaysMask(c));

    app.allCalendars.toggleWorkingDay(c, 6); // back off
    assertEquals(before, app.allCalendars.getWorkingDaysMask(c));
  }

  @Test
  void calendars_setWorkingDaysMask_masksToTheLow7Bits () {
    int c = app.allCalendars.create("Standard");

    app.allCalendars.setWorkingDaysMask(c, 0xFFFFFFFF); // every bit set, including far above bit 6
    assertEquals(0x7F, app.allCalendars.getWorkingDaysMask(c));
  }

  @Test
  void calendars_addWorkingDays_skipsNonWorkingDaysInBetween () {
    int c = app.allCalendars.create("Standard");

    // Day 0 is Thursday 1970-01-01. One working day forward is Friday
    // (day 1). Two working days forward skips the Sat/Sun weekend
    // (days 2-3) and lands on Monday (day 4).
    assertEquals(1, app.allCalendars.addWorkingDays(c, 0, 1));
    assertEquals(4, app.allCalendars.addWorkingDays(c, 0, 2));
  }

  @Test
  void calendars_addWorkingDays_zeroOrNegativeDurationIsANoOp () {
    int c = app.allCalendars.create("Standard");

    assertEquals(100, app.allCalendars.addWorkingDays(c, 100, 0));
    assertEquals(100, app.allCalendars.addWorkingDays(c, 100, -5));
  }

  @Test
  void calendars_workingDaysBetween_isTheInverseOfAddWorkingDays () {
    int c = app.allCalendars.create("Standard");

    int finish = app.allCalendars.addWorkingDays(c, 0, 2); // day 4, per the test above
    assertEquals(2, app.allCalendars.workingDaysBetween(c, 0, finish));
  }

  @Test
  void calendars_workingDaysBetween_nonPositiveRangeReturnsZero () {
    int c = app.allCalendars.create("Standard");

    assertEquals(0, app.allCalendars.workingDaysBetween(c, 10, 10));
    assertEquals(0, app.allCalendars.workingDaysBetween(c, 10, 5));
  }

  @Test
  void calendars_subtractWorkingDays_isTheReverseOfAddWorkingDays () {
    int c = app.allCalendars.create("Standard");

    int finish = app.allCalendars.addWorkingDays(c, 0, 2); // day 4, per calendars_addWorkingDays_skipsNonWorkingDaysInBetween
    assertEquals(0, app.allCalendars.subtractWorkingDays(c, finish, 2));
  }

  @Test
  void calendars_subtractWorkingDays_skipsNonWorkingDaysInBetween () {
    int c = app.allCalendars.create("Standard");

    // Day 4 is Monday. One working day back is Friday (day 1), skipping
    // the Sat/Sun weekend (days 2-3) it would otherwise land inside.
    assertEquals(1, app.allCalendars.subtractWorkingDays(c, 4, 1));
  }

  @Test
  void calendars_subtractWorkingDays_zeroOrNegativeDurationIsANoOp () {
    int c = app.allCalendars.create("Standard");

    assertEquals(100, app.allCalendars.subtractWorkingDays(c, 100, 0));
    assertEquals(100, app.allCalendars.subtractWorkingDays(c, 100, -5));
  }

  @Test
  void calendars_snapForwardToWorkingDay_leavesAnAlreadyWorkingDayUnchanged () {
    int c = app.allCalendars.create("Standard");

    assertEquals(0, app.allCalendars.snapForwardToWorkingDay(c, 0)); // Thu, already working
  }

  @Test
  void calendars_snapForwardToWorkingDay_stepsForwardOffAWeekend () {
    int c = app.allCalendars.create("Standard");

    assertEquals(4, app.allCalendars.snapForwardToWorkingDay(c, 2)); // Sat -> Mon
    assertEquals(4, app.allCalendars.snapForwardToWorkingDay(c, 3)); // Sun -> Mon
  }

  @Test
  void calendars_snapBackwardToWorkingDay_leavesAnAlreadyWorkingDayUnchanged () {
    int c = app.allCalendars.create("Standard");

    assertEquals(1, app.allCalendars.snapBackwardToWorkingDay(c, 1)); // Fri, already working
  }

  @Test
  void calendars_snapBackwardToWorkingDay_stepsBackwardOffAWeekend () {
    int c = app.allCalendars.create("Standard");

    assertEquals(1, app.allCalendars.snapBackwardToWorkingDay(c, 2)); // Sat -> Fri
    assertEquals(1, app.allCalendars.snapBackwardToWorkingDay(c, 3)); // Sun -> Fri
  }

  @Test
  void calendars_addWorkingDays_allDaysOffDoesNotHangAndReturnsCappedResult () {
    // Every weekday toggled off - the degenerate calendar
    // MAX_CALENDAR_STEP_DAYS (calendars.pde's own field comment) guards
    // against. Only claim here is that this returns (doesn't loop
    // forever) - the exact capped value isn't itself meaningful.
    int c = app.allCalendars.create("Never Working");
    app.allCalendars.setWorkingDaysMask(c, 0);

    int result = app.allCalendars.addWorkingDays(c, 0, 5);
    assertTrue(result > 0); // stepped forward up to the cap, didn't hang
  }

  @Test
  void calendars_snapForwardToWorkingDay_allDaysOffFallsBackToInputUnchanged () {
    int c = app.allCalendars.create("Never Working");
    app.allCalendars.setWorkingDaysMask(c, 0);

    assertEquals(50, app.allCalendars.snapForwardToWorkingDay(c, 50));
  }

  @Test
  void calendars_effectiveCalendarIndexForActivity_usesOwnOverrideWhenSet () {
    int cal0 = app.allCalendars.create("A");
    int cal1 = app.allCalendars.create("B");
    app.allDefaultCalendarIndex = cal0;

    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCalendarIndex(a, cal1);

    assertEquals(cal1, app.allCalendars.effectiveCalendarIndexForActivity(a));
  }

  @Test
  void calendars_effectiveCalendarIndexForActivity_fallsBackToProjectDefaultWhenUnset () {
    int cal0 = app.allCalendars.create("A");
    app.allDefaultCalendarIndex = cal0;

    int a = app.allActivities.create("Pour Footings", -1); // calendarIndex defaults to -1 - never overridden

    assertEquals(cal0, app.allCalendars.effectiveCalendarIndexForActivity(a));
  }

  @Test
  void calendars_toXmlFromXml_roundTripsNameMaskAndExceptions () {
    int c = app.allCalendars.create("Night Shift");
    app.allCalendars.setWorkingDaysMask(c, 0x7F); // every day working
    app.allCalendars.addExceptionDay(c, 10);
    app.allCalendars.addExceptionDay(c, 20);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allCalendars.to_XML(xml);

    app.allCalendars.makeEmpty(0);
    app.allCalendars.from_XML(xml);

    assertEquals(1, app.allCalendars.num);
    assertEquals("Night Shift", app.allCalendars.getName(0));
    assertEquals(0x7F, app.allCalendars.getWorkingDaysMask(0));
    assertEquals(2, app.allCalendars.getExceptionDayCount(0));
    assertTrue(app.allCalendars.isExceptionDay(0, 10));
    assertTrue(app.allCalendars.isExceptionDay(0, 20));
  }

  @Test
  void calendars_toXmlFromXml_roundTripsACalendarWithNoExceptions () {
    // The empty-exceptions-list path (an empty joined string) is its
    // own edge case worth covering separately from the "has exceptions"
    // test above - a naive split(",") on an empty string returns [""],
    // not an empty array, which from_XML()'s own try/catch around
    // Integer.parseInt must tolerate without adding a bogus "0"
    // exception day.
    int c = app.allCalendars.create("Standard");

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allCalendars.to_XML(xml);

    app.allCalendars.makeEmpty(0);
    app.allCalendars.from_XML(xml);

    assertEquals(0, app.allCalendars.getExceptionDayCount(0));
  }

  // ================= Activities.calendarIndex ============================

  @Test
  void activities_calendarIndex_defaultsToMinusOne () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertEquals(-1, app.allActivities.getCalendarIndex(a));
  }

  @Test
  void activities_calendarIndex_roundTripsThroughXml () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCalendarIndex(a, 3);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allActivities.to_XML(xml);

    app.allActivities.makeEmpty(0);
    app.allActivities.from_XML(xml);

    assertEquals(3, app.allActivities.getCalendarIndex(0));
  }

  @Test
  void purgeDeleted_preservesCalendarIndexAttachedToTheCorrectActivity () {
    int a = app.allActivities.create("Pour Footings", -1); // will be deleted
    int b = app.allActivities.create("Frame Walls", -1);

    app.allActivities.setCalendarIndex(b, 2);
    app.allActivities.markDeleted(a);
    app.allActivities.purgeDeleted();

    assertEquals(1, app.allActivities.num);
    assertEquals(2, app.allActivities.getCalendarIndex(0));
  }

  @Test
  void purgeDeleted_preservesSuspendAndResumeDatesAttachedToTheCorrectActivity () {
    int a = app.allActivities.create("Pour Footings", -1); // will be deleted
    int b = app.allActivities.create("Frame Walls", -1);

    app.allActivities.setSuspendDate(b, 50);
    app.allActivities.setResumeDate(b, 60);
    app.allActivities.markDeleted(a);
    app.allActivities.purgeDeleted();

    assertEquals(1, app.allActivities.num);
    assertEquals(50f, app.allActivities.getSuspendDate(0), 0.0001f);
    assertEquals(60f, app.allActivities.getResumeDate(0), 0.0001f);
  }

  // ================= previousCompletion (activities.pde's own          =
  // ================= "one step back" field) ==============================

  @Test
  void activities_previousCompletion_defaultsToZeroOnANewActivity () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertEquals(0f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void activities_previousCompletion_isIndependentOfCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setCompletion(a, 0.9f);
    app.allActivities.setPreviousCompletion(a, 0.3f);

    assertEquals(0.9f, app.allActivities.getCompletion(a), 0.0001f);
    assertEquals(0.3f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  @Test
  void activities_setPreviousCompletion_clampsToZeroOneSamePolicyAsCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);

    app.allActivities.setPreviousCompletion(a, 1.5f);
    assertEquals(1f, app.allActivities.getPreviousCompletion(a), 0.0001f);

    app.allActivities.setPreviousCompletion(a, -0.3f);
    assertEquals(0f, app.allActivities.getPreviousCompletion(a), 0.0001f);
  }

  // ================= completionFromAsOfDate (activities.pde) ============

  @Test
  void completionFromAsOfDate_actualFinishSet_isAlwaysOneRegardlessOfAsOfDate () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 105);

    // Even an as-of date well before the Activity ever started - once
    // actualFinish is set it reads as done, no ramping (this method's
    // own header comment).
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 50), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_eitherEndpointUnset_returnsCurrentCompletionUnchanged () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.42f);

    // Neither Start nor Finish set at all.
    assertEquals(0.42f, app.allActivities.completionFromAsOfDate(a, 500), 0.0001f);

    // Only Finish set - Start (Planned and Actual both) still 0. This is
    // the case the method's own header comment calls out: ramping
    // against a fabricated day-0 Start would be wrong, so it must bail
    // out the same as the fully-unset case above.
    app.allActivities.setScheduleFinish(a, 110);
    assertEquals(0.42f, app.allActivities.completionFromAsOfDate(a, 500), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_beforeStart_isZero () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 100), 0.0001f);
    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 90), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_atOrAfterFinish_isOne () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 110), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 200), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_midway_rampsLinearlyBetweenStartAndFinish () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0.5f, app.allActivities.completionFromAsOfDate(a, 105), 0.0001f);
    assertEquals(0.3f, app.allActivities.completionFromAsOfDate(a, 103), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_zeroDurationMilestone_isAStepFunctionNotADivideByZero () {
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100);

    assertEquals(0f, app.allActivities.completionFromAsOfDate(a, 99), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 100), 0.0001f);
    assertEquals(1f, app.allActivities.completionFromAsOfDate(a, 101), 0.0001f);
  }

  @Test
  void completionFromAsOfDate_prefersActualStartOverPlannedStart () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100); // Planned - would put asOfDays=105 at the very start, 0%
    app.allActivities.setActualStart(a, 90);    // Actual - same asOfDays is now 15 of 20 days in
    app.allActivities.setScheduleFinish(a, 110);

    assertEquals(0.75f, app.allActivities.completionFromAsOfDate(a, 105), 0.0001f);
  }

  // ================= isInProgressAsOf (activities.pde) =====================

  @Test
  void isInProgressAsOf_actualFinishSet_isAlwaysFalseRegardlessOfAsOfDate () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 105);

    // Same "actualFinish wins, no ramping" precedence as
    // completionFromAsOfDate_actualFinishSet_isAlwaysOneRegardlessOfAsOfDate
    // above - an as-of date well before this Activity ever started still
    // reads as already finished, never "in progress".
    assertFalse(app.allActivities.isInProgressAsOf(a, 50));
    assertFalse(app.allActivities.isInProgressAsOf(a, 105));
  }

  @Test
  void isInProgressAsOf_eitherEndpointUnset_isAlwaysFalse_evenWithAFractionalStoredCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);
    // Deliberately a fractional, clearly-"in progress"-looking stored
    // completion - this method must NOT fall back to it the way
    // completionFromAsOfDate() does (see this method's own header
    // comment on exactly why): "no usable dates" must read as "not
    // in progress", not get confused with a genuinely in-progress Activity.
    app.allActivities.setCompletion(a, 0.42f);

    // Neither Start nor Finish set at all.
    assertFalse(app.allActivities.isInProgressAsOf(a, 500));

    // Only Finish set - Start (Planned and Actual both) still 0.
    app.allActivities.setScheduleFinish(a, 110);
    assertFalse(app.allActivities.isInProgressAsOf(a, 500));
  }

  @Test
  void isInProgressAsOf_beforeStart_isFalse () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    // At exactly effectiveStart it hasn't started yet either - same
    // "<=" boundary completionFromAsOfDate() itself uses for its own
    // "before start -> 0" case.
    assertFalse(app.allActivities.isInProgressAsOf(a, 100));
    assertFalse(app.allActivities.isInProgressAsOf(a, 90));
  }

  @Test
  void isInProgressAsOf_atOrAfterFinish_isFalse () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertFalse(app.allActivities.isInProgressAsOf(a, 110));
    assertFalse(app.allActivities.isInProgressAsOf(a, 200));
  }

  @Test
  void isInProgressAsOf_strictlyBetweenStartAndFinish_isTrue () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertTrue(app.allActivities.isInProgressAsOf(a, 105));
    assertTrue(app.allActivities.isInProgressAsOf(a, 101));
    assertTrue(app.allActivities.isInProgressAsOf(a, 109));
  }

  @Test
  void isInProgressAsOf_zeroDurationMilestone_isNeverInProgress () {
    // A milestone is instantaneous - never "in progress", only
    // not-yet-reached or already-reached, same reasoning as
    // completionFromAsOfDate_zeroDurationMilestone_isAStepFunctionNotADivideByZero
    // above, just with both of that step function's own two sides
    // being "false" here instead of 0/1.
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100);

    assertFalse(app.allActivities.isInProgressAsOf(a, 99));
    assertFalse(app.allActivities.isInProgressAsOf(a, 100));
    assertFalse(app.allActivities.isInProgressAsOf(a, 101));
  }

  @Test
  void isInProgressAsOf_prefersActualStartOverPlannedStart () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100); // Planned - asOfDays=95 would be "before start" against this alone
    app.allActivities.setActualStart(a, 90);    // Actual - the same asOfDays is now after this one
    app.allActivities.setScheduleFinish(a, 110);

    assertTrue(app.allActivities.isInProgressAsOf(a, 95));
  }

  // ================= isCompletedAsOf (activities.pde) ====================

  @Test
  void isCompletedAsOf_actualFinishSet_isAlwaysTrueRegardlessOfAsOfDate () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 105);

    assertTrue(app.allActivities.isCompletedAsOf(a, 50));
    assertTrue(app.allActivities.isCompletedAsOf(a, 105));
  }

  @Test
  void isCompletedAsOf_eitherEndpointUnset_isAlwaysFalse_evenWithAFractionalStoredCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.42f);

    // Neither Start nor Finish set at all.
    assertFalse(app.allActivities.isCompletedAsOf(a, 500));

    // Only Finish set - Start (Planned and Actual both) still 0.
    app.allActivities.setScheduleFinish(a, 110);
    assertFalse(app.allActivities.isCompletedAsOf(a, 500));
  }

  @Test
  void isCompletedAsOf_beforeFinish_isFalse () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertFalse(app.allActivities.isCompletedAsOf(a, 90));
    assertFalse(app.allActivities.isCompletedAsOf(a, 105));
    assertFalse(app.allActivities.isCompletedAsOf(a, 109));
  }

  @Test
  void isCompletedAsOf_atOrAfterFinish_isTrue () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertTrue(app.allActivities.isCompletedAsOf(a, 110));
    assertTrue(app.allActivities.isCompletedAsOf(a, 200));
  }

  @Test
  void isCompletedAsOf_zeroDurationMilestone_isAStepFunction () {
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100);

    assertFalse(app.allActivities.isCompletedAsOf(a, 99));
    assertTrue(app.allActivities.isCompletedAsOf(a, 100));
    assertTrue(app.allActivities.isCompletedAsOf(a, 101));
  }

  @Test
  void isCompletedAsOf_prefersActualStartOverPlannedStart_forTheMilestoneCase () {
    // effectiveStart comes from Actual Start when set, same as
    // isInProgressAsOf's own precedence test above - exercised here via a
    // milestone, whose completed/not-completed split sits right at
    // effectiveStart itself.
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100); // Planned
    app.allActivities.setActualStart(a, 90);    // Actual - wins
    app.allActivities.setScheduleFinish(a, 90); // milestone at the Actual Start

    assertTrue(app.allActivities.isCompletedAsOf(a, 90));
    assertFalse(app.allActivities.isCompletedAsOf(a, 89));
  }

  // ================= isNotStartedAsOf (activities.pde) ======================

  @Test
  void isNotStartedAsOf_actualFinishSet_isAlwaysFalseRegardlessOfAsOfDate () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 105);

    assertFalse(app.allActivities.isNotStartedAsOf(a, 50));
    assertFalse(app.allActivities.isNotStartedAsOf(a, 105));
  }

  @Test
  void isNotStartedAsOf_eitherEndpointUnset_isAlwaysFalse_evenWithAFractionalStoredCompletion () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(a, 0.42f);

    assertFalse(app.allActivities.isNotStartedAsOf(a, 500));

    app.allActivities.setScheduleFinish(a, 110);
    assertFalse(app.allActivities.isNotStartedAsOf(a, 500));
  }

  @Test
  void isNotStartedAsOf_atOrBeforeStart_isTrue () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    // At exactly effectiveStart it hasn't started yet either - same
    // "<=" boundary isInProgressAsOf_beforeStart_isFalse exercises above.
    assertTrue(app.allActivities.isNotStartedAsOf(a, 100));
    assertTrue(app.allActivities.isNotStartedAsOf(a, 90));
  }

  @Test
  void isNotStartedAsOf_afterStart_isFalse () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertFalse(app.allActivities.isNotStartedAsOf(a, 101));
    assertFalse(app.allActivities.isNotStartedAsOf(a, 110));
    assertFalse(app.allActivities.isNotStartedAsOf(a, 200));
  }

  @Test
  void isNotStartedAsOf_zeroDurationMilestone_isAStepFunction () {
    int a = app.allActivities.create("Submit Permit", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100);

    assertTrue(app.allActivities.isNotStartedAsOf(a, 99));
    assertFalse(app.allActivities.isNotStartedAsOf(a, 100));
    assertFalse(app.allActivities.isNotStartedAsOf(a, 101));
  }

  @Test
  void isNotStartedAsOf_prefersActualStartOverPlannedStart () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100); // Planned - asOfDays=95 would be "not started" against this alone
    app.allActivities.setActualStart(a, 90);    // Actual - the same asOfDays is now after this one
    app.allActivities.setScheduleFinish(a, 110);

    assertFalse(app.allActivities.isNotStartedAsOf(a, 95));
  }

  @Test
  void isInProgressCompletedNotStarted_partitionEveryAsOfDayIntoExactlyOne_whenDatesAreSolid () {
    // The three-way split invariant called out in isCompletedAsOf's/
    // isNotStartedAsOf's own header comments: once effectiveStart and
    // effectiveFinish are both actually set, isInProgressAsOf/
    // isCompletedAsOf/isNotStartedAsOf partition every asOfDays into
    // exactly one true verdict, never zero and never two.
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    float[] samples = { 50, 99, 100, 101, 105, 109, 110, 111, 200 };
    for (float asOfDays : samples) {
      boolean inProgress = app.allActivities.isInProgressAsOf(a, asOfDays);
      boolean completed = app.allActivities.isCompletedAsOf(a, asOfDays);
      boolean notStarted = app.allActivities.isNotStartedAsOf(a, asOfDays);
      int trueCount = (inProgress ? 1 : 0) + (completed ? 1 : 0) + (notStarted ? 1 : 0);
      assertEquals(1, trueCount, "asOfDays=" + asOfDays + " should match exactly one of in-progress/completed/not-started");
    }
  }

  // ================= isDelayedAsOf (activities.pde) =======================

  @Test
  void isDelayedAsOf_noDatesSetAtAll_isAlwaysFalse () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertFalse(app.allActivities.isDelayedAsOf(a, 50));
    assertFalse(app.allActivities.isDelayedAsOf(a, 500));
  }

  @Test
  void isDelayedAsOf_notYetPastScheduleFinish_isFalse () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertFalse(app.allActivities.isDelayedAsOf(a, 99));
    assertFalse(app.allActivities.isDelayedAsOf(a, 105));
    assertFalse(app.allActivities.isDelayedAsOf(a, 109));
  }

  @Test
  void isDelayedAsOf_pastScheduleFinishWithNoActualFinishRecorded_isTrue () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    assertTrue(app.allActivities.isDelayedAsOf(a, 110));
    assertTrue(app.allActivities.isDelayedAsOf(a, 200));
  }

  @Test
  void isDelayedAsOf_actualFinishSet_isNeverDelayedWhateverAsOfDaysIs () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);
    app.allActivities.setActualFinish(a, 150); // finished late, but it DID finish

    assertFalse(app.allActivities.isDelayedAsOf(a, 110));
    assertFalse(app.allActivities.isDelayedAsOf(a, 150));
    assertFalse(app.allActivities.isDelayedAsOf(a, 500));
  }

  @Test
  void isDelayedAsOf_milestone_isOverdueOnceEffectiveStartIsReachedWithNoActualFinish () {
    int a = app.allActivities.create("Permit Approved", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 100); // milestone - instantaneous

    assertFalse(app.allActivities.isDelayedAsOf(a, 99));
    assertTrue(app.allActivities.isDelayedAsOf(a, 100));
    assertTrue(app.allActivities.isDelayedAsOf(a, 200));
  }

  @Test
  void isDelayedAsOf_isExactlyTheComplementOfIsCompletedAsOfsOwnActualFinishFreeVerdict () {
    // isCompletedAsOf() (activities.pde) treats "asOfDays has reached
    // effectiveFinish, with no actualFinish recorded" as "completed" on
    // faith - isDelayedAsOf() is that exact same condition read as
    // "overdue" instead. With no actualFinish ever set, the two must
    // always agree with each other (completed <=> delayed) across every
    // asOfDays sample, by construction.
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 100);
    app.allActivities.setScheduleFinish(a, 110);

    float[] samples = { 50, 99, 100, 101, 105, 109, 110, 111, 200 };
    for (float asOfDays : samples) {
      boolean completed = app.allActivities.isCompletedAsOf(a, asOfDays);
      boolean delayed = app.allActivities.isDelayedAsOf(a, asOfDays);
      assertEquals(completed, delayed, "asOfDays=" + asOfDays + " - completed and delayed should agree with no actualFinish set");
    }
  }

  // ================= isOnHoldAsOf / isCurrentlyOnHold (activities.pde) ===

  @Test
  void isOnHoldAsOf_neverSuspended_isAlwaysFalse () {
    int a = app.allActivities.create("Pour Footings", -1);

    assertFalse(app.allActivities.isOnHoldAsOf(a, 50));
    assertFalse(app.allActivities.isOnHoldAsOf(a, 500));
  }

  @Test
  void isOnHoldAsOf_suspendedWithNoResumeYet_isOpenEndedTrueFromSuspendDateOnward () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setSuspendDate(a, 100);

    assertFalse(app.allActivities.isOnHoldAsOf(a, 99)); // before the hold even started
    assertTrue(app.allActivities.isOnHoldAsOf(a, 100));
    assertTrue(app.allActivities.isOnHoldAsOf(a, 500)); // still open-ended, far into the future
  }

  @Test
  void isOnHoldAsOf_resumed_isTrueOnlyInsideTheClosedHistoricalWindow () {
    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setSuspendDate(a, 100);
    app.allActivities.setResumeDate(a, 110);

    assertFalse(app.allActivities.isOnHoldAsOf(a, 99));
    assertTrue(app.allActivities.isOnHoldAsOf(a, 100));
    assertTrue(app.allActivities.isOnHoldAsOf(a, 105));
    assertFalse(app.allActivities.isOnHoldAsOf(a, 110)); // resumeDate itself - no longer held
    assertFalse(app.allActivities.isOnHoldAsOf(a, 200));
  }

  @Test
  void isCurrentlyOnHold_trueOnlyWhileSuspendedAndNotYetResumed () {
    int a = app.allActivities.create("Pour Footings", -1);
    assertFalse(app.allActivities.isCurrentlyOnHold(a));

    app.allActivities.setSuspendDate(a, 100);
    assertTrue(app.allActivities.isCurrentlyOnHold(a));

    app.allActivities.setResumeDate(a, 110);
    assertFalse(app.allActivities.isCurrentlyOnHold(a));
  }

  // ================= Links / purgeDeleted ================================

  @Test
  void links_create_referencesActivitiesByIndex () {
    int a = app.allActivities.create("Pour Footings", -1);
    int b = app.allActivities.create("Frame Walls", -1);

    int link = app.allLinks.create(a, b, "FS", 0);

    assertEquals(a, app.allLinks.getFromActivity(link));
    assertEquals(b, app.allLinks.getToActivity(link));
    assertEquals("FS", app.allLinks.getType(link));
  }

  @Test
  void purgeDeleted_removesOnlyTombstonedActivitiesAndReindexesLinks () {
    int a = app.allActivities.create("Pour Footings", -1); // will be deleted
    int b = app.allActivities.create("Frame Walls", -1);
    int c = app.allActivities.create("Roof", -1);

    int linkAB = app.allLinks.create(a, b, "FS", 0); // touches the deleted one - must be dropped
    int linkBC = app.allLinks.create(b, c, "FS", 0); // untouched - must survive, reindexed

    String idB = app.allActivities.getPersistentId(b);
    String idC = app.allActivities.getPersistentId(c);

    // b's own baseline data must survive compaction attached to b, not
    // end up on whatever Activity happens to land at b's old index -
    // same concern purgeDeleted()'s own header comment raises for every
    // other per-Activity field.
    app.allActivities.setBaseline1Start(b, 50);
    app.allActivities.setBaseline1Finish(b, 60);
    app.allActivities.setBaseline2Start(b, 55);
    app.allActivities.setBaseline2Finish(b, 65);
    app.allActivities.setPreviousCompletion(b, 0.33f);

    app.allActivities.markDeleted(a);
    app.allActivities.purgeDeleted();

    assertEquals(2, app.allActivities.num);
    assertEquals(1, app.allLinks.num); // only linkBC should survive

    // b and c shifted down by one slot each (a's own slot was removed) -
    // persistentId is what actually identifies them now, not their old
    // index, exactly the distinction this class's own header comment
    // draws.
    int newB = app.allActivities.findByPersistentId(idB);
    int newC = app.allActivities.findByPersistentId(idC);
    assertEquals(0, newB);
    assertEquals(1, newC);

    assertEquals(newB, app.allLinks.getFromActivity(0));
    assertEquals(newC, app.allLinks.getToActivity(0));

    assertEquals(50f, app.allActivities.getBaseline1Start(newB), 0.0001f);
    assertEquals(60f, app.allActivities.getBaseline1Finish(newB), 0.0001f);
    assertEquals(55f, app.allActivities.getBaseline2Start(newB), 0.0001f);
    assertEquals(65f, app.allActivities.getBaseline2Finish(newB), 0.0001f);
    assertEquals(0.33f, app.allActivities.getPreviousCompletion(newB), 0.0001f);
  }

  @Test
  void purgeDeleted_doesNothingWhenNoActivityIsDeleted () {
    app.allActivities.create("Pour Footings", -1);
    app.allActivities.create("Frame Walls", -1);
    app.allLinks.create(0, 1, "FS", 0);

    app.allActivities.purgeDeleted();

    assertEquals(2, app.allActivities.num);
    assertEquals(1, app.allLinks.num);
  }

  // ================= Resources / ResourceAssignments (resources.pde) =====

  @Test
  void resources_makeEmpty_startsAtZero () {
    assertEquals(0, app.allResources.num);
  }

  @Test
  void resources_create_appendsWithDefaultMaxAvailabilityOfOne () {
    int r = app.allResources.create("Crew A");

    assertEquals(1, app.allResources.num);
    assertEquals(0, r);
    assertEquals("Crew A", app.allResources.getName(r));
    assertEquals(1f, app.allResources.getMaxAvailability(r), 0.0001f);
  }

  @Test
  void resources_setName_setMaxAvailability () {
    int r = app.allResources.create("Crew A");

    app.allResources.setName(r, "Night Shift Crew");
    app.allResources.setMaxAvailability(r, 4);

    assertEquals("Night Shift Crew", app.allResources.getName(r));
    assertEquals(4f, app.allResources.getMaxAvailability(r), 0.0001f);
  }

  @Test
  void resources_toXmlFromXml_roundTrips () {
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 3);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allResources.to_XML(xml);

    app.allResources.makeEmpty(0);
    assertEquals(0, app.allResources.num);

    app.allResources.from_XML(xml);

    assertEquals(1, app.allResources.num);
    assertEquals("Crew A", app.allResources.getName(0));
    assertEquals(3f, app.allResources.getMaxAvailability(0), 0.0001f);
  }

  @Test
  void resourceAssignments_makeEmpty_startsAtZero () {
    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void resourceAssignments_create_referencesActivityAndResourceByIndex () {
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");

    int asg = app.allResourceAssignments.create(a, r, 2.5f);

    assertEquals(a, app.allResourceAssignments.getActivityIndex(asg));
    assertEquals(r, app.allResourceAssignments.getResourceIndex(asg));
    assertEquals(2.5f, app.allResourceAssignments.getUnits(asg), 0.0001f);
  }

  @Test
  void resourceAssignments_setUnits () {
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");
    int asg = app.allResourceAssignments.create(a, r, 1);

    app.allResourceAssignments.setUnits(asg, 5);

    assertEquals(5f, app.allResourceAssignments.getUnits(asg), 0.0001f);
  }

  @Test
  void resourceAssignments_removeAt_compactsArray () {
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");
    app.allResourceAssignments.create(a, r, 1);
    int second = app.allResourceAssignments.create(a, r, 2);

    app.allResourceAssignments.removeAt(0);

    assertEquals(1, app.allResourceAssignments.num);
    assertEquals(2f, app.allResourceAssignments.getUnits(0), 0.0001f); // the surviving (former second) entry shifted down
  }

  @Test
  void resourceAssignments_toXmlFromXml_roundTrips () {
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");
    app.allResourceAssignments.create(a, r, 2.5f);

    processing.data.XML xml = new processing.data.XML("wrapper");
    app.allResourceAssignments.to_XML(xml);

    app.allResourceAssignments.makeEmpty(0);
    assertEquals(0, app.allResourceAssignments.num);

    app.allResourceAssignments.from_XML(xml);

    assertEquals(1, app.allResourceAssignments.num);
    assertEquals(a, app.allResourceAssignments.getActivityIndex(0));
    assertEquals(r, app.allResourceAssignments.getResourceIndex(0));
    assertEquals(2.5f, app.allResourceAssignments.getUnits(0), 0.0001f);
  }

  @Test
  void purgeDeleted_removesAssignmentsTouchingDeletedActivityAndReindexesSurvivors () {
    int a = app.allActivities.create("Pour Footings", -1); // will be deleted
    int b = app.allActivities.create("Frame Walls", -1);
    int r = app.allResources.create("Crew A");

    app.allResourceAssignments.create(a, r, 1); // touches the deleted one - must be dropped
    int survivingAssignment = app.allResourceAssignments.create(b, r, 3); // untouched - must survive, reindexed

    String idB = app.allActivities.getPersistentId(b);

    app.allActivities.markDeleted(a);
    app.allActivities.purgeDeleted();

    assertEquals(1, app.allActivities.num);
    assertEquals(1, app.allResourceAssignments.num); // only the assignment on b survives

    int newB = app.allActivities.findByPersistentId(idB);
    assertEquals(0, newB);
    assertEquals(newB, app.allResourceAssignments.getActivityIndex(0));
    assertEquals(3f, app.allResourceAssignments.getUnits(0), 0.0001f);
  }

  // ================= computeResourceOverallocation (resources.pde) =======
  //
  // Same pure-function shape computeCriticalPath() (criticalPath.pde)
  // already establishes - every test calls it directly. Day 0 is
  // Thursday 1970-01-01, same epoch/weekday anchor the Calendars tests
  // above already rely on.

  @Test
  void computeResourceOverallocation_noResources_returnsEmptyResult () {
    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertEquals(0, result.numResources);
  }

  @Test
  void computeResourceOverallocation_resourceWithNoAssignments_isNeverOverallocated () {
    app.allResources.create("Idle Crew");

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertFalse(result.overallocated[0]);
    assertEquals(0, result.overallocatedDays.get(0).size());
  }

  @Test
  void computeResourceOverallocation_demandAtOrUnderMax_isNotOverallocated () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 2);

    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 0); // Thu
    app.allActivities.setScheduleFinish(a, 1); // Fri
    app.allResourceAssignments.create(a, r, 2); // exactly at max, not over

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertFalse(result.overallocated[r]);
    assertEquals(2f, result.peakDemand[r], 0.0001f);
  }

  @Test
  void computeResourceOverallocation_demandOverMax_flagsOnlyTheWorkingDaysInRange () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 1);

    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 0); // Thu
    app.allActivities.setScheduleFinish(a, 3); // Sun - spans the Sat/Sun weekend
    app.allResourceAssignments.create(a, r, 2); // over the max of 1

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertTrue(result.overallocated[r]);
    assertEquals(2f, result.peakDemand[r], 0.0001f);
    // Only Thu (0) and Fri (1) are working days in this range - Sat (2)
    // and Sun (3) never demand the Resource at all, so they're never
    // flagged even though they fall inside the Activity's own date span.
    assertEquals(java.util.Arrays.asList(0, 1), result.overallocatedDays.get(r));
  }

  @Test
  void computeResourceOverallocation_twoOverlappingAssignments_demandSums () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 1);

    int x = app.allActivities.create("X", -1);
    app.allActivities.setScheduleStart(x, 4); // Mon - not day 0, which activities.pde's own convention treats as "not set" when both ends are 0
    app.allActivities.setScheduleFinish(x, 4);
    app.allResourceAssignments.create(x, r, 1);

    int y = app.allActivities.create("Y", -1);
    app.allActivities.setScheduleStart(y, 4); // same day
    app.allActivities.setScheduleFinish(y, 4);
    app.allResourceAssignments.create(y, r, 1);

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertTrue(result.overallocated[r]);
    assertEquals(2f, result.peakDemand[r], 0.0001f); // 1 + 1, both demanding the same day
  }

  @Test
  void computeResourceOverallocation_deletedActivity_ignoredEntirely () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 1);

    int a = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(a, 4);
    app.allActivities.setScheduleFinish(a, 4);
    app.allResourceAssignments.create(a, r, 5); // would hugely overallocate if counted
    app.allActivities.markDeleted(a);

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertFalse(result.overallocated[r]);
  }

  @Test
  void computeResourceOverallocation_milestone_demandsExactlyThatOneDay () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 1);

    int a = app.allActivities.create("Inspection", -1);
    app.allActivities.setScheduleStart(a, 4); // Mon - not day 0, which activities.pde's own convention treats as "not set" when both ends are 0
    app.allActivities.setScheduleFinish(a, 4); // same day - a milestone
    app.allResourceAssignments.create(a, r, 2);

    solarchvision_bim.ResourceOverallocationResult result = app.computeResourceOverallocation();

    assertEquals(java.util.Arrays.asList(4), result.overallocatedDays.get(r));
  }

  // ================= Schedule undo/redo (undoRedoSchedule.pde) ===========

  @Test
  void scheduleUndoRedo_undoesAndRedoesAnActivityCreate () {
    app.seedScheduleHistory();

    app.allActivities.create("Pour Footings", -1);
    assertEquals(1, app.allActivities.num);

    app.undoScheduleChange();
    assertEquals(0, app.allActivities.num);

    app.redoScheduleChange();
    assertEquals(1, app.allActivities.num);
  }

  @Test
  void scheduleUndoRedo_isIndependentOfScene3DUndoRedo () {
    app.seedScheduleHistory();
    app.seedScene3DHistory();

    app.allActivities.create("Pour Footings", -1);

    // A Scene3D-history undo must never move the Schedule - see
    // undoRedoSchedule.pde's own header comment on why this is a
    // separate history in the first place.
    app.undoScene3DChange();

    assertEquals(1, app.allActivities.num);
  }

  @Test
  void scheduleUndoRedo_undoesAndRedoesAResourceAssignmentCreate () {
    // ResourceAssignments (resources.pde) lives inside this same
    // snapshot, unlike Resources itself - this file's own header
    // comment on why - so an assignment create/undo/redo must behave
    // exactly like the Activity create test just above.
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");
    app.seedScheduleHistory();

    app.allResourceAssignments.create(a, r, 2);
    assertEquals(1, app.allResourceAssignments.num);

    app.undoScheduleChange();
    assertEquals(0, app.allResourceAssignments.num);

    app.redoScheduleChange();
    assertEquals(1, app.allResourceAssignments.num);
  }

  // ================= scheduleLinking.pde (object <-> Activity) ==========

  @Test
  void linking_unassignedTargetResolvesToMinusOne () {
    app.allGroups.makeEmpty(1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);

    assertEquals(-1, app.linkedActivityIndexForTarget(target));
  }

  @Test
  void linking_assignThenResolve_roundTrips () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);

    app.setLinkedActivityForTarget(target, activity);

    assertEquals(activity, app.linkedActivityIndexForTarget(target));
    // Stored by persistentId, not by index - the actual value sitting
    // in the entity's own extraParams must be the Activity's id string,
    // never a bare array index (see this file's own header comment on
    // why a cross-history reference can't be an index).
    assertEquals(
      app.allActivities.getPersistentId(activity),
      app.allGroups.getExtraParamsObject(0).getString(app.ACTIVITY_LINK_KEY, "")
    );
  }

  @Test
  void linking_unassign_removesTheKeyEntirely () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.setLinkedActivityForTarget(target, -1);

    assertEquals(-1, app.linkedActivityIndexForTarget(target));
    assertFalse(app.allGroups.getExtraParamsObject(0).hasKey(app.ACTIVITY_LINK_KEY));
  }

  @Test
  void linking_danglingLinkAfterPurgeResolvesToMinusOne () {
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.allActivities.markDeleted(activity);
    app.allActivities.purgeDeleted();

    // The link's own stale persistentId is left in place (purge only
    // ever touches Activities/Links, never any scene entity's own
    // extraParams) but must no longer resolve to a live Activity.
    assertEquals(-1, app.linkedActivityIndexForTarget(target));
  }

  @Test
  void linking_targetsLinkedToActivity_findsOnlyItsOwnLinks () {
    app.allGroups.makeEmpty(2);
    int activityA = app.allActivities.create("Pour Footings", -1);
    int activityB = app.allActivities.create("Frame Walls", -1);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activityA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 1), activityB);

    java.util.ArrayList<solarchvision_bim.ExtraParamsSelectionTarget> linkedToA = app.targetsLinkedToActivity(activityA);

    assertEquals(1, linkedToA.size());
    assertEquals("group", linkedToA.get(0).category);
    assertEquals(0, linkedToA.get(0).index);
  }

  // ================= immediateSuccessorActivities / allSuccessorActivities
  // (scheduleLinking.pde) ====================================================

  @Test
  void immediateSuccessors_leafActivity_isEmpty () {
    int a = app.allActivities.create("Leaf", -1);

    assertTrue(app.immediateSuccessorActivities(a).isEmpty());
  }

  @Test
  void immediateSuccessors_findsOnlyActivitiesDirectlyLinkedFrom_notTransitively () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0); // A -> B -> C, but A's own IMMEDIATE successor is only B

    java.util.Set<Integer> successorsOfA = app.immediateSuccessorActivities(a);

    assertEquals(1, successorsOfA.size());
    assertTrue(successorsOfA.contains(b));
    assertFalse(successorsOfA.contains(c));
  }

  @Test
  void immediateSuccessors_anyLinkTypeCounts_notJustFS () {
    int a = app.allActivities.create("A", -1);
    int ss = app.allActivities.create("SS", -1);
    int ff = app.allActivities.create("FF", -1);
    int sf = app.allActivities.create("SF", -1);
    app.allLinks.create(a, ss, "SS", 0);
    app.allLinks.create(a, ff, "FF", 0);
    app.allLinks.create(a, sf, "SF", 0);

    java.util.Set<Integer> successorsOfA = app.immediateSuccessorActivities(a);

    assertEquals(3, successorsOfA.size());
    assertTrue(successorsOfA.contains(ss));
    assertTrue(successorsOfA.contains(ff));
    assertTrue(successorsOfA.contains(sf));
  }

  @Test
  void immediateSuccessors_dedupesMultipleLinksToTheSameTarget () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(a, b, "SS", 2); // a second, different Link between the same pair

    assertEquals(1, app.immediateSuccessorActivities(a).size());
  }

  @Test
  void immediateSuccessors_excludesALinkTargetThatsBeenDeleted () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allActivities.markDeleted(b); // tombstoned, not yet purged - the dangling Link is left in place

    assertTrue(app.immediateSuccessorActivities(a).isEmpty());
  }

  @Test
  void immediateSuccessors_outOfRangeActivityIndex_isEmpty () {
    assertTrue(app.immediateSuccessorActivities(-1).isEmpty());
    assertTrue(app.immediateSuccessorActivities(999).isEmpty());
  }

  @Test
  void allSuccessors_walksTheFullTransitiveClosure_notJustOneHop () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    int d = app.allActivities.create("D", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allLinks.create(c, d, "FS", 0);

    java.util.Set<Integer> successorsOfA = app.allSuccessorActivities(a);

    assertEquals(3, successorsOfA.size());
    assertTrue(successorsOfA.contains(b));
    assertTrue(successorsOfA.contains(c));
    assertTrue(successorsOfA.contains(d));
  }

  @Test
  void allSuccessors_diamondReconverge_neverDuplicatesTheSharedDescendant () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    int join = app.allActivities.create("Join", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(a, c, "FS", 0);
    app.allLinks.create(b, join, "FS", 0);
    app.allLinks.create(c, join, "FS", 0); // join is reachable through BOTH branches

    java.util.Set<Integer> successorsOfA = app.allSuccessorActivities(a);

    assertEquals(3, successorsOfA.size()); // b, c, join - join counted once, not twice
    assertTrue(successorsOfA.contains(b));
    assertTrue(successorsOfA.contains(c));
    assertTrue(successorsOfA.contains(join));
  }

  @Test
  void allSuccessors_cycleInTheNetwork_terminatesAndNeverIncludesTheStartingActivityItself () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allLinks.create(c, a, "FS", 0); // closes the cycle back to A

    java.util.Set<Integer> successorsOfA = app.allSuccessorActivities(a); // must terminate, not loop forever

    assertEquals(2, successorsOfA.size());
    assertTrue(successorsOfA.contains(b));
    assertTrue(successorsOfA.contains(c));
    assertFalse(successorsOfA.contains(a)); // never includes the starting Activity itself, cycle or not
  }

  @Test
  void allSuccessors_excludesASuccessorThatsBeenDeletedAndAnythingOnlyReachableThroughIt () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1); // only reachable through B
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allActivities.markDeleted(b);

    java.util.Set<Integer> successorsOfA = app.allSuccessorActivities(a);

    assertTrue(successorsOfA.isEmpty());
  }

  // ================= immediatePredecessorActivities / allPredecessorActivities
  // (scheduleLinking.pde) - exact mirror of the Successors tests above, walking
  // the Links graph backward instead of forward ===============================

  @Test
  void immediatePredecessors_leafActivity_isEmpty () {
    int a = app.allActivities.create("Leaf", -1);

    assertTrue(app.immediatePredecessorActivities(a).isEmpty());
  }

  @Test
  void immediatePredecessors_findsOnlyActivitiesDirectlyLinkedTo_notTransitively () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0); // A -> B -> C, but C's own IMMEDIATE predecessor is only B

    java.util.Set<Integer> predecessorsOfC = app.immediatePredecessorActivities(c);

    assertEquals(1, predecessorsOfC.size());
    assertTrue(predecessorsOfC.contains(b));
    assertFalse(predecessorsOfC.contains(a));
  }

  @Test
  void immediatePredecessors_anyLinkTypeCounts_notJustFS () {
    int a = app.allActivities.create("A", -1);
    int ss = app.allActivities.create("SS", -1);
    int ff = app.allActivities.create("FF", -1);
    int sf = app.allActivities.create("SF", -1);
    app.allLinks.create(ss, a, "SS", 0);
    app.allLinks.create(ff, a, "FF", 0);
    app.allLinks.create(sf, a, "SF", 0);

    java.util.Set<Integer> predecessorsOfA = app.immediatePredecessorActivities(a);

    assertEquals(3, predecessorsOfA.size());
    assertTrue(predecessorsOfA.contains(ss));
    assertTrue(predecessorsOfA.contains(ff));
    assertTrue(predecessorsOfA.contains(sf));
  }

  @Test
  void immediatePredecessors_dedupesMultipleLinksFromTheSameSource () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(a, b, "SS", 2); // a second, different Link between the same pair

    assertEquals(1, app.immediatePredecessorActivities(b).size());
  }

  @Test
  void immediatePredecessors_excludesALinkSourceThatsBeenDeleted () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allActivities.markDeleted(a); // tombstoned, not yet purged - the dangling Link is left in place

    assertTrue(app.immediatePredecessorActivities(b).isEmpty());
  }

  @Test
  void immediatePredecessors_outOfRangeActivityIndex_isEmpty () {
    assertTrue(app.immediatePredecessorActivities(-1).isEmpty());
    assertTrue(app.immediatePredecessorActivities(999).isEmpty());
  }

  @Test
  void allPredecessors_walksTheFullTransitiveClosure_notJustOneHop () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    int d = app.allActivities.create("D", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allLinks.create(c, d, "FS", 0);

    java.util.Set<Integer> predecessorsOfD = app.allPredecessorActivities(d);

    assertEquals(3, predecessorsOfD.size());
    assertTrue(predecessorsOfD.contains(a));
    assertTrue(predecessorsOfD.contains(b));
    assertTrue(predecessorsOfD.contains(c));
  }

  @Test
  void allPredecessors_diamondConverge_neverDuplicatesTheSharedAncestor () {
    int source = app.allActivities.create("Source", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    int join = app.allActivities.create("Join", -1);
    app.allLinks.create(source, b, "FS", 0);
    app.allLinks.create(source, c, "FS", 0);
    app.allLinks.create(b, join, "FS", 0);
    app.allLinks.create(c, join, "FS", 0); // source is reachable through BOTH branches

    java.util.Set<Integer> predecessorsOfJoin = app.allPredecessorActivities(join);

    assertEquals(3, predecessorsOfJoin.size()); // source, b, c - source counted once, not twice
    assertTrue(predecessorsOfJoin.contains(source));
    assertTrue(predecessorsOfJoin.contains(b));
    assertTrue(predecessorsOfJoin.contains(c));
  }

  @Test
  void allPredecessors_cycleInTheNetwork_terminatesAndNeverIncludesTheStartingActivityItself () {
    int a = app.allActivities.create("A", -1);
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allLinks.create(c, a, "FS", 0); // closes the cycle back to A

    java.util.Set<Integer> predecessorsOfA = app.allPredecessorActivities(a); // must terminate, not loop forever

    assertEquals(2, predecessorsOfA.size());
    assertTrue(predecessorsOfA.contains(b));
    assertTrue(predecessorsOfA.contains(c));
    assertFalse(predecessorsOfA.contains(a)); // never includes the starting Activity itself, cycle or not
  }

  @Test
  void allPredecessors_excludesAPredecessorThatsBeenDeletedAndAnythingOnlyReachableThroughIt () {
    int a = app.allActivities.create("A", -1); // only reachable through B
    int b = app.allActivities.create("B", -1);
    int c = app.allActivities.create("C", -1);
    app.allLinks.create(a, b, "FS", 0);
    app.allLinks.create(b, c, "FS", 0);
    app.allActivities.markDeleted(b);

    java.util.Set<Integer> predecessorsOfC = app.allPredecessorActivities(c);

    assertTrue(predecessorsOfC.isEmpty());
  }

  // ================= scheduleShading.pde (Phase Ratio <- Activity) ======

  @Test
  void shading_unlinkedFaceIsLeftAlone () {
    app.allFaces.makeEmpty(1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);

    boolean synced = app.syncPhaseRatioFromLinkedActivity(target);

    assertFalse(synced);
    assertEquals(1f, app.allFaces.getPhaseRatio(0), 0.0001f); // untouched default
  }

  @Test
  void shading_linkedFacePicksUpItsActivitysCompletion () {
    app.allFaces.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(activity, 0.3f);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);
    app.setLinkedActivityForTarget(target, activity);

    boolean synced = app.syncPhaseRatioFromLinkedActivity(target);

    assertTrue(synced);
    assertEquals(0.3f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void shading_groupCategoryHasNoPhaseRatioToSync () {
    // scheduleLinking.pde lets a "group" be linked, but groups.pde has
    // no phaseRatio field of its own to drive (groupsHasPhaseRatio ==
    // false) - see this file's own header comment on why cascading to
    // member geometry is future work, not this step's.
    app.allGroups.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("group", 0);
    app.setLinkedActivityForTarget(target, activity);

    assertFalse(app.syncPhaseRatioFromLinkedActivity(target));
  }

  @Test
  void shading_syncAll_onlyTouchesLinkedPhaseRatioEntities () {
    app.allFaces.makeEmpty(2);
    app.allGroups.makeEmpty(1);
    int activityA = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setCompletion(activityA, 0.6f);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), activityA);
    // face index 1 left unlinked; the group link (no phaseRatio) must not count either.
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activityA);

    int syncedCount = app.syncAllPhaseRatiosFromActivities();

    assertEquals(1, syncedCount);
    assertEquals(0.6f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(1f, app.allFaces.getPhaseRatio(1), 0.0001f); // unlinked - left at default
  }

  // ===== Group-link cascade (scheduleShading.pde's own syncGroupCascade) =====

  @Test
  void shadingCascade_linkedGroupPushesItsActivitysCompletionToEveryMember () {
    app.allFaces.makeEmpty(3);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 1); // owns faces 0 and 1; face 2 is outside the group entirely

    int activity = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setCompletion(activity, 0.75f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activity);

    int syncedCount = app.syncAllPhaseRatiosFromActivities();

    assertEquals(2, syncedCount);
    assertEquals(0.75f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(0.75f, app.allFaces.getPhaseRatio(1), 0.0001f);
    assertEquals(1f, app.allFaces.getPhaseRatio(2), 0.0001f); // outside the group's own range - untouched
  }

  @Test
  void shadingCascade_aDirectPerEntityLinkOutranksItsOwnGroupsCascade () {
    app.allFaces.makeEmpty(2);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 1); // owns both faces

    int groupActivity = app.allActivities.create("Frame Walls", -1);
    app.allActivities.setCompletion(groupActivity, 0.3f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), groupActivity);

    int faceActivity = app.allActivities.create("Install Window", -1);
    app.allActivities.setCompletion(faceActivity, 0.9f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), faceActivity); // more specific than the group's own cascade

    int syncedCount = app.syncAllPhaseRatiosFromActivities();

    assertEquals(2, syncedCount); // face 0 (direct) + face 1 (cascaded)
    assertEquals(0.9f, app.allFaces.getPhaseRatio(0), 0.0001f); // its own direct link wins
    assertEquals(0.3f, app.allFaces.getPhaseRatio(1), 0.0001f); // only the group's own cascade reaches it
  }

  @Test
  void shadingCascade_twoOverlappingGroups_theLowerIndexedGroupWins () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(2);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);
    app.allGroups.setStart_Face(1, 0);
    app.allGroups.setStop_Face(1, 0); // both groups claim the same one face

    int activity0 = app.allActivities.create("Group 0 Activity", -1);
    app.allActivities.setCompletion(activity0, 0.4f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activity0);

    int activity1 = app.allActivities.create("Group 1 Activity", -1);
    app.allActivities.setCompletion(activity1, 0.8f);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 1), activity1);

    app.syncAllPhaseRatiosFromActivities();

    assertEquals(0.4f, app.allFaces.getPhaseRatio(0), 0.0001f); // Group 0's own cascade claimed it first
  }

  @Test
  void shadingCascade_worksForTheAsOfDateSweepToo () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);

    int activity = app.allActivities.create("Pour Slab", -1);
    app.allActivities.setScheduleStart(activity, 10);
    app.allActivities.setScheduleFinish(activity, 20);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activity);

    int syncedCount = app.syncAllPhaseRatiosFromActivitiesAsOf(15);

    assertEquals(1, syncedCount);
    assertEquals(0.5f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void shadingCascade_unlinkedGroupCascadesNothing () {
    app.allFaces.makeEmpty(1);
    app.allGroups.makeEmpty(1);
    app.allGroups.setStart_Face(0, 0);
    app.allGroups.setStop_Face(0, 0);
    // no link set on the group at all

    int syncedCount = app.syncAllPhaseRatiosFromActivities();

    assertEquals(0, syncedCount);
    assertEquals(1f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  // ========== scheduleShading.pde (Phase Ratio <- As-Of Date, "4D") ======

  @Test
  void shadingAsOf_unlinkedFaceIsLeftAlone () {
    app.allFaces.makeEmpty(1);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);

    boolean synced = app.syncPhaseRatioFromLinkedActivityAsOf(target, 10);

    assertFalse(synced);
    assertEquals(1f, app.allFaces.getPhaseRatio(0), 0.0001f); // untouched default
  }

  @Test
  void shadingAsOf_linkedFaceDerivesFromAsOfDateNotStoredCompletion () {
    app.allFaces.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(activity, 10);
    app.allActivities.setScheduleFinish(activity, 20);
    app.allActivities.setCompletion(activity, 0.9f); // deliberately stale/unrelated to the as-of derivation below
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);
    app.setLinkedActivityForTarget(target, activity);

    boolean synced = app.syncPhaseRatioFromLinkedActivityAsOf(target, 15); // halfway through

    assertTrue(synced);
    assertEquals(0.5f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(0.9f, app.allActivities.getCompletion(activity), 0.0001f); // never written back - view-only
  }

  @Test
  void shadingAsOf_beforeStart_isZero () {
    app.allFaces.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(activity, 10);
    app.allActivities.setScheduleFinish(activity, 20);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.syncPhaseRatioFromLinkedActivityAsOf(target, 5);

    assertEquals(0f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void shadingAsOf_afterFinish_isOne () {
    app.allFaces.makeEmpty(1);
    int activity = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(activity, 10);
    app.allActivities.setScheduleFinish(activity, 20);
    solarchvision_bim.ExtraParamsSelectionTarget target = app.new ExtraParamsSelectionTarget("face", 0);
    app.setLinkedActivityForTarget(target, activity);

    app.syncPhaseRatioFromLinkedActivityAsOf(target, 99);

    assertEquals(1f, app.allFaces.getPhaseRatio(0), 0.0001f);
  }

  @Test
  void shadingAsOf_syncAll_onlyTouchesLinkedPhaseRatioEntities () {
    app.allFaces.makeEmpty(2);
    app.allGroups.makeEmpty(1);
    int activityA = app.allActivities.create("Pour Footings", -1);
    app.allActivities.setScheduleStart(activityA, 10);
    app.allActivities.setScheduleFinish(activityA, 20);

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("face", 0), activityA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("group", 0), activityA); // no phaseRatio - must not count

    int syncedCount = app.syncAllPhaseRatiosFromActivitiesAsOf(15);

    assertEquals(1, syncedCount);
    assertEquals(0.5f, app.allFaces.getPhaseRatio(0), 0.0001f);
    assertEquals(1f, app.allFaces.getPhaseRatio(1), 0.0001f); // unlinked - left at default
  }

  // ================= Critical Path (criticalPath.pde) =====================
  //
  // computeCriticalPath() is a pure function (no UI_rollout, no
  // beginScheduleChange()/endScheduleChange()), so every test below
  // calls it directly and inspects the returned CriticalPathResult -
  // scheduleComputeCriticalPath()'s own thin wrapper (storing the
  // result on UI_rollout, returning a critical count) is covered
  // separately in ScheduleMenuActionsTest.java. Day 0 is Thursday
  // 1970-01-01, same epoch/weekday anchor the Calendars tests above
  // already rely on.

  @Test
  void computeCriticalPath_noActivities_returnsEmptyResult () {
    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertEquals(0, result.num);
    assertEquals(0f, result.projectFinish, 0.001f);
  }

  @Test
  void computeCriticalPath_singleActivityNoLinks_hasZeroFloatAndIsCritical () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int start = 0;
    int finish = app.allCalendars.addWorkingDays(c, start, 5);
    int a = app.allActivities.create("Solo", -1);
    app.allActivities.setScheduleStart(a, start);
    app.allActivities.setScheduleFinish(a, finish);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertEquals(start, result.earlyStart[a], 0.001f);
    assertEquals(finish, result.earlyFinish[a], 0.001f);
    assertEquals(start, result.lateStart[a], 0.001f);
    assertEquals(finish, result.lateFinish[a], 0.001f);
    assertEquals(0f, result.totalFloat[a], 0.001f);
    assertTrue(result.critical[a]);
    assertEquals(finish, result.projectFinish, 0.001f);
  }

  @Test
  void computeCriticalPath_fsLinkZeroLag_chainHasNoFloatAndBothCritical () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int predStart = 0;
    int predFinish = app.allCalendars.addWorkingDays(c, predStart, 3);
    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, predStart);
    app.allActivities.setScheduleFinish(pred, predFinish);

    int succStart = 1000; // irrelevant - overridden entirely by the FS Link below
    int succDuration = 2;
    int succFinish = app.allCalendars.addWorkingDays(c, succStart, succDuration);
    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, succStart);
    app.allActivities.setScheduleFinish(succ, succFinish);

    app.allLinks.create(pred, succ, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertEquals(predFinish, result.earlyStart[succ], 0.001f); // FS, zero lag - starts exactly when the predecessor finishes
    float expectedSuccFinish = app.allCalendars.addWorkingDays(c, predFinish, succDuration);
    assertEquals(expectedSuccFinish, result.earlyFinish[succ], 0.001f);
    assertEquals(expectedSuccFinish, result.projectFinish, 0.001f);
    assertEquals(0f, result.totalFloat[pred], 0.001f);
    assertEquals(0f, result.totalFloat[succ], 0.001f);
    assertTrue(result.critical[pred]);
    assertTrue(result.critical[succ]);
  }

  @Test
  void computeCriticalPath_parallelPaths_shorterPathHasPositiveFloatAndIsNotCritical () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int start = 0;
    int longPath = app.allActivities.create("Long", -1);
    app.allActivities.setScheduleStart(longPath, start);
    app.allActivities.setScheduleFinish(longPath, app.allCalendars.addWorkingDays(c, start, 5));

    int shortPath = app.allActivities.create("Short", -1);
    app.allActivities.setScheduleStart(shortPath, start);
    app.allActivities.setScheduleFinish(shortPath, app.allCalendars.addWorkingDays(c, start, 2));

    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 2000); // irrelevant, overridden by its two FS predecessors
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(c, 2000, 1));

    app.allLinks.create(longPath, join, "FS", 0);
    app.allLinks.create(shortPath, join, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertEquals(0f, result.totalFloat[longPath], 0.001f);
    assertTrue(result.critical[longPath]);
    assertTrue(result.totalFloat[shortPath] > 0f); // slack equal to how much shorter it is than the Long path
    assertFalse(result.critical[shortPath]);
    assertEquals(0f, result.totalFloat[join], 0.001f);
    assertTrue(result.critical[join]);
  }

  @Test
  void computeCriticalPath_ssLink_successorStartsSameDayAsPredecessor () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0);
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, 0, 5));

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 2));

    app.allLinks.create(pred, succ, "SS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(result.earlyStart[pred], result.earlyStart[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_ffLink_successorFinishesSameDayAsPredecessor () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int predFinish = app.allCalendars.addWorkingDays(c, 0, 5);
    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0);
    app.allActivities.setScheduleFinish(pred, predFinish);

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 2));

    app.allLinks.create(pred, succ, "FF", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(predFinish, result.earlyFinish[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_sfLink_successorFinishesWhenPredecessorStarts () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int predStart = 0;
    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, predStart);
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, predStart, 5));

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 2));

    app.allLinks.create(pred, succ, "SF", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(predStart, result.earlyFinish[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_positiveFsLag_pushesSuccessorStartOutByThatManyDays () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0); // Thu
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, 0, 1)); // Fri (day 1)

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 1));

    app.allLinks.create(pred, succ, "FS", 3); // Fri (1) + 3 = day 4, Monday - no weekend snap needed

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(4f, result.earlyStart[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_negativeSsLag_allowsSuccessorToStartBeforePredecessor () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0); // Thu
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, 0, 5));

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 1));

    app.allLinks.create(pred, succ, "SS", -2); // day -2, a Tuesday - still a working day, no snap

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(-2f, result.earlyStart[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_calendarAware_snapsAConstraintThatLandsOnAWeekendForward () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0); // Thu
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, 0, 1)); // Fri (day 1)

    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 1000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 1000, 1));

    app.allLinks.create(pred, succ, "FS", 1); // Fri (1) + 1 = day 2, Saturday - must snap forward to Monday (day 4)

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(4f, result.earlyStart[succ], 0.001f);
  }

  @Test
  void computeCriticalPath_zeroDurationMilestone_earlyAndLateStartEqualFinish () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int a = app.allActivities.create("Milestone", -1);
    app.allActivities.setScheduleStart(a, 5);
    app.allActivities.setScheduleFinish(a, 5); // same day - zero duration

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertEquals(result.earlyStart[a], result.earlyFinish[a], 0.001f);
    assertEquals(result.lateStart[a], result.lateFinish[a], 0.001f);
    assertEquals(result.earlyStart[a], result.lateStart[a], 0.001f);
  }

  @Test
  void computeCriticalPath_cycle_detectedAndNoNumbersComputed () {
    int a1 = app.allActivities.create("A1", -1);
    app.allActivities.setScheduleStart(a1, 0);
    app.allActivities.setScheduleFinish(a1, 1);
    int a2 = app.allActivities.create("A2", -1);
    app.allActivities.setScheduleStart(a2, 0);
    app.allActivities.setScheduleFinish(a2, 1);

    app.allLinks.create(a1, a2, "FS", 0);
    app.allLinks.create(a2, a1, "FS", 0); // closes the cycle

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertTrue(result.hasCycle);
    assertTrue(result.cycleActivities.contains(a1));
    assertTrue(result.cycleActivities.contains(a2));
    // No partial numbers for either Activity caught in the cycle - this
    // class's own header comment on why.
    assertEquals(0f, result.earlyStart[a1], 0.001f);
    assertEquals(0f, result.earlyFinish[a1], 0.001f);
    assertFalse(result.critical[a1]);
  }

  @Test
  void computeCriticalPath_deletedActivity_excludedFromTheNetworkEntirely () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int a1 = app.allActivities.create("Keep", -1);
    app.allActivities.setScheduleStart(a1, 0);
    app.allActivities.setScheduleFinish(a1, app.allCalendars.addWorkingDays(c, 0, 3));

    int a2 = app.allActivities.create("Deleted", -1);
    app.allActivities.setScheduleStart(a2, 0);
    app.allActivities.setScheduleFinish(a2, app.allCalendars.addWorkingDays(c, 0, 3));
    app.allActivities.markDeleted(a2);

    // A Link still exists pointing at the deleted Activity (only
    // purgeDeleted() would actually remove it, same reason
    // Links.removeLinksTouchingActivity()'s own header comment gives) -
    // computeCriticalPath() must treat it as if it weren't there, not
    // let it drag a1's own result off from what it'd be standalone.
    app.allLinks.create(a1, a2, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertEquals(0f, result.totalFloat[a1], 0.001f);
    assertTrue(result.critical[a1]);
    // The deleted Activity's own slot is left at the all-zero/false default.
    assertEquals(0f, result.earlyStart[a2], 0.001f);
    assertEquals(0f, result.earlyFinish[a2], 0.001f);
    assertFalse(result.critical[a2]);
  }

  // ================= computeCriticalPath - complex networks ==============
  // Every test above exercises exactly one link, or (at most) two
  // predecessors of the SAME type feeding the same successor. These
  // exercise shapes the single-link tests above can't reach at all:
  // a diverge-then-reconverge diamond, two fully tied critical paths at
  // once, a successor/predecessor with DIFFERENT-typed constraints
  // competing against each other simultaneously (the esConstraint-vs-
  // efConstraint and lfConstraint-vs-lsConstraint max()/min() combines,
  // criticalPath.pde's own forward/backward pass bodies), and a longer
  // multi-hop chain with a near-critical (but not critical) side branch
  // buried in the middle rather than right next to the join itself.

  @Test
  void computeCriticalPath_diamondNetwork_divergeThenReconverge_onlyTheLongerBranchIsCritical () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int a = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(a, 0);
    app.allActivities.setScheduleFinish(a, app.allCalendars.addWorkingDays(c, 0, 2));

    int longBranch = app.allActivities.create("LongBranch", -1);
    app.allActivities.setScheduleStart(longBranch, 2000);
    app.allActivities.setScheduleFinish(longBranch, app.allCalendars.addWorkingDays(c, 2000, 5));

    int shortBranch = app.allActivities.create("ShortBranch", -1);
    app.allActivities.setScheduleStart(shortBranch, 3000);
    app.allActivities.setScheduleFinish(shortBranch, app.allCalendars.addWorkingDays(c, 3000, 2));

    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 4000);
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(c, 4000, 1));

    int tail = app.allActivities.create("Tail", -1);
    app.allActivities.setScheduleStart(tail, 5000);
    app.allActivities.setScheduleFinish(tail, app.allCalendars.addWorkingDays(c, 5000, 3));

    app.allLinks.create(a, longBranch, "FS", 0);
    app.allLinks.create(a, shortBranch, "FS", 0);
    app.allLinks.create(longBranch, join, "FS", 0);
    app.allLinks.create(shortBranch, join, "FS", 0);
    app.allLinks.create(join, tail, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    // Every node on the diverge->longBranch->join->tail spine is
    // critical - a diamond's own longer branch, unlike the simpler
    // two-node "parallel paths" test above, sits in the MIDDLE of a
    // 5-activity chain rather than right next to the join.
    assertTrue(result.critical[a]);
    assertTrue(result.critical[longBranch]);
    assertTrue(result.critical[join]);
    assertTrue(result.critical[tail]);
    assertEquals(0f, result.totalFloat[a], 0.001f);
    assertEquals(0f, result.totalFloat[longBranch], 0.001f);
    assertEquals(0f, result.totalFloat[join], 0.001f);
    assertEquals(0f, result.totalFloat[tail], 0.001f);
    // The shorter branch alone carries the slack the diamond creates -
    // exactly how much shorter it is than longBranch.
    assertTrue(result.totalFloat[shortBranch] > 0f);
    assertFalse(result.critical[shortBranch]);
    // join's own Early Start is driven by the LONGER branch's own
    // finish, not the shorter one's - the max()-across-predecessors
    // combine in the forward pass's own FS branch, same mechanism the
    // "parallel paths" test above already covers for a 2-predecessor
    // join, just one hop further from A than that test ever places it.
    assertEquals(result.earlyFinish[longBranch], result.earlyStart[join], 0.001f);
  }

  @Test
  void computeCriticalPath_twoEquallyLongPaths_bothFullyCritical () {
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int pathOne = app.allActivities.create("PathOne", -1);
    app.allActivities.setScheduleStart(pathOne, 0);
    app.allActivities.setScheduleFinish(pathOne, app.allCalendars.addWorkingDays(c, 0, 4));

    int pathTwo = app.allActivities.create("PathTwo", -1);
    app.allActivities.setScheduleStart(pathTwo, 0); // same start as PathOne - both are network "start" nodes, anchored to their own raw Planned Start
    app.allActivities.setScheduleFinish(pathTwo, app.allCalendars.addWorkingDays(c, 0, 4)); // same duration as PathOne

    int join = app.allActivities.create("Join", -1);
    app.allActivities.setScheduleStart(join, 2000);
    app.allActivities.setScheduleFinish(join, app.allCalendars.addWorkingDays(c, 2000, 1));

    app.allLinks.create(pathOne, join, "FS", 0);
    app.allLinks.create(pathTwo, join, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    // Neither path is "the" critical path on its own here - with equal
    // durations and no other distinguishing constraint, totalFloat <= 0
    // makes BOTH critical at once, unlike every other test in this file
    // where exactly one branch ends up with slack.
    assertEquals(0f, result.totalFloat[pathOne], 0.001f);
    assertEquals(0f, result.totalFloat[pathTwo], 0.001f);
    assertTrue(result.critical[pathOne]);
    assertTrue(result.critical[pathTwo]);
    assertTrue(result.critical[join]);
  }

  @Test
  void computeCriticalPath_successorWithBothAnFsAndAnFfPredecessorAtOnce_earlyStartIsTheMaxOfBothDerivedConstraints () {
    // The forward pass (criticalPath.pde) keeps an FS/SS-derived
    // esConstraint and an FF/SF-derived efConstraint entirely separately
    // per successor, then takes proposedES = max(esFromES, esFromEF) -
    // every existing FS/SS/FF/SF test above only ever gives its
    // successor ONE predecessor, so that max() between two DIFFERENT
    // constraint kinds on the very same successor has never actually
    // been exercised until now. Chosen so the FF-derived constraint
    // (efConstraint, converted back to an ES via subtractWorkingDays)
    // dominates the FS-derived one (esConstraint) outright.
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int fsPred = app.allActivities.create("FsPred", -1); // finishes early - a weak constraint on its own
    app.allActivities.setScheduleStart(fsPred, 0);
    app.allActivities.setScheduleFinish(fsPred, app.allCalendars.addWorkingDays(c, 0, 1));

    int ffPred = app.allActivities.create("FfPred", -1); // finishes much later - the dominant constraint
    app.allActivities.setScheduleStart(ffPred, 1000);
    app.allActivities.setScheduleFinish(ffPred, app.allCalendars.addWorkingDays(c, 1000, 10));

    int succDuration = 2;
    int succ = app.allActivities.create("Succ", -1);
    app.allActivities.setScheduleStart(succ, 2000);
    app.allActivities.setScheduleFinish(succ, app.allCalendars.addWorkingDays(c, 2000, succDuration));

    app.allLinks.create(fsPred, succ, "FS", 0);
    app.allLinks.create(ffPred, succ, "FF", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    float esFromEF = app.allCalendars.subtractWorkingDays(c, (int) result.earlyFinish[ffPred], succDuration);
    assertTrue(esFromEF > result.earlyFinish[fsPred]); // confirms this fixture actually exercises the "FF wins" case
    assertEquals(esFromEF, result.earlyStart[succ], 0.001f); // the FF-derived constraint wins, not the (earlier) FS one
    assertEquals(result.earlyFinish[ffPred], result.earlyFinish[succ], 0.001f); // FF's own "same finish day" guarantee still holds
  }

  @Test
  void computeCriticalPath_predecessorWithBothAnFfAndAnSsSuccessorAtOnce_lateFinishIsTheMinOfBothDerivedConstraints () {
    // The backward pass's own mirror of the forward-pass test above:
    // proposedLF = min(lfFromLF, lfFromLS), combining an FF-successor's
    // own lateFinish-derived lfConstraint with an SS-successor's own
    // lateStart-derived lsConstraint (converted back to an LF via
    // addWorkingDays) on the very same predecessor at once.
    //
    // ffSucc is left a bare leaf on purpose (its own Late Finish is
    // then exactly the network's own projectFinish, same "no further
    // constraint" default every other leaf gets). ssSucc is deliberately
    // given one more hop of its own (ssTail) so its own Late Finish is
    // forced genuinely earlier than projectFinish by ssTail's own
    // duration - pinning ssSucc (and so Pred) to a provably tighter
    // Late Finish than the FF branch alone would ever produce, rather
    // than both successors coincidentally landing on the same
    // leaf-default value.
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int predDuration = 3;
    int pred = app.allActivities.create("Pred", -1);
    app.allActivities.setScheduleStart(pred, 0);
    app.allActivities.setScheduleFinish(pred, app.allCalendars.addWorkingDays(c, 0, predDuration));

    int ffSucc = app.allActivities.create("FfSucc", -1); // a bare leaf - its own Late Finish is exactly projectFinish
    app.allActivities.setScheduleStart(ffSucc, 1000);
    app.allActivities.setScheduleFinish(ffSucc, app.allCalendars.addWorkingDays(c, 1000, 20));

    int ssSuccDuration = 1;
    int ssSucc = app.allActivities.create("SsSucc", -1);
    app.allActivities.setScheduleStart(ssSucc, 2000);
    app.allActivities.setScheduleFinish(ssSucc, app.allCalendars.addWorkingDays(c, 2000, ssSuccDuration));

    int ssTail = app.allActivities.create("SsTail", -1); // forces ssSucc's own Late Finish earlier than a bare leaf's
    app.allActivities.setScheduleStart(ssTail, 3000);
    app.allActivities.setScheduleFinish(ssTail, app.allCalendars.addWorkingDays(c, 3000, 5));

    app.allLinks.create(pred, ffSucc, "FF", 0);
    app.allLinks.create(pred, ssSucc, "SS", 0);
    app.allLinks.create(ssSucc, ssTail, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    float lfFromLF = result.lateFinish[ffSucc]; // the FF-derived candidate, read straight off its own leaf-default Late Finish
    float lfFromLS = app.allCalendars.addWorkingDays(c, (int) result.lateStart[ssSucc], predDuration); // the SS-derived candidate
    assertTrue(lfFromLS < lfFromLF); // confirms this fixture actually exercises the "SS wins" case, not a tie
    assertEquals(lfFromLS, result.lateFinish[pred], 0.001f); // the SS-derived constraint wins the min(), not the looser FF one
  }

  @Test
  void computeCriticalPath_longerChainWithANearCriticalSideBranchBuriedInTheMiddle_floatOfOneIsStillNotCritical () {
    // A 6-activity network (A -> B -> {onSpine, sideBranch} -> D -> E,
    // sideBranch one working day shorter than onSpine) - checks the
    // float-<=0 boundary still holds precisely once it's buried several
    // hops deep in a longer chain, not computed from a bare 2-activity
    // join the way every float-boundary test elsewhere in this file is.
    int c = app.allCalendars.create("Standard");
    app.allDefaultCalendarIndex = c;

    int aAct = app.allActivities.create("A", -1);
    app.allActivities.setScheduleStart(aAct, 0);
    app.allActivities.setScheduleFinish(aAct, app.allCalendars.addWorkingDays(c, 0, 2));

    int bAct = app.allActivities.create("B", -1);
    app.allActivities.setScheduleStart(bAct, 1000);
    app.allActivities.setScheduleFinish(bAct, app.allCalendars.addWorkingDays(c, 1000, 2));

    int onSpine = app.allActivities.create("OnSpine", -1);
    app.allActivities.setScheduleStart(onSpine, 2000);
    app.allActivities.setScheduleFinish(onSpine, app.allCalendars.addWorkingDays(c, 2000, 4));

    int sideBranch = app.allActivities.create("SideBranch", -1); // exactly 1 working day shorter than onSpine
    app.allActivities.setScheduleStart(sideBranch, 3000);
    app.allActivities.setScheduleFinish(sideBranch, app.allCalendars.addWorkingDays(c, 3000, 3));

    int dAct = app.allActivities.create("D", -1);
    app.allActivities.setScheduleStart(dAct, 4000);
    app.allActivities.setScheduleFinish(dAct, app.allCalendars.addWorkingDays(c, 4000, 1));

    int eAct = app.allActivities.create("E", -1);
    app.allActivities.setScheduleStart(eAct, 5000);
    app.allActivities.setScheduleFinish(eAct, app.allCalendars.addWorkingDays(c, 5000, 2));

    app.allLinks.create(aAct, bAct, "FS", 0);
    app.allLinks.create(bAct, onSpine, "FS", 0);
    app.allLinks.create(bAct, sideBranch, "FS", 0);
    app.allLinks.create(onSpine, dAct, "FS", 0);
    app.allLinks.create(sideBranch, dAct, "FS", 0);
    app.allLinks.create(dAct, eAct, "FS", 0);

    solarchvision_bim.CriticalPathResult result = app.computeCriticalPath();

    assertFalse(result.hasCycle);
    assertTrue(result.critical[aAct]);
    assertTrue(result.critical[bAct]);
    assertTrue(result.critical[onSpine]);
    assertTrue(result.critical[dAct]);
    assertTrue(result.critical[eAct]);
    // sideBranch is exactly 1 working day shorter than onSpine - just
    // barely off the critical path, not merely "somewhere positive".
    assertEquals(1f, result.totalFloat[sideBranch], 0.001f);
    assertFalse(result.critical[sideBranch]);
  }

  // ================= attemptClashDetection (attemptClashDetection.pde) =======
  //
  // scheduleSelectLikelySpatioTemporalClashes() itself (the thin UI_rollout-storing
  // wrapper) is covered in ScheduleMenuActionsTest.java - these tests
  // are scoped to this file's own responsibility, the pure algorithm.

  @Test
  void attemptClashDetection_noLinkedPolylines_returnsEmptyResult () {
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    // Neither Polyline is linked to an Activity.

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty());
  }

  @Test
  void attemptClashDetection_unlinkedPolyline_isSkippedEvenThoughItWouldOtherwiseClash () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    app.allActivities.create("Track", -1); // left unlinked below - its own window is irrelevant here

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    // polyB deliberately left unlinked - no time window of its own, so
    // it can't be tested "4D" at all, however close its geometry sits.

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty());
  }

  @Test
  void attemptClashDetection_samePolylinePairLinkedToTheSameActivity_isSkipped () {
    int act = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(act, 0);
    app.allActivities.setScheduleFinish(act, 10);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), act);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), act);

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty()); // one piece of work, not two trades competing for space
  }

  @Test
  void attemptClashDetection_noTemporalOverlap_isNotAClashEvenThoughGeometryCrosses () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 20); // starts well after Road finishes - a normal handoff
    app.allActivities.setScheduleFinish(actB, 30);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty());
  }

  @Test
  void attemptClashDetection_overlappingScheduleAndCrossingGeometry_isReportedWithTheOverlapWindow () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 5); // overlaps Road for days 5..10
    app.allActivities.setScheduleFinish(actB, 15);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 0}, {1, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(1, result.hits.size());
    solarchvision_bim.ClashDetectionHit hit = result.hits.get(0);
    assertEquals(polyA, hit.polylineA);
    assertEquals(polyB, hit.polylineB);
    assertEquals(actA, hit.activityA);
    assertEquals(actB, hit.activityB);
    assertEquals(5f, hit.overlapStart, 0.001f);
    assertEquals(10f, hit.overlapFinish, 0.001f);
    assertEquals(0f, hit.horizontalGap, 0.001f); // the two segments genuinely cross at the origin
    assertEquals(0f, hit.verticalGap, 0.001f); // both segments sit at z=0
    assertEquals(2 * app.clashClearanceDefault, hit.requiredHorizontalClearance, 0.001f); // neither Polyline has its own override
    assertEquals(2 * app.clashVerticalClearanceDefault, hit.requiredVerticalClearance, 0.001f); // neither Polyline has its own override
  }

  @Test
  void attemptClashDetection_distanceBeyondCombinedClearance_isNotAClash () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    // Two parallel segments, far enough apart (100m) that even a large
    // clearance default could never bridge the gap.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 100, 0}, {10, 100, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty());
  }

  @Test
  void attemptClashDetection_perPolylineClearanceOverride_combinesWithTheOtherSidesDefault () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    // Two parallel segments 3m apart - clashClearanceDefault (1) alone
    // on both sides sums to 2, not enough to reach the 3m gap; a wide
    // road's own clearance override pushes the combined threshold past
    // it.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 3, 0}, {10, 3, 0}});
    int polyA = app.allPolylines.nodes.length - 2;
    int polyB = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyA), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyB), actB);

    solarchvision_bim.ClashDetectionResult withoutOverride = app.attemptClashDetection();
    assertTrue(withoutOverride.hits.isEmpty());

    // Set directly for test convenience - a real Polyline-override
    // would normally be typed into the Extra Params panel by hand
    // (this file's own header comment on why there's no dedicated UI).
    processing.data.JSONObject obj = app.allPolylines.getExtraParamsObject(polyA);
    obj.setFloat(app.CLASH_CLEARANCE_KEY, 2.5f);
    app.allPolylines.setExtraParamsObject(polyA, obj);

    solarchvision_bim.ClashDetectionResult withOverride = app.attemptClashDetection();

    assertEquals(1, withOverride.hits.size());
    assertEquals(3.5f, withOverride.hits.get(0).requiredHorizontalClearance, 0.001f); // 2.5 (A's horizontal override) + 1 (B's own horizontal default)
  }

  @Test
  void attemptClashDetection_multipleClashes_sortedWorstGapFirst () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track 1", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);
    int actC = app.allActivities.create("Track 2", -1);
    app.allActivities.setScheduleStart(actC, 0);
    app.allActivities.setScheduleFinish(actC, 10);

    // Road crosses Track 1 exactly (gap 0) and Track 2 with a small
    // vertical standoff (gap 0.5) - both within the default 2m
    // combined clearance, Track 1's own crossing the more severe.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-10, 0, 0}, {10, 0, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{5, -1, 0.5f}, {5, 1, 0.5f}});
    int polyRoad = app.allPolylines.nodes.length - 3;
    int polyTrack1 = app.allPolylines.nodes.length - 2;
    int polyTrack2 = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyTrack1), actB);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyTrack2), actC);

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(2, result.hits.size());
    assertEquals(polyTrack1, result.hits.get(0).polylineB);
    assertEquals(polyTrack2, result.hits.get(1).polylineB);
  }

  // ----- clashUseTessellatedCurves (globalVariables.pde) --------------
  //
  // Off by default - these pin down the actual behavior difference the
  // toggle makes, not just that it's wired up. Each uses exact,
  // hand-derived geometry (see the comments inline) rather than a loose
  // "some number changed" assertion, so a probe Polyline is placed
  // somewhere the straight control polygon and the true curve
  // genuinely disagree about the distance, with a clearance set
  // strictly between the two - toggled off, that gap is a safe miss;
  // toggled on, it's a real clash.

  @Test
  void attemptClashDetection_tessellatedCurvesOff_curveSplineUsesItsStraightControlPolygon () {
    clashUseTessellatedCurvesTestSetup();
    app.clashUseTessellatedCurves = false;

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(0, result.hits.size(), "the straight chord's own closest point is 0.625m away - outside the 0.3m clearance set up");
  }

  @Test
  void attemptClashDetection_tessellatedCurvesOn_curveSplineUsesItsTrueCurveInstead () {
    clashUseTessellatedCurvesTestSetup();
    app.clashUseTessellatedCurves = true;

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(1, result.hits.size(), "the true Catmull-Rom curve's own q=2 sample sits almost exactly on the probe Polyline - well inside the 0.3m clearance");
  }

  // Shared setup for the two tests just above: a CURVE_SPLINE Polyline
  // bent 90deg at its own middle vertex (0,0,0)->(10,0,0)->(10,10,0) -
  // by hand (the standard Catmull-Rom Hermite basis, Polylines.pde's
  // own tessellatedVertices() comment has the formula), segment 0's own
  // q=2 sample (t=0.5, tessellation=4 since Spline gets +2 on top of
  // this item's own default tessellation level 0) lands at EXACTLY
  // (5.625, -0.625, 0) - P0=(-10,0,0) (open-end reflection), P3=(10,10,0)
  // (the real neighbor), weight=0 so tensionScale=1, m1=(10,0,0),
  // m2=(5,5,0), h00(0.5)=0.5/h10(0.5)=0.125/h01(0.5)=0.5/h11(0.5)=-0.125.
  // The straight chord from (0,0,0) to (10,0,0) instead has its own
  // closest point to that same spot at (5.625,0,0) (clamped y=0),
  // distance 0.625 - a clearance of 0.3 sits strictly between 0 (the
  // tessellated distance, since the probe sits almost exactly on that
  // sample point) and 0.625 (the straight-chord distance).
  void clashUseTessellatedCurvesTestSetup () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Probe", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, 0, 0}, {10, 0, 0}, {10, 10, 0}});
    int polyRoad = app.allPolylines.nodes.length - 1;
    app.allPolylines.setCurveType(polyRoad, app.allPolylines.CURVE_SPLINE);

    // A near-degenerate "point-like" probe Polyline, almost exactly on
    // the true curve's own q=2 sample - closestPoints_segmentXsegment()
    // (FunctionsTest.java's own coverage) handles a near-zero-length
    // segment correctly, falling back to a plain point distance.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{5.625f, -0.625f, 0}, {5.6251f, -0.625f, 0}});
    int polyProbe = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyProbe), actB);

    app.clashClearanceDefault = 0.15f; // combined with the probe's own default 0.15 -> 0.3m total, strictly between 0 and 0.625
  }

  @Test
  void attemptClashDetection_tessellatedCurvesOff_arcUsesItsBakedPolygonChords () {
    clashUseTessellatedCurvesArcTestSetup();
    app.clashUseTessellatedCurves = false;

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(0, result.hits.size(), "the baked chord's own closest point is ~0.495m away - outside the 0.3m clearance set up");
  }

  @Test
  void attemptClashDetection_tessellatedCurvesOn_arcResamplesTheTrueCircleInstead () {
    clashUseTessellatedCurvesArcTestSetup();
    app.clashUseTessellatedCurves = true;

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(1, result.hits.size(), "the true circle's own q=2 sample (angle 45deg) sits much closer to the probe Polyline - well inside the 0.3m clearance");
  }

  // Shared setup for the two tests just above: the same quarter-circle
  // this file's own addArc tests use elsewhere (radius 1 around the
  // origin, baked at only 2 segments: vertex 0 at angle 0 {1,0,0},
  // vertex 1 at angle 90 {0,1,0}, vertex 2 at angle 180 {-1,0,0}).
  // Segment 0's own baked chord (vertex 0 -> vertex 1) has its closest
  // point to the probe below at (0.5,0.5,0) - the chord's own flat
  // midpoint, distance from the probe {0.85,0.85,0} = 0.35*sqrt(2) =
  // ~0.495. The TRUE circle's own q=2 resample at that same segment's
  // own t=0.5 (tessellation=4: Arc gets +2 on top of this item's
  // default tessellation level 0) instead lands at angle 45deg,
  // EXACTLY (cos45,sin45,0) = (0.7071,0.7071,0) - on the circle, not
  // the undershooting chord - distance from the same probe =
  // 0.1429*sqrt(2) = ~0.202. A clearance of 0.3 sits strictly between
  // the two.
  void clashUseTessellatedCurvesArcTestSetup () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Probe", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    app.allPolylines.add_Arc(0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 2, 0, 180); // a half-circle, 2 segments
    int polyRoad = app.allPolylines.nodes.length - 1;

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0.85f, 0.85f, 0}, {0.8501f, 0.85f, 0}});
    int polyProbe = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyProbe), actB);

    app.clashClearanceDefault = 0.15f; // combined with the probe's own default 0.15 -> 0.3m total, strictly between ~0.202 and ~0.495
  }

  @Test
  void attemptClashDetection_tessellatedCurvesOn_leavesAPlainCurveStraightPolylineAlone () {
    // Scope check (settled in discussion: "just curve spline, arc") -
    // a CURVE_STRAIGHT Polyline with a nonzero weight has its OWN,
    // separate weight-bulge mechanism (Polylines' own header comment),
    // but clashEffectiveVertices() never tessellates it either way -
    // the toggle must produce the EXACT SAME result for one, not just
    // "probably similar".
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Probe", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    // Same bend as the Spline setup above, but CURVE_STRAIGHT (the
    // default) with a nonzero weight - bulged on screen, if drawn, but
    // never tessellated for clash purposes regardless of this toggle.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 5, 0, new float[][]{{0, 0, 0}, {10, 0, 0}, {10, 10, 0}});
    int polyRoad = app.allPolylines.nodes.length - 1;

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{5, -0.1f, 0}, {5.0001f, -0.1f, 0}});
    int polyProbe = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyProbe), actB);

    app.clashUseTessellatedCurves = false;
    solarchvision_bim.ClashDetectionResult off = app.attemptClashDetection();

    app.clashUseTessellatedCurves = true;
    solarchvision_bim.ClashDetectionResult on = app.attemptClashDetection();

    assertEquals(off.hits.size(), on.hits.size());
    assertEquals(1, on.hits.size());
    assertEquals(off.hits.get(0).horizontalGap, on.hits.get(0).horizontalGap, 0.0001f);
  }

  // ----- box model: independent horizontal/vertical clearance --------
  //
  // The behavior this split actually exists for: a grade-separated
  // crossing (road passing directly over a track on a bridge) has a
  // near-zero HORIZONTAL gap in plan view - the two paths visually
  // cross - but a generous VERTICAL gap (the soffit-to-track
  // clearance). Under the old single-distance "sphere" model this used
  // to pass only because the overall 3D distance (dominated by the
  // vertical separation) happened to exceed the combined clearance;
  // under the box/AND model it's correctly not a clash on its own
  // terms - the horizontal gap alone would read as a clash, but the
  // vertical gap clears its own (independently configurable, and here
  // deliberately set much larger than the horizontal one) requirement,
  // so the AND fails and no hit is reported. This directly answers
  // "how do we handle crossovers" for the case a single scalar
  // clearance couldn't represent: tight horizontally, generous
  // vertically.
  @Test
  void attemptClashDetection_gradeSeparatedCrossing_tightHorizontallyButClearVertically_isNotAClash () {
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    // Road at z=5 (deck elevation) passing directly over Track at z=0 -
    // horizontal gap 0 (they cross in plan view), vertical gap 5.
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 5}, {1, 0, 5}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyRoad = app.allPolylines.nodes.length - 2;
    int polyTrack = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyTrack), actB);

    app.clashClearanceDefault = 1; // combined horizontal 2 - the horizontal gap (0) alone WOULD be a clash
    app.clashVerticalClearanceDefault = 1; // combined vertical 2 - the actual vertical gap (5) clears this easily

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertTrue(result.hits.isEmpty(), "horizontal gap (0) alone would clash, but the vertical gap (5) clears its own required clearance - AND fails, so no hit");
  }

  @Test
  void attemptClashDetection_gradeSeparatedCrossing_withInsufficientVerticalClearance_isAClash () {
    // Same crossing geometry as the test just above, but the vertical
    // clearance requirement this time is larger than the actual
    // vertical gap - a bridge deck sitting too close above the track
    // it crosses. Both axes now read as a clash, so the AND succeeds.
    int actA = app.allActivities.create("Road", -1);
    app.allActivities.setScheduleStart(actA, 0);
    app.allActivities.setScheduleFinish(actA, 10);
    int actB = app.allActivities.create("Track", -1);
    app.allActivities.setScheduleStart(actB, 0);
    app.allActivities.setScheduleFinish(actB, 10);

    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{-1, 0, 5}, {1, 0, 5}});
    app.allPolylines.add_Polyline(0, 0, 0, 1, 0, 0, new float[][]{{0, -1, 0}, {0, 1, 0}});
    int polyRoad = app.allPolylines.nodes.length - 2;
    int polyTrack = app.allPolylines.nodes.length - 1;

    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyRoad), actA);
    app.setLinkedActivityForTarget(app.new ExtraParamsSelectionTarget("polyline", polyTrack), actB);

    app.clashClearanceDefault = 1; // combined horizontal 2 - matches the actual horizontal gap (0)
    app.clashVerticalClearanceDefault = 3; // combined vertical 6 - now exceeds the actual vertical gap (5) too

    solarchvision_bim.ClashDetectionResult result = app.attemptClashDetection();

    assertEquals(1, result.hits.size(), "both horizontal (0 < 2) and vertical (5 < 6) now read as a clash, so the AND succeeds");
    solarchvision_bim.ClashDetectionHit hit = result.hits.get(0);
    assertEquals(0f, hit.horizontalGap, 0.001f);
    assertEquals(5f, hit.verticalGap, 0.001f);
    assertEquals(2f, hit.requiredHorizontalClearance, 0.001f);
    assertEquals(6f, hit.requiredVerticalClearance, 0.001f);
  }
}

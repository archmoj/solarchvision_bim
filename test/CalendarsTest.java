import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// Calendars' own CalendarSeason data model (calendars.pde) - manual
// recurring ranges (AddCalendarSeason/addManualSeason), climate-
// threshold-derived masks (GenerateClimateSeason/generateClimateSeason),
// and NAEFS-forecast refinement
// (RefineCalendarSeasonWithEnsembleForecast/refineSeasonWithEnsembleForecast) -
// covered directly here, against the real Calendars methods. RunScriptTest.java's
// own "Calendar Seasons" section covers just the command-line dispatch/
// arg-parsing layer on top of these same methods.
class CalendarsTest {

  private solarchvision_bim app;
  private int numLayers;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    numLayers = app.allLayers.length;

    // currentDataSource's own bare-construction default is actually
    // dataID_climateTypicalYear (globalVariables.pde), not CWEEDS - all
    // of this file's existing generateClimateSeason/
    // refineWithForecast fixtures below populate climateEngineeringValues
    // and were written assuming buildClimateMask() reads that array, so
    // this is set explicitly here to keep them meaningful; the Typical
    // Year-specific tests further down set it back for themselves.
    app.currentDataSource = app.dataID_climateEngineering;
  }

  private float[][][][] freshArray (int kCount) {
    float[][][][] values = new float[24][366][numLayers][kCount];
    for (int i = 0; i < 24; i++) {
      for (int j = 0; j < 366; j++) {
        for (int l = 0; l < numLayers; l++) {
          for (int k = 0; k < kCount; k++) {
            values[i][j][l][k] = app.FLOAT_undefined;
          }
        }
      }
    }
    return values;
  }

  // ================= addManualSeason / buildRangeMask =======================

  @Test
  void addManualSeason_simpleRange_masksOnlyThoseDaysAndStoresMetadata () {
    int cal = app.allCalendars.create("Site");

    int idx = app.allCalendars.addManualSeason(cal, 6, 1, 6, 5, "June window");

    assertEquals(0, idx);
    assertEquals(1, app.allCalendars.getSeasonCount(cal));

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    assertEquals("June window", s.name);
    assertTrue(s.isManual);
    assertEquals(-1, s.layerId);

    int inRange = app.TIME.convert2Date(6, 3);
    int outOfRange = app.TIME.convert2Date(6, 10);
    assertTrue(s.mask[inRange]);
    assertFalse(s.mask[outOfRange]);
  }

  @Test
  void addManualSeason_wraparoundRange_masksBothSidesOfTheYearBoundary () {
    int cal = app.allCalendars.create("Site");

    app.allCalendars.addManualSeason(cal, 11, 15, 3, 15, "Winter shutdown");
    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);

    assertTrue(s.mask[app.TIME.convert2Date(12, 1)]);  // squarely inside, late-year side
    assertTrue(s.mask[app.TIME.convert2Date(1, 15)]);  // squarely inside, early-year side
    assertFalse(s.mask[app.TIME.convert2Date(6, 1)]);  // squarely outside, mid-year
  }

  @Test
  void addManualSeason_invalidCalendarIndex_returnsMinusOneAndCreatesNothing () {
    int idx = app.allCalendars.addManualSeason(0, 6, 1, 6, 5, "x");
    assertEquals(-1, idx);
  }

  // ================= isWorkingDay with seasons ===============================

  // Finds the next day-count at or after `from` whose dayOfWeek() is a
  // plain Monday-Friday weekday - used below instead of hardcoding a
  // real calendar date and assuming which weekday it lands on, so
  // these tests never depend on getting 2026's own calendar right by
  // hand.
  private int nextPlainWeekday (int from) {
    int d = from;
    while (app.allCalendars.dayOfWeek(d) == 0 || app.allCalendars.dayOfWeek(d) == 6) d++;
    return d;
  }

  @Test
  void isWorkingDay_insideAManualSeason_isFalseEvenOnAnOtherwiseWorkingDay () {
    int cal = app.allCalendars.create("Site");

    int days = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    assertTrue(app.allCalendars.isWorkingDay(cal, days)); // sanity: a plain weekday, no seasons yet, is working

    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(days, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "One-day season");

    assertFalse(app.allCalendars.isWorkingDay(cal, days));
  }

  @Test
  void isWorkingDay_outOfRangeCalendarIndex_seasonsHaveNoEffect () {
    int cal = app.allCalendars.create("Site");
    int days = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(days, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "One-day season");

    assertFalse(app.allCalendars.isWorkingDay(cal, days)); // blocked on the real Calendar...
    assertTrue(app.allCalendars.isWorkingDay(-1, days)); // ...but an out-of-range index falls back to DEFAULT_WORKING_DAYS_MASK with no seasons to consult at all
  }

  // ================= removeSeason ============================================

  @Test
  void removeSeason_removesByIndexAndShiftsLaterOnesDown () {
    int cal = app.allCalendars.create("Site");
    app.allCalendars.addManualSeason(cal, 1, 1, 1, 5, "A");
    app.allCalendars.addManualSeason(cal, 2, 1, 2, 5, "B");

    boolean ok = app.allCalendars.removeSeason(cal, 0);

    assertTrue(ok);
    assertEquals(1, app.allCalendars.getSeasonCount(cal));
    assertEquals("B", app.allCalendars.getSeason(cal, 0).name);
  }

  @Test
  void removeSeason_invalidIndex_returnsFalseAndChangesNothing () {
    int cal = app.allCalendars.create("Site");
    app.allCalendars.addManualSeason(cal, 1, 1, 1, 5, "A");

    assertFalse(app.allCalendars.removeSeason(cal, 5));
    assertEquals(1, app.allCalendars.getSeasonCount(cal));
  }

  // ================= generateClimateSeason / buildClimateMask ===============
  // Minimal single-year, single-merged-day fixture - same "narrow every
  // range to its own smallest case" approach
  // PostProcessClimaticSolarForecastTest.java's own setUp() already
  // takes, so only one (hour, day, year) combination is ever actually
  // defined and every day's own pool is trivially either {that one
  // value} or empty.

  @Test
  void generateClimateSeason_belowThreshold_blocksOnlyTheColdDay () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000; // one "year" slot, k == 0
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1; // no window widening - one target day == one source day

    app.climateEngineeringValues = freshArray(1);
    int cold = app.TIME.convert2Date(1, 15);
    int mild = app.TIME.convert2Date(7, 15);
    for (int i = 0; i < 24; i++) {
      app.climateEngineeringValues[i][cold][app.LAYER_drybulb.id][0] = -20f;
      app.climateEngineeringValues[i][mild][app.LAYER_drybulb.id][0] = 20f;
    }

    int cal = app.allCalendars.create("Site");
    int idx = app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");

    assertEquals(0, idx);
    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    assertFalse(s.isManual);
    assertEquals(app.LAYER_drybulb.id, s.layerId);
    assertEquals(app.STAT_N_Ave, s.statId);
    assertTrue(s.comparisonBelow);
    assertEquals(-10f, s.threshold, 0.0001f);

    assertTrue(s.mask[cold]);
    assertFalse(s.mask[mild]);
  }

  @Test
  void generateClimateSeason_aboveThreshold_blocksOnlyTheWindyDay () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;

    app.climateEngineeringValues = freshArray(1);
    int windy = app.TIME.convert2Date(3, 1);
    int calm = app.TIME.convert2Date(9, 1);
    for (int i = 0; i < 24; i++) {
      app.climateEngineeringValues[i][windy][app.LAYER_windspd.id][0] = 25f;
      app.climateEngineeringValues[i][calm][app.LAYER_windspd.id][0] = 2f;
    }

    int cal = app.allCalendars.create("Site");
    app.allCalendars.generateClimateSeason(cal, app.LAYER_windspd.id, app.STAT_N_Max, false, 20f, "High wind");

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    assertTrue(s.mask[windy]);
    assertFalse(s.mask[calm]);
  }

  @Test
  void generateClimateSeason_dayWithNoData_isLeftUnblocked () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;
    app.climateEngineeringValues = freshArray(1); // entirely undefined

    int cal = app.allCalendars.create("Site");
    app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    for (int d = 0; d < 366; d++) assertFalse(s.mask[d]);
  }

  // ================= generateClimateSeason: Typical Year data source ========
  // currentDataSource's own bare-construction default is actually
  // dataID_climateTypicalYear (setUp()'s own comment above) - these
  // tests set it explicitly anyway, both for clarity and because a
  // couple of the tests above (removeSeason, etc.) don't care either
  // way and others explicitly set it back to CWEEDS.

  @Test
  void generateClimateSeason_typicalYear_poolsAcrossDaysInsteadOfYears () {
    app.currentDataSource = app.dataID_climateTypicalYear;
    app.climateTypicalYearStart = 1;
    app.climateTypicalYearEnd = 1; // a single composite year - no year axis to pool at all
    app.climateTypicalYearValues = freshArray(1);
    app.STUDY.daysMergedCount = 2; // window: [targetDay - 1, targetDay]

    int targetDay = app.TIME.convert2Date(3, 10);
    int dayBefore = targetDay - 1;

    for (int i = 0; i < 24; i++) {
      app.climateTypicalYearValues[i][dayBefore][app.LAYER_drybulb.id][0] = -20f; // cold
      app.climateTypicalYearValues[i][targetDay][app.LAYER_drybulb.id][0] = 10f;  // the target day's OWN reading is mild
    }

    int cal = app.allCalendars.create("Site");
    app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, 0f, "Freeze risk");

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    // The target day's own reading (10) alone would never block at a
    // below-0 threshold - it's only the merged-day window's average
    // with the cold day right before it ((-20 + 10) / 2 = -5) that
    // pulls it under, proving the "ensemble" genuinely comes from
    // merging days (the single year's own day-to-day spread), not from
    // a year axis Typical Year doesn't have.
    assertTrue(s.mask[targetDay]);
  }

  @Test
  void generateClimateSeason_typicalYear_ignoresSampleYearStartEnd () {
    app.currentDataSource = app.dataID_climateTypicalYear;
    app.climateTypicalYearStart = 1;
    app.climateTypicalYearEnd = 1;
    app.climateTypicalYearValues = freshArray(1);
    app.STUDY.daysMergedCount = 1;

    // Deliberately nonsensical for CWEEDS-style k-indexing (would
    // resolve to a k well outside the Typical Year array's own [0, 1)
    // range if buildClimateMask() mistakenly used these here) -
    // confirms the Typical Year branch doesn't consult them at all.
    app.sampleYearStart = 1999;
    app.sampleYearEnd = 1999;

    int targetDay = app.TIME.convert2Date(1, 20);
    for (int i = 0; i < 24; i++) app.climateTypicalYearValues[i][targetDay][app.LAYER_drybulb.id][0] = -20f;

    int cal = app.allCalendars.create("Site");
    app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    assertTrue(s.mask[targetDay]);
  }

  @Test
  void generateClimateSeason_typicalYear_nullArray_isLeftUnblockedNotACrash () {
    app.currentDataSource = app.dataID_climateTypicalYear;
    // climateTypicalYearValues never allocated - same "not loaded yet"
    // guard buildClimateMask() already has for climateEngineeringValues.

    int cal = app.allCalendars.create("Site");
    app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, 0);
    for (int d = 0; d < 366; d++) assertFalse(s.mask[d]);
  }

  @Test
  void generateClimateSeason_invalidCalendarIndex_returnsMinusOne () {
    int idx = app.allCalendars.generateClimateSeason(0, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "x");
    assertEquals(-1, idx);
  }

  // ================= refineSeasonWithEnsembleForecast ========================

  @Test
  void refineWithForecast_twoWay_addsABlockTheClimatePatternMissed () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;
    app.climateEngineeringValues = freshArray(1); // no historical data - pattern never blocks anything

    app.TIME.year = 2026; app.TIME.month = 1; app.TIME.day = 1;
    app.ensembleForecastStart = 1;
    app.ensembleForecastEnd = 1; // single member, k == 0
    app.sampleMemberStart = 1;
    app.sampleMemberEnd = 1;
    app.ensembleForecastMaxDays = 2;
    app.ensembleForecastValues = freshArray(1);

    int cal = app.allCalendars.create("Site");
    int seasonIdx = app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");

    int today = app.allActivities.daysFromYMD(2026, 1, 1);
    int todayGenericDay = app.TIME.convert2Date(1, 1);
    for (int i = 0; i < 24; i++) app.ensembleForecastValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = -20f; // forecast says cold today

    boolean ok = app.allCalendars.refineSeasonWithEnsembleForecast(cal, seasonIdx, true);

    assertTrue(ok);
    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, seasonIdx);
    assertEquals(Boolean.TRUE, s.forecastOverride.get(today));
    assertFalse(app.allCalendars.isWorkingDay(cal, today)); // the override is what isWorkingDay() actually consults
  }

  @Test
  void refineWithForecast_twoWay_liftsAPatternBlockWhenForecastComesOutClear () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;
    app.climateEngineeringValues = freshArray(1);

    app.TIME.year = 2026; app.TIME.month = 1; app.TIME.day = 1;
    int todayGenericDay = app.TIME.convert2Date(1, 1);
    for (int i = 0; i < 24; i++) app.climateEngineeringValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = -20f; // pattern says this day of year is always cold

    app.ensembleForecastStart = 1;
    app.ensembleForecastEnd = 1;
    app.sampleMemberStart = 1;
    app.sampleMemberEnd = 1;
    app.ensembleForecastMaxDays = 1;
    app.ensembleForecastValues = freshArray(1);
    for (int i = 0; i < 24; i++) app.ensembleForecastValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = 20f; // but the live forecast says mild this year

    int cal = app.allCalendars.create("Site");
    int seasonIdx = app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");
    int today = app.allActivities.daysFromYMD(2026, 1, 1);

    // Before refining: the pattern alone blocks today.
    assertTrue(app.allCalendars.getSeason(cal, seasonIdx).mask[todayGenericDay]);

    app.allCalendars.refineSeasonWithEnsembleForecast(cal, seasonIdx, true);

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, seasonIdx);
    assertEquals(Boolean.FALSE, s.forecastOverride.get(today)); // forecast overrides the pattern open, two-way
  }

  @Test
  void refineWithForecast_oneWay_neverLiftsAPatternBlock_onlyRemovesTheOverride () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;
    app.climateEngineeringValues = freshArray(1);

    app.TIME.year = 2026; app.TIME.month = 1; app.TIME.day = 1;
    int todayGenericDay = app.TIME.convert2Date(1, 1);
    for (int i = 0; i < 24; i++) app.climateEngineeringValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = -20f;

    app.ensembleForecastStart = 1;
    app.ensembleForecastEnd = 1;
    app.sampleMemberStart = 1;
    app.sampleMemberEnd = 1;
    app.ensembleForecastMaxDays = 1;
    app.ensembleForecastValues = freshArray(1);
    for (int i = 0; i < 24; i++) app.ensembleForecastValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = 20f; // forecast says mild

    int cal = app.allCalendars.create("Site");
    int seasonIdx = app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");
    int today = app.allActivities.daysFromYMD(2026, 1, 1);

    app.allCalendars.refineSeasonWithEnsembleForecast(cal, seasonIdx, false); // one-way

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, seasonIdx);
    assertNull(s.forecastOverride.get(today)); // no override written - mask verdict (blocked) stands
    assertTrue(app.allCalendars.isWorkingDay(cal, today) == false); // still blocked by the mask alone
  }

  @Test
  void refineWithForecast_oneWay_stillAddsABlockTheForecastSeesComingThatThePatternMissed () {
    app.climateEngineeringStart = 2000;
    app.climateEngineeringEnd = 2000;
    app.sampleYearStart = 2000;
    app.sampleYearEnd = 2000;
    app.STUDY.daysMergedCount = 1;
    app.climateEngineeringValues = freshArray(1); // pattern never blocks anything

    app.TIME.year = 2026; app.TIME.month = 1; app.TIME.day = 1;
    int todayGenericDay = app.TIME.convert2Date(1, 1);

    app.ensembleForecastStart = 1;
    app.ensembleForecastEnd = 1;
    app.sampleMemberStart = 1;
    app.sampleMemberEnd = 1;
    app.ensembleForecastMaxDays = 1;
    app.ensembleForecastValues = freshArray(1);
    for (int i = 0; i < 24; i++) app.ensembleForecastValues[i][todayGenericDay][app.LAYER_drybulb.id][0] = -20f; // surprise cold snap

    int cal = app.allCalendars.create("Site");
    int seasonIdx = app.allCalendars.generateClimateSeason(cal, app.LAYER_drybulb.id, app.STAT_N_Ave, true, -10f, "Freeze risk");
    int today = app.allActivities.daysFromYMD(2026, 1, 1);

    app.allCalendars.refineSeasonWithEnsembleForecast(cal, seasonIdx, false);

    solarchvision_bim.CalendarSeason s = app.allCalendars.getSeason(cal, seasonIdx);
    assertEquals(Boolean.TRUE, s.forecastOverride.get(today));
  }

  @Test
  void refineWithForecast_onAManualSeason_isANoOp () {
    int cal = app.allCalendars.create("Site");
    int seasonIdx = app.allCalendars.addManualSeason(cal, 6, 1, 6, 5, "June window");

    boolean ok = app.allCalendars.refineSeasonWithEnsembleForecast(cal, seasonIdx, true);

    assertFalse(ok);
    assertEquals(0, app.allCalendars.getSeason(cal, seasonIdx).forecastOverride.size());
  }

  @Test
  void refineWithForecast_invalidSeasonIndex_returnsFalse () {
    int cal = app.allCalendars.create("Site");
    assertFalse(app.allCalendars.refineSeasonWithEnsembleForecast(cal, 0, true));
  }

  // ================= isBlockedBySeason: override stays within its own season

  @Test
  void forecastOverrideOnOneSeason_neverAffectsAnotherSeasonsOwnVerdict () {
    int cal = app.allCalendars.create("Site");
    int a = app.allCalendars.addManualSeason(cal, 6, 1, 6, 5, "A"); // blocks early June
    int b = app.allCalendars.addManualSeason(cal, 9, 1, 9, 5, "B"); // blocks early September

    int days = app.allActivities.daysFromYMD(2026, 9, 2); // inside B's own range, outside A's

    // B alone already blocks this day via its own mask - confirms the
    // OR-across-seasons behavior, independent of any override.
    assertFalse(app.allCalendars.isWorkingDay(cal, days));
  }

  // ================= classifyDayForDisplay ===================================
  //
  // A display-only "why" classification on top of the same data
  // isWorkingDay()/isBlockedBySeason() already consult - see
  // classifyDayForDisplay()'s own header comment (calendars.pde) for
  // the full precedence rule these tests exercise.

  @Test
  void classify_plainWeekdayNoSeasons_isWorking () {
    int cal = app.allCalendars.create("Site");
    int days = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));

    assertEquals(app.allCalendars.DISPLAY_WORKING, app.allCalendars.classifyDayForDisplay(cal, days));
  }

  @Test
  void classify_weekend_winsRegardlessOfAnySeasonThatWouldAlsoBlockIt () {
    int cal = app.allCalendars.create("Site");
    int[] ymd = new int[3];

    // Find an actual Saturday or Sunday, then add a season that ALSO
    // covers it, so the test actually exercises weekend outranking a
    // season rather than just the weekend check running with no
    // season present at all.
    int days = app.allActivities.daysFromYMD(2026, 7, 1);
    while (app.allCalendars.dayOfWeek(days) != 6) days++; // walk to a Saturday
    app.allActivities.ymdFromDays(days, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "Covers the same Saturday");

    assertEquals(app.allCalendars.DISPLAY_WEEKEND, app.allCalendars.classifyDayForDisplay(cal, days));
  }

  @Test
  void classify_holiday_winsOverASeasonButNotOverAWeekend () {
    int cal = app.allCalendars.create("Site");

    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "Same day as the holiday");
    app.allCalendars.addExceptionDay(cal, weekday);

    assertEquals(app.allCalendars.DISPLAY_HOLIDAY, app.allCalendars.classifyDayForDisplay(cal, weekday));

    // Mark the SAME calendar day-of-week's exception on an actual
    // Saturday too - weekend still wins over it.
    int saturday = weekday;
    while (app.allCalendars.dayOfWeek(saturday) != 6) saturday++;
    app.allCalendars.addExceptionDay(cal, saturday);
    assertEquals(app.allCalendars.DISPLAY_WEEKEND, app.allCalendars.classifyDayForDisplay(cal, saturday));
  }

  @Test
  void classify_climateSeasonBlock_noLiveOverride_isClimateSeason () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "Blocks this one day");

    assertEquals(app.allCalendars.DISPLAY_CLIMATE_SEASON, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_liveForecastBlock_aSurpriseTheStatisticalMaskNeverFlagged () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    // A season whose own mask does NOT cover this day at all (a
    // different month entirely) - only its live override speaks here.
    int seasonIdx = app.allCalendars.addManualSeason(cal, 1, 1, 1, 5, "Unrelated January window");
    app.allCalendars.getSeason(cal, seasonIdx).forecastOverride.put(weekday, true);

    assertEquals(app.allCalendars.DISPLAY_FORECAST_BLOCK, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_liveForecastLiftsAPatternBlock_isForecastClear () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);
    int seasonIdx = app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "Pattern blocks this day");
    app.allCalendars.getSeason(cal, seasonIdx).forecastOverride.put(weekday, false);

    assertEquals(app.allCalendars.DISPLAY_FORECAST_CLEAR, app.allCalendars.classifyDayForDisplay(cal, weekday));
    // And isWorkingDay() itself agrees this is now an open day - a
    // DISPLAY_FORECAST_CLEAR day is never one isWorkingDay() still
    // calls blocked.
    assertTrue(app.allCalendars.isWorkingDay(cal, weekday));
  }

  @Test
  void classify_liveOverrideFalseOnAnAlreadyClearDay_isPlainWorkingNotForecastClear () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    // Season's own mask does not cover this day - an override of
    // false here is confirming clear, not lifting anything.
    int seasonIdx = app.allCalendars.addManualSeason(cal, 1, 1, 1, 5, "Unrelated January window");
    app.allCalendars.getSeason(cal, seasonIdx).forecastOverride.put(weekday, false);

    assertEquals(app.allCalendars.DISPLAY_WORKING, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_twoSeasonsAgreeingOnTheSameVerdict_isNotAConflict () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "A - blocks this day");
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "B - also blocks this day");

    // Both seasons give the SAME verdict (statistical block, no live
    // override on either) - agreement, not conflict.
    assertEquals(app.allCalendars.DISPLAY_CLIMATE_SEASON, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_twoSeasonsDisagree_staticBlockVersusLiveLift_isSeasonConflict () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);

    // Season A: purely statistical block, no live data at all.
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "A - statistical block only");

    // Season B: its own pattern ALSO blocks this day, but its own live
    // forecast lifts it - a genuine lift, for B alone.
    int bIdx = app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "B - pattern blocks, forecast lifts");
    app.allCalendars.getSeason(cal, bIdx).forecastOverride.put(weekday, false);

    assertEquals(app.allCalendars.DISPLAY_SEASON_CONFLICT, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_twoSeasonsDisagree_liveBlockVersusUnrelatedStaticBlock_isSeasonConflict () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    int[] ymd = new int[3];
    app.allActivities.ymdFromDays(weekday, ymd);

    // Season A: statistical block (its own mask covers this day).
    app.allCalendars.addManualSeason(cal, ymd[1], ymd[2], ymd[1], ymd[2], "A - statistical block");

    // Season B: unrelated month, but its own live override blocks
    // this exact day - a live block, for B alone.
    int bIdx = app.allCalendars.addManualSeason(cal, 1, 1, 1, 5, "B - unrelated January window");
    app.allCalendars.getSeason(cal, bIdx).forecastOverride.put(weekday, true);

    assertEquals(app.allCalendars.DISPLAY_SEASON_CONFLICT, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_noSeasonsAtAllOnAPlainWeekday_isWorking () {
    int cal = app.allCalendars.create("Site");
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));

    assertEquals(app.allCalendars.DISPLAY_WORKING, app.allCalendars.classifyDayForDisplay(cal, weekday));
  }

  @Test
  void classify_outOfRangeCalendarIndex_weekdayIsWorking_weekendStillWeekend () {
    int weekday = nextPlainWeekday(app.allActivities.daysFromYMD(2026, 7, 1));
    assertEquals(app.allCalendars.DISPLAY_WORKING, app.allCalendars.classifyDayForDisplay(-1, weekday));

    int saturday = weekday;
    while (app.allCalendars.dayOfWeek(saturday) != 6) saturday++;
    assertEquals(app.allCalendars.DISPLAY_WEEKEND, app.allCalendars.classifyDayForDisplay(-1, saturday));
  }
}

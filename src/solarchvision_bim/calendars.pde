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
// One named blackout rule on a Calendar, layered on top of its own
// working-days mask/exceptionDays (this file's own header comment) -
// see AddCalendarSeason/GenerateClimateSeason/
// RefineCalendarSeasonWithEnsembleForecast (scheduleMenuActions.pde)
// for how each field actually gets populated.
//
// A season is a RECURRING, year-agnostic rule (a day-of-year mask, not
// a set of absolute day-counts the way exceptionDays is) - deliberately
// so, for two different reasons depending on how it was created:
//   - AddCalendarSeason (isManual = true): a hand-typed month/day range
//     (e.g. "Nov 15 - Mar 15" for a winter shutdown) is inherently a
//     recurring pattern, the same one every year the project spans,
//     not a single year's own dates.
//   - GenerateClimateSeason (isManual = false): thresholding real
//     multi-year CWEEDS data does NOT produce one clean contiguous
//     range - there's noise at the edges, the odd mild day inside a
//     cold stretch - so the result has to be an arbitrary per-day
//     mask, never a {startMonth,startDay,endMonth,endDay} pair.
// mask is indexed by TIME.convert2Date()'s own generic, Jan-1-is-0,
// 0..365 day-of-year index - the SAME indexing every climate/ensemble
// layer in this codebase already keys off (loadClimateEngineering.pde,
// loadNAEFS.pde, ...), so a day-count is converted to it via
// allActivities.ymdFromDays() + TIME.convert2Date(), never a separately
// invented index space.
//
// layerId/statId/comparisonBelow/threshold are only meaningful when
// isManual is false (a manual season has no layer/threshold rule to
// remember - layerId stays -1) - kept on the season itself, not thrown
// away after generating mask, specifically so
// RefineCalendarSeasonWithEnsembleForecast can later re-evaluate the
// SAME rule against live Ensemble Forecast data instead of the pooled
// CWEEDS distribution, without the person having to retype it.
//
// forecastOverride is a second, independent layer on top of mask -
// keyed by absolute day-count (not day-of-year: unlike the recurring
// mask, a forecast override is tied to one specific real calendar
// date), holding exactly the days RefineCalendarSeasonWithEnsembleForecast
// has an opinion about right now. Present and true: forecast says
// blocked, overriding the mask for that one real date either way (the
// whole point - the live forecast can also LIFT a mask-predicted block
// for a day that turns out mild). Present and false: forecast
// explicitly says clear (two-way mode only - see
// refineSeasonWithEnsembleForecast() below). Absent: no live forecast
// opinion for that date (outside the forecast's own horizon, or
// one-way mode saw it as clear and removed any earlier entry) - mask
// alone decides.
class CalendarSeason {
  String name = "";
  boolean[] mask = new boolean[366];
  boolean isManual = true;
  int layerId = -1;
  int statId = -1;
  boolean comparisonBelow = true; // true = "below" (bad when LOW, e.g. freeze risk); false = "above" (bad when HIGH, e.g. high wind)
  float threshold = 0;
  java.util.HashMap<Integer, Boolean> forecastOverride = new java.util.HashMap<Integer, Boolean>();
}

class Calendars {

  final static String CLASS_STAMP = "calendar";
  final static int DEFAULT_WORKING_DAYS_MASK = 0b0111110; // Mon-Fri: bits 1..5 set, Sun (bit 0) and Sat (bit 6) clear

  // classifyDayForDisplay()'s own return values - a display layer's
  // (the Gantt tab's, or a viewport2D plot's) read-only "why is this
  // day colored the way it is" classification, richer than
  // isWorkingDay()'s plain boolean. See that function's own header
  // comment for the full precedence rule.
  final static int DISPLAY_WORKING = 0;
  final static int DISPLAY_WEEKEND = 1;
  final static int DISPLAY_HOLIDAY = 2;
  final static int DISPLAY_CLIMATE_SEASON = 3;
  final static int DISPLAY_FORECAST_BLOCK = 4;
  final static int DISPLAY_SEASON_CONFLICT = 5;
  final static int DISPLAY_FORECAST_CLEAR = 6;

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

  // One ArrayList<CalendarSeason> per Calendar - variable-length, same
  // reason exceptionDays above is a HashSet rather than a fixed-width
  // array (CalendarSeason's own header comment has the full picture of
  // what a season actually holds and why it's shaped the way it is).
  // ArrayList, not a HashSet: unlike exceptionDays this is a small,
  // user-curated, index-addressed list (AddCalendarSeason/
  // RemoveCalendarSeason/RefineCalendarSeasonWithEnsembleForecast all
  // address a season by its position, the same way WbsNodes/Activities
  // are addressed by index everywhere else in this codebase) rather
  // than a pure membership set, and isBlockedBySeason() below only
  // ever walks it start to end, never looks one up by key.
  java.util.ArrayList<CalendarSeason>[] seasons;

  void makeEmpty (int n) {
    this.num = n;
    this.name = new String[n];
    this.workingDaysMask = new int[n];
    java.util.Arrays.fill(this.name, "");
    java.util.Arrays.fill(this.workingDaysMask, DEFAULT_WORKING_DAYS_MASK);

    this.exceptionDays = new java.util.HashSet[n];
    for (int i = 0; i < n; i++) this.exceptionDays[i] = new java.util.HashSet<Integer>();

    this.seasons = new java.util.ArrayList[n];
    for (int i = 0; i < n; i++) this.seasons[i] = new java.util.ArrayList<CalendarSeason>();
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

    java.util.ArrayList<CalendarSeason>[] newSeasons = new java.util.ArrayList[this.seasons.length + 1];
    arrayCopy(this.seasons, newSeasons, this.seasons.length);
    newSeasons[this.seasons.length] = new java.util.ArrayList<CalendarSeason>();
    this.seasons = newSeasons;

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
    if (n >= 0 && n < this.num && isBlockedBySeason(n, days)) return false;
    return true;
  }

  // Weather-driven verdict only, checked last and strictly after the
  // weekday mask/exceptionDays above - same one-way asymmetry
  // exceptionDays itself already has (a season can only ever turn an
  // otherwise-working day OFF; it can never turn a weekend or a named
  // holiday back on). OR'd across every season on the Calendar: any
  // one season blocking `days` blocks it, full stop - mirroring how a
  // Calendar can carry any number of independent exceptionDays, each
  // sufficient on its own.
  //
  // Within one season, a forecastOverride entry for this exact
  // absolute day-count (CalendarSeason's own header comment) replaces
  // that season's own recurring mask bit for this one check; with no
  // override present (either outside the forecast's own horizon, or
  // no RefineCalendarSeasonWithEnsembleForecast has run yet), the mask
  // alone decides. This lookup never crosses between seasons - one
  // season's own forecast refinement can't suppress or add to a
  // different season's own verdict for the same day.
  boolean isBlockedBySeason (int n, int days) {
    java.util.ArrayList<CalendarSeason> list = this.seasons[n];
    if (list.size() == 0) return false;

    int[] ymd = new int[3];
    allActivities.ymdFromDays(days, ymd);
    int genericDay = TIME.convert2Date(ymd[1], ymd[2]);

    for (CalendarSeason s : list) {
      Boolean override = s.forecastOverride.get(days);
      boolean blocked = (override != null) ? override : s.mask[genericDay];
      if (blocked) return true;
    }
    return false;
  }

  // The single read-only entry point a display layer should use to
  // color one calendar day by WHY it's non-working, or by the live
  // forecast having cleared an otherwise-predicted block - never a
  // substitute for isWorkingDay() itself (critical path, scheduling,
  // etc. keep calling that), purely a richer "why" for drawing.
  //
  // Mirrors isWorkingDay()'s own precedence exactly for the
  // weekday-mask and exceptionDays tiers (DISPLAY_WEEKEND,
  // DISPLAY_HOLIDAY), so a day's own color can never contradict what
  // isWorkingDay() actually decided for it - a day classified
  // DISPLAY_WEEKEND or DISPLAY_HOLIDAY here is guaranteed non-working
  // there too, regardless of what any season on the Calendar would
  // otherwise say.
  //
  // Past that tier, every season on the Calendar is reduced to one of
  // three non-trivial verdicts (a season that has nothing to say about
  // this day contributes none of them): a live forecastOverride of
  // true (DISPLAY_FORECAST_BLOCK - the live data itself blocks this
  // real date); a live forecastOverride of false where that SAME
  // season's own statistical mask flags the day (DISPLAY_FORECAST_CLEAR
  // - a genuine lift: the pattern says risky, the live forecast says
  // this one real date is actually fine); or, with no live override at
  // all, the statistical mask alone (DISPLAY_CLIMATE_SEASON). A live
  // override of false where the mask ALSO already says clear is a
  // no-op either way - nothing notable to report for that season.
  //
  // Any one of these three verdicts, seen from exactly one season (or
  // from several seasons that all agree with each other), decides the
  // result outright - the same "any one is enough, OR'd across every
  // season" stance isBlockedBySeason() takes for its own plain
  // boolean. But where two or more of a Calendar's own seasons would
  // give a genuinely DIFFERENT verdict for this same day - one season
  // blocking (live or statistical) while another lifts its own block,
  // or a live block alongside an unrelated statistical-only block -
  // this returns DISPLAY_SEASON_CONFLICT instead of silently picking
  // one: a deliberately distinct state, not a severity ranking, since
  // the seasons disagree rather than one simply outranking the other.
  int classifyDayForDisplay (int n, int days) {
    int mask = (n >= 0 && n < this.num) ? this.workingDaysMask[n] : DEFAULT_WORKING_DAYS_MASK;
    if (((mask >> dayOfWeek(days)) & 1) == 0) return DISPLAY_WEEKEND;
    if (n >= 0 && n < this.num && this.exceptionDays[n].contains(days)) return DISPLAY_HOLIDAY;

    if (n < 0 || n >= this.num) return DISPLAY_WORKING;
    java.util.ArrayList<CalendarSeason> list = this.seasons[n];
    if (list.size() == 0) return DISPLAY_WORKING;

    int[] ymd = new int[3];
    allActivities.ymdFromDays(days, ymd);
    int genericDay = TIME.convert2Date(ymd[1], ymd[2]);

    boolean sawStaticBlock = false;
    boolean sawLiveBlock = false;
    boolean sawLiveClear = false;

    for (CalendarSeason s : list) {
      Boolean override = s.forecastOverride.get(days);
      boolean statBlocked = s.mask[genericDay];
      if (override != null) {
        if (override) sawLiveBlock = true;
        else if (statBlocked) sawLiveClear = true; // a genuine lift
        // override==false with statBlocked==false: nothing notable
      } else if (statBlocked) {
        sawStaticBlock = true;
      }
    }

    int distinctVerdicts = (sawStaticBlock ? 1 : 0) + (sawLiveBlock ? 1 : 0) + (sawLiveClear ? 1 : 0);
    if (distinctVerdicts >= 2) return DISPLAY_SEASON_CONFLICT;
    if (sawLiveBlock) return DISPLAY_FORECAST_BLOCK;
    if (sawStaticBlock) return DISPLAY_CLIMATE_SEASON;
    if (sawLiveClear) return DISPLAY_FORECAST_CLEAR;
    return DISPLAY_WORKING;
  }

  int getSeasonCount (int n) { return (n >= 0 && n < this.num) ? this.seasons[n].size() : 0; }

  CalendarSeason getSeason (int n, int seasonIdx) { return this.seasons[n].get(seasonIdx); }

  boolean removeSeason (int n, int seasonIdx) {
    if (n < 0 || n >= this.num) return false;
    if (seasonIdx < 0 || seasonIdx >= this.seasons[n].size()) return false;
    this.seasons[n].remove(seasonIdx);
    return true;
  }

  // Builds a 366-slot generic-day-of-year mask (TIME.convert2Date's own
  // Jan-1-is-0 indexing) for a plain month/day range, true for every
  // day inside it - wraparound-aware (startIdx > endIdx means the
  // range crosses the year boundary, e.g. a winter shutdown Nov 15 -
  // Mar 15), which is also exactly why a season is a recurring mask
  // rather than a pair of absolute day-counts: the SAME range has to
  // apply every year a multi-year project schedule spans, with no
  // per-year materialization needed. AddCalendarSeason below is this
  // method's only caller.
  boolean[] buildRangeMask (int startMonth, int startDay, int endMonth, int endDay) {
    boolean[] mask = new boolean[366];
    int startIdx = TIME.convert2Date(startMonth, startDay);
    int endIdx = TIME.convert2Date(endMonth, endDay);

    if (startIdx <= endIdx) {
      for (int d = startIdx; d <= endIdx; d++) mask[d] = true;
    } else {
      for (int d = startIdx; d < 366; d++) mask[d] = true;
      for (int d = 0; d <= endIdx; d++) mask[d] = true;
    }
    return mask;
  }

  // Adds a manually-ranged season (AddCalendarSeason) to Calendar n,
  // returning its new index (-1 on an out-of-range Calendar) -
  // CalendarSeason's own header comment covers why this is a recurring
  // mask, not a stored month/day pair.
  int addManualSeason (int n, int startMonth, int startDay, int endMonth, int endDay, String name) {
    if (n < 0 || n >= this.num) return -1;
    CalendarSeason s = new CalendarSeason();
    s.name = name;
    s.isManual = true;
    s.mask = buildRangeMask(startMonth, startDay, endMonth, endDay);
    this.seasons[n].add(s);
    return this.seasons[n].size() - 1;
  }

  // One day's representative sample, reducing a layer's 24 hourly
  // values - read directly out of a [hour][dayOfYear][layer][k] array
  // (climateEngineeringValues and ensembleForecastValues share exactly
  // this shape, confirmed in updateClimateEngineering.pde/
  // updateNAEFS.pde, so one method serves both; k is a
  // specific CWEEDS year's own index for the former, a specific NAEFS
  // member's own index for the latter) - down to ONE number: the
  // MINIMUM hourly value when comparisonBelow (a "below X" rule cares
  // whether conditions ever sank that low during the day), the MAXIMUM
  // otherwise (an "above X" wind/heat rule cares whether conditions
  // ever peaked that high). This is what lets a day of 24 hourly
  // samples contribute exactly one point to the pooled distribution
  // NORMAL() is asked for below, rather than 24 - so the pool's own
  // size reflects how many distinct days (or day/year, or day/member
  // combinations) were actually observed, not how many hours a day
  // happens to have. Returns FLOAT_undefined if every hour that day,
  // for that layer/k, is undefined.
  float dailyRepresentativeValue (float[][][][] values, int genericDay, int layerId, int k, boolean comparisonBelow) {
    float best = FLOAT_undefined;
    for (int i = 0; i < 24; i++) {
      float v = values[i][genericDay][layerId][k];
      if (is_undefined(v)) continue;
      if (is_undefined(best)) best = v;
      else if (comparisonBelow) best = min(best, v);
      else best = max(best, v);
    }
    return best;
  }

  // Pools either climateEngineeringValues (multi-year CWEEDS, the
  // default) or climateTypicalYearValues (TMY/CWEC, when "Use Climate
  // Typical Year" is the currently active data source - currentDataSource
  // == dataID_climateTypicalYear) within a Days Merged Count-wide
  // window centered on each of the 366 generic days of year - the same
  // day-merging convention findScenarioCloseToDailyStatistic.pde's own
  // "±15days" charts already use, just walked over every day of year
  // instead of a handful of sparse representative ones (Day Increment
  // itself only spaces out which days a CHART displays; it plays no
  // part in how wide any one day's own pooling window is, so it has no
  // place in this loop).
  //
  // Typical Year is a single composite year
  // (climateTypicalYearStart == climateTypicalYearEnd == 1,
  // globalVariables.pde) - there is no year-to-year spread to pool at
  // all, so every sample in that case comes from a DIFFERENT day
  // within the merged-day window around each target day, all drawn
  // from that one same year: the day axis does the "ensembling" that
  // the year axis does for CWEEDS. This isn't a separate code path -
  // it falls out of the exact same loop below just by kCount always
  // being 1 for that source, so Sample Year Start/End (sampleYearStart/
  // sampleYearEnd, CWEEDS-only) plays no part in it.
  //
  // Reads NORMAL()'s own [statId] off each day's pool and compares it
  // to threshold to decide that day's mask bit. GenerateClimateSeason
  // below is this method's only caller.
  boolean[] buildClimateMask (int layerId, int statId, boolean comparisonBelow, float threshold) {
    boolean[] mask = new boolean[366];

    float[][][][] source;
    int startK, endK, kCount;

    if (currentDataSource == dataID_climateTypicalYear) {
      source = climateTypicalYearValues;
      startK = 0;
      endK = climateTypicalYearEnd - climateTypicalYearStart;
      kCount = 1 + climateTypicalYearEnd - climateTypicalYearStart;
    } else {
      source = climateEngineeringValues;
      startK = sampleYearStart - climateEngineeringStart;
      endK = sampleYearEnd - climateEngineeringStart;
      kCount = 1 + climateEngineeringEnd - climateEngineeringStart;
    }

    // Neither array is allocated until setup() has run its own
    // update_climateEngineering()/update_climateTypicalYear() (same
    // reason every other reader of these arrays -
    // postProcessClimaticSolarForecast.pde, dataUtils.pde - never has
    // to guard against it, since by the time a person can type a
    // script line one of them always has) - guarded here anyway, "fail
    // toward not crashing" the same stance isWorkingDay()'s own
    // out-of-range fallback and MAX_CALENDAR_STEP_DAYS already take, so
    // nothing to pool against just leaves every day unblocked rather
    // than throwing.
    if (source == null) return mask;

    int daysMergedCount = STUDY.daysMergedCount;
    int halfWindow = int(funcs.roundTo(0.5 * daysMergedCount, 1));

    for (int targetDay = 0; targetDay < 366; targetDay++) {
      java.util.ArrayList<Float> pooled = new java.util.ArrayList<Float>();

      int baseJ = targetDay + 366 - halfWindow;
      for (int jAdd = 0; jAdd < daysMergedCount; jAdd++) {
        int nowJ = (baseJ + jAdd) % 366;
        if (nowJ < 0) nowJ += 366;

        for (int k = startK; k <= endK; k++) {
          if (k < 0 || k >= kCount) continue;
          float v = dailyRepresentativeValue(source, nowJ, layerId, k, comparisonBelow);
          if (is_defined(v)) pooled.add(v);
        }
      }

      if (pooled.size() == 0) continue; // nothing to judge this day by - leave it unblocked

      float[] values = new float[pooled.size()];
      for (int p = 0; p < values.length; p++) values[p] = pooled.get(p);

      float stat = NORMAL(values)[statId];
      mask[targetDay] = comparisonBelow ? (stat < threshold) : (stat > threshold);
    }

    return mask;
  }

  // Adds a climate-threshold-derived season (GenerateClimateSeason) to
  // Calendar n, returning its new index (-1 on an out-of-range
  // Calendar). Stores the generating rule on the season itself (not
  // just the resulting mask) so RefineCalendarSeasonWithEnsembleForecast
  // below can later re-evaluate the SAME rule against live forecast
  // data - CalendarSeason's own header comment covers why.
  int generateClimateSeason (int n, int layerId, int statId, boolean comparisonBelow, float threshold, String name) {
    if (n < 0 || n >= this.num) return -1;
    CalendarSeason s = new CalendarSeason();
    s.name = name;
    s.isManual = false;
    s.layerId = layerId;
    s.statId = statId;
    s.comparisonBelow = comparisonBelow;
    s.threshold = threshold;
    s.mask = buildClimateMask(layerId, statId, comparisonBelow, threshold);
    this.seasons[n].add(s);
    return this.seasons[n].size() - 1;
  }

  // GenerateSpringTideExceptionDays command. Spring tides - the
  // largest tidal range, when the Sun and Moon align at syzygy (new or
  // full moon) and their pull adds together - are a CalendarSeason
  // mask's exact wrong fit: a season recurs on the SAME day-of-year
  // every year (buildRangeMask()'s/buildClimateMask()'s own header
  // comments), which is true of climate and of a fixed shutdown window,
  // but not of spring tides - 12 synodic months (~354.37 days,
  // 12 * SYNODIC_MONTH_DAYS) run about 11 days short of one solar year,
  // so each year's own spring tide dates land about 11 days earlier
  // than the year before, never repeating on a fixed calendar date.
  // This instead adds plain, one-off absolute exception days (like
  // AddCalendarExceptionDay), computed directly across
  // [startDays, endDays] rather than stored as a recurring rule.
  //
  // Syzygies fall exactly half a synodic month (~14.765 days) apart,
  // alternating new/full - this doesn't need to know which is which,
  // only where the nearest one is - anchored to the same real new moon
  // functions.pde's MoonPosition() itself is calibrated against
  // (REFERENCE_NEW_MOON_EPOCH_DAY, globalVariables.pde). For each
  // whole day in range, this locates the nearest syzygy (by rounding
  // that day's offset from the reference, in half-synodic-month units,
  // to the nearest whole half-cycle) and blocks it if it falls within
  // <daysBefore> days before, or <daysAfter> days after, that syzygy -
  // asymmetric on purpose, since real tide/operational risk doesn't
  // have to be symmetric around the exact moment of syzygy. Returns how
  // many NEW exception days were actually added (a day already an
  // exception isn't double counted - addExceptionDay()'s own HashSet
  // already dedups, this just reports it); -1 on an out-of-range
  // Calendar.
  int generateSpringTideExceptionDays (int n, int startDays, int endDays, int daysBefore, int daysAfter) {
    if (n < 0 || n >= this.num) return -1;
    float halfSynodic = SYNODIC_MONTH_DAYS / 2.0;
    int added = 0;
    for (int days = startDays; days <= endDays; days++) {
      float cyclesFromReference = (((float) days) - REFERENCE_NEW_MOON_EPOCH_DAY) / halfSynodic;
      float nearestSyzygyDays = REFERENCE_NEW_MOON_EPOCH_DAY + round(cyclesFromReference) * halfSynodic;
      float offset = ((float) days) - nearestSyzygyDays; // negative = before syzygy, positive = at/after
      boolean blocked = (offset < 0) ? (-offset <= daysBefore) : (offset <= daysAfter);
      if (!blocked) continue;
      if (this.exceptionDays[n].contains(days)) continue;
      this.exceptionDays[n].add(days);
      added++;
    }
    return added;
  }

  // Re-derives a climate-generated season's own forecastOverride map
  // from whatever Ensemble Forecast data is currently loaded, for just
  // the days inside the forecast's own horizon (TIME.beginDay .. +
  // ensembleForecastMaxDays) - reusing the season's own stored
  // layer/stat/comparison/threshold, pooled across Sample Member
  // Start/End NAEFS members (ensembleForecastValues) instead of across
  // CWEEDS years, via the same NORMAL() call buildClimateMask() above
  // uses.
  //
  // twoWay (the default) writes the override outright either way - the
  // whole point being the live forecast can both ADD a block the
  // long-run climate pattern missed AND LIFT one the pattern wrongly
  // predicted, for this one specific real date. oneWay only ever ADDS
  // a block: when the forecast comes out clear for a day, any existing
  // override for that day is REMOVED instead of being set to false, so
  // this mode can never force a pattern-flagged day back open - it can
  // only warn of a surprise block the pattern didn't see coming.
  //
  // A no-op (returns false) on a manual season (layerId < 0 - nothing
  // generated it from a layer/stat/threshold to re-evaluate), on an
  // out-of-range Calendar/season index, or on a day with no forecast
  // data yet (pool empty - that day's own existing override, if any,
  // is left untouched rather than guessed at).
  boolean refineSeasonWithEnsembleForecast (int n, int seasonIdx, boolean twoWay) {
    if (n < 0 || n >= this.num) return false;
    if (seasonIdx < 0 || seasonIdx >= this.seasons[n].size()) return false;

    CalendarSeason s = this.seasons[n].get(seasonIdx);
    if (s.layerId < 0) return false; // manual season - nothing to re-evaluate

    // Same "not allocated yet" guard as buildClimateMask() above, for
    // the same reason - ensembleForecastValues is only allocated once
    // setup() has run updateEnsembleForecast(). Treated as "no forecast
    // data for any day in the horizon", same as this method's own
    // per-day pooled.size() == 0 case below - a legitimate call on a
    // valid climate-generated season that simply has nothing to refine
    // against yet, not an error.
    if (ensembleForecastValues == null) return true;

    int todayDayCount = allActivities.daysFromYMD(TIME.year, TIME.month, TIME.day);

    int startK = sampleMemberStart - ensembleForecastStart;
    int endK = sampleMemberEnd - ensembleForecastStart;
    int kCount = 1 + ensembleForecastEnd - ensembleForecastStart;

    int[] ymd = new int[3];
    for (int jFor = 0; jFor < ensembleForecastMaxDays; jFor++) {
      int realDayCount = todayDayCount + jFor;
      allActivities.ymdFromDays(realDayCount, ymd);
      int genericDay = TIME.convert2Date(ymd[1], ymd[2]);

      java.util.ArrayList<Float> pooled = new java.util.ArrayList<Float>();
      for (int k = startK; k <= endK; k++) {
        if (k < 0 || k >= kCount) continue;
        float v = dailyRepresentativeValue(ensembleForecastValues, genericDay, s.layerId, k, s.comparisonBelow);
        if (is_defined(v)) pooled.add(v);
      }

      if (pooled.size() == 0) continue; // no forecast data for this day yet

      float[] values = new float[pooled.size()];
      for (int p = 0; p < values.length; p++) values[p] = pooled.get(p);

      float stat = NORMAL(values)[s.statId];
      boolean forecastBlocked = s.comparisonBelow ? (stat < s.threshold) : (stat > s.threshold);

      if (twoWay) {
        s.forecastOverride.put(realDayCount, forecastBlocked);
      } else {
        if (forecastBlocked) s.forecastOverride.put(realDayCount, true);
        else s.forecastOverride.remove(realDayCount);
      }
    }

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

      // Seasons: one <season> child per CalendarSeason - a
      // repeated-child shape (unlike exceptionDays' own single
      // comma-joined attribute above) because a season's
      // forecastOverride itself needs a key:value encoding
      // (day-count:0 or 1) that a plain comma list can't express - a
      // plain day list, like exceptionDays, can't distinguish an
      // explicit "forecast says clear" entry from "no forecast
      // opinion at all", and that direction matters here in a way a
      // plain holiday list never had to.
      java.util.ArrayList<CalendarSeason> seasonList = this.seasons[i];
      XML_setInt(child, "nSeasons", seasonList.size());
      for (int si = 0; si < seasonList.size(); si++) {
        CalendarSeason s = seasonList.get(si);
        XML seasonXml = child.addChild("season");
        XML_setInt(seasonXml, "id", si);
        XML_setString(seasonXml, "name", s.name);
        XML_setInt(seasonXml, "isManual", s.isManual ? 1 : 0);
        XML_setInt(seasonXml, "layerId", s.layerId);
        XML_setInt(seasonXml, "statId", s.statId);
        XML_setInt(seasonXml, "comparisonBelow", s.comparisonBelow ? 1 : 0);
        XML_setFloat(seasonXml, "threshold", s.threshold);

        StringBuilder maskSb = new StringBuilder();
        for (int d = 0; d < 366; d++) {
          if (s.mask[d]) {
            if (maskSb.length() > 0) maskSb.append(",");
            maskSb.append(d);
          }
        }
        XML_setString(seasonXml, "maskDays", maskSb.toString());

        StringBuilder overrideSb = new StringBuilder();
        for (java.util.Map.Entry<Integer, Boolean> e : s.forecastOverride.entrySet()) {
          if (overrideSb.length() > 0) overrideSb.append(",");
          overrideSb.append(e.getKey()).append(":").append(e.getValue() ? 1 : 0);
        }
        XML_setString(seasonXml, "forecastOverride", overrideSb.toString());
      }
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

      XML[] seasonChildren = children[i].getChildren("season");
      for (XML seasonXml : seasonChildren) {
        try {
          CalendarSeason s = new CalendarSeason();
          s.name = XML_getString(seasonXml, "name", "");
          s.isManual = XML_getInt(seasonXml, "isManual", 1) != 0;
          s.layerId = XML_getInt(seasonXml, "layerId", -1);
          s.statId = XML_getInt(seasonXml, "statId", -1);
          s.comparisonBelow = XML_getInt(seasonXml, "comparisonBelow", 1) != 0;
          s.threshold = XML_getFloat(seasonXml, "threshold", 0);

          String maskRaw = XML_getString(seasonXml, "maskDays", "");
          if (maskRaw.length() > 0) {
            for (String token : maskRaw.split(",")) {
              try {
                int d = Integer.parseInt(token.trim());
                if (d >= 0 && d < 366) s.mask[d] = true;
              }
              catch (Exception ex) {
                // malformed/hand-edited save file - skip the one bad day
              }
            }
          }

          String overrideRaw = XML_getString(seasonXml, "forecastOverride", "");
          if (overrideRaw.length() > 0) {
            for (String token : overrideRaw.split(",")) {
              try {
                String[] kv = token.trim().split(":");
                s.forecastOverride.put(Integer.parseInt(kv[0]), kv[1].equals("1"));
              }
              catch (Exception ex) {
                // malformed/hand-edited save file - skip the one bad entry
              }
            }
          }

          this.seasons[i].add(s);
        }
        catch (Exception ex) {
          // malformed/hand-edited save file - skip the one bad season
          // rather than failing the whole load, same tolerant stance
          // every other try/catch in this method already takes.
        }
      }
    }
  }
}

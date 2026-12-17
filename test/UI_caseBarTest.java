import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// draw()/drawTabs()/drawTrackBackground()/drawDaysBands()/
// drawDaysMonthLabels()/renderImpactLayerIndexGrid()/
// renderSkyScenarioGrid()/renderImpactControlsGrid()/drawWrappedRect()
// all touch live drawing primitives (fill(), rect(), text(), ...) and
// aren't unit-testable as-is (see test/README.md). What's covered
// instead: the pure math (scaledIndexFromClick, dayOfYearFromClick,
// impactCellBounds, skyScenarioCellBounds, impactControlsCellBounds,
// scenarioRange, scenarioCurrentValues, scenarioTickLabel) and the six
// click handlers (handleHoursClick, handleDaysClick, handleScenarioClick,
// handleImpactLayerIndexClicks, handleSkyScenarioClicks,
// handleImpactControlsClicks) - none of which touch drawing, only
// isInside()/runScriptLine() dispatch. handleHoursClick and
// handleScenarioClick were pulled out of drawHoursTab/drawScenarioTab
// specifically to make this possible, matching handleDaysClick/
// handleImpactLayerIndexClicks/handleSkyScenarioClicks/
// handleImpactControlsClicks, which already had their own dedicated
// functions.
class UI_caseBarTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
  }

  // ================= scaledIndexFromClick ====================================

  @Test
  void scaledIndexFromClick_atTheStartOfTheRange_withAHalfBucketOffset () {
    // Hours' own offset (-0.5): a click at the very start of bucket 0
    // (x=5 of 10px-wide buckets) lands mid-bucket, resolving to index 0.
    assertEquals(0, app.UI_caseBar.scaledIndexFromClick(5, 0, 240, 24.0f, -0.5f));
  }

  @Test
  void scaledIndexFromClick_oneBucketIn_withAHalfBucketOffset () {
    assertEquals(1, app.UI_caseBar.scaledIndexFromClick(15, 0, 240, 24.0f, -0.5f));
  }

  @Test
  void scaledIndexFromClick_atTheEndOfTheRange_withAHalfBucketOffset () {
    assertEquals(23, app.UI_caseBar.scaledIndexFromClick(235, 0, 240, 24.0f, -0.5f));
  }

  @Test
  void scaledIndexFromClick_noOffset_mapsLinearly () {
    // Days' own usage: offset 0, so the click position maps directly.
    assertEquals(100, app.UI_caseBar.scaledIndexFromClick(100, 0, 365, 365.0f, 0));
  }

  // ================= dayOfYearFromClick =======================================

  @Test
  void dayOfYearFromClick_beforeTheWrapPoint_addsTheMarchEquinoxOffset () {
    assertEquals(200, app.UI_caseBar.dayOfYearFromClick(280, 0, 366));
  }

  @Test
  void dayOfYearFromClick_pastTheWrapPoint_wrapsAroundToZero () {
    // +286 pushes clickX=80 (-> scaled index 80) to exactly 366, which
    // wraps to 0 - this is the TIME.date convention (0 == March 21,
    // 286 == Jan 1) documented in solarchvision_bim.pde's setup().
    assertEquals(0, app.UI_caseBar.dayOfYearFromClick(80, 0, 366));
  }

  // ================= impactCellBounds =========================================

  @Test
  void impactCellBounds_cellZero_isTheTopLeftCorner () {
    float[] b = app.UI_caseBar.impactCellBounds(0, 0, 0, 300, 300);
    assertEquals(52f, b[0], 0.01f);
    assertEquals(148f, b[1], 0.01f);
    assertEquals(55f, b[2], 0.01f);
    assertEquals(145f, b[3], 0.01f);
  }

  @Test
  void impactCellBounds_cellFour_isTheCenteredAroundTheOffset () {
    float[] b = app.UI_caseBar.impactCellBounds(4, 0, 0, 300, 300);
    assertEquals(-48f, b[0], 0.01f);
    assertEquals(48f, b[1], 0.01f);
    assertEquals(-45f, b[2], 0.01f);
    assertEquals(45f, b[3], 0.01f);
  }

  @Test
  void impactCellBounds_cellEight_isTheBottomRightCorner () {
    float[] b = app.UI_caseBar.impactCellBounds(8, 0, 0, 300, 300);
    assertEquals(-148f, b[0], 0.01f);
    assertEquals(-52f, b[1], 0.01f);
    assertEquals(-145f, b[2], 0.01f);
    assertEquals(-55f, b[3], 0.01f);
  }

  // ================= scenarioRange ============================================

  @Test
  void scenarioRange_climateEngineering_isTheFixed1950To2050Range () {
    int[] r = app.UI_caseBar.scenarioRange(app.dataID_climateEngineering);
    assertArrayEquals(new int[]{1950, 2050}, r);
  }

  @Test
  void scenarioRange_climateArchive_isTheSameFixedRangeAsClimateEngineering () {
    int[] r = app.UI_caseBar.scenarioRange(app.dataID_climateArchive);
    assertArrayEquals(new int[]{1950, 2050}, r);
  }

  @Test
  void scenarioRange_climateTypicalYear_isAlsoTheSameFixedRange () {
    int[] r = app.UI_caseBar.scenarioRange(app.dataID_climateTypicalYear);
    assertArrayEquals(new int[]{1950, 2050}, r);
  }

  @Test
  void scenarioRange_ensembleForecast_isTheEnsembleForecastStartEndGlobals () {
    app.ensembleForecastStart = 1;
    app.ensembleForecastEnd = 43;
    int[] r = app.UI_caseBar.scenarioRange(app.dataID_ensembleForecast);
    assertArrayEquals(new int[]{1, 43}, r);
  }

  @Test
  void scenarioRange_ensembleObservation_isTheEnsembleObservationStartEndGlobals () {
    app.ensembleObservationStart = 1;
    app.ensembleObservationEnd = 20;
    int[] r = app.UI_caseBar.scenarioRange(app.dataID_ensembleObservation);
    assertArrayEquals(new int[]{1, 20}, r);
  }

  @Test
  void scenarioRange_anUnrecognizedDataSource_fallsBackToZeroOne () {
    int[] r = app.UI_caseBar.scenarioRange(-1);
    assertArrayEquals(new int[]{0, 1}, r);
  }

  // ================= scenarioCurrentValues ====================================

  @Test
  void scenarioCurrentValues_climateEngineeringOrArchive_isSampleYearStartEnd () {
    app.sampleYearStart = 1980;
    app.sampleYearEnd = 2020;
    assertArrayEquals(new int[]{1980, 2020}, app.UI_caseBar.scenarioCurrentValues(app.dataID_climateEngineering));
    assertArrayEquals(new int[]{1980, 2020}, app.UI_caseBar.scenarioCurrentValues(app.dataID_climateArchive));
  }

  @Test
  void scenarioCurrentValues_ensembleForecast_isSampleMemberStartEnd () {
    app.sampleMemberStart = 1;
    app.sampleMemberEnd = 43;
    assertArrayEquals(new int[]{1, 43}, app.UI_caseBar.scenarioCurrentValues(app.dataID_ensembleForecast));
  }

  @Test
  void scenarioCurrentValues_ensembleObservation_isSampleStationStartEnd () {
    app.sampleStationStart = 1;
    app.sampleStationEnd = 20;
    assertArrayEquals(new int[]{1, 20}, app.UI_caseBar.scenarioCurrentValues(app.dataID_ensembleObservation));
  }

  @Test
  void scenarioCurrentValues_anUnrecognizedDataSource_fallsBackToZeroZero () {
    assertArrayEquals(new int[]{0, 0}, app.UI_caseBar.scenarioCurrentValues(-1));
  }

  // ================= scenarioTickLabel ========================================

  @Test
  void scenarioTickLabel_climateEngineering_everyFifthTickIsABar () {
    assertEquals("|", app.UI_caseBar.scenarioTickLabel(app.dataID_climateEngineering, 0, 1950, 1));
  }

  @Test
  void scenarioTickLabel_climateEngineering_offTickIsADot () {
    assertEquals(".", app.UI_caseBar.scenarioTickLabel(app.dataID_climateEngineering, 3, 1950, 1));
  }

  @Test
  void scenarioTickLabel_climateEngineering_everyTenthTickFromFive_isADecadeLabel () {
    // j=5 is also a j%5==0 tick ("|"), but the decade-label branch wins.
    assertEquals("1950s", app.UI_caseBar.scenarioTickLabel(app.dataID_climateEngineering, 5, 1950, 1));
  }

  @Test
  void scenarioTickLabel_climateArchive_alsoGetsDecadeLabels () {
    assertEquals("1950s", app.UI_caseBar.scenarioTickLabel(app.dataID_climateArchive, 5, 1950, 1));
  }

  @Test
  void scenarioTickLabel_climateTypicalYear_isNotDecadeLabeled_fallsBackToBarsAndDots () {
    // Only climateEngineering/climateArchive get the decade-label
    // treatment, even at a j%10==5 position.
    assertEquals("|", app.UI_caseBar.scenarioTickLabel(app.dataID_climateTypicalYear, 5, 1950, 1));
  }

  @Test
  void scenarioTickLabel_ensembleForecast_isTheMemberNumber_whenItIsOnAStrideBoundary () {
    assertEquals("4", app.UI_caseBar.scenarioTickLabel(app.dataID_ensembleForecast, 3, 1, 1));
  }

  @Test
  void scenarioTickLabel_ensembleForecast_offStrideTickIsADot () {
    // labelStride 2: j=3 is off a stride boundary (3 % 2 != 0), so it
    // falls back to the same minor-tick filler climate's own off ticks
    // use, instead of overlapping the previous/next real label.
    assertEquals(".", app.UI_caseBar.scenarioTickLabel(app.dataID_ensembleForecast, 3, 1, 2));
  }

  @Test
  void scenarioTickLabel_ensembleObservation_looksUpTheNearestStationCode_whenOnAStrideBoundary () {
    app.ensembleObservationCoordinates = new solarchvision_bim.STATION[]{app.new STATION(), app.new STATION(), app.new STATION()};
    app.ensembleObservationCoordinates[2].setCode("ABC");
    app.ensembleObservationNearestStationIndex[0] = 2;

    assertEquals("ABC", app.UI_caseBar.scenarioTickLabel(app.dataID_ensembleObservation, 0, 1, 1));
  }

  @Test
  void scenarioTickLabelStride_fixedRangeDataSources_alwaysOne () {
    // climateEngineering/climateArchive/climateTypicalYear's own ranges
    // are fixed size (1950-2050) and already thinned to one real label
    // per decade by scenarioTickLabel itself - no dynamic stride needed,
    // whatever width a label would measure at.
    assertEquals(1, app.UI_caseBar.scenarioTickLabelStride(app.dataID_climateEngineering, 40.0f, 1.0f));
  }

  @Test
  void scenarioTickLabelStride_ensembleForecast_oneWhenEveryLabelFits () {
    // A 10px-wide label with 25px of tick spacing (1.5x breathing room
    // still well under the spacing) comfortably fits at every tick, so
    // no thinning is needed.
    assertEquals(1, app.UI_caseBar.scenarioTickLabelStride(app.dataID_ensembleForecast, 10.0f, 25.0f));
  }

  @Test
  void scenarioTickLabelStride_ensembleForecast_growsWhenTrackIsTooNarrow () {
    // A 20px-wide label squeezed into only 2px of tick spacing can't fit
    // at every tick - the stride should grow past 1 to thin them out
    // instead of letting them overlap.
    assertTrue(app.UI_caseBar.scenarioTickLabelStride(app.dataID_ensembleForecast, 20.0f, 2.0f) > 1);
  }

  // ================= handleHoursClick =========================================

  @Test
  void handleHoursClick_leftClick_setsStartHour () {
    app.allActions = new java.util.HashMap<>();
    app.vm.startHour(0);
    app.X_clicked = 15;
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleHoursClick(0, 0, 240, 20);

    assertEquals(1, app.STUDY.startHour);
  }

  @Test
  void handleHoursClick_rightClick_setsEndHour () {
    app.allActions = new java.util.HashMap<>();
    app.vm.endHour(0);
    app.X_clicked = 15;
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleHoursClick(0, 0, 240, 20);

    assertEquals(1, app.STUDY.endHour);
  }

  @Test
  void handleHoursClick_outsideTheTrack_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.vm.startHour(0);
    int before = app.STUDY.startHour;
    app.X_clicked = -1; // the "nothing clicked" sentinel
    app.Y_clicked = -1;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleHoursClick(0, 0, 240, 20);

    assertEquals(before, app.STUDY.startHour);
  }

  // ================= handleDaysClick ==========================================

  @Test
  void handleDaysClick_leftClick_setsDateAndShiftsBeginDayByTheSameDelta () {
    app.allActions = new java.util.HashMap<>();
    app.vm.date(0);
    app.vm.beginDay(0);
    app.TIME.date = 100;
    app.TIME.beginDay = 50;
    app.X_clicked = 280; // -> dayOfYearFromClick(280, 0, 366) == 200
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    assertEquals(200f, app.TIME.date, 0.001f);
    // newBeginDay = (50 + (200 - 100) + 366) % 366 = 150
    assertEquals(150, app.TIME.beginDay);
  }

  @Test
  void handleDaysClick_rightClick_setsDayIncrementFromTheDragSpan () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.TIME.date = 50;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12;
    app.X_clicked = 180; // -> dayOfYearFromClick(180, 0, 366) == 100
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // There are endDay - startDay - 1 == 11 dayIncrement-sized steps
    // between the first drawn group's center (j == startDay, which
    // left-click keeps centered on TIME.date) and the last drawn
    // group's center (j == endDay - 1) - not endDay - startDay == 12 -
    // so the last group's center lands on the dragged-to day too.
    // roundTo((100 - 50) / 11, 0.5) == 4.5
    assertEquals(4.5f, app.STUDY.dayIncrement, 0.001f);
  }

  @Test
  void handleDaysClick_rightClick_neverGoesBelowOne () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.TIME.date = 100;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12;
    // dayOfYearFromClick(180, 0, 366) == 100, exactly TIME.date itself -
    // a zero-length drag, which without the clamp would compute a
    // selectedValue of 0.
    app.X_clicked = 180;
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    assertEquals(1f, app.STUDY.dayIncrement, 0.001f);
  }

  @Test
  void handleDaysClick_rightClick_dividesByTheStepCountNotTheGroupCount_evenWithANonZeroStartDay () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.TIME.date = 10;
    app.STUDY.startDay = 2;
    app.STUDY.endDay = 8; // daySteps == endDay - startDay - 1 == 5, not the 6-group count
    app.X_clicked = 280; // -> dayOfYearFromClick(280, 0, 366) == 200
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // roundTo((200 - 10) / 5, 0.5) == 38.0 - dividing by the 6-group
    // count instead (190 / 6 == 31.67, rounding to 31.5) would give a
    // clearly different value, so this pins down which one is used.
    assertEquals(38.0f, app.STUDY.dayIncrement, 0.001f);
  }

  @Test
  void handleDaysClick_rightClick_guardsTheStepCountAgainstDivideByZero_withOnlyOneGroup () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.TIME.date = 50;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 1; // only one group drawn -> endDay - startDay - 1 == 0, floored to 1
    app.X_clicked = 180; // -> dayOfYearFromClick(180, 0, 366) == 100
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // Without the >= 1 floor this would divide by zero.
    // roundTo((100 - 50) / 1, 0.5) == 50.0
    assertEquals(50.0f, app.STUDY.dayIncrement, 0.001f);
  }

  @Test
  void handleDaysClick_rightClick_setsDaysMergedCountToTheRoundedDayIncrement () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.vm.daysMergedCount(0);
    app.TIME.date = 50;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12; // daySteps == 11
    app.STUDY.daysMergedCount = 1; // different from the target, so the change is observable
    app.X_clicked = 180; // -> dayOfYearFromClick(180, 0, 366) == 100
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // selectedValue == 4.5 (see ...setsDayIncrementFromTheDragSpan above);
    // round(4.5) == 5 - Java's Math.round rounds a .5 tie up, the same
    // direction that keeps the last band's center from falling short.
    assertEquals(5, app.STUDY.daysMergedCount);
  }

  @Test
  void handleDaysClick_rightClick_zeroLengthDragSetsDaysMergedCountToOneToo () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.vm.daysMergedCount(0);
    app.TIME.date = 100;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12;
    app.STUDY.daysMergedCount = 5; // different from the target, so the change is observable
    // dayOfYearFromClick(180, 0, 366) == 100, a zero-length drag - see
    // ...neverGoesBelowOne above, which pins the matching dayIncrement
    // clamp.
    app.X_clicked = 180;
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    assertEquals(1, app.STUDY.daysMergedCount);
  }

  @Test
  void handleDaysClick_rightClick_clampsDaysMergedCountToTheSpinnersOwnUpperBound () {
    // Under the old 365-day (odd) calendar, "Day Increment"'s own float
    // upper bound (182.5) and "Days Merged Count"'s own int upper bound
    // (182, i.e. floor(182.5)) were half a day apart, so a selectedValue
    // sitting exactly on the former (182.5) still rounded (ties up) past
    // the latter, demonstrating the two caps are enforced independently.
    // 366 is even, so that gap no longer exists - floor(366 / 2) == 183
    // == 366 / 2.0 exactly, both caps now coincide, and no value accepted
    // by "Day Increment" can ever round past "Days Merged Count"'s own
    // cap anymore. What's still real and worth covering: a selectedValue
    // large enough to be rejected outright by "Day Increment" (so
    // STUDY.dayIncrement is left untouched) must still get its own,
    // separately-computed "Days Merged Count" clamped and applied -
    // the two commands are independent dispatches, not one rejecting
    // the other.
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.vm.daysMergedCount(0);
    app.STUDY.dayIncrement = 1f; // distinct from both the rejected request and its own default (30.5), so "unchanged" is observable
    app.TIME.date = 0;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 2; // daySteps == endDay - startDay - 1 == 1
    app.STUDY.daysMergedCount = 1; // different from the clamped target, so the change is observable
    app.X_clicked = 79; // -> dayOfYearFromClick(79, 0, 366) == 365 (no wrap needed: TIME.date (0) is not > 365)
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // selectedValue == roundTo((365 - 0) / 1, 0.5) == 365.0 - well past
    // "Day Increment"'s own 183.0 upper bound, so that command is
    // rejected outright (putValueAction's own min/max check) and
    // STUDY.dayIncrement is left exactly as this test set it. round(365)
    // == 365 still gets clamped to "Days Merged Count"'s own, separate,
    // 183 upper bound and applied regardless.
    assertEquals(1f, app.STUDY.dayIncrement, 0.001f);
    assertEquals(183, app.STUDY.daysMergedCount);
  }

  @Test
  void handleDaysClick_rightClick_leavesBothValuesAloneWhenAlreadyAtTheBestFit () {
    app.allActions = new java.util.HashMap<>();
    app.vm.dayIncrement(0);
    app.vm.daysMergedCount(0);
    app.TIME.date = 50;
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 12; // daySteps == 11
    app.STUDY.dayIncrement = 4.5f; // already the value this drag would compute
    app.STUDY.daysMergedCount = 5; // already round(4.5) == 5
    app.X_clicked = 180; // -> dayOfYearFromClick(180, 0, 366) == 100
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;
    app.UI_caseBar.update = false;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    // Neither value actually changes here, so neither putValueAction
    // should fire its onChanged/revise callback - UI_caseBar.update
    // staying false is the observable proof that happened for both
    // "Day Increment" and "Days Merged Count", not just one of them.
    assertEquals(4.5f, app.STUDY.dayIncrement, 0.001f);
    assertEquals(5, app.STUDY.daysMergedCount);
    assertFalse(app.UI_caseBar.update);
  }

  @Test
  void handleDaysClick_outsideTheTrack_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.vm.date(0);
    float before = app.TIME.date;
    app.X_clicked = -1;
    app.Y_clicked = -1;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleDaysClick(0, 0, 366, 20);

    assertEquals(before, app.TIME.date, 0.001f);
  }

  // ================= handleScenarioClick ======================================

  @Test
  void handleScenarioClick_climateEngineering_leftSetsSampleYearStart () {
    app.allActions = new java.util.HashMap<>();
    app.vm.sampleYearStart(0);
    app.currentDataSource = app.dataID_climateEngineering;
    app.X_clicked = 110;
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1980, 2000);

    assertEquals(1991, app.sampleYearStart);
  }

  @Test
  void handleScenarioClick_climateEngineering_rightSetsSampleYearEnd () {
    app.allActions = new java.util.HashMap<>();
    app.vm.sampleYearEnd(0);
    app.currentDataSource = app.dataID_climateEngineering;
    app.X_clicked = 110;
    app.Y_clicked = 10;
    app.mouseButton = app.RIGHT;

    app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1980, 2000);

    assertEquals(1991, app.sampleYearEnd);
  }

  @Test
  void handleScenarioClick_ensembleForecast_leftSetsSampleMemberStart () {
    app.allActions = new java.util.HashMap<>();
    app.vm.sampleMemberStart(0);
    app.currentDataSource = app.dataID_ensembleForecast;
    app.X_clicked = 110;
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1, 21);

    assertEquals(12, app.sampleMemberStart);
  }

  @Test
  void handleScenarioClick_ensembleObservation_leftSetsSampleStationStart () {
    app.allActions = new java.util.HashMap<>();
    app.vm.sampleStationStart(0);
    // Sample Station Start's own bounds are ensembleObservationStart/End
    // (the default End is just nearestWeatherStationCount, 1 by
    // default) - widened here so 12 is actually in range.
    app.ensembleObservationStart = 1;
    app.ensembleObservationEnd = 20;
    app.currentDataSource = app.dataID_ensembleObservation;
    app.X_clicked = 110;
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1, 21);

    assertEquals(12, app.sampleStationStart);
  }

  @Test
  void handleScenarioClick_anUnrecognizedDataSource_dispatchesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.currentDataSource = app.dataID_climateTypicalYear; // none of the three handled branches
    app.X_clicked = 110;
    app.Y_clicked = 10;
    app.mouseButton = app.LEFT;

    assertDoesNotThrow(() -> app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1980, 2000));
  }

  @Test
  void handleScenarioClick_outsideTheTrack_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.vm.sampleYearStart(0);
    app.currentDataSource = app.dataID_climateEngineering;
    int before = app.sampleYearStart;
    app.X_clicked = -1;
    app.Y_clicked = -1;
    app.mouseButton = app.LEFT;

    app.UI_caseBar.handleScenarioClick(0, 0, 200, 20, 1980, 2000);

    assertEquals(before, app.sampleYearStart);
  }

  // ================= handleImpactLayerIndexClicks =============================

  @Test
  void handleImpactLayerIndexClicks_clickingACell_setsImpactLayerIndex () {
    app.allActions = new java.util.HashMap<>();
    app.vm.impactLayerIndex(0);
    // Dead center of cell 4 (see impactCellBounds_cellFour_... above).
    app.X_clicked = 0;
    app.Y_clicked = 0;

    app.UI_caseBar.handleImpactLayerIndexClicks(0, 0, 300, 300);

    assertEquals(4, app.STUDY.impactLayerIndex);
  }

  @Test
  void handleImpactLayerIndexClicks_outsideEveryCell_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.vm.impactLayerIndex(0);
    int before = app.STUDY.impactLayerIndex;
    app.X_clicked = 10000;
    app.Y_clicked = 10000;

    app.UI_caseBar.handleImpactLayerIndexClicks(0, 0, 300, 300);

    assertEquals(before, app.STUDY.impactLayerIndex);
  }

  // ================= skyScenarioCellBounds ====================================
  // Sky scenario's 4 cells now share one 2-row x 5-col grid with Impact
  // Controls' 6 (impactControlsCellBounds below) rather than having their
  // own separate 1x4 row: n += 6 lands them at combined-grid positions
  // 6..9 - row 1 (the grid's second row, since row = n / 5), columns
  // 1..4 (col = n % 5) - directly after Impact Controls' own 6 cells
  // (0..5, row 0 cols 0..4 plus row 1 col 0 - impactControlsCellBounds's
  // own comment). y1/y2 (15/135 of a 300-tall box) reflect that second
  // row; x1/x2 are now evenly spread one column apart, unlike before this
  // commit.

  @Test
  void skyScenarioCellBounds_cellZero_isTheLeftmostColumn () {
    float[] b = app.UI_caseBar.skyScenarioCellBounds(0, 0, 0, 300, 300);
    assertEquals(7.5f, b[0], 0.01f);
    assertEquals(142.5f, b[1], 0.01f);
    assertEquals(15f, b[2], 0.01f);
    assertEquals(135f, b[3], 0.01f);
  }

  @Test
  void skyScenarioCellBounds_cellOne_isTheSecondColumn () {
    float[] b = app.UI_caseBar.skyScenarioCellBounds(1, 0, 0, 300, 300);
    assertEquals(157.5f, b[0], 0.01f);
    assertEquals(292.5f, b[1], 0.01f);
    assertEquals(15f, b[2], 0.01f);
    assertEquals(135f, b[3], 0.01f);
  }

  @Test
  void skyScenarioCellBounds_cellThree_isTheRightmostColumn () {
    float[] b = app.UI_caseBar.skyScenarioCellBounds(3, 0, 0, 300, 300);
    assertEquals(457.5f, b[0], 0.01f);
    assertEquals(592.5f, b[1], 0.01f);
    assertEquals(15f, b[2], 0.01f);
    assertEquals(135f, b[3], 0.01f);
  }

  // ================= handleSkyScenarioClicks ==================================

  @Test
  void handleSkyScenarioClicks_clickingACell_setsSkyScenarioSetting () {
    app.allActions = new java.util.HashMap<>();
    app.vm.skyScenarioSetting(0);
    // Dead center of cell 3 (see skyScenarioCellBounds_cellThree_... above):
    // cell n maps to skyScenarioSetting value n + 1, so this sets it to 4.
    app.X_clicked = 525;
    app.Y_clicked = 75;

    app.UI_caseBar.handleSkyScenarioClicks(0, 0, 300, 300);

    assertEquals(4, app.STUDY.skyScenarioSetting);
  }

  @Test
  void handleSkyScenarioClicks_outsideEveryCell_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.vm.skyScenarioSetting(0);
    int before = app.STUDY.skyScenarioSetting;
    app.X_clicked = 10000;
    app.Y_clicked = 10000;

    app.UI_caseBar.handleSkyScenarioClicks(0, 0, 300, 300);

    assertEquals(before, app.STUDY.skyScenarioSetting);
  }

  // ================= impactControlsCellBounds =================================
  // Same 2x5 grid math as skyScenarioCellBounds (n directly, no +6 offset
  // though - Impact Controls owns the grid's first 6 cells, 0..5: row 0
  // cols 0..4 plus row 1 col 0, with Sky Scenario's own 4 cells
  // continuing on right after at combined positions 6..9 -
  // skyScenarioCellBounds's own comment above). For n < 5 this lands in
  // row 0 (above the grid's own center, y in [-135, -15] below) exactly
  // like before this grid became 2x5 - only n == 5 (row 1, same y band
  // as every Sky Scenario cell) is new.

  @Test
  void impactControlsCellBounds_cellZero_isTheLeftmostColumn () {
    float[] b = app.UI_caseBar.impactControlsCellBounds(0, 0, 0, 300, 300);
    assertEquals(-142.5f, b[0], 0.01f);
    assertEquals(-7.5f, b[1], 0.01f);
    assertEquals(-135f, b[2], 0.01f);
    assertEquals(-15f, b[3], 0.01f);
  }

  @Test
  void impactControlsCellBounds_cellThree_isTheRightmostColumn () {
    float[] b = app.UI_caseBar.impactControlsCellBounds(3, 0, 0, 300, 300);
    assertEquals(307.5f, b[0], 0.01f);
    assertEquals(442.5f, b[1], 0.01f);
    assertEquals(-135f, b[2], 0.01f);
    assertEquals(-15f, b[3], 0.01f);
  }

  // ================= handleImpactControlsClicks ================================
  // build_allActions() (rather than registering one vm field) since
  // these are plain putAction entries in actions.pde, not ValueModifier-
  // backed spinner fields - matching WIN3DActionsTest's own setup for
  // exercising real action names through callAction. Cell order is now
  // Active(0), Previous day(1, "|<<"), Previous hour(2, "<"),
  // Next hour(3, ">"), Next day(4, ">>|"), Passive(5) - Active and
  // Passive stay at the row's two ends (0 and, now, 5 instead of 1), with
  // the day/hour steppers in between.

  @Test
  void handleImpactControlsClicks_clickingActive_setsImpactTypeIndexToActive () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.WIN3D.impactTypeIndex = app.Impact_PASSIVE;
    // Dead center of cell 0 (see impactControlsCellBounds_cellZero_... above).
    app.X_clicked = -75;
    app.Y_clicked = -75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(app.Impact_ACTIVE, app.WIN3D.impactTypeIndex);
  }

  @Test
  void handleImpactControlsClicks_clickingPassive_setsImpactTypeIndexToPassive () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.WIN3D.impactTypeIndex = app.Impact_ACTIVE;
    // Dead center of cell 5 (x: -142.5..-7.5, row 1 - same y band as
    // every Sky Scenario cell, y: 15..135): "Passive" moved here from
    // cell 1 to make room for the new hour-stepper cells 2/3.
    app.X_clicked = -75;
    app.Y_clicked = 75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(app.Impact_PASSIVE, app.WIN3D.impactTypeIndex);
  }

  @Test
  void handleImpactControlsClicks_clickingPrevious_rewindsImpactDisplayDay () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.STUDY.endDay = 5;
    app.impactDisplayDay = 2;
    // Dead center of cell 1 (x: 7.5..142.5, same y band as cell 0) -
    // "Previous Impact Day" ("|<<") moved here from cell 2, which is now
    // "Shade Previous Hour" instead.
    app.X_clicked = 75;
    app.Y_clicked = -75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(1, app.impactDisplayDay);
  }

  @Test
  void handleImpactControlsClicks_clickingNext_advancesImpactDisplayDay () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.STUDY.endDay = 5;
    app.impactDisplayDay = 2;
    // Dead center of cell 4 (x: 457.5..592.5, same y band as cell 0) -
    // "Next Impact Day" (">>|") moved here from cell 3, which is now
    // "Shade Next Hour" instead.
    app.X_clicked = 525;
    app.Y_clicked = -75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(3, app.impactDisplayDay);
  }

  @Test
  void handleImpactControlsClicks_clickingPreviousHour_rewindsSHADE_HOUR_ANGLE () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.STUDY.startHour = 0;
    app.STUDY.endHour = 23;
    app.SHADE_HOUR_ANGLE = 10;
    // Dead center of cell 2 (x: 157.5..292.5, same y band as cell 0) -
    // "Shade Previous Hour" ("<"), the same action Alt+Down and 'T'
    // already use (handleAltArrowKeys()'s own comment - RIGHT/UP and
    // LEFT/DOWN are swapped there, so it's Down that drives the hour).
    app.X_clicked = 225;
    app.Y_clicked = -75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(9, app.SHADE_HOUR_ANGLE);
  }

  @Test
  void handleImpactControlsClicks_clickingNextHour_advancesSHADE_HOUR_ANGLE () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    app.STUDY.startHour = 0;
    app.STUDY.endHour = 23;
    app.SHADE_HOUR_ANGLE = 10;
    // Dead center of cell 3 (see impactControlsCellBounds_cellThree_...
    // above) - "Shade Next Hour" (">"), the same action Alt+Up and
    // 't' already use (handleAltArrowKeys()'s own comment - RIGHT/UP and
    // LEFT/DOWN are swapped there, so it's Up that drives the hour).
    app.X_clicked = 375;
    app.Y_clicked = -75;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(11, app.SHADE_HOUR_ANGLE);
  }

  @Test
  void handleImpactControlsClicks_outsideEveryCell_doesNothing () {
    app.allActions = new java.util.HashMap<>();
    app.build_allActions();
    int before = app.impactDisplayDay;
    app.X_clicked = 10000;
    app.Y_clicked = 10000;

    app.UI_caseBar.handleImpactControlsClicks(0, 0, 300, 300);

    assertEquals(before, app.impactDisplayDay);
  }
}

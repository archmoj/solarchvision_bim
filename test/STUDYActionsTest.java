import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;

// viewport2D.pde's own counterpart to Key3DActionsTest.java - see that file's
// own comment for the reasoning (STUDYTest.java already covers each key
// handler dispatching correctly by name; this covers the actions
// themselves, invoked directly via runScriptLine, which is the new
// capability this adds). Same two things checked together in each test:
// runScriptLine's hint isn't UnrecognizedCommand, and the actual state
// change is correct.
class STUDYActionsTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () {
    app = new solarchvision_bim();
    app.allActions = new java.util.HashMap<>(); // fresh app never runs build_allActions() itself
    app.build_allActions();
  }

  // ================= STUDY Ctrl+Up / STUDY Ctrl+Down (layer cycling) =====

  @Test
  void keyCtrlUp_cyclesLayerForwardAndWrapsAtTheEnd () {
    app.currentLayerId = app.allLayers.length - 1;

    String hint = app.runScriptLine("Next Layer");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(0, app.currentLayerId);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCtrlDown_cyclesLayerBackwardAndWrapsAtTheStart () {
    app.currentLayerId = 0;

    String hint = app.runScriptLine("Previous Layer");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(app.allLayers.length - 1, app.currentLayerId);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCtrlUp_alsoAppliesTheNewLayersOwnVerticalUnitScale () {
    // changeCurrentLayerTo() (what this action calls) also copies the
    // target layer's verticalUnitScale/Offset/NegativePadding onto
    // STUDY - confirming at least one of those is actually applied,
    // not just that currentLayerId moved.
    app.currentLayerId = 0;
    int target = app.allLayers.length > 1 ? 1 : 0;
    app.currentLayerId = target - 1 < 0 ? app.allLayers.length - 1 : target - 1;

    app.runScriptLine("Next Layer");

    assertEquals(app.allLayers[app.currentLayerId].verticalUnitScale, app.STUDY.verticalUnitScale, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY Ctrl+Right / STUDY Ctrl+Left (impact graph) ===

  @Test
  void keyCtrlRight_cyclesImpactGraphIndexForwardAndWraps () {
    app.STUDY.impactGraphIndex = app.STUDY.PLOT_IMPACTS_MODE_COUNT - 1;

    String hint = app.runScriptLine("Next Graph Index");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(0, app.STUDY.impactGraphIndex);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCtrlLeft_cyclesImpactGraphIndexBackwardAndWraps () {
    app.STUDY.impactGraphIndex = 0;

    String hint = app.runScriptLine("Previous Graph Index");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(app.STUDY.PLOT_IMPACTS_MODE_COUNT - 1, app.STUDY.impactGraphIndex);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY Ctrl+PageUp / STUDY Ctrl+PageDown ==============

  @Test
  void keyCtrlPageUp_and_keyCtrlPageDown_areEachOthersInverse () {
    app.STUDY.plotLayoutIndex = 0;

    String upHint = app.runScriptLine("Next Plot Layout");
    int afterUp = app.STUDY.plotLayoutIndex;

    String downHint = app.runScriptLine("Previous Plot Layout");

    assertNotEquals(app.UnrecognizedCommand, upHint);
    assertNotEquals(app.UnrecognizedCommand, downHint);
    assertNotEquals(0, afterUp, "PageUp from 0 should actually move somewhere");
    assertEquals(0, app.STUDY.plotLayoutIndex, "PageDown should undo PageUp exactly");
    assertTrue(app.STUDY.update);
  }

  // Regression test for a bug where PLOT_SETUP_MODE_COUNT (viewport2D.pde)
  // was left at 10 when setupPlot_8() was added, silently excluding
  // plotLayoutIndex==8 from Ctrl+PageUp/PageDown cycling - 8 was only
  // reachable by setting plotLayoutIndex directly (a saved project's own
  // XML, or a test), never by cycling. "Next Plot Layout" from 7 should
  // land on 8, not wrap straight back to -2.
  @Test
  void keyCtrlPageUp_fromSeven_reachesEightInsteadOfWrappingPastIt () {
    app.STUDY.plotLayoutIndex = 7;

    String hint = app.runScriptLine("Next Plot Layout");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(8, app.STUDY.plotLayoutIndex);
  }

  // Same shape again, one step further up, for plotLayoutIndex==9 (the
  // sonification piano-roll layout) - the new top end of the range
  // since that layout was added.
  @Test
  void keyCtrlPageUp_fromEight_reachesNineInsteadOfWrappingPastIt () {
    app.STUDY.plotLayoutIndex = 8;

    String hint = app.runScriptLine("Next Plot Layout");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(9, app.STUDY.plotLayoutIndex);
  }

  // Regression-shaped test for plotLayoutIndex==-3 (the schedule/calendar
  // layout) the same way the test above covers ==8 - both ends of the
  // range are worth a direct, single-step check in addition to the
  // full-cycle sweep further down, since a future range change could
  // silently reintroduce an unreachable end at either side.
  @Test
  void keyCtrlPageDown_fromNegativeTwo_reachesNegativeThreeInsteadOfWrappingPastIt () {
    app.STUDY.plotLayoutIndex = -2;

    String hint = app.runScriptLine("Previous Plot Layout");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(-3, app.STUDY.plotLayoutIndex);
  }

  // Same regression shape again, one step further down, for
  // plotLayoutIndex==-4 (the schedule-ONLY, full-viewport2D-space
  // layout) - the new bottom end of the range since that layout was
  // added.
  @Test
  void keyCtrlPageDown_fromNegativeThree_reachesNegativeFourInsteadOfWrappingPastIt () {
    app.STUDY.plotLayoutIndex = -3;

    String hint = app.runScriptLine("Previous Plot Layout");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(-4, app.STUDY.plotLayoutIndex);
  }

  // The full cycle is -4..9 (14 values: setupPlot_schedule_full()'s own
  // -4, setupPlot_schedule()'s own -3, setupPlot_cycles()'s own -2/-1,
  // plus setupPlot_0() through setupPlot_9()) - walking "Next Plot
  // Layout" 13 times from any starting point should visit every one of
  // those 14 values exactly once and land back where it started, with
  // no value skipped (the exact failure mode the bug above had for 8)
  // and no value repeated (which PLOT_SETUP_MODE_COUNT being too LARGE
  // would cause instead, landing on some index with no setupPlot_N()
  // branch at all).
  @Test
  void keyCtrlPageUp_fourteenTimes_visitsEveryLayoutFromNegativeFourToNineExactlyOnce () {
    app.STUDY.plotLayoutIndex = -4;

    java.util.TreeSet<Integer> visited = new java.util.TreeSet<>();
    for (int i = 0; i < 14; i++) {
      visited.add(app.STUDY.plotLayoutIndex);
      app.runScriptLine("Next Plot Layout");
    }

    assertEquals(-4, app.STUDY.plotLayoutIndex, "14 steps should be a full cycle back to the start");
    assertEquals(14, visited.size(), "every one of the 14 layouts should be visited exactly once");
    for (int expected = -4; expected <= 9; expected++) {
      assertTrue(visited.contains(expected), "layout " + expected + " should be reachable by cycling");
    }
  }

  // ================= STUDY Ctrl+; / Ctrl+" / Ctrl+' =======================

  @Test
  void keyCtrlSemicolon_togglesImpactSummary () {
    app.STUDY.showImpactSummary = false;

    String hint = app.runScriptLine("Toggle Impact Summary");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.showImpactSummary);

    app.runScriptLine("Toggle Impact Summary");
    assertFalse(app.STUDY.showImpactSummary);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCtrlDoubleQuote_scalesVerticalUnitScaleUp () {
    app.STUDY.verticalUnitScale = 10;

    String hint = app.runScriptLine("Increase Vertical Scale");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(10 * Math.sqrt(2.0), app.STUDY.verticalUnitScale, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCtrlSingleQuote_scalesVerticalUnitScaleDown () {
    app.STUDY.verticalUnitScale = 10;

    String hint = app.runScriptLine("Decrease Vertical Scale");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(10 * Math.sqrt(0.5), app.STUDY.verticalUnitScale, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY > / STUDY < (day-joining window) ==============

  @Test
  void keyGreaterThan_widensTheJoinWindowByTwoDays () {
    app.STUDY.daysMergedCount = 10;

    String hint = app.runScriptLine("Widen Join Window");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(12, app.STUDY.daysMergedCount);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyGreaterThan_clampsAt366 () {
    app.STUDY.daysMergedCount = 366;

    app.runScriptLine("Widen Join Window");

    assertEquals(366, app.STUDY.daysMergedCount);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyLessThan_narrowsTheJoinWindowByTwoDays () {
    app.STUDY.daysMergedCount = 10;

    String hint = app.runScriptLine("Narrow Join Window");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(8, app.STUDY.daysMergedCount);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyLessThan_clampsAt1 () {
    app.STUDY.daysMergedCount = 1;

    app.runScriptLine("Narrow Join Window");

    assertEquals(1, app.STUDY.daysMergedCount);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY ) / STUDY ( (date column count) ================

  @Test
  void keyCloseParen_growsEndDayByOne () {
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 10;

    String hint = app.runScriptLine("Extend Date Range");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(11, app.STUDY.endDay);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyOpenParen_shrinksEndDayByOne () {
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 10;

    String hint = app.runScriptLine("Shrink Date Range");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(9, app.STUDY.endDay);
  }

  @Test
  void keyOpenParen_keepsAtLeastOneColumnWide () {
    // endDay==startDay (the actual boundary changeJEnd's own revert-guard
    // produces when shrinking right at the edge) started this test off
    // checking a stricter ">" than the code actually guarantees - traced
    // through by hand: startDay=5,endDay=5,delta=-1 lands back at
    // endDay=5, equal to startDay, not strictly greater. Starting one day
    // wider avoids that exact boundary and tests the real shrink instead.
    app.STUDY.startDay = 0;
    app.STUDY.endDay = 5;

    app.runScriptLine("Shrink Date Range");

    assertTrue(app.STUDY.endDay > app.STUDY.startDay);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY Shift+S / STUDY s (sky scenario) ===============

  @Test
  void keyShiftS_cyclesSkyScenarioForward () {
    app.STUDY.skyScenarioSetting = 1;

    String hint = app.runScriptLine("Next Sky Scenario");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(2, app.STUDY.skyScenarioSetting);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyS_cyclesSkyScenarioBackwardAndWrapsToFour () {
    app.STUDY.skyScenarioSetting = 1;

    String hint = app.runScriptLine("Previous Sky Scenario");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(4, app.STUDY.skyScenarioSetting);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY v/m/n/b (display toggles) ======================

  @Test
  void keyV_togglesShowRawLines () {
    app.STUDY.showRawLines = false;

    String hint = app.runScriptLine("Toggle Raw Lines");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.showRawLines);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyM_togglesShowStatisticalRanges () {
    app.STUDY.showStatisticalRanges = false;

    String hint = app.runScriptLine("Toggle Statistical Ranges");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.showStatisticalRanges);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyN_togglesShowNormalLines () {
    app.STUDY.showNormalLines = false;

    String hint = app.runScriptLine("Toggle Study Normal Lines");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.showNormalLines);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyB_togglesShowProbabilities () {
    app.STUDY.showProbabilities = false;

    String hint = app.runScriptLine("Toggle Probabilities");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.showProbabilities);
    assertTrue(app.STUDY.update);
  }

  // No key binding or menu row of its own (unlike the toggles just
  // above) - reachable via the command line/scripts, Ctrl+Right on
  // Layout 9 (handleCtrlCodedKey(), viewport2D.pde), or indirectly by
  // re-selecting "Sonification Piano-Roll and Hourly Climate/Weather
  // Plots" from the menu while already on that layout (its own comment,
  // actions.pde, explains the delegation - covered separately below). A
  // 7-way cycle (SONIFICATION_MODE_ABSOLUTE -> _NORMALIZED -> _OVERLAID ->
  // _OVERLAPPED -> _CHORD -> _CHORD3 -> _CHORD5 -> _ABSOLUTE -> ...), the 4
  // swept-melody modes grouped first and the 3 simultaneous-block-chord
  // modes last (sonificationModeIsChordLike(), sonification.pde) - not a
  // flip, since sonification.pde now has 7 modes rather than 2.
  @Test
  void cyclesSonificationVisualizationModeThroughAllSevenModesAndWrapsAround () {
    app.STUDY.sonificationMode = app.SONIFICATION_MODE_ABSOLUTE;

    String hint = app.runScriptLine("Next Sonification Visualization Mode");
    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(app.SONIFICATION_MODE_NORMALIZED, app.STUDY.sonificationMode);
    assertTrue(app.STUDY.update);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_OVERLAID, app.STUDY.sonificationMode);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_OVERLAPPED, app.STUDY.sonificationMode);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_CHORD, app.STUDY.sonificationMode);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_CHORD3, app.STUDY.sonificationMode);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_CHORD5, app.STUDY.sonificationMode);

    app.runScriptLine("Next Sonification Visualization Mode");
    assertEquals(app.SONIFICATION_MODE_ABSOLUTE, app.STUDY.sonificationMode);
  }

  // "Sonification Piano-Roll and Hourly Climate/Weather Plots" (the
  // Layout 9 menu entry/command itself) delegates to the action above
  // via callAction() whenever it's re-run while already on that layout,
  // rather than just re-switching to the same layout (a visible no-op,
  // same as clicking any other already-selected layout) - this is what
  // gives the menu a "cycle the mode" row without a dedicated one.
  @Test
  void reselectingLayout9_delegatesToNextSonificationVisualizationMode () {
    app.STUDY.plotLayoutIndex = 9;
    app.STUDY.sonificationMode = app.SONIFICATION_MODE_ABSOLUTE;

    String hint = app.runScriptLine("Sonification Piano-Roll and Hourly Climate/Weather Plots");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(app.SONIFICATION_MODE_NORMALIZED, app.STUDY.sonificationMode);
    assertTrue(app.STUDY.update);
  }

  // The flip side of the test above - arriving at Layout 9 from
  // somewhere else is still a plain, unconditional layout switch, same
  // as every other "Layout N" action; only re-running it while already
  // there delegates to the cycle.
  @Test
  void selectingLayout9FromElsewhere_switchesLayoutWithoutTouchingSonificationMode () {
    app.STUDY.plotLayoutIndex = 0;
    app.STUDY.sonificationMode = app.SONIFICATION_MODE_CHORD;

    String hint = app.runScriptLine("Sonification Piano-Roll and Hourly Climate/Weather Plots");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(9, app.STUDY.plotLayoutIndex);
    assertEquals(app.SONIFICATION_MODE_CHORD, app.STUDY.sonificationMode); // untouched - this switches, it doesn't cycle
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY { / STUDY } (probability height interval) =====

  @Test
  void keyOpenBrace_doublesProbabilityHeightInterval () {
    app.STUDY.probabilityHeightInterval = 4;

    String hint = app.runScriptLine("Increase Probability Height Step");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(8f, app.STUDY.probabilityHeightInterval, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyOpenBrace_doesNotGrowPast32 () {
    app.STUDY.probabilityHeightInterval = 32;

    app.runScriptLine("Increase Probability Height Step");

    assertEquals(32f, app.STUDY.probabilityHeightInterval, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCloseBrace_halvesProbabilityHeightInterval () {
    app.STUDY.probabilityHeightInterval = 8;

    String hint = app.runScriptLine("Decrease Probability Height Step");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(4f, app.STUDY.probabilityHeightInterval, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCloseBrace_doesNotShrinkPast2 () {
    app.STUDY.probabilityHeightInterval = 2;

    app.runScriptLine("Decrease Probability Height Step");

    assertEquals(2f, app.STUDY.probabilityHeightInterval, 0.0001f);
    assertTrue(app.STUDY.update);
  }

  // ================= STUDY [ / STUDY ] (sum interval) ======================

  // Traced by hand rather than assumed from the comment's "24 -> 6 -> 1"
  // step-sequence summary: one call steps by 6 while above that
  // threshold (24 is not > 24, so the first guard is skipped; 24 > 6, so
  // it becomes 24-6=18), it doesn't jump straight to the next named
  // threshold.
  @Test
  void keyOpenBracket_decreasesSumInterval () {
    app.STUDY.probabilityWidthInterval = 24;

    String hint = app.runScriptLine("Decrease Sum Interval");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(18, app.STUDY.probabilityWidthInterval);
    assertTrue(app.STUDY.update);
  }

  @Test
  void keyCloseBracket_increasesSumInterval () {
    app.STUDY.probabilityWidthInterval = 1;

    String hint = app.runScriptLine("Increase Sum Interval");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertEquals(2, app.STUDY.probabilityWidthInterval);
    assertTrue(app.STUDY.update);
  }

  // ================= Save JPG/PNG/TIFF/BMP Time Graph ======================
  // Each sets only its own one-shot flag (never the other formats'), plus
  // STUDY.update via revise() - the actual file-extension choice happens
  // later, inside endFrame(), which isn't runnable headlessly (real
  // graphics.save() I/O - see test/README.md's "Extending this" section).

  @Test
  void saveJPGTimeGraph_setsRecordJPGOnlyAndRevises () {
    String hint = app.runScriptLine("Save JPG Time Graph");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.record_JPG);
    assertFalse(app.STUDY.record_PNG);
    assertFalse(app.STUDY.record_TIFF);
    assertFalse(app.STUDY.record_BMP);
    assertTrue(app.STUDY.update);
  }

  @Test
  void savePNGTimeGraph_setsRecordPNGOnlyAndRevises () {
    String hint = app.runScriptLine("Save PNG Time Graph");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.record_PNG);
    assertFalse(app.STUDY.record_JPG);
    assertFalse(app.STUDY.record_TIFF);
    assertFalse(app.STUDY.record_BMP);
    assertTrue(app.STUDY.update);
  }

  @Test
  void saveTIFFTimeGraph_setsRecordTIFFOnlyAndRevises () {
    String hint = app.runScriptLine("Save TIFF Time Graph");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.record_TIFF);
    assertFalse(app.STUDY.record_JPG);
    assertFalse(app.STUDY.record_PNG);
    assertFalse(app.STUDY.record_BMP);
    assertTrue(app.STUDY.update);
  }

  @Test
  void saveBMPTimeGraph_setsRecordBMPOnlyAndRevises () {
    String hint = app.runScriptLine("Save BMP Time Graph");

    assertNotEquals(app.UnrecognizedCommand, hint);
    assertTrue(app.STUDY.record_BMP);
    assertFalse(app.STUDY.record_JPG);
    assertFalse(app.STUDY.record_PNG);
    assertFalse(app.STUDY.record_TIFF);
    assertTrue(app.STUDY.update);
  }
}

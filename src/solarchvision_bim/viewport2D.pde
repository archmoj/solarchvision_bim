class STUDY {

  final static String CLASS_STAMP = "viewport2D";

  int statisticalRangesColorScaleIndex = -1;
  int statisticalRangesColorScaleDirection = -1;
  float statisticalRangesColorScaleFactor = 2;

  int probabilitiesColorScaleIndex = -1;
  int probabilitiesColorScaleDirection = 1;
  float probabilitiesColorScaleFactor = 0.5;

  int activeColorScaleIndex = 19; //15; //14;
  int activeColorScaleDirection = 1;
  float activeColorScaleFactor = 0.5; // 0.5*10/0.5 = 10 kWh/m2 at the palette's max swatch (was 0.625, giving 8 kWh/m2)

  int passiveColorScaleIndex = 1;
  int passiveColorScaleDirection = 1;
  float passiveColorScaleFactor = 0.125; // 2.0*(10-5)/0.125 = 80 %kW°C/m2 at the palette's max swatch (was 0.16, giving 62.5)


  int cX = 0;
  int cY = pixel_A + pixel_B + pixel_H;
  int dX = 2 * pixel_W;
  int dY = 1 * pixel_H;
  float view_R = float(dY) / float(dX);
  float view_S;

  // User-driven zoom/pan on top of this panel's own fixed view_S/
  // positionX/positionY layout math - mouseWheel.pde's own handleStudyWheel()
  // (wheel = zoom, same pow(2.0, wheelValue) exponential step WIN3D.zoom
  // already uses) and mouseDragged.pde's own handleStudyDrag() (drag =
  // pan, in this.graphics' own device-pixel space) are the only two
  // writers. Applied in renderFrame() below as one extra scale()/
  // translate() wrapped around the existing layout transform, inside its
  // own pushMatrix()/popMatrix() pair so it can never leak into whatever
  // (if anything) draws after setupPlot() once this panel's own fixed
  // layout math has done its own translate-there-and-back. Deliberately
  // NOT reset by anything else in this file (not even a full data
  // refresh) - a person who zoomed/panned to look closely at one part of
  // the graph almost certainly wants that framing to survive whatever
  // triggered the redraw, the same reasoning WORLD.zoom/panOffsetLon/
  // panOffsetLat already apply to its own map.
  float userZoom = 1;
  float userPanX = 0;
  float userPanY = 0;

  // Ctrl+Shift+Arrow's own per-keypress nudge amount (actions.pde's own
  // "Pan Study Up/Down/Left/Right", keyPressed() further below) - same
  // device-pixel units handleStudyDrag() itself already resolves a
  // mouse-drag delta into before calling panStudyView(), so one keypress
  // reads as roughly one small mouse nudge, not a huge jump.
  float panKeyStep = 25;

  // --- Skin Potential hover support (studyImpactHover.pde) -----------------
  // Appended to by plotImpact_urban() itself, each time it actually
  // redraws - one entry per thumbnail actually drawn, holding its center
  // in this.graphics' own device-pixel space (before the cX/cY/ImageScale
  // compositing transform that lands it on the real screen) and a self-
  // contained snapshot of the raw data that produced it. A list rather
  // than an array indexed by dayIndex, and a per-entry data snapshot
  // rather than a pointer back into allSolarImpacts' own fields, both for
  // the same reason: viewLayout==2's setupPlot_0() can call this function
  // up to three times in one render pass (one per 25th/50th/75th-
  // percentile row, each its own calculate_Impact_CurrentPreBaked() call)
  // - same dayIndex, different screen row, different underlying data each
  // time, since each call's calculate_Impact_CurrentPreBaked() overwrites
  // allSolarImpacts' own Matrix_ARGB/total_Matrix_ARGB in place. Reading
  // each day's actual screen position via screenX/screenY, rather than
  // re-deriving it from centralGraphScale/sx_Plot/the active setupPlot_N
  // layout by hand, sidesteps needing to keep a hand-written formula in
  // sync with however many different layouts position this graph
  // differently. Reset once per render pass, in renderFrame() below - not
  // once per plotImpact_urban() call, which is exactly what would lose
  // the earlier rows again.
  ArrayList<UrbanThumbnailHoverInfo> urbanThumbnailHoverInfo;
  float urbanThumbnail_sizeX = 0;
  float urbanThumbnail_sizeY = 0;

  // Same idea as urbanThumbnailHoverInfo above, for Pose Potential's own
  // sky-dome diagrams instead of Skin Potential's thumbnails - see
  // GlobalPoseHoverInfo's own comment (studyPoseHover.pde) for why this
  // needs its own list too: setupPlot_4()'s viewLayout==2 branch calls
  // plotImpact_global() twice in one render pass (two of the three
  // percentile group members), the same kind of multi-call situation
  // that motivated urbanThumbnailHoverInfo in the first place.
  ArrayList<GlobalPoseHoverInfo> globalPoseHoverInfo;

  // Every day index's own on-screen rectangle, from every panel drawn
  // this render pass (drawDailyGrid()'s own dayCellBounds()-based ones
  // for the plotImpact_wind/urban/global/sunpath/cycles family, and
  // plotHourly()'s own plain day-column ones) - recorded via
  // recordDayHighlightCandidate(), both above. Not drawn here: see
  // drawViewport2DLayers.pde's own header comment for why impactDisplayDay's
  // highlight has to be a live, every-frame overlay instead of something
  // baked into this.graphics directly. Reset once per render pass, in
  // renderFrame() below - same reasoning as urbanThumbnailHoverInfo's own
  // comment above.
  ArrayList<StudyDayHighlightCandidate> dayHighlightCandidates;

  // Same idea again, for "Hourly Sun" (plotImpact_sunpath() internally -
  // see studySunpathHover.pde's own comment on the UI-label/internal-name
  // mismatch) - a growing list of individual points rather than a grid,
  // since this graph draws one independent ellipse per actual (day, hour)
  // sample at the sun's own continuous altitude/azimuth position, not a
  // regular grid of buckets the way Pose Potential's dome is.
  ArrayList<SunpathHoverPoint> sunpathHoverPoints;

  // Same idea again, for "Sun Path" (plotImpact_cycles() internally - see
  // hoverOnStudySunpath.pde's own comment on the UI-label/internal-name
  // mismatch, and hoverOnStudyCycles.pde's own comment for why this one's
  // different again: a continuous, vertex-interpolated mesh rather than
  // either Hourly Sun's independent points or Pose Potential's discrete
  // grid buckets). Populated by sun3D.pde's drawCycles() itself, not by a
  // STUDY method - that's where the mesh's vertices actually get drawn,
  // for STUDY only (WIN3D/OBJ3D/WORLD don't touch this list, by design).
  ArrayList<CyclesHoverPoint> cyclesHoverPoints;

  // Same idea again, for drawNormals() - the 9-statistic-line overlay
  // shared by every plotHourly() graph (temperature, humidity, wind
  // speed, radiation, etc. - whichever currentLayerId is active). Several
  // of these can be stacked at different screen heights within one
  // render pass (setupPlot_3() alone shows two), so unlike a single
  // shared "which layer/unit is active" lookup at hover time, each column
  // snapshots its own layer name/unit/offset - the same multi-call
  // caution every other hover feature this session needed.
  ArrayList<NormalsHoverColumn> normalsHoverColumns;

  // Same idea again, for drawProbs() - the probability histogram overlay.
  // Unlike NormalsHoverColumn (a crosshair-style hover over thin lines,
  // needing a hit radius since a line has no area), each probability box
  // is itself a drawn rectangle with real screen-space area, so hover here
  // is a plain point-in-rect test against that same rectangle - see
  // hoverOnStudyProbs.pde.
  ArrayList<ProbsHoverBox> probsHoverBoxes;

  // Same idea again, for plotGantt()'s own Activity bars - a filled
  // rectangle per Activity with a live schedule bar, so hover here is
  // the same plain point-in-rect test probsHoverBoxes just above uses,
  // against this board's own bars instead - see hoverOnStudyGantt.pde.
  ArrayList<GanttActivityHoverBox> ganttHoverBoxes;

  // Palette legend hover - see studyPaletteHover.pde's own comment on
  // which graphs' legends this covers and why. Unlike the other hover
  // features, there's no per-call data snapshot needed here: each
  // swatch's own value is a direct function of its index and
  // PAL_multiplier, already computed fresh by each legend's own existing
  // text-label formula, not read back from any shared/overwritable state.
  ArrayList<PaletteSwatchHoverInfo> paletteSwatchHoverInfo;

  // Records one legend swatch for hover, in this.graphics' own device-
  // pixel space - called from each of urban/global/sunpath/cycles' own
  // legend-drawing loops, right alongside their existing rect() call,
  // with whatever label string that same loop already computed for its
  // own on-swatch text. col is the swatch's own RGBA (the exact same
  // array already used to fill() and stroke() it), carried through so
  // the hover box can use the same color rather than a generic one.
  void recordPaletteSwatchHover (float localX, float localY, float localW, float localH, String label, float[] col) {
    PaletteSwatchHoverInfo info = new PaletteSwatchHoverInfo();
    info.screenX1 = this.graphics.screenX(localX, localY);
    info.screenY1 = this.graphics.screenY(localX, localY);
    info.screenX2 = this.graphics.screenX(localX + localW, localY + localH);
    info.screenY2 = this.graphics.screenY(localX + localW, localY + localH);
    info.label = label;
    info.col = col;
    this.paletteSwatchHoverInfo.add(info);
  }

  // Incremented once per real redraw, in endFrame() below - lets
  // studyImpactHover.pde tell "STUDY just redrew this frame" from "it
  // didn't," which the global drawnFrame counter (also bumped by WIN3D's
  // and WORLD's own renders) can't do on its own.
  int renderGeneration = 0;

  boolean update = true;
  boolean include = true;

  boolean record_JPG = false;
  boolean record_PNG = false;
  boolean record_TIFF = false;
  boolean record_BMP = false;
  boolean record_PDF = false;
  boolean record_AUTO = false;


  int startHour = 0;
  int endHour = 23;

  int startDay = 0; // constant
  int endDay = 12; //8; //6; //2; //16; // Variable

  float dayIncrement = 30.5; //1; //45; //61;
  int daysMergedCount = 30; //1; //dayIncrement; // it should be set up to 1 in order to plot only one day

  boolean PrintTtitle = true;

  float strokeScale = 0.5;
  float horizontalUnitScale = 18.0 / float(endDay - startDay);

  float verticalUnitScale;
  float verticalUnitOffset;
  float verticalNegativePadding;

  int skyScenarioSetting = 1; // 1: all scenarios, 2: Total Cloud Cover < 0.33, 3: middle range, 4: Total Cloud Cover > 0.66
  int temporalFilterSetting = filter_DAILY;

  boolean rawLinesExporter = false;
  boolean normalLinesExporter = false;
  boolean probabilitiesExporter = false;

  float positionX = 0;
  float positionY = 0;

  float opacityPercentage = 50.0;

  float centralGraphScale = 1.0;
  float centralGraphOffsetX = 0.0;

  boolean showImpactSummary = true;

  int impactLayerIndex = 1; // 1 = Well-tempered

  int impactGraphIndex = impactGraphIndex_GLOBAL_PASSIVE;

  boolean updateImpactGraph = true;

  boolean showRawLines = false;
  boolean showStatisticalRanges = true;
  boolean showNormalLines = true;
  boolean showProbabilities = false;

  // Which mode Layout 9's own piano-roll panel (plotMusicSheet(),
  // below) draws - one of sonification.pde's own SONIFICATION_MODE_
  // ABSOLUTE (the default, every stat on one shared C0-C8 scale),
  // _NORMALIZED (5 fixed octave lanes, each stat rescaled against its
  // own interval's min/max), _CHORD (just the 3 middle lanes, sounded
  // together as one simultaneous chord instead of swept), _OVERLAID
  // (Absolute's and Normalized's own 8-step melodies, both at once), or
  // _OVERLAPPED (that same both-at-once idea, swept across just the 3
  // middle lanes' own shorter 4-step shape instead) - mirrored here as
  // a persistent STUDY field the same way every other panel-visibility
  // toggle above already is, so "Next Sonification Visualization Mode"
  // (actions.pde) can cycle it and a script/user can inspect any mode
  // without needing a UI control of its own beyond that one action.
  int sonificationMode = SONIFICATION_MODE_ABSOLUTE;

  // Which of sonification.pde's own two melody shapes (SONIFICATION_
  // MELODY_SHAPE_MIRROR, the default/original up-and-back-down sweep, or
  // SONIFICATION_MELODY_SHAPE_ASCENT, the alternate up-dip-up-again
  // sweep) plotMusicSheet() below draws for whichever of Absolute/
  // Normalized/Overlaid sonificationMode above currently selects - an
  // independent field from sonificationMode itself, same "persistent
  // STUDY field a script/user can inspect or cycle without a UI control
  // of its own" pattern that field's own comment explains, here cycled
  // by "Next/Previous Sonification Melody Shape" (actions.pde) instead.
  // Has no visible effect at all for any mode sonificationModeUsesMelodyShape()
  // (sonification.pde) says false for - Overlapped sweeps its own,
  // different, fixed shape, and every Chord-like mode isn't swept at
  // all.
  int sonificationMelodyShape = SONIFICATION_MELODY_SHAPE_MIRROR;

  // How many hours apart the sonification/piano-roll column loop steps
  // (plotMusicSheet() below, exportSonificationMidi()/
  // exportSonificationMusicXML()) - 1 sonifies every hour (0, 1, 2, ...,
  // 23, the original/default-feeling behavior), 4 (the default here)
  // every fourth (0, 4, 8, ..., 20), etc. Deliberately restricted to 1-4
  // (the Spinner's own s1/s2 bounds, valueModifier.pde) rather than a
  // wider range: every value in that range divides 24 evenly, so the
  // loop below (`for (int i = 0; i < 24; i += this.
  // sonificationHourInterval)`) always lands back on hour 0 for the
  // next day with no leftover remainder hour, and - just as
  // importantly - skipped hours are skipped by the loop itself, never
  // visited at all, so they don't reserve any silent gap the way a
  // missing/undefined normals reading already does (exportSonificationMidi.
  // pde's own columnIndex, exportSonificationMusicXML.pde's own
  // measureNumber): a kept hour's own column always sits right next to
  // the previous kept hour's column, packed tight, not spaced out across
  // the hours in between. A UI/script change here is live, not
  // persisted with the project (same as sonificationMode above) - it's
  // a how-you're-currently-listening setting, not scene data.
  int sonificationHourInterval = 4;

  int probabilityWidthInterval = 2;
  float probabilityHeightInterval = 8;

  color color_data_raws = color(0, 0, 0);

  int plotLayoutIndex = 0;

  float ImageScale = 1.0;

  int impactTypeIndex = 1;

  PGraphics graphics;

  boolean isInHourlyRange (float i) {
    boolean result = true;
    if (this.startHour <= this.endHour) {
      result = false;
      if ((this.startHour <= i) && (i <= (this.endHour + 24) % 24)) result = true;
    } else {
      result = true;
      if ((this.startHour > i) && (i > (this.endHour + 24) % 24)) result = false;
    }
    return result;
  }

  // How many of the 24 integer hours in a day satisfy the user's own
  // selected hour range (startHour/endHour, via isInHourlyRange()) -
  // shared by effectiveDayTime() below (which scales the underlying
  // energy data for a restricted range) and paletteColorScaleMultiplier()
  // (which scales a palette's own displayed maximum the same way).
  int selectedRangeHours () {
    int count = 0;
    for (int h = 0; h < 24; h++) {
      if (this.isInHourlyRange(h)) count++;
    }
    return count;
  }

  // The day's own energy-extrapolation duration: funcs.DayTime() (the
  // astronomical daylight duration, from sunrise to sunset) clamped to
  // the duration of the user's own selected hour range (startHour/
  // endHour, via isInHourlyRange()) whenever that range is narrower than
  // the full day.
  //
  // solarImpacts.pde, calculateGlobalSolarArray.pde and calculate
  // VertexSolarArray.pde all extrapolate a sum of hourly samples into a
  // total energy value the same way: average-per-sample (valuesSUM /
  // valuesNUM) times this duration. That's a sound "average times
  // duration equals total" approach when the sampled hours span a fair
  // cross-section of the day - but valuesNUM only counts hours actually
  // satisfying isInHourlyRange(), so once the user narrows that range
  // (down to a single hour, say), the "average" stops being a day-
  // representative average and becomes just that hour's own value -
  // often close to the day's peak, not its mean. Multiplying a near-peak
  // value by the full day's daylight duration as if it still represented
  // a fair average is exactly the over-extrapolation this clamps.
  //
  // For the default, unrestricted range (every one of the 24 integer
  // hours satisfies isInHourlyRange()), selectedRangeHours() is 24, so
  // this returns the plain astronomical DayTime() unchanged - the same
  // value all three pipelines already used before this existed, and the
  // same one their own existing consistency tests were built against.
  float effectiveDayTime (float Latitude, float DateAngle) {
    float astronomicalDayTime = funcs.DayTime(Latitude, DateAngle);
    return min(astronomicalDayTime, this.selectedRangeHours());
  }

  // Nominal "full day" reference the existing, calibrated palette scales
  // (allFaces.activeColorScaleFactor/passiveColorScaleFactor and their
  // STUDY-owned counterparts) were tuned against. A fixed constant
  // rather than a specific date's own astronomical DayTime(), because a
  // palette is drawn once per graph, not once per day the way the
  // underlying energy data is - some of the legend-drawing sites have no
  // particular date in scope at the point where they draw their own
  // legend, and a palette that shifted with whatever day happened to be
  // processed last would be a confusing, unstable reference for reading
  // colors against. 12 hours - daylight duration at the equinox,
  // independent of latitude and season - keeps this simple and
  // predictable at the cost of being only an approximation of the true
  // astronomical day length for whatever season/latitude is actually
  // being studied.
  final float paletteNominalDayHours = 12.0;

  // Scales a palette's own colorScale multiplier so its displayed
  // maximum shrinks proportionally when the user restricts analysis to a
  // shorter-than-nominal hour range - the counterpart to
  // effectiveDayTime() (which applies the same proportional correction
  // to the underlying energy data), applied here to a legend's own scale
  // instead, so reading a 1-hour (or 3-hour) analysis against its legend
  // means reading it against a legend sized for that period, not a full
  // day's worth of accumulated energy. Only relevant to palettes whose
  // underlying values are themselves extrapolated via effectiveDayTime()
  // - Skin Potential (plotImpact_urban(), via allFaces.*ColorScaleFactor)
  // and Pose Potential (plotImpact_global(), via this.*ColorScaleFactor).
  // Hourly Sun, Sun Path, drawProbs, drawSorted and plotImpact_wind all
  // show raw single-hour samples, frequencies/percentiles, or a direct
  // weather reading rather than a day-extrapolated energy total, so none
  // of their own palettes change with the selected hour range at all.
  //
  // For the default, unrestricted range, selectedRangeHours() is 24 (at
  // least paletteNominalDayHours), so this returns originalMultiplier
  // unchanged.
  float paletteColorScaleMultiplier (float originalMultiplier) {
    float effectiveHours = min(this.paletteNominalDayHours, this.selectedRangeHours());
    return originalMultiplier * (this.paletteNominalDayHours / effectiveHours);
  }

  // Maps (j, j_ADD) - a plotted day column and its within-join-window
  // offset - to the actual day-of-year index (0-364) those two values
  // represent, wrapping around the year boundary either direction.
  // Pulled out of plotHourly()/plotImpact_wind()/plotImpact_global()/
  // plotImpact_sunpath(), which each computed this identical 8-line
  // expression inline (character-for-character identical across all 5
  // call sites, confirmed before extracting) - some as a fresh `int
  // now_j = ...` declaration, others as a reassignment of an existing
  // now_j; both call sites now just do `now_j = computeWrappedDayIndex(j,
  // j_ADD);` instead. Note the `now_j >= 366` branch is unreachable in
  // practice (Java's % already bounds the preceding expression to
  // (-365, 365)) - preserved as-is rather than removed, since this is a
  // refactor, not a behavior change.
  int computeWrappedDayIndex (int j, int j_ADD) {
    int now_j = int(j * this.dayIncrement + (j_ADD - int(funcs.roundTo(0.5 * this.daysMergedCount, 1))) + TIME.beginDay + 366) % 366;

    if (now_j >= 366) {
      now_j = now_j % 366;
    }
    if (now_j < 0) {
      now_j = (now_j + 366) % 366;
    }

    return now_j;
  }

  // Counts how many values at the start of a sort()-ed array (undefined
  // values sort to the end) are actually defined - i.e. the number of
  // real values sort() found, before the run of undefined padding
  // begins. Pulled out of drawSorted(), which ran this exact loop twice
  // in a row (once for valuesA, once for valuesB, confirmed identical
  // before extracting).
  int countDefinedPrefix (float[] sortedValues) {
    int count = 0;
    for (int l = 0; l < sortedValues.length; l++) {
      if (is_defined(sortedValues[l])) {
        count += 1;
      } else break;
    }
    return count;
  }


  // Number of impactGraphIndex modes (kept in sync with the impactGraphIndex_* constants).
  final static int PLOT_IMPACTS_MODE_COUNT = 10;

  // Number of plotLayoutIndex modes cycled by Ctrl+PageUp/PageDown -
  // the full -4..9 range (setupPlot_schedule_full()'s own -4,
  // setupPlot_schedule()'s own -3, setupPlot_cycles()'s own -2/-1, plus
  // setupPlot_0() through setupPlot_9() below), 14 values in total. The
  // Next/Previous Plot Layout actions (actions.pde) derive their own
  // modulo wrap from this same constant AND its own "-4"/"4"
  // base-offset literals there - both have to move together whenever
  // the bottom of the range moves (this was a real bug once already:
  // PLOT_SETUP_MODE_COUNT was left at 10 when setupPlot_8() was added,
  // silently excluding plotLayoutIndex==8 from cycling entirely - 8 was
  // still reachable by setting plotLayoutIndex directly (a saved
  // project's own XML, or a test) and via the Impact-mode buttons' own
  // setimpactGraphIndex()-driven paths, just never by cycling; fixed by
  // bumping this to 11, before plotLayoutIndex==-3 was added here and
  // this was bumped again, to 12, alongside actions.pde's own
  // base-offset change; then to 13, alongside that same base-offset
  // change again, when plotLayoutIndex==-4 - the schedule-only, full-
  // viewport2D-space layout - was added; then to 14, with no further
  // base-offset change needed (the bottom of the range stayed at -4),
  // when plotLayoutIndex==9 - the sonification piano-roll layout - was
  // added here).
  final static int PLOT_SETUP_MODE_COUNT = 14;

  final static int PAGE_UP_KEYCODE = 16;
  final static int PAGE_DOWN_KEYCODE = 11;

  void requestDataRefresh () {
    developDataUpdate = true;
    UI_caseBar.revise();
    this.revise();
    WIN3D.revise();
    UI_rollout.revise();
  }

  void keyPressed (KeyEvent e) {
    if (this.include == false) return;

    if (e.isAltDown()) {
      return;
    }

    if (e.isControlDown()) {
      if (key == CODED) {
        handleCtrlCodedKey(e);
      } else {
        handleCtrlCharKey();
      }
      return;
    }

    if (key != CODED) {
      handlePlainCharKey();
    }
  }

  // See actions.pde's own viewport2D.pde-key-shortcuts section (right after
  // the WIN3D one) for the full explanation of these action names
  void handleCtrlCodedKey (KeyEvent e) {
    // Ctrl+Shift+Arrow pans the graph (actions.pde's own "Pan Study
    // Up/Down/Left/Right") - checked, and returned from, BEFORE the
    // plain Ctrl+Arrow layer/graph-index navigation below, since that
    // switch's own arrow-key cases have no Shift guard of their own
    // (unlike PAGE_UP_KEYCODE/PAGE_DOWN_KEYCODE just below them, which
    // already did): without this early return, Ctrl+Shift+Up would
    // have silently changed layers instead of panning, exactly the
    // ambiguity those two cases were already written to avoid.
    if (e.isShiftDown()) {
      switch (keyCode) {
        case UP :
          callAction("Pan Study Up");
          break;

        case DOWN :
          callAction("Pan Study Down");
          break;

        case LEFT :
          callAction("Pan Study Left");
          break;

        case RIGHT :
          callAction("Pan Study Right");
          break;
      }
      return;
    }

    switch (keyCode) {
      case UP :
        callAction("Next Layer");
        break;

      case DOWN :
        callAction("Previous Layer");
        break;

      // On Layout 9 (the sonification piano roll), Ctrl+Right/Left
      // cycle STUDY.sonificationMode via "Next/Previous Sonification
      // Visualization Mode" (actions.pde) instead of impactGraphIndex -
      // impactGraphIndex has no visible effect on that layout anyway
      // (it only matters to the Impact-mode plots, plotLayoutIndex -2/
      // -1), so repurposing this same pair of keys there doesn't take
      // anything away from it. Neither action has its own menu row (the
      // layout-select action's own comment explains why), but both are
      // still named, independently callable actions - this is just
      // another caller, same as the sonification test script's own
      // .svs cycling steps.
      case RIGHT :
        callAction(this.plotLayoutIndex == 9 ? "Next Sonification Visualization Mode" : "Next Graph Index");
        break;

      case LEFT :
        callAction(this.plotLayoutIndex == 9 ? "Previous Sonification Visualization Mode" : "Previous Graph Index");
        break;

      case PAGE_UP_KEYCODE :
        callAction("Next Plot Layout");
        break;

      case PAGE_DOWN_KEYCODE :
        callAction("Previous Plot Layout");
        break;
    }
  }

  void handleCtrlCharKey () {
    switch (key) {
      case ';' :
        callAction("Toggle Impact Summary");
        break;

      case '"' :
        callAction("Increase Vertical Scale");
        break;

      case '\'' :
        callAction("Decrease Vertical Scale");
        break;

      // Ctrl+= / Ctrl+- - the universal zoom-in/zoom-out pairing (see
      // actions.pde's own comment on "Zoom In Study"/"Zoom Out Study"
      // for why this replaced Ctrl+Q/Ctrl+Shift+Q).
      case '=' :
        callAction("Zoom In Study");
        break;

      case '-' :
        callAction("Zoom Out Study");
        break;
    }
  }

  void handlePlainCharKey () {
    switch (key) {

      // No modifier - resets the graph back to its own default view
      // (actions.pde's own "Reset Study View").
      case '=' :
        callAction("Reset Study View");
        break;

      case '>' :
        callAction("Widen Join Window");
        break;
      case '<' :
        callAction("Narrow Join Window");
        break;

      case ')' :
        callAction("Extend Date Range");
        break;
      case '(' :
        callAction("Shrink Date Range");
        break;

      case 'S' :
        callAction("Next Sky Scenario");
        break;
      case 's' :
        callAction("Previous Sky Scenario");
        break;

      case 'V' :
      case 'v' :
        callAction("Toggle Raw Lines");
        break;

      case 'm' :
      case 'M' :
        callAction("Toggle Statistical Ranges");
        break;

      case 'n' :
      case 'N' :
        callAction("Toggle Study Normal Lines");
        break;

      case 'b' :
      case 'B' :
        callAction("Toggle Probabilities");
        break;

      case '{' :
        callAction("Increase Probability Height Step");
        break;
      case '}' :
        callAction("Decrease Probability Height Step");
        break;

      case '[' :
        callAction("Decrease Sum Interval");
        break;
      case ']' :
        callAction("Increase Sum Interval");
        break;
    }
  }

  // '>' / '<' : widen or narrow the day-joining (averaging) window, clamped
  // to [1, 366] days.
  void changeJoinDays (int delta) {
    this.daysMergedCount += delta;
    if (this.daysMergedCount > 366) this.daysMergedCount = 366;
    if (this.daysMergedCount < 1) this.daysMergedCount = 1;
    requestDataRefresh();
  }

  // ')' / '(' : grow or shrink the number of date columns (endDay), clamped so
  // the window stays within (startDay, startDay + 61] and always at least one
  // column wide, then flags every dependent view for rebuilding.
  void changeJEnd (int delta) {
    this.endDay += delta;
    if (delta > 0 && this.endDay > this.startDay + 61) this.endDay -= delta;
    if (delta < 0 && this.endDay <= this.startDay) this.endDay -= delta;
    this.horizontalUnitScale = 18.0 / float(this.endDay - this.startDay);

    developDataUpdate = true;

    find_which_bakings_to_regenerate();
    allSections.resize_solarImpact_array();

    UI_caseBar.revise();
    this.revise();
    UI_rollout.revise();
  }

  // 'S' / 's' : cycle the sky scenario filter forward/backward through its 4
  // states (1..4).
  void changeSkyScenario (int delta) {
    this.skyScenarioSetting = 1 + (((this.skyScenarioSetting - 1) + delta) % 4 + 4) % 4;
    developDataUpdate = true;
    this.revise();
    WIN3D.revise();
    UI_rollout.revise();
    UI_caseBar.revise();
  }

  // '[' : shrink the hourly summing interval, following the step sequence
  // ...24 -> 6 -> 1 (skipping 5, snapping it to 4).
  void decreaseSumInterval () {
    if (this.probabilityWidthInterval > 24) this.probabilityWidthInterval -= 24;
    if (this.probabilityWidthInterval > 6) this.probabilityWidthInterval -= 6;
    else if (this.probabilityWidthInterval > 1) this.probabilityWidthInterval -= 1;
    if (this.probabilityWidthInterval == 5) this.probabilityWidthInterval = 4;
  }

  // ']' : grow the hourly summing interval, following the step sequence
  // 1 -> 6 -> 24... (skipping 5, snapping it to 6).
  void increaseSumInterval () {
    if (this.probabilityWidthInterval < 6) this.probabilityWidthInterval += 1;
    else if (this.probabilityWidthInterval < 24) this.probabilityWidthInterval += 6;
    else this.probabilityWidthInterval += 24;
    if (this.probabilityWidthInterval == 5) this.probabilityWidthInterval = 6;
  }



  void applyLegendTextStyle (float[] COL) {
    if (COL[1] + COL[2] + COL[3] > 1.75 * 255) {
      this.graphics.stroke(127);
      this.graphics.fill(127);
      this.graphics.strokeWeight(0);
    } else {
      this.graphics.stroke(255);
      this.graphics.fill(255);
      this.graphics.strokeWeight(2);
    }
  }

  void drawTimeGrid (float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {
    this.graphics.strokeWeight(this.strokeScale * 1);

    float Shift_DOWN = 0;
    if (this.verticalNegativePadding != 0) Shift_DOWN = -75;

    for (int i = 100; i >= Shift_DOWN; i -= 25) {
      if (-this.verticalUnitOffset + funcs.roundTo(i / this.verticalUnitScale, 0.1) != 0) {
        this.graphics.stroke(0, 63);
        this.graphics.fill(0, 63);
      } else {
        this.graphics.stroke(0);
        this.graphics.fill(0);
      }

      float y = -i * this.view_S;

      this.graphics.line(this.startDay * sx_Plot, y, this.endDay * sx_Plot, y);

      if ((i >= 0) || (this.verticalNegativePadding != 0)) {
        this.graphics.stroke(0);
        this.graphics.fill(0);
        this.graphics.textSize(sx_Plot * 0.150 / this.horizontalUnitScale);
        this.graphics.textAlign(RIGHT, CENTER);
        this.graphics.text(((nf(-this.verticalUnitOffset + funcs.roundTo(i / this.verticalUnitScale, 0.1), 0, 1)) + CurrentLayer_unit), -5, y);
        //this.graphics.text(((String.valueOf(int(-this.verticalUnitOffset + funcs.roundTo(i / this.verticalUnitScale, 0.1)))) + CurrentLayer_unit), -5, y);
      }
    }

    this.graphics.stroke(0, 63);
    this.graphics.fill(0, 63);
    for (int i = this.startDay; i <= this.endDay; i++) {
      if (i < this.endDay) {
        int j_step = 3;
        for (int j = j_step; j <= 24; j += j_step) {

          float x = (i + j / 24.0) * sx_Plot;

          if (j != 24) {
            this.graphics.line(x, -5 * this.view_S, x, 5 * this.view_S);
          } else {
            this.graphics.line(x, -105 * this.view_S, x, (5 - Shift_DOWN) * this.view_S);
          }
        }
      }
    }

    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.textAlign(CENTER, CENTER);

    for (int i = this.startDay; i < this.endDay; i++) {
      if (this.horizontalUnitScale >= 0.75) {

        float x = (i - ((0 - 12) / 24.0)) * sx_Plot;
        float y = 0.1 * sx_Plot / this.horizontalUnitScale;
        float h = sx_Plot * 0.15 / this.horizontalUnitScale;

        this.graphics.textSize(h);
        this.graphics.text("12:00", x, y);
      }
    }

    this.drawInfo(sx_Plot, this.verticalNegativePadding);
  }



  void drawPositionGrid (float x_Plot, float y_Plot, float sx_Plot, float sy_Plot, int fill_back) {
    this.graphics.strokeWeight(this.strokeScale * 1);

    if (fill_back != 0) {
      for (int i = this.startDay; i < this.endDay; i++) {

        float x1 = (i + (this.centralGraphOffsetX + 0.5)) * sx_Plot;
        float y1 = 0;
        float h = 2 * 90 * (this.centralGraphScale / 200) * sx_Plot;

        this.graphics.stroke(223);
        this.graphics.fill(223);
        this.graphics.ellipse(x1, y1, h, h);
      }
    }

    for (int i = this.startDay; i < this.endDay; i++) {
      for (int t = 0; t < 360; t += 15) {

        if ((t % 45) != 0) {
          this.graphics.stroke(0, 63);
          this.graphics.fill(0, 63);
        } else {

          this.graphics.stroke(0);
          this.graphics.fill(0);
        }
        int r = 0;
        if ((t % 45) != 0) r = 15;

        float x1 = (i + (this.centralGraphOffsetX + 0.5) + r * (this.centralGraphScale / 200) * funcs.cos_ang(t)) * sx_Plot;
        float x2 = (i + (this.centralGraphOffsetX + 0.5) + 90 * (this.centralGraphScale / 200) * funcs.cos_ang(t)) * sx_Plot;
        float y1 = -(r * (this.centralGraphScale / 200) * funcs.sin_ang(t)) * sx_Plot;
        float y2 = -(90 * (this.centralGraphScale / 200) * funcs.sin_ang(t)) * sx_Plot;

        this.graphics.line(x1, y1, x2, y2);

        boolean displayText = false;
        if ((this.endDay == 2) && (t % 45 == 0)) displayText = true;
        else if ((t + 45) % 90 == 0) displayText = true;

        if (displayText) {
          float textR = 105;
          float textSize = sx_Plot * 0.150 / this.horizontalUnitScale;

          if (this.endDay == 2) {
            textR = 95;
            textSize *= 1.5;
          }

          this.graphics.stroke(0, 127);
          this.graphics.fill(0, 127);
          this.graphics.textSize(textSize);
          this.graphics.textAlign(CENTER, CENTER);

          String txt = "";
          switch((360 + 90 - t) % 360) {
          case 0 :
            txt = "N";
            break;
          case 45 :
            txt = "NE";
            break;
          case 90 :
            txt = "E";
            break;
          case 135 :
            txt = "SE";
            break;
          case 180 :
            txt = "S";
            break;
          case 225 :
            txt = "SW";
            break;
          case 270 :
            txt = "W";
            break;
          case 315 :
            txt = "NW";
            break;
          }

          float x = (i + (this.centralGraphOffsetX + 0.5) + textR * (this.centralGraphScale / 200) * funcs.cos_ang(t)) * sx_Plot;
          float y = -(textR * (this.centralGraphScale / 200) * funcs.sin_ang(t)) * sx_Plot;

          this.graphics.text(txt, x, y);
        }
      }

      float impact_scale = 1;
      if ((this.impactGraphIndex == impactGraphIndex_WIND_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_WIND_PASSIVE)) impact_scale = LAYER_windspd.verticalUnitScale * 45 / 50.0;

      for (int r = 90; r > 0; r -= 15) {
        if ((r % 90) != 0) {
          this.graphics.stroke(0, 63);
          this.graphics.noFill();
        } else {
          this.graphics.stroke(0);
          this.graphics.noFill();
        }

        float x1 = (i + (this.centralGraphOffsetX + 0.5)) * sx_Plot;
        float y1 = 0;
        float h = 2 * r * (this.centralGraphScale / 200) * sx_Plot;

        this.graphics.ellipse(x1, y1, h, h);

        int t = 90;
        if (t == 90) {
          float textSize = sx_Plot * 0.150 / this.horizontalUnitScale;
          if (this.endDay == 2) {
            textSize *= 1.5;
          }

          float x = (i + (this.centralGraphOffsetX + 0.5) + r * (this.centralGraphScale / 200) * funcs.cos_ang(t)) * sx_Plot;
          float y = -(r * (this.centralGraphScale / 200) * funcs.sin_ang(t)) * sx_Plot;

          this.graphics.stroke(0, 127);
          this.graphics.fill(0, 127);
          this.graphics.textSize(textSize);
          this.graphics.textAlign(CENTER, CENTER);
          this.graphics.text(nf(int(r / impact_scale), 1), x, y);
        }
      }
    }
  }


  void drawDailyGrid (float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.textAlign(CENTER, CENTER);

    float h = sx_Plot * 0.2 / this.horizontalUnitScale;
    float y = -1.2 * sx_Plot / this.horizontalUnitScale;
    this.graphics.textSize(h);
    int dayStep = this.dayLabelStep(sx_Plot);

    for (int j = this.startDay; j < this.endDay; j++) {
      if (((j - this.startDay) % dayStep) == 0) {

        float x = (j - ((0 - 12) / 24.0)) * sx_Plot;

        if ((this.plotLayoutIndex == -2) || (this.plotLayoutIndex == -1)) {
          this.graphics.text(
            TIME.getDayText(j == 0 ? 92 : 275) + " \u2013 " +
            TIME.getDayText(j == 1 ? 92 : 275), x, 4 * y + h);
        } else {
          this.graphics.text(TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay), x, y + h);
          if (this.daysMergedCount > 1) {
            this.graphics.text(("±" + int(this.daysMergedCount / 2) + TIME.WORDS[2][activeLanguage] + "s"), x, y);
          }
        }
      }
    }

    this.drawInfo(sx_Plot, 1);

    // Recorded here, once per day, rather than drawn directly - see
    // drawViewport2DLayers.pde's own header comment for why: this.graphics
    // is STUDY's own cached buffer, only actually re-rendered when
    // STUDY.update is set, but impactDisplayDay ("Next/Previous Impact
    // Day", actions.pde) changes without ever setting that - drawing
    // directly into this buffer would leave the highlight frozen at
    // whichever day was selected the last time STUDY actually re-rendered
    // for some other reason. drawDailyGrid() is the one place every
    // impact-graph type (wind/urban/global/sunpath/cycles) already routes
    // through regardless of which is active, so recording here covers
    // all of them from one call site.
    for (int j = this.startDay; j < this.endDay; j++) {
      float[] b = this.dayCellBounds(j, sx_Plot);
      this.recordDayHighlightCandidate(j, b[0], b[1], b[0] + b[2], b[1] + b[3]);
    }
  }

  // Day index j's own bounding square, in plotImpact()'s local graphics
  // space (already translated to x_Plot, y_Plot by the time drawDailyGrid()/
  // plotImpact_wind()/.../plotImpact_global() run) - centered at
  // (j + centralGraphOffsetX + 0.5) * sx_Plot horizontally and y=0
  // vertically, centralGraphScale * sx_Plot wide and tall. Matches,
  // verbatim, the bounds every plotImpact_wind/urban/global call already
  // draws its own per-day backdrop square and content within (e.g.
  // plotImpact_wind's own "this.graphics.rect((j + (this.
  // centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) *
  // sx_Plot, ...)" just above its allWindRoses.Image[...] call) and
  // drawPositionGrid()'s own circular content for sunpath/cycles (whose
  // outermost ring, radius 90 * (centralGraphScale / 200) * sx_Plot, sits
  // just inside this same square) - pulled out here, rather than reusing
  // one of those existing inline copies directly, so
  // recordDayHighlightCandidate()'s own callers have one formula to call
  // instead of depending on whichever graph type happened to run.
  // Returned as {x, y, w, h} (CORNER-mode rect args) to match those
  // existing inline copies' own shape.
  float[] dayCellBounds (int j, float sx_Plot) {
    float half = 100 * (this.centralGraphScale / 200) * sx_Plot;
    float cx = (j + this.centralGraphOffsetX + 0.5) * sx_Plot;
    return new float[]{ cx - half, -half, 2 * half, 2 * half };
  }

  // Records day index j's own rectangle (opposite corners x1,y1/x2,y2,
  // still in this.graphics' own CURRENT local coordinate space - i.e.
  // whatever pushMatrix()/translate() the caller is already inside) as a
  // StudyDayHighlightCandidate, converted through this.graphics.screenX()/
  // screenY() (which resolves the full active transform matrix, same as
  // plotImpact_urban()'s own info.centerX = this.graphics.screenX(...)
  // already does for its own hover bookkeeping) and then through the same
  // cX/cY/ImageScale compositing transform endFrame()'s own blit uses -
  // the exact inverse of studyUrbanHover_hitTest()'s own "actual screen
  // coordinates -> this.graphics' device-pixel space" conversion
  // (hoverOnStudyImpact.pde), run the other way here so the result lands
  // in real, on-screen pixel coordinates up front. drawViewport2DLayers.pde
  // then only has to filter this list by dayIndex, every frame, with no
  // further transform work of its own.
  void recordDayHighlightCandidate (int j, float x1, float y1, float x2, float y2) {
    StudyDayHighlightCandidate c = new StudyDayHighlightCandidate();
    c.dayIndex = j;
    c.x1 = this.cX + this.graphics.screenX(x1, y1) / this.ImageScale;
    c.y1 = this.cY + this.graphics.screenY(x1, y1) / this.ImageScale;
    c.x2 = this.cX + this.graphics.screenX(x2, y2) / this.ImageScale;
    c.y2 = this.cY + this.graphics.screenY(x2, y2) / this.ImageScale;

    this.dayHighlightCandidates.add(c);
  }


  void drawInfo (float sx_Plot, float verticalNegativePadding) {
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(RIGHT, TOP);

    String txt = STATION.getCity();

    if (currentDataSource == dataID_ensembleForecast) {
      txt += "\n(" + nf(TIME.year, 4) + "_" + nf(TIME.month, 2) + "_" + nf(TIME.day, 2) + "_" + nf(TIME.hour, 2) + ")";
    }

    //this.graphics.text(txt, -1.0 * sx_Plot / this.horizontalUnitScale, -1.25 * sx_Plot / this.horizontalUnitScale);

    switch(this.skyScenarioSetting) {
    case 1 :
      this.graphics.stroke(0, 0, 0);
      this.graphics.fill(0, 0, 0);
      break;
    case 2 :
      this.graphics.stroke(0, 0, 255);
      this.graphics.fill(0, 0, 255);
      break;
    case 3 :
      this.graphics.stroke(0, 127, 0);
      this.graphics.fill(0, 127, 0);
      break;
    case 4 :
      this.graphics.stroke(255, 0, 0);
      this.graphics.fill(255, 0, 0);
      break;
    }

    this.graphics.textAlign(RIGHT, TOP);

    this.graphics.text(skyScenarioSetting_Title[this.skyScenarioSetting], -1.75 * sx_Plot / this.horizontalUnitScale, -0.25 * sx_Plot / this.horizontalUnitScale);
  }



  void drawData (float[] Ax_LINES, float[] Ay_LINES, float[] Bx_LINES, float[] By_LINES) {
    //this.graphics.stroke(this.color_data_raws);
    //this.graphics.fill(this.color_data_raws);
    //this.graphics.strokeWeight(this.strokeScale * 1);

    this.graphics.stroke(0, PAINT.getOpacity(this.opacityPercentage));
    this.graphics.fill(0, PAINT.getOpacity(this.opacityPercentage));
    this.graphics.strokeWeight(this.strokeScale * 0.5);

    for (int i = 0; i < Ax_LINES.length; i++) {
      this.graphics.line(Ax_LINES[i], Ay_LINES[i], Bx_LINES[i], By_LINES[i]);
    }
  }


  // valuesRaw holds one entry per individual valid hourly reading collected
  // across the whole probabilityWidthInterval-hour window (every ensemble
  // member/day, every hour in the window) - each entry is counted into its
  // own bin directly, rather than averaging per ensemble member/day first.
  void drawProbs (int i, int j, float[] valuesRaw, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    float _pix = 90.0 * this.view_S / this.probabilityHeightInterval;

    int PAL_type = this.probabilitiesColorScaleIndex;
    int PAL_direction = this.probabilitiesColorScaleDirection;
    float PAL_multiplier = this.probabilitiesColorScaleFactor;

    float txt_max_width = (this.probabilityWidthInterval * this.view_S * 100 / 24.0) * this.horizontalUnitScale;
    float txt_max_height = _pix;
    float txt_size = 1;
    if (txt_max_height > txt_max_width) {
      txt_size = 0.9 * txt_max_width;
    }
    else {
      txt_size = 0.9 * txt_max_height;
    }
    this.graphics.textSize(txt_size);


    this.graphics.rectMode(CORNER);
    this.graphics.textAlign(CENTER, CENTER);

    // min_V/max_V bound the histogram's bin range below. For wind direction,
    // values at/above 360 degrees are wrapped back down by 360 (see the
    // identical wrap in the binning loop further down) so that this range
    // is computed from the same, already-wrapped values that actually get
    // binned - otherwise a raw 360-degree reading could size a dedicated
    // top bin that the wrap then steers away from, leaving it empty.
    float min_V = FLOAT_undefined;
    float max_V = -FLOAT_undefined;

    for (int k = 0; k < valuesRaw.length; k++) {
      if (is_defined(valuesRaw[k])) {
        float the_value = valuesRaw[k];

        if (currentLayerId == LAYER_winddir.id) {
          if (funcs.roundTo((the_value * abs(sy_Plot)), _pix) >= (360 * abs(sy_Plot))) the_value -= 360;
        }

        if (min_V > the_value) min_V = the_value;
        if (max_V < the_value) max_V = the_value;
      }
    }

    if ((is_defined(min_V)) && (is_defined(-max_V))) {
      // round(), not int(): funcs.roundTo(...) / _pix is only conceptually
      // a whole bin index - floating-point noise in that division can land
      // it a hair under the true value (e.g. 4.9999997 instead of 5.0).
      // int() truncates toward zero and would silently shave the top bin
      // off by one in that case; round() is immune to which side of the
      // whole number the noise falls on.
      int min_b = round(funcs.roundTo((min_V * abs(sy_Plot)), _pix) / _pix);
      int max_b = round(funcs.roundTo((max_V * abs(sy_Plot)), _pix) / _pix);

      if (currentLayerId == LAYER_winddir.id) min_b = 0;

      int[] probs;
      int totalProbs = 0;

      probs = new int [floor(max_b - min_b) + 1];

      for (int k = 0; k < valuesRaw.length; k++) {
        if (is_defined(valuesRaw[k])) {
          float the_value = valuesRaw[k];

          if (currentLayerId == LAYER_winddir.id) {
            if (funcs.roundTo((the_value * abs(sy_Plot)), _pix) >= (360 * abs(sy_Plot))) the_value -= 360;
          }

          int h = int(funcs.roundTo((funcs.roundTo((the_value * abs(sy_Plot)), _pix) / _pix) - min_b, 1));

          if (h < 0) h = 0;
          else if (h > probs.length - 1) h = probs.length - 1;
          probs[h] += 1;
          totalProbs += 1;
        }
      }

      if (totalProbs != 0) {
        for (int n = 0; n < probs.length; n++) {
          float prob_V = 1.0 * probs[n] / totalProbs;

          //if (int(funcs.roundTo(100 * prob_V, 1)) > 0) {
          if ((100 * prob_V) > 0) {

            float _u = PAL_multiplier * prob_V;

            _u = applyPalDirection(_u, PAL_direction);

            float[] COL = PAINT.getColorStyle(PAL_type, _u);

            float w = (this.probabilityWidthInterval * this.view_S * 100 / 24.0) * this.horizontalUnitScale;
            // h must equal _pix, not a multiple of it: _pix is the pixel
            // height of one counting bin (and the scale the probabilities
            // text export below already uses via "(min_b + n) * _pix"), and
            // the vertical axis grid (drawTimeGrid()) places a value v at
            // -v * verticalUnitScale * view_S with no extra factor either.
            // A box here needs to line up with both, so it must be drawn
            // and spaced at that same one-bin-per-_pix scale.
            float h = _pix;

            float x1 = (j + ((i + 1) / 24.0)) * sx_Plot;
            float y1 = -(min_b + n + 0.5) * h;

            this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
            this.graphics.noStroke();
            this.graphics.rect(x1 - w, y1, w, h);

            // Record this box for hover - its own screen-space rectangle
            // (both corners, order not assumed - see ProbsHoverBox), the
            // real-world value range it covers, and the window/sample
            // info drawNormals()'s own NormalsHoverColumn already records
            // the day/merged-days half of (targetDate/daysMergedHalf) -
            // see hoverOnStudyProbs.pde.
            ProbsHoverBox hoverBox = new ProbsHoverBox();
            hoverBox.screenX1 = this.graphics.screenX(x1 - w, y1);
            hoverBox.screenY1 = this.graphics.screenY(x1 - w, y1);
            hoverBox.screenX2 = this.graphics.screenX(x1, y1 + h);
            hoverBox.screenY2 = this.graphics.screenY(x1, y1 + h);
            hoverBox.binLow = (min_b + n) * _pix / abs(sy_Plot) - this.verticalUnitOffset;
            hoverBox.binHigh = (min_b + n + 1) * _pix / abs(sy_Plot) - this.verticalUnitOffset;
            hoverBox.probPercent = 100 * prob_V;
            hoverBox.sampleCount = probs[n];
            hoverBox.totalCount = totalProbs;
            hoverBox.targetDate = j * this.dayIncrement + 286 + TIME.beginDay;
            hoverBox.daysMergedHalf = (this.daysMergedCount > 1) ? int(this.daysMergedCount / 2) : 0;
            hoverBox.hourEnd = i;
            hoverBox.hourWidth = this.probabilityWidthInterval;
            hoverBox.layerName = CurrentLayer_descriptions[activeLanguage];
            hoverBox.layerUnit = CurrentLayer_unit;
            this.probsHoverBoxes.add(hoverBox);

            if (COL[1] + COL[2] + COL[3] > 1.75 * 255) {
              this.graphics.fill(127);
              this.graphics.noStroke();
            } else {
              this.graphics.fill(255);
              this.graphics.stroke(255);
              this.graphics.strokeWeight(2);
            }

            this.graphics.text((String.valueOf(int(funcs.roundTo(100 * prob_V, 1)))), x1 - 0.5 * w, y1 + 0.5 * h - 0.25 * txt_size);

            if ((this.probabilitiesExporter) && (this.showProbabilities)) {
              FILE_outputProbs[(j - this.startDay)].print(nfs((min_b + n) * _pix / abs(sy_Plot) - this.verticalUnitOffset, 5, 5) + ":\t" + nf(100 * prob_V, 3, 3) + "\t");
            }

          }
        }

        if ((this.probabilitiesExporter) && (this.showProbabilities)) {
          FILE_outputProbs[(j - this.startDay)].println("");
        }
      }
    }

    float pal_length = 400;
    float pal_ox = 700;
    float pal_oy = (50 * this.verticalNegativePadding) + 40;

    for (int q = 0; q < 11; q++) {
      float prob_V = 10 * q / 100.0;

      float _u = PAL_multiplier * prob_V;

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      this.graphics.strokeWeight(0);

      this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

      applyLegendTextStyle(COL);

      this.graphics.textSize(15.0 * this.view_S);
      this.graphics.textAlign(CENTER, CENTER);

      float x = (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S;
      float y = (10 + pal_oy - 0.05 * 20) * this.view_S;

      String swatchLabel = String.valueOf(int(funcs.roundTo(100 * prob_V, 1)));
      this.graphics.text(swatchLabel, x, y);

      this.recordPaletteSwatchHover(
        (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
        (pal_length / 11.0) * this.view_S, 20 * this.view_S,
        swatchLabel + " %", COL
      );
    }
  }


  void drawSorted (int i, int j, float[] valuesA, float[] valuesB, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    int PAL_type = this.statisticalRangesColorScaleIndex;
    int PAL_direction = this.statisticalRangesColorScaleDirection;
    float PAL_multiplier = this.statisticalRangesColorScaleFactor;

    float[] sortedvaluesA = sort(valuesA);
    int num_sortedvaluesA = countDefinedPrefix(sortedvaluesA);

    float[] sortedvaluesB = sort(valuesB);
    int num_sortedvaluesB = countDefinedPrefix(sortedvaluesB);

    int num_sortedvaluesAB = min(num_sortedvaluesA, num_sortedvaluesB);

    for (int l = 0; l < (num_sortedvaluesAB - 1); l++) {
      float sort_V = 1.1 * (0.5 - ((num_sortedvaluesAB - (l + 1)) / float(num_sortedvaluesAB)));

      float _u = 0.5 + 0.5 * (PAL_multiplier * sort_V);

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      this.graphics.strokeWeight(this.strokeScale * 0.0);
      //this.graphics.rect((j + ((i + 1) / 24.0)) * sx_Plot, sortedvaluesA[l] * sy_Plot, -(1 * 100 / 24.0) * this.horizontalUnitScale, (sortedvaluesA[(l + 1)] - sortedvaluesA[l]) * sy_Plot);

      float P1x = (j + ((i + 0.5) / 24.0)) * sx_Plot;
      float P2x = (j + ((i + 0.5) / 24.0)) * sx_Plot;
      float P3x = (j + ((i + 1.5) / 24.0)) * sx_Plot;
      float P4x = (j + ((i + 1.5) / 24.0)) * sx_Plot;

      float P1y = sortedvaluesA[l] * sy_Plot;
      float P2y = sortedvaluesA[(l + 1)] * sy_Plot;
      float P3y = sortedvaluesB[(l + 1)] * sy_Plot;
      float P4y = sortedvaluesB[l] * sy_Plot;

      this.graphics.quad(P1x, P1y, P2x, P2y, P3x, P3y, P4x, P4y);
      /*
      this.graphics.stroke(255);
       this.graphics.strokeWeight(this.strokeScale * 0.5);
       this.graphics.line(P1x, P1y, P4x, P4y);
       this.graphics.line(P2x, P2y, P3x, P3y);
       */
    }

    String[] _txt = {
      "MIN", "", "25%", "", "MED", "", "75%", "", "MAX"
    };
    float pal_length = 400;
    float pal_ox = 700;
    float pal_oy = (50 * this.verticalNegativePadding) + 40;

    for (int q = 0; q < 9; q++) {
      float sort_V = 1.1 * (q - 4) / 8.0;

      float _u = 0.5 + 0.5 * (PAL_multiplier * sort_V);

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      //this.graphics.strokeWeight(0.0);
      this.graphics.stroke(255);
      this.graphics.strokeWeight(0.5);
      this.graphics.rect((pal_ox + q * (pal_length / 9.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 9.0) * this.view_S, 20 * this.view_S);

      applyLegendTextStyle(COL);

      this.graphics.textSize(15.0 * this.view_S);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.text(_txt[q], (25 + pal_ox + q * (pal_length / 9.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

      if (!_txt[q].equals("")) {
        this.recordPaletteSwatchHover(
          (pal_ox + q * (pal_length / 9.0)) * this.view_S, pal_oy * this.view_S,
          (pal_length / 9.0) * this.view_S, 20 * this.view_S,
          _txt[q], COL
        );
      }
    }
  }


  void drawNormals (int i, int j, float[] valuesA, float[] valuesB, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {
    float[] NormalsA = NORMAL(valuesA);
    float[] NormalsB = NORMAL(valuesB);

    if (currentLayerId == LAYER_winddir.id) {
      float[] XvaluesA;
      float[] YvaluesA;
      XvaluesA = new float [valuesA.length];
      YvaluesA = new float [valuesA.length];

      for (int l = 0; l < valuesA.length; l++) {
        if (is_defined(valuesA[l])) {
          XvaluesA[l] = funcs.cos_ang(90 - valuesA[l]);
          YvaluesA[l] = funcs.sin_ang(90 - valuesA[l]);
        } else {
          XvaluesA[l] = FLOAT_undefined;
          YvaluesA[l] = FLOAT_undefined;
        }
      }

      float[] X_NormalsA = NORMAL(XvaluesA);
      float[] Y_NormalsA = NORMAL(YvaluesA);

      for (int l = 0; l < NormalsA.length; l++) {
        if (is_defined(NormalsA[l])) {
          NormalsA[l] = 90 - funcs.atan2_ang(Y_NormalsA[l], X_NormalsA[l]);
          if (NormalsA[l] < 0) NormalsA[l] += 360;
        }

        if ((l == STAT_N_Max) || (l == STAT_N_Min)) {
          NormalsA[l] = FLOAT_undefined;
        }
      }

      float[] XvaluesB;
      float[] YvaluesB;
      XvaluesB = new float [valuesB.length];
      YvaluesB = new float [valuesB.length];

      for (int l = 0; l < valuesB.length; l++) {
        if (is_defined(valuesB[l])) {
          XvaluesB[l] = funcs.cos_ang(90 - valuesB[l]);
          YvaluesB[l] = funcs.sin_ang(90 - valuesB[l]);
        } else {
          XvaluesB[l] = FLOAT_undefined;
          YvaluesB[l] = FLOAT_undefined;
        }
      }

      float[] X_NormalsB = NORMAL(XvaluesB);
      float[] Y_NormalsB = NORMAL(YvaluesB);

      for (int l = 0; l < NormalsB.length; l++) {
        if (is_defined(NormalsB[l])) {
          NormalsB[l] = 90 - funcs.atan2_ang(Y_NormalsB[l], X_NormalsB[l]);
          if (NormalsB[l] < 0) NormalsB[l] += 360;
        }

        if ((l == STAT_N_Max) || (l == STAT_N_Min)) {
          NormalsB[l] = FLOAT_undefined;
        }
      }
    }
    int _OPACITY = 191;

    {
      float xA = (j + ((i + 0.5) / 24.0)) * sx_Plot;
      float xB = (j + ((i + 0.5 + TIME.interval) / 24.0)) * sx_Plot;

      float minYA = Float.MAX_VALUE, maxYA = -Float.MAX_VALUE;
      float minYB = Float.MAX_VALUE, maxYB = -Float.MAX_VALUE;
      boolean anyDefinedA = false, anyDefinedB = false;

      for (int l = 0; l < 9; l++) {
        if (is_defined(NormalsA[l])) {
          float y = NormalsA[l] * sy_Plot;
          minYA = min(minYA, y);
          maxYA = max(maxYA, y);
          anyDefinedA = true;
        }
        if (is_defined(NormalsB[l])) {
          float y = NormalsB[l] * sy_Plot;
          minYB = min(minYB, y);
          maxYB = max(maxYB, y);
          anyDefinedB = true;
        }
      }

      // Half-hour offset, measured in screen space via screenX the same
      // way every other hover this session measures its own hit size -
      // used both as the column's own hit radius along the time axis and
      // as a reasonable vertical margin around its line envelope.
      float halfHourScreenOffset = abs(this.graphics.screenX(xA, 0) - this.graphics.screenX(xA + sx_Plot / 48.0, 0));

      if (anyDefinedA) {
        NormalsHoverColumn col = new NormalsHoverColumn();
        col.screenX = this.graphics.screenX(xA, 0);
        col.hitRadiusX = halfHourScreenOffset;
        col.screenY1 = this.graphics.screenY(xA, minYA);
        col.screenY2 = this.graphics.screenY(xA, maxYA);
        col.targetDate = j * this.dayIncrement + 286 + TIME.beginDay;
        col.daysMergedHalf = (this.daysMergedCount > 1) ? int(this.daysMergedCount / 2) : 0;
        col.hourIndex = i;
        col.normalsValues = NormalsA;
        col.layerName = CurrentLayer_descriptions[activeLanguage];
        col.layerUnit = CurrentLayer_unit;
        col.verticalUnitOffset = this.verticalUnitOffset;
        this.normalsHoverColumns.add(col);
      }

      if (anyDefinedB) {
        int hourB = i + int(TIME.interval);
        int dayB = j;
        if (hourB >= 24) {
          hourB -= 24;
          dayB += 1;
        }

        NormalsHoverColumn col = new NormalsHoverColumn();
        col.screenX = this.graphics.screenX(xB, 0);
        col.hitRadiusX = halfHourScreenOffset;
        col.screenY1 = this.graphics.screenY(xB, minYB);
        col.screenY2 = this.graphics.screenY(xB, maxYB);
        col.targetDate = dayB * this.dayIncrement + 286 + TIME.beginDay;
        col.daysMergedHalf = (this.daysMergedCount > 1) ? int(this.daysMergedCount / 2) : 0;
        col.hourIndex = hourB;
        col.normalsValues = NormalsB;
        col.layerName = CurrentLayer_descriptions[activeLanguage];
        col.layerUnit = CurrentLayer_unit;
        col.verticalUnitOffset = this.verticalUnitOffset;
        this.normalsHoverColumns.add(col);
      }
    }

    for (int l = 0; l < 9; l++) {


      if (l == STAT_N_Middle) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(0, 191, 0);
        this.graphics.fill(0, 191, 0);
      } else if (l == STAT_N_MidHigh) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(191, 0, 0);
        this.graphics.fill(191, 0, 0);
      } else if (l == STAT_N_MidLow) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(0, 0, 191);
        this.graphics.fill(0, 0, 191);
      } else if (l == STAT_N_Max) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(255, 127, 127);
        this.graphics.fill(255, 127, 127);
      } else if (l == STAT_N_Min) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(127, 127, 255);
        this.graphics.fill(127, 127, 255);
      } else if (l == STAT_N_M50) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(0, 127, 0);
        this.graphics.fill(0, 127, 0);
      } else if (l == STAT_N_M75) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(127, 0, 0);
        this.graphics.fill(127, 0, 0);
      } else if (l == STAT_N_M25) {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(0, 0, 127);
        this.graphics.fill(0, 0, 127);
      } else {
        this.graphics.strokeWeight(this.strokeScale * 1);
        this.graphics.stroke(0, 0, 0);
        this.graphics.fill(0, 0, 0);
      }



      if (l == this.impactLayerIndex) {
       this.graphics.strokeWeight(this.strokeScale * 4);
       this.graphics.stroke(127, 127, 127, _OPACITY);
       this.graphics.fill(127, 127, 127, _OPACITY);
      }




      float z_l = 60; //l;
      if (l == STAT_N_M75) z_l = 61;
      if (l == STAT_N_M50) z_l = 61;
      if (l == STAT_N_M25) z_l = 61;
      if (l == STAT_N_Ave) z_l = 62;

      if ((is_defined(NormalsA[l])) && (is_defined(NormalsB[l]))) {

        float x1 = (j + ((i + 0.5) / 24.0)) * sx_Plot;
        float y1 = NormalsA[l] * sy_Plot;
        float x2 = (j + ((i + 0.5 + TIME.interval) / 24.0)) * sx_Plot;
        float y2 = NormalsB[l] * sy_Plot;

        this.graphics.line(x1, y1, x2, y2);
      }

      if ((this.normalLinesExporter) && (this.showNormalLines)) {
        if (is_defined(NormalsA[l])) FILE_outputNorms[(j - this.startDay)].print(nfs(NormalsA[l] - this.verticalUnitOffset, 5, 5) + "\t");
        else FILE_outputNorms[(j - this.startDay)].print("[undefined]\t");
      }
    }
    if ((this.normalLinesExporter) && (this.showNormalLines)) FILE_outputNorms[(j - this.startDay)].println();
  }



  // Draws the "[start-end] <layer description>" title above the hourly plot
  // (top-right: the record range in the current data source's own numbering;
  // top-left: the active layer's description).
  void drawColumnRangeTitle (float sx_Plot, int start_k, int end_k) {
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.strokeWeight(this.strokeScale * 0);

    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(RIGHT, CENTER);

    if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, 1.0 * sx_Plot / this.horizontalUnitScale);
    if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, 1.0 * sx_Plot / this.horizontalUnitScale);
    if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, 1.0 * sx_Plot / this.horizontalUnitScale);

    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(LEFT, CENTER);
    this.graphics.text((CurrentLayer_descriptions[activeLanguage]), 0, 1.0 * sx_Plot / this.horizontalUnitScale);
  }

  // Shared by drawDayHeader() (just below - plotHourly()'s own per-day
  // temperature/humidity/wind column labels) and drawDailyGrid()
  // (plotImpact()'s own, the row above the hemisphere/wind-rose/sunpath
  // panels) - both used to thin their labels with a fixed
  // "this.horizontalUnitScale >= 0.75" guess, tuned for whatever day
  // count a layout's own default window happened to have. That guess
  // silently stopped thinning (and let labels overlap) the moment a
  // window widened past it without getting proportionally MORE days
  // than it was tuned for - exactly what setupPlot_schedule()'s own
  // recomputed horizontalUnitScale (18.0/dayCount, same file) still
  // hits once an earlier Baseline (the project's own real start, say)
  // pulls the schedule's date range wider than its default 16-18 days.
  // This measures each label's own rendered pixel width against
  // sx_Plot - the actual day-to-day pitch both callers already draw
  // at - the same approach plotGantt()'s own per-day axis (this file,
  // its own sxDay/dayStep, right next to the baseline-divergence
  // lines) already uses, so a widened window thins labels the same way
  // in all three places rather than only the one. Two samples (first
  // and last day in range) rather than one, so a span crossing a
  // longer-named month still measures a representative worst case.
  // Caller must already have set this.graphics' own textSize before
  // calling this, since textWidth() measures at whatever size is
  // currently active.
  int dayLabelStep (float sx_Plot) {
    int lastDay = max(this.startDay, this.endDay - 1);
    float labelW = max(
      this.graphics.textWidth(TIME.getDayText(this.startDay * this.dayIncrement + 286 + TIME.beginDay)),
      this.graphics.textWidth(TIME.getDayText(lastDay * this.dayIncrement + 286 + TIME.beginDay))
    );
    return max(1, ceil(labelW * 1.15 / sx_Plot));
  }

  // Draws the date label (and the "±N days" join-window label, if joining
  // more than one day) above column j, unless it's been thinned out by
  // dayLabelStep()'s own measured-width spacing rule.
  void drawDayHeader (int j, float sx_Plot) {
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.textAlign(CENTER, CENTER);

    float h = sx_Plot * 0.2 / this.horizontalUnitScale;
    this.graphics.textSize(h);

    if (((j - this.startDay) % this.dayLabelStep(sx_Plot)) == 0) {

      float x = (j - ((0 - 12) / 24.0)) * sx_Plot;
      float y = -1.4 * sx_Plot / this.horizontalUnitScale;

      this.graphics.text(TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay), x, y + h);
      if (this.daysMergedCount > 1) {
        this.graphics.text(("±" + int(this.daysMergedCount / 2) + TIME.WORDS[2][activeLanguage] + "s"), x, y);
      }
    }
  }

  // Opens (and writes the header row for) the raw/normal/probability export
  // files for column j, for whichever of the three are currently enabled.
  // Mirrors closePerDayOutputFiles(), which flushes and closes them again
  // once column j is fully drawn.
  void openPerDayOutputFiles (int j, int count_k, int start_k, int end_k, int DATA_start, String Main_name) {
    String _FilenamesAdd = "";
    if (this.daysMergedCount > 1) {
      _FilenamesAdd = ("±" + int(this.daysMergedCount / 2) + TIME.WORDS[2][activeLanguage] + "s");
    }
    if ((this.rawLinesExporter) && (this.showRawLines)) {
      FILE_outputRaw[(j - this.startDay)] = createWriter(Folder_Export + "/" + Main_name + "/" + databaseString[currentDataSource] + "_node_" + STATION.getCity() + "_from_" + String.valueOf(start_k + DATA_start) + "_to_" + String.valueOf(end_k + DATA_start) + "_" + CurrentLayer_descriptions[Language_EN] + "_" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "_" + TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + ".txt");
      FILE_outputRaw[(j - this.startDay)].println(TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + "\t" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "\t" + CurrentLayer_descriptions[Language_EN] + "(" + CurrentLayer_unit + ")" + "\tfrom:" + String.valueOf(start_k + DATA_start) + "\tto:" + String.valueOf(end_k + DATA_start) + "\t" + STATION.getCity() + "\tHourly data");

      FILE_outputRaw[(j - this.startDay)].print("Hour\t");
      for (int k = 0; k < count_k; k++) {
        FILE_outputRaw[(j - this.startDay)].print(nf(k, 4) + "        \t");
      }
      FILE_outputRaw[(j - this.startDay)].println("");
    }
    if ((this.normalLinesExporter) && (this.showNormalLines)) {
      FILE_outputNorms[(j - this.startDay)] = createWriter(Folder_Export + "/" + Main_name + "/" + databaseString[currentDataSource] + "_norm_" + STATION.getCity() + "_from_" + String.valueOf(start_k + DATA_start) + "_to_" + String.valueOf(end_k + DATA_start) + "_" + CurrentLayer_descriptions[Language_EN] + "_" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "_" + TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + ".txt");
      FILE_outputNorms[(j - this.startDay)].println(TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + "\t" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "\t" + CurrentLayer_descriptions[Language_EN] + "(" + CurrentLayer_unit + ")" + "\tfrom:" + String.valueOf(start_k + DATA_start) + "\tto:" + String.valueOf(end_k + DATA_start) + "\t" + STATION.getCity() + "\tHourly normal");
      FILE_outputNorms[(j - this.startDay)].print("Hour\t");
      for (int l = 0; l < 9; l++) {
        FILE_outputNorms[(j - this.startDay)].print(STAT_N_Title[l] + "\t");
      }
      FILE_outputNorms[(j - this.startDay)].println("");
    }
    if ((this.probabilitiesExporter) && (this.showProbabilities)) {
      FILE_outputProbs[(j - this.startDay)] = createWriter(Folder_Export + "/" + Main_name + "/" + databaseString[currentDataSource] + "_prob_" + STATION.getCity() + "_from_" + String.valueOf(start_k + DATA_start) + "_to_" + String.valueOf(end_k + DATA_start) + "_" + CurrentLayer_descriptions[Language_EN] + "_" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "_" + TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + ".txt");
      FILE_outputProbs[(j - this.startDay)].println(TIME.getDayText(j * this.dayIncrement + 286 + TIME.beginDay) + _FilenamesAdd + "\t" + skyScenarioSetting_FileTXT[this.skyScenarioSetting] + "\t" + CurrentLayer_descriptions[Language_EN] + "(" + CurrentLayer_unit + ")" + "\tfrom:" + String.valueOf(start_k + DATA_start) + "\tto:" + String.valueOf(end_k + DATA_start) + "\t" + STATION.getCity() + "\tHourly probabilities");

      FILE_outputProbs[(j - this.startDay)].print("Hour:\t");
      FILE_outputProbs[(j - this.startDay)].println("");
    }
  }

  // Flushes and closes whichever of the raw/normal/probability export files
  // for column j were opened by openPerDayOutputFiles().
  void closePerDayOutputFiles (int j) {
    if ((this.rawLinesExporter) && (this.showRawLines)) {
      FILE_outputRaw[(j - this.startDay)].flush();
      FILE_outputRaw[(j - this.startDay)].close();
    }

    if ((this.normalLinesExporter) && (this.showNormalLines)) {
      FILE_outputNorms[(j - this.startDay)].flush();
      FILE_outputNorms[(j - this.startDay)].close();
    }

    if ((this.probabilitiesExporter) && (this.showProbabilities)) {
      FILE_outputProbs[(j - this.startDay)].flush();
      FILE_outputProbs[(j - this.startDay)].close();
    }
  }

  void plotHourly (float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    int DATA_start = getStart_currentDataSource();
    int DATA_end = getEnd_currentDataSource();
    String DATA_reference = getReference_currentDataSource();

    this.graphics.pushMatrix();
    this.graphics.translate(x_Plot, y_Plot);

    this.color_data_raws = color(0, 0, 63, PAINT.getOpacity(this.opacityPercentage));

    this.drawTimeGrid(x_Plot, y_Plot, sx_Plot, sy_Plot);

    int[] startK_endK = get_startK_endK();
    int start_k = startK_endK[0];
    int end_k = startK_endK[1];
    int count_k = 1 + end_k - start_k;
    if (count_k < 0) count_k = 0;


    if (this.PrintTtitle) {
      this.drawColumnRangeTitle(sx_Plot, start_k, end_k);
    }

    float Pa = FLOAT_undefined;
    float Pb = FLOAT_undefined;

    float[] valuesA;
    float[] valuesB;
    valuesA = new float [count_k * this.daysMergedCount];
    valuesB = new float [count_k * this.daysMergedCount];

    // Every valid hourly reading within the current probability window gets
    // appended here as its own data point (not averaged per ensemble
    // member/day first), so drawProbs() bins and counts actual individual
    // samples. Grows across the window's hours and is cleared once the
    // window closes and has been drawn (see the trigger block below).
    float[] valuesWindow = new float [0];
    int _interval = 0;

    java.util.Arrays.fill(valuesA, FLOAT_undefined);
    java.util.Arrays.fill(valuesB, FLOAT_undefined);

    float[] Ax_LINES = new float [0];
    float[] Ay_LINES = new float [0];
    float[] Bx_LINES = new float [0];
    float[] By_LINES = new float [0];

    FILE_outputRaw = new PrintWriter [(this.endDay - this.startDay)];
    FILE_outputNorms = new PrintWriter [(this.endDay - this.startDay)];
    FILE_outputProbs = new PrintWriter [(this.endDay - this.startDay)];

    String Main_name = MAKE_MainName();

    for (int j = this.startDay; j < this.endDay; j++) {

      this.drawDayHeader(j, sx_Plot);
      this.openPerDayOutputFiles(j, count_k, start_k, end_k, DATA_start, Main_name);

      for (int i = 0; i < 24; i++) {
        if (this.isInHourlyRange(i)) {
          if ((this.rawLinesExporter) && (this.showRawLines)) FILE_outputRaw[(j - this.startDay)].print(nf(i, 2) + "\t");
          if ((this.normalLinesExporter) && (this.showNormalLines)) FILE_outputNorms[(j - this.startDay)].print(nf(i, 2) + "\t");
          if ((this.probabilitiesExporter) && (this.showProbabilities)) FILE_outputProbs[(j - this.startDay)].print(nf(i, 2) + "\t");

          for (int k = 0; k < count_k; k++) {
            for (int j_ADD = 0; j_ADD < this.daysMergedCount; j_ADD++) {
              int idx = k * this.daysMergedCount + j_ADD;

              valuesA[idx] = FLOAT_undefined;
              valuesB[idx] = FLOAT_undefined;
              // Note: valuesWindow is NOT reset here. It accumulates one
              // entry per valid hourly reading across every hour of the
              // current probability window (reset only once the window
              // closes, below), so drawProbs() sees and bins every
              // individual sample from the whole window instead of only
              // its last hour.

              float[] COL = PAINT.getColorStyle(currentColorStyle, (1.0 * k / (1 + DATA_end - DATA_start)));
              this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
              this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);


              int now_k = k + start_k;
              int now_i = i;
              int now_j = computeWrappedDayIndex(j, j_ADD);

              int next_i = now_i + 1;
              int next_j = now_j;
              int next_k = now_k;
              if (next_i == 24) {
                next_i = 0;
                next_j += 1;
                if (next_j == 366) {
                  next_j = 0;
                  next_k += 1;
                }
              }

              Pa = getValue_currentDataSource(now_i, now_j, now_k, currentLayerId);

              if (is_undefined(Pa)) {
                valuesA[idx] = FLOAT_undefined;

                if ((this.rawLinesExporter) && (this.showRawLines)) FILE_outputRaw[(j - this.startDay)].print("[undefined]\t");
              } else {
                boolean isMemberCounted = filter(currentDataSource, LAYER_cloudcover.id, this.temporalFilterSetting, this.skyScenarioSetting, now_i, now_j, now_k);

                if (isMemberCounted) {
                  valuesA[idx] = Pa;
                  valuesA[idx] += this.verticalUnitOffset;

                  if ((this.showProbabilities) && (is_defined(valuesA[idx]))) {
                    valuesWindow = append(valuesWindow, valuesA[idx]);
                  }

                  if ((this.rawLinesExporter) && (this.showRawLines)) {
                    if (is_defined(valuesA[idx])) {
                      FILE_outputRaw[(j - this.startDay)].print(nfs(valuesA[idx] - this.verticalUnitOffset, 5, 5) + "\t");
                    }
                    else {
                      FILE_outputRaw[(j - this.startDay)].print("[undefined]\t");
                    }
                  }

                  if (next_k < (1 + DATA_end - DATA_start)) {

                    Pb = getValue_currentDataSource(next_i, next_j, next_k, currentLayerId);

                    if (is_undefined(Pb)) {
                      valuesB[idx] = FLOAT_undefined;
                    } else {
                      valuesB[idx] = Pb;
                      valuesB[idx] += this.verticalUnitOffset;

                      if (this.showRawLines) {
                        if ((currentLayerId == LAYER_winddir.id) && (abs(valuesB[idx] - valuesA[idx]) > 180)) {
                        } else {
                          Ax_LINES = append(Ax_LINES, (j + ((i + 0.5) / 24.0)) * sx_Plot);
                          Ay_LINES = append(Ay_LINES, valuesA[idx] * sy_Plot);

                          Bx_LINES = append(Bx_LINES, (j + ((i + 1.5) / 24.0)) * sx_Plot);
                          By_LINES = append(By_LINES, valuesB[idx] * sy_Plot);
                        }
                      }
                    }
                  }
                } else {
                  if ((this.rawLinesExporter) && (this.showRawLines)) FILE_outputRaw[(j - this.startDay)].print("not_the_case\t");
                }
              }
            }
          }


          if ((this.rawLinesExporter) && (this.showRawLines)) FILE_outputRaw[(j - this.startDay)].println();

          if (this.showProbabilities) {
            _interval += 1;
            if ((_interval % this.probabilityWidthInterval) == 0) {
              // valuesWindow already holds one entry per valid hourly
              // reading collected across every hour of this window (see
              // where it's appended to, above) - drawProbs() bins and
              // counts each of those individual samples directly, so no
              // per-index averaging happens here.
              this.drawProbs(i, j, valuesWindow, x_Plot, y_Plot, sx_Plot, sy_Plot);

              // The window that just closed is now drawn; start the next
              // probabilityWidthInterval-hour window's collection empty
              // instead of carrying these samples over.
              valuesWindow = new float [0];
            }
          }

          if (this.showStatisticalRanges) {
            this.drawSorted(i, j, valuesA, valuesB, x_Plot, y_Plot, sx_Plot, sy_Plot);
          }

          if (this.showNormalLines) {
            this.drawNormals(i, j, valuesA, valuesB, x_Plot, y_Plot, sx_Plot, sy_Plot);
          }
        }
      }

      this.closePerDayOutputFiles(j);

    }

    if (this.showRawLines) {
      this.drawData(Ax_LINES, Ay_LINES, Bx_LINES, By_LINES);
    }

    // Recorded here, once per day - see drawDailyGrid()'s own matching
    // comment, and drawViewport2DLayers.pde's header comment, for why this
    // is recorded (for a later, live, every-frame redraw) rather than
    // drawn directly into this.graphics here.
    // Shift_DOWN mirrors drawTimeGrid()'s own local copy exactly (its
    // grid lines span i from 100 down to this same Shift_DOWN), so each
    // day's recorded rectangle matches that grid's own full height.
    float Shift_DOWN = (this.verticalNegativePadding != 0) ? -75 : 0;
    for (int j = this.startDay; j < this.endDay; j++) {
      this.recordDayHighlightCandidate(j, j * sx_Plot, -100 * this.view_S, (j + 1) * sx_Plot, -Shift_DOWN * this.view_S);
    }

    this.graphics.popMatrix();
  }


  void setupPlot () {
    if (this.plotLayoutIndex == -4) {
      setupPlot_schedule_full();
    }

    if (this.plotLayoutIndex == -3) {
      setupPlot_schedule();
    }

    if ((this.plotLayoutIndex == -2) || (this.plotLayoutIndex == -1)) {
      setupPlot_cycles();
    }

    if (this.plotLayoutIndex == 0) {
      setupPlot_0();
    }

    if (this.plotLayoutIndex == 1) {
      setupPlot_1();
    }

    if (this.plotLayoutIndex == 2) {
      setupPlot_2();
    }

    if (this.plotLayoutIndex == 3) {
      setupPlot_3();
    }

    if (this.plotLayoutIndex == 4) {
      setupPlot_4();
    }

    if (this.plotLayoutIndex == 5) {
      setupPlot_5();
    }

    if (this.plotLayoutIndex == 6) {
      setupPlot_6();
    }

    if (this.plotLayoutIndex == 7) {
      setupPlot_7();
    }

    if (this.plotLayoutIndex == 8) {
      setupPlot_8();
    }

    if (this.plotLayoutIndex == 9) {
      setupPlot_9();
    }
  }

  // plotLayoutIndex == -2 / -1 : the single "cycles" diagram (annual active/passive
  // solar cycle) used for the YC-book-style layout. Temporarily overrides the
  // date window (a fixed, 5-day-joined, half-year view starting at day 183)
  // and restores every overridden field afterward.
  void setupPlot_cycles () {
    int keep_TIME_BeginDay = TIME.beginDay;
    float keep_STUDY_dayIncrement = this.dayIncrement;
    int keep_daysMergedCount = this.daysMergedCount;
    int keep_STUDY_startDay = this.startDay;
    int keep_STUDY_endDay = this.endDay;
    float keep_STUDY_horizontalUnitScale = this.horizontalUnitScale;
    int keep_STUDY_impactGraphIndex = this.impactGraphIndex;
    int keep_STUDY_impactTypeIndex = this.impactTypeIndex;

    TIME.beginDay = 183; //0; // 183: to put the summer diagram on the left similar to the YC book
    this.dayIncrement = 183;
    this.daysMergedCount = 5;
    this.startDay = 0;
    this.endDay = 2;
    this.horizontalUnitScale = 18.0 / float(this.endDay - this.startDay);
    this.impactGraphIndex = (this.plotLayoutIndex == -1) ? impactGraphIndex_CYCLES_PASSIVE : impactGraphIndex_CYCLES_ACTIVE;
    this.impactTypeIndex = (this.plotLayoutIndex == -1) ? Impact_PASSIVE : Impact_ACTIVE;

    float scale = (viewLayout == 2) ? 1 : 0.65;
    this.plotImpact(0, 0 * this.view_S, scale * (100.0 * this.horizontalUnitScale * this.view_S), scale * (-1.0 * this.verticalUnitScale * this.view_S));

    TIME.beginDay = keep_TIME_BeginDay;
    this.dayIncrement = keep_STUDY_dayIncrement;
    this.daysMergedCount = keep_daysMergedCount;
    this.startDay = keep_STUDY_startDay;
    this.endDay = keep_STUDY_endDay;
    this.horizontalUnitScale = keep_STUDY_horizontalUnitScale;
    this.impactGraphIndex = keep_STUDY_impactGraphIndex;
    this.impactTypeIndex = keep_STUDY_impactTypeIndex;
  }


  // plotLayoutIndex == -3 : the schedule/Gantt layout - setupPlot_0()'s own
  // shape (one diagram on top, one plotHourly() of whatever parameter is
  // currently selected underneath, same sx_Plot/sy_Plot/y-offset
  // convention), with the Gantt chart (plotGantt(), below) standing in
  // for setupPlot_0()'s own top plotImpact() call, PLUS a third panel
  // above both: a "total solar on sphere" global impact diagram
  // (impactGraphIndex_GLOBAL_ACTIVE, plotImpact_global() - the same
  // hemisphere/sphere diagram setupPlot_1()'s/setupPlot_2()'s own
  // viewLayout==2 branches already draw), always shown rather than
  // tracking whatever impact graph happens to be selected elsewhere (an
  // explicit design choice, not an oversight - this layout's own fixed
  // point of reference, unlike the bottom plotHourly() panel which does
  // track the current selection). Unconditional (not itself a toggle),
  // same as every one of this layout's own other panels - "optional"
  // here means "additional to the schedule+parameter shape already
  // shipped", not a separate on/off switch.
  //
  // plotHourly() itself needs no change to show "whatever parameter is
  // currently selected" - it already reads the project's own
  // currentLayerId exactly as every other setupPlot_N()'s own
  // plotHourly() call does, so switching the Days:/parameter selector
  // changes this layout's own bottom plot the same way it would
  // setupPlot_0()'s.
  //
  // Both weather panels' own date window (TIME.beginDay/dayIncrement/
  // daysMergedCount/startDay/endDay - the same fields the Days:/Hours:
  // selectors at the bottom of the window themselves drive) is
  // temporarily overridden here to span exactly the schedule's own
  // date range (ganttDateRangeDays(), the same range the calendar strip
  // and the date-axis labels already use) before either panel draws,
  // same "temporarily override, then put back" convention
  // setupPlot_1()'s/setupPlot_2()'s own viewLayout==2 branches and
  // setupPlot_cycles() already use for impactGraphIndex/impactTypeIndex
  // just below. Without this, the weather panels would keep showing
  // whatever window the person last left the Days:/Hours: selectors on
  // - unconnected to this specific schedule's own dates, and easy to
  // misread as "the weather for this project" when it might be a
  // different month or a different averaging window entirely. One day
  // per column (dayIncrement=daysMergedCount=1) so every column is a
  // real calendar day, exactly matching the calendar strip's own
  // day-for-day classifyDayForDisplay() verdicts and the Gantt bars'
  // own day-level resolution. horizontalUnitScale (which sizes every
  // column to fit a fixed total plot width - renderFrame()'s own
  // "18.0 / (endDay - startDay)") is recomputed here too, for the same
  // reason: it's normally set once per frame from the default window,
  // before this override ever runs, so without recomputing it here a
  // schedule window wider than that default would just draw its extra
  // columns past the edge of the plot instead of shrinking to fit. Left
  // untouched (range == null) when there are no Activities to derive a
  // range from - plotGantt() itself already shows its own "No
  // Activities..." message for that same case, and there is nothing
  // sensible to align the weather panels to.
  void setupPlot_schedule () {
    int keep_TIME_beginDay = TIME.beginDay;
    float keep_dayIncrement = this.dayIncrement;
    int keep_daysMergedCount = this.daysMergedCount;
    int keep_startDay = this.startDay;
    int keep_endDay = this.endDay;
    float keep_horizontalUnitScale = this.horizontalUnitScale;

    float[] scheduleRange = ganttDateRangeDays();
    if (scheduleRange != null) {
      int dayFirst = (int) floor(scheduleRange[0]);
      int dayLast = max(dayFirst, (int) ceil(scheduleRange[1]) - 1);

      int[] firstYmd = new int[3];
      allActivities.ymdFromDays(dayFirst, firstYmd);
      TIME.beginDay = TIME.convert2Date(firstYmd[1], firstYmd[2]);
      // One day per column (dayIncrement==daysMergedCount==1, endDay ==
      // the real day span) only when the active data source is
      // day-resolution to begin with (live forecast/observation - the
      // handful of weeks these two actually cover). A climate-driven
      // schedule (GenerateClimateSeason, Use Climate Engineering/Climate
      // Typical Year) is already pooling many days together to classify
      // even ONE day (buildClimateMask()'s own Days Merged Count-wide
      // window, calendars.pde), and every OTHER reader of
      // dayIncrement/daysMergedCount in this file (computeWrappedDayIndex(),
      // drawDayHeader(), plotGantt()'s own date axis just below) already
      // treats "j" as a MERGED-WINDOW COLUMN INDEX, not a real day
      // index - it's j*dayIncrement that recovers the real day offset
      // (computeWrappedDayIndex()'s own first line), the same convention
      // "Day Increment 15" already relies on elsewhere (skin.svs) without
      // ever touching endDay itself, because those scripts' own endDay
      // is already a small, independently-set column count to begin
      // with. This schedule-driven override is the one place endDay
      // itself gets DERIVED (from the schedule's own real day span)
      // rather than left alone, and it was deriving it as though every
      // column were still one real day apart regardless of
      // dayIncrement - so plotHourly()'s own "for (j = startDay; j <
      // endDay; j++)" loop (this file) kept stepping 366 times across a
      // year-long project even once dayIncrement/daysMergedCount above
      // were fixed to 31, each of those 366 columns independently
      // re-pooling its own heavily-overlapping +/-15-day window instead
      // of the ~12 distinct, non-overlapping windows that same 31 is
      // meant to divide a year into (keep_daysMergedCount, whatever Days
      // Merged Count is actually set to, was simply being left out of
      // the loop-length math below, even once it stopped being thrown
      // away above). Dividing the real day span by dayIncrement here
      // too keeps the loop itself, not just the window width each
      // iteration of it pools, in proportion to that setting - the
      // handful of merged-window steps (~366/31 = 12 for the default
      // 31) it implies everywhere else it's read.
      boolean usingClimate = (currentDataSource == dataID_climateEngineering
        || currentDataSource == dataID_climateArchive
        || currentDataSource == dataID_climateTypicalYear);
      this.daysMergedCount = usingClimate ? max(keep_daysMergedCount, 1) : 1;
      this.dayIncrement = usingClimate ? this.daysMergedCount : 1;
      this.startDay = 0;
      int realDaySpan = max(dayLast - dayFirst, 0);
      this.endDay = usingClimate ? max(ceil(realDaySpan / this.dayIncrement), 1) : realDaySpan;

      // renderFrame() (viewport2D.pde) sets this.horizontalUnitScale from
      // this.endDay/this.startDay once per frame, BEFORE setupPlot()/
      // setupPlot_schedule() ever runs - so a startDay/endDay change made
      // here, alone, leaves every day column drawn at the pixel width
      // sized for the OLD (default) window. plotImpact()'s/plotHourly()'s
      // own sx_Plot is a fixed total span (18 horizontalUnitScale-units)
      // divided across however many columns are actually drawn, so with
      // the stale (narrower-window) scale still in effect, widening the
      // window here to more days than that scale was sized for just runs
      // the extra columns off the right edge of the plot instead of
      // shrinking all of them to fit - exactly what was happening before
      // this recompute was added. Recomputed with the exact same formula
      // renderFrame() itself uses, so this schedule's own (possibly much
      // wider or narrower) window is sized the same way the default
      // window already is every other frame.
      this.horizontalUnitScale = 18.0 / float(max(this.endDay - this.startDay, 1));
    }

    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;
    float sy_Plot = -1.0 * this.verticalUnitScale * this.view_S;

    // plotGantt()'s own box width is otherwise unrelated to sx_Plot - it
    // reserves its first 28% (labelW, plotGantt()'s own local constant)
    // for row labels before its date axis even starts, so a plain
    // width match would still leave the two axes different widths.
    // Deriving ganttPlotW/ganttX from sx_Plot instead makes plotGantt()'s
    // axis (from local x=labelW to x=plotW) span exactly the same
    // [0, totalSpan] this layout's own day columns already use above
    // and below it, with day boundaries lined up across all three
    // panels - at the cost of the row-label column itself now sitting
    // left of x=0, in the same horizontal territory the temperature/
    // impact panels' own y-axis labels occupy (on a different row, so
    // nothing actually overlaps).
    float totalSpan = (this.endDay - this.startDay) * sx_Plot;
    float ganttPlotW = totalSpan / 0.72;
    float ganttX = -0.28 * ganttPlotW;

    if (viewLayout == 2) {
      // Enlarged view - the STUDY plot board has the whole window, so
      // plotImpact()'s own solar-on-sphere panel (optional - only drawn
      // here, never in the default/narrow case below) and plotGantt()
      // itself both draw at their natural, uncompressed size, with
      // plotHourly() positioned from plotGantt()'s own RETURN value
      // (the actual bottom Y_plot it drew to - this function's own
      // plotH argument is never read for anything else, see its header
      // comment) so the two stacked panels never overlap regardless of
      // how many WBS/Activities the project ends up with.
      int keep_impactGraphIndex = this.impactGraphIndex;
      int keep_impactTypeIndex = this.impactTypeIndex;
      this.impactGraphIndex = impactGraphIndex_GLOBAL_ACTIVE;
      this.plotImpact(0, -450 * this.view_S, sx_Plot, sy_Plot);
      this.impactGraphIndex = keep_impactGraphIndex;
      this.impactTypeIndex = keep_impactTypeIndex;

      // Raised from -150 (measured against a rendered frame: that left
      // a roughly 100px-tall fully blank band between plotImpact()'s
      // own sun-path panel above and this board's own date axis -
      // requested: use that dead space as drawing room for the Gantt
      // board itself rather than leaving it empty) - shifting the
      // whole board (and, via ganttContentH below, plotHourly() under
      // it too) up by the same amount, in effect pushing that
      // reclaimed space down to the BOTTOM of this layout's fixed
      // camera framing, where rowH (plotGantt(), this file) can
      // actually spend it.
      float ganttY = -240 * this.view_S;
      float ganttContentH = this.plotGantt(ganttX, ganttY, ganttPlotW, 0);

      // plotHourly()'s own y_Plot is its DATA area's anchor, not its
      // visual top - drawTimeGrid()'s own day-header row
      // (drawDayHeader(), this file) draws ABOVE that anchor, same as
      // drawColumnRangeTitle()'s own title row above that again, so
      // plain "end of Gantt + a small gap" still let that header row
      // collide with the Gantt's own last rows. 160*view_S clears both
      // (drawDayHeader()'s own "1.4*sx_Plot/horizontalUnitScale" offset
      // above y_Plot, which reduces to 140*view_S regardless of
      // horizontalUnitScale, plus a visible gap). A second, merged-
      // window "+/-Ndays" line (drawDayHeader()'s own daysMergedCount>1
      // case, printed one text line - 20*view_S - above the plain date
      // line) needs that much extra clearance again, or that line
      // collides with whatever is directly above it instead.
      float hourlyMargin = (160 + ((this.daysMergedCount > 1) ? 20 : 0)) * this.view_S;
      this.plotHourly(0, ganttY + ganttContentH + hourlyMargin, sx_Plot, sy_Plot);
    } else {
      // Default (non-enlarged) view - the regular 2D+3D+Map quarter-
      // pane split, with roughly half the vertical room the enlarged
      // case above gets. plotImpact()'s own solar-on-sphere panel is
      // dropped here entirely (requested: that panel is optional, and
      // belongs to the enlarged view only - there's no room left for a
      // third stacked panel on top of both the Gantt and the
      // temperature graph in this narrower pane), and plotHourly()
      // stays at the exact same fixed y every OTHER layout's own
      // non-enlarged case already uses (150*view_S - see
      // setupPlot_0()'s own non-enlarged plotHourly() call, for
      // instance) rather than following plotGantt()'s own return value
      // the way the enlarged branch above does - so the temperature
      // graph never moves regardless of how this board's own row count
      // changes, and plotGantt() itself has to compress (its own plotH
      // argument, read for exactly this when it's > 0 - see that
      // function's own header comment) to fit whatever fixed budget is
      // actually left above it instead.
      float hourlyY = 150 * this.view_S;
      // Same clearance the enlarged branch's own hourlyMargin reserves
      // (including its own extra daysMergedCount>1 line), just
      // subtracted from a fixed budget here instead of added to a
      // dynamic one.
      float hourlyMargin = (160 + ((this.daysMergedCount > 1) ? 20 : 0)) * this.view_S;
      // This pane's own vertical half-extent (dY/2, in view_S-scaled
      // "unit" space) is roughly half of the enlarged case's - -450 (the
      // enlarged branch's own plotImpact-era anchor one screen up) sits
      // well past that budget here, which let the Gantt board draw up
      // and out of this pane entirely, over whatever the map/3D panes
      // draw above it (discovered from a rendered frame, not visible in
      // local/logical unit arithmetic alone - view_S itself is set from
      // dX, same in both views, so a Y offset tuned for the enlarged
      // view's own FULL dY carries over unchanged into this pane's own
      // HALF dY instead of shrinking with it). -280 keeps a visible
      // margin inside that same half-extent, the same way setupPlot_0()'s
      // own default-view anchors (-150/+150) already stay well inside it.
      float ganttY = -280 * this.view_S;
      float ganttBudgetH = (hourlyY - hourlyMargin) - ganttY;
      this.plotGantt(ganttX, ganttY, ganttPlotW, ganttBudgetH);
      this.plotHourly(0, hourlyY, sx_Plot, sy_Plot);
    }

    TIME.beginDay = keep_TIME_beginDay;
    this.dayIncrement = keep_dayIncrement;
    this.daysMergedCount = keep_daysMergedCount;
    this.startDay = keep_startDay;
    this.endDay = keep_endDay;
    this.horizontalUnitScale = keep_horizontalUnitScale;
  }

  // plotLayoutIndex == -4 : the schedule-ONLY layout - exactly
  // setupPlot_schedule()'s own calendar/date-window override (the same
  // ganttDateRangeDays()-derived TIME.beginDay/dayIncrement/
  // daysMergedCount/startDay/endDay/horizontalUnitScale swap, restored
  // the same way afterward - duplicated rather than shared, same as
  // setupPlot_cycles()'s own independent keep/restore block just above,
  // so this layout stays self-contained like every other setupPlot_N()
  // here), but handing plotGantt() this pane's own FULL canonical
  // extent - the same -450..450 (enlarged) / -150..150 (default)
  // bounds setupPlot_0()'s/setupPlot_1()'s own anchors already treat as
  // this pane's whole usable span - rather than setupPlot_schedule()'s
  // own narrower, Gantt-specific offsets (-240/-280), which were tuned
  // to leave room for the global-impact panel above and the hourly
  // panel below that THIS layout drops entirely.
  //
  // Requested: a dedicated layout for when the WBS/Activity list itself
  // has enough rows that plotLayoutIndex==-3's own, much smaller Gantt
  // budget compresses them past legibility (plotGantt()'s own
  // plotH>0 branch, this file, shrinks every row/bar/label together to
  // fit whatever budget it's given, down to a small nonzero floor
  // purely to keep that division sane - not a legibility target). This
  // layout has nothing else on the pane competing for room, so the
  // budget handed to plotGantt() here is roughly 3x (enlarged) /
  // slightly wider (default) than plotLayoutIndex==-3's own, letting
  // rows stay at their natural, uncompressed size for far longer before
  // that same graceful-shrink kicks in at all.
  void setupPlot_schedule_full () {
    int keep_TIME_beginDay = TIME.beginDay;
    float keep_dayIncrement = this.dayIncrement;
    int keep_daysMergedCount = this.daysMergedCount;
    int keep_startDay = this.startDay;
    int keep_endDay = this.endDay;
    float keep_horizontalUnitScale = this.horizontalUnitScale;

    float[] scheduleRange = ganttDateRangeDays();
    if (scheduleRange != null) {
      int dayFirst = (int) floor(scheduleRange[0]);
      int dayLast = max(dayFirst, (int) ceil(scheduleRange[1]) - 1);

      int[] firstYmd = new int[3];
      allActivities.ymdFromDays(dayFirst, firstYmd);
      TIME.beginDay = TIME.convert2Date(firstYmd[1], firstYmd[2]);
      boolean usingClimate = (currentDataSource == dataID_climateEngineering
        || currentDataSource == dataID_climateArchive
        || currentDataSource == dataID_climateTypicalYear);
      this.daysMergedCount = usingClimate ? max(keep_daysMergedCount, 1) : 1;
      this.dayIncrement = usingClimate ? this.daysMergedCount : 1;
      this.startDay = 0;
      int realDaySpan = max(dayLast - dayFirst, 0);
      this.endDay = usingClimate ? max(ceil(realDaySpan / this.dayIncrement), 1) : realDaySpan;
      this.horizontalUnitScale = 18.0 / float(max(this.endDay - this.startDay, 1));
    }

    // Same labelW/axis-matching derivation setupPlot_schedule() itself
    // uses (that function's own header comment explains why plotGantt()'s
    // box width can't just match sx_Plot directly).
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;
    float totalSpan = (this.endDay - this.startDay) * sx_Plot;
    float ganttPlotW = totalSpan / 0.72;
    float ganttX = -0.28 * ganttPlotW;

    if (viewLayout == 2) {
      // Enlarged view's own full, canonical pane extent (-450..450,
      // setupPlot_0()'s/setupPlot_1()'s own anchors) - nothing else
      // drawn on this pane for this layout, so the whole 900*view_S
      // span is this board's budget alone.
      float ganttY = -450 * this.view_S;
      this.plotGantt(ganttX, ganttY, ganttPlotW, 900 * this.view_S);
    } else {
      // Default/narrow view's own full, canonical pane extent
      // (-150..150, same anchors setupPlot_0()'s own non-enlarged
      // branch uses for its single impact panel) - again the whole
      // 300*view_S span, uncontested.
      float ganttY = -150 * this.view_S;
      this.plotGantt(ganttX, ganttY, ganttPlotW, 300 * this.view_S);
    }

    TIME.beginDay = keep_TIME_beginDay;
    this.dayIncrement = keep_dayIncrement;
    this.daysMergedCount = keep_daysMergedCount;
    this.startDay = keep_startDay;
    this.endDay = keep_endDay;
    this.horizontalUnitScale = keep_horizontalUnitScale;
  }

  // One color per classifyDayForDisplay() (calendars.pde) reason -
  // DISPLAY_WORKING returns null (nothing drawn; an ordinary day is
  // just the plot's own background, not a fill color of its own).
  // DISPLAY_WEEKEND/HOLIDAY/CLIMATE_SEASON/FORECAST_BLOCK share one
  // warm (yellow -> gold -> amber) ramp, increasingly saturated with
  // how current/severe the reason is - deliberately kept inside muted
  // yellow/amber territory (nowhere near true red or true orange)
  // specifically so it can never be confused with this same chart's
  // own critical-path bar red (200,60,60) or Resource-Overallocation
  // tick orange (200,120,0), both drawn in this same plot.
  // DISPLAY_SEASON_CONFLICT is a distinct warm hue outside that ramp
  // (a muted maroon-brown) - a different KIND of situation (seasons
  // disagreeing), not a more-severe step on the same ramp.
  // DISPLAY_FORECAST_CLEAR is a cool green, deliberately the one
  // non-warm color here - the live forecast actively vouching this day
  // is clear reads as the opposite of every warm/blocking state, not a
  // milder version of one.
  color scheduleDisplayColor (int reason) {
    if (reason == Calendars.DISPLAY_WEEKEND) return color(255, 245, 200);
    if (reason == Calendars.DISPLAY_HOLIDAY) return color(255, 222, 140);
    if (reason == Calendars.DISPLAY_CLIMATE_SEASON) return color(226, 176, 88);
    if (reason == Calendars.DISPLAY_FORECAST_BLOCK) return color(176, 118, 40);
    if (reason == Calendars.DISPLAY_SEASON_CONFLICT) return color(120, 70, 60);
    if (reason == Calendars.DISPLAY_FORECAST_CLEAR) return color(120, 195, 140);
    return 0; // DISPLAY_WORKING - never actually drawn, see plotGantt()'s own strip loop
  }

  // One short label per classifyDayForDisplay() (calendars.pde) reason -
  // same one-reason-per-line structure as scheduleDisplayColor() just
  // above, so a new reason added there is a reminder to add its label
  // here too. DISPLAY_WORKING returns "" (nothing printed - an ordinary
  // day gets no strip rect from scheduleDisplayColor() either, so no
  // label has anywhere to sit).
  String scheduleDisplayLabel (int reason) {
    if (reason == Calendars.DISPLAY_WEEKEND) return "Weekend";
    if (reason == Calendars.DISPLAY_HOLIDAY) return "Holiday";
    if (reason == Calendars.DISPLAY_CLIMATE_SEASON) return "Climate Season";
    if (reason == Calendars.DISPLAY_FORECAST_BLOCK) return "Forecast Block";
    if (reason == Calendars.DISPLAY_SEASON_CONFLICT) return "Season Conflict";
    if (reason == Calendars.DISPLAY_FORECAST_CLEAR) return "Forecast Clear";
    return "";
  }

  // Truncates a row label (with a trailing "…") to fit within maxW
  // pixels at this.graphics' own CURRENT textSize - plotGantt()'s own
  // row-label column (labelW, just below) sits mostly to the LEFT of
  // this whole board's own local x=0 (ganttX's own header comment in
  // setupPlot_schedule() explains why: aligning the date axis with the
  // weather panels' above/below it pushes the label column into
  // negative local-x territory), and a long WBS/Activity name (often
  // 40+ characters, this script's own longest with its "(N%)"
  // completion suffix included) drawn at its own natural width
  // overflows that column by far more than a short axis-value label
  // (the only other text sharing that same territory, drawTimeGrid()'s
  // own y-axis numbers) ever would - left untruncated, most of a long
  // name's own text fell entirely off whatever's actually visible,
  // leaving only its last few characters in view. Caller measures its
  // OWN available width (maxW) from whatever it actually knows about
  // this row - here, the distance from this row's own indent to
  // axisX0, since that is this column's own declared budget even
  // though only part of it, in turn, ends up on-screen. Removes one
  // character at a time rather than computing a split position
  // directly, since textWidth() is itself irregular per character
  // (kerning, variable-width glyphs) - cheap enough for a row count
  // this script's own scale actually reaches.
  String truncateToWidth (String s, float maxW) {
    if (this.graphics.textWidth(s) <= maxW) return s;
    String ellipsis = "…";
    for (int n = s.length() - 1; n > 0; n--) {
      String candidate = s.substring(0, n) + ellipsis;
      if (this.graphics.textWidth(candidate) <= maxW) return candidate;
    }
    return ellipsis;
  }


  // Draws the same project-wide Activity timeline drawScheduleGanttTab()
  // (uiRollout.pde) draws on the Schedule tab, onto this.graphics as a
  // plot board instead of the rollout panel - same bars/As-Of
  // line/overallocation ticks/dependency arrows, all read from the
  // exact same scheduleGantt.pde data layer, plus one addition that
  // tab doesn't have yet: a thin calendar/weather-reason strip along
  // the axis (classifyDayForDisplay(), calendars.pde), always read
  // from the project's own DEFAULT Calendar (allDefaultCalendarIndex) -
  // a single SHARED strip rather than one per Activity's own possibly-
  // different Calendar, same simplification this layout's own design
  // discussion settled on.
  //
  // Read-only, recomputed fresh every call - no selection, no click
  // handling, no mutation of anything, same "just a plot" stance every
  // other setupPlot_N() plot already takes (unlike the rollout tab's
  // own row-click-to-select behavior, which belongs to an on-screen
  // panel, not a world-placed board).
  // Returns the actual content height this call drew, in the SAME
  // local units Y_plot itself accumulates in below (plotH, unlike
  // every other plot_N() function's own plotW/plotH pair, was never
  // actually read anywhere past the two early-exit messages just below -
  // every row/strip/line position comes from Y_plot's own running
  // total, which grows with however many WBS/Activity rows the project
  // actually has, not from this argument) - so a caller that needs to
  // place something else below this board (setupPlot_schedule()'s own
  // plotHourly() call, just below this function) positions it from
  // THIS return value instead of a guessed plotH, and never overlaps
  // this board regardless of how many rows it ends up drawing.
  float plotGantt (float x_Plot, float y_Plot, float plotW, float plotH) {
    this.graphics.pushMatrix();
    this.graphics.translate(x_Plot, y_Plot);

    float[] range = ganttDateRangeDays();
    if (range == null) {
      this.graphics.fill(0);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(20 * this.view_S);
      this.graphics.text("No Activities have Planned Start/Finish set yet.", plotW / 2.0, plotH / 2.0);
      this.graphics.popMatrix();
      return plotH;
    }

    ArrayList<ScheduleExplorerRow> rows = buildGanttRows();
    if (rows.size() == 0) {
      this.graphics.fill(0);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(20 * this.view_S);
      this.graphics.text("No WBS or Activities yet.", plotW / 2.0, plotH / 2.0);
      this.graphics.popMatrix();
      return plotH;
    }

    float labelW = 0.28 * plotW;
    float axisX0 = labelW;
    float axisX1 = plotW;
    float axisW = axisX1 - axisX0;
    if (axisW < 10 * this.view_S) axisW = 10 * this.view_S; // degenerate-narrow-plot guard, same spirit as ganttXFraction()'s own span<=0 guard

    float Y_plot = 0;

    // dayFirst/dayLast - every whole calendar day the axis spans,
    // needed both by the per-day date labels just below and by the
    // calendar-reason strip's own run-length loop further down.
    int dayFirst = (int) floor(range[0]);
    int dayLast = max(dayFirst, (int) ceil(range[1]) - 1);

    // Per-day date axis labels - one per day (thinned with the exact
    // same spacing rule, and the same "+/-N days" merged-window suffix,
    // drawDayHeader() (this file) uses for the weather/impact panels'
    // own day columns above/below this board), printed with
    // TIME.getDayText() so the wording matches those panels exactly
    // rather than this board's own "yyyy-MM-dd" format - setupPlot_
    // schedule() already points TIME.beginDay/dayIncrement at this same
    // axis window before calling plotGantt(), so the day-index formula
    // below (d - dayFirst) is exactly drawDayHeader()'s own "j" for day d.
    //
    // Positioned on a day-pitch computed straight from axisW/(dayLast-
    // dayFirst) - the same integer day count setupPlot_schedule() built
    // sx_Plot/totalSpan/ganttPlotW from - rather than through
    // ganttXFraction(d, range) (range's own min/max come from the
    // Activities' actual, possibly-fractional, Schedule/Baseline times,
    // a fraction of a day off whatever integer-day span sx_Plot was
    // sized for); that small a mismatch is invisible on bars, but
    // compounds visibly over many day labels, crowding them slightly
    // tighter than drawDayHeader()'s own identical-content labels below.
    Y_plot += 25 * this.view_S;
    this.graphics.fill(0);
    this.graphics.textAlign(CENTER, CENTER);
    this.graphics.textSize(20 * this.view_S);
    float sxDay = axisW / max(dayLast - dayFirst, 1);
    // Thinned directly from each label's own measured pixel width
    // against sxDay, rather than through horizontalUnitScale (tuned for
    // drawDayHeader()'s own axis, sized off the live schedule's own
    // fixed day count - not this one, which widens whenever a Baseline
    // sits outside the live schedule's own range, same as the project's
    // own "Site Survey and Clearing" baseline above): on a widened
    // range, horizontalUnitScale alone could still read as "zoomed in
    // enough for every day," printing every label even though sxDay
    // itself has shrunk and they'd now overlap. Two samples (first and
    // last day in range) rather than one, so a span crossing a
    // longer-named month still measures a representative worst case.
    float sampleLabelW = max(
      this.graphics.textWidth(TIME.getDayText(286 + TIME.beginDay)),
      this.graphics.textWidth(TIME.getDayText((dayLast - dayFirst) + 286 + TIME.beginDay))
    );
    int dayStep = max(1, ceil(sampleLabelW * 1.15 / sxDay));
    for (int d = dayFirst; d <= dayLast; d++) {
      if (((d - dayFirst) % dayStep) != 0 && d != dayLast) continue; // thinned out, except the last day is always kept
      float x = axisX0 + (d - dayFirst + 0.5) * sxDay;
      this.graphics.text(TIME.getDayText((d - dayFirst) + 286 + TIME.beginDay), x, Y_plot - 14 * this.view_S);
      if (this.daysMergedCount > 1) {
        this.graphics.text(("±" + int(this.daysMergedCount / 2) + TIME.WORDS[2][activeLanguage] + "s"), x, Y_plot + 2 * this.view_S);
      }
    }

    this.graphics.strokeWeight(1);
    this.graphics.stroke(120);
    this.graphics.line(axisX0, Y_plot, axisX1, Y_plot);

    // Calendar/weather-reason strip - one shared band, the project
    // default Calendar's own classifyDayForDisplay() verdict for every
    // whole calendar day spanning the axis range, drawn as one filled
    // rect per contiguous same-reason run rather than one rect per day
    // (a long project can easily span thousands of days - a run-length
    // pass keeps this a handful of rects, not thousands). A day
    // classified DISPLAY_WORKING draws nothing at all - the plot's own
    // background shows through, same as every other library/background
    // day on this axis.
    float stripY0 = Y_plot + 3 * this.view_S;
    float stripH = 14 * this.view_S; // thickened from 5*view_S so the color band reads clearly next to the now-larger day/period labels around it
    // One data-day per whole-day interval [d, d+1) overlapping the
    // axis range - dayFirst..dayLast inclusive - run-length-merged into
    // one rect per contiguous same-reason stretch rather than one rect
    // per day (a multi-year project can span thousands of days). The
    // sentinel past dayLast (runReason + 1, guaranteed to differ from
    // whatever runReason actually is, DISPLAY_WORKING==0 included)
    // forces the final run to flush unconditionally. dayFirst/dayLast
    // were already computed above, for the per-day date axis labels.
    // Every labeled run's own name is printed below its rect, centered
    // within that run's own span - scheduleDisplayLabel() (just above
    // scheduleDisplayColor()) is the one function both this loop and
    // any future caller draw these names from, so every "day window"
    // gets the same name wherever it's printed, in the same text
    // format (size/fill) the date-range labels above this strip
    // already use (the "schedule text too small" fix).
    float stripLabelY = stripY0 + stripH + 13 * this.view_S;
    this.graphics.textSize(20 * this.view_S);
    this.graphics.textAlign(CENTER, CENTER);
    int runStart = dayFirst;
    int runReason = allCalendars.classifyDayForDisplay(allDefaultCalendarIndex, dayFirst);
    // Every run's own rect is still filled immediately, below, in this
    // one left-to-right walk - only each run's own LABEL is deferred,
    // collected here instead (two parallel lists, WEEKEND's own runs
    // kept apart from every other reason's), so the two label-placement
    // passes further below can give WEEKEND - by far the most frequent
    // reason, and the one every other reason already implies isn't a
    // plain working day without needing its own repeated caption - the
    // LOWEST placement priority instead of whichever rect a plain
    // left-to-right sweep happened to reach first. A year-long
    // project's own compressed date axis packs far more alternating
    // runs into the same width than the ~17-day scripts this strip was
    // first built against ever did, where a single greedy sweep was
    // still fine - dense enough here that "Weekend" (recurring roughly
    // weekly) would otherwise claim almost every gap first and crowd
    // out the rarer, more informative "Freeze Risk"/"Heat Risk"/
    // "Holiday"/etc. labels this whole feature exists to show.
    ArrayList<float[]> weekendRunX = new ArrayList<float[]>();
    ArrayList<float[]> otherRunX = new ArrayList<float[]>();
    ArrayList<String> otherRunLabel = new ArrayList<String>();
    for (int d = dayFirst + 1; d <= dayLast + 1; d++) {
      int reason = (d <= dayLast) ? allCalendars.classifyDayForDisplay(allDefaultCalendarIndex, d) : (runReason + 1);
      if (reason != runReason) {
        if (runReason != Calendars.DISPLAY_WORKING) {
          float x0 = axisX0 + ganttXFraction(runStart, range) * axisW;
          float x1 = axisX0 + ganttXFraction(d, range) * axisW;
          this.graphics.noStroke();
          this.graphics.fill(scheduleDisplayColor(runReason));
          this.graphics.rect(x0, stripY0, max(x1 - x0, 1), stripH);
          if (runReason == Calendars.DISPLAY_WEEKEND) {
            weekendRunX.add(new float[]{x0, x1});
          } else {
            otherRunX.add(new float[]{x0, x1});
            otherRunLabel.add(scheduleDisplayLabel(runReason));
          }
        }
        runStart = d;
        runReason = reason;
      }
    }
    this.graphics.fill(0);
    // Pass 1: every non-WEEKEND run's own label, in date order, hidden
    // only against ANOTHER SUCH label already drawn just before it
    // (lastLabelRightX) - unchanged from a plain greedy left-to-right
    // sweep, since this pass alone is exactly that.
    float lastLabelRightX = Float.NEGATIVE_INFINITY;
    ArrayList<float[]> claimedX = new ArrayList<float[]>();
    for (int i = 0; i < otherRunX.size(); i++) {
      float[] xs = otherRunX.get(i);
      float labelCenterX = (xs[0] + xs[1]) / 2.0;
      float labelHalfW = this.graphics.textWidth(otherRunLabel.get(i)) / 2.0;
      if (labelCenterX - labelHalfW > lastLabelRightX) {
        this.graphics.text(otherRunLabel.get(i), labelCenterX, stripLabelY);
        lastLabelRightX = labelCenterX + labelHalfW;
        claimedX.add(new float[]{labelCenterX - labelHalfW, lastLabelRightX});
      }
    }
    // Pass 2: "Weekend" labels fill in whatever gaps pass 1 left -
    // hidden against EVERY label pass 1 already claimed (not just its
    // own immediately preceding "Weekend", the way pass 1's own
    // single-tracker check works), since a "Weekend" run sitting
    // between two labeled non-WEEKEND runs can otherwise still overlap
    // one of them despite never colliding with another "Weekend".
    String weekendLabel = scheduleDisplayLabel(Calendars.DISPLAY_WEEKEND);
    float weekendHalfW = this.graphics.textWidth(weekendLabel) / 2.0;
    lastLabelRightX = Float.NEGATIVE_INFINITY;
    for (float[] xs : weekendRunX) {
      float labelCenterX = (xs[0] + xs[1]) / 2.0;
      float left = labelCenterX - weekendHalfW;
      float right = labelCenterX + weekendHalfW;
      if (left <= lastLabelRightX) continue;
      boolean collides = false;
      for (float[] c : claimedX) {
        if (left < c[1] && right > c[0]) { collides = true; break; }
      }
      if (collides) continue;
      this.graphics.text(weekendLabel, labelCenterX, stripLabelY);
      lastLabelRightX = right;
    }
    Y_plot = stripLabelY + 12 * this.view_S;

    // As-Of Date marker - label text sized the same as the calendar-
    // reason strip's own labels just above it (20*view_S, "Weekend"/
    // "Forecast Block"/etc.), not a smaller size of its own, so the
    // two read as one consistent row of captions rather than the
    // As-Of one looking undersized next to them. The line itself
    // (asOfLineX/asOfLineTop, carried past this block) is drawn once
    // the row loop below has run, not here - this point is only this
    // line's own TOP; its actual bottom depends on how many WBS/
    // Activity rows the project ends up with, same reason
    // plotGantt()'s own header comment gives for reading
    // ganttContentH back from this function rather than it being
    // known in advance.
    float asOfLineX = 0;
    boolean drawAsOfLine = (scheduleAsOfDate != 0);
    if (drawAsOfLine) {
      asOfLineX = axisX0 + ganttXFraction(scheduleAsOfDate, range) * axisW;
      this.graphics.strokeWeight(1);
      this.graphics.stroke(0, 0, 200);
      this.graphics.line(asOfLineX, Y_plot, asOfLineX, Y_plot + 6 * this.view_S);
      this.graphics.fill(0, 0, 200);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(20 * this.view_S);
      this.graphics.text("As-Of", asOfLineX, Y_plot + 16 * this.view_S);
      Y_plot += 26 * this.view_S;
    }

    // Resource Overallocation day-ticks, same as drawScheduleGanttTab()'s own -
    // resourceOverallocationResult/criticalPathResult are UI_rollout's
    // own cached fields (uiRollout.pde), not STUDY's - the Schedule tab
    // is where "Check Resource Overallocation"/"Compute Critical Path"
    // actually run and cache their result, so this plot reads the same
    // shared cache rather than keeping (or ever recomputing) its own.
    ArrayList<Integer> overDays = ganttOverallocatedDaysFlat(UI_rollout.resourceOverallocationResult);
    for (int d : overDays) {
      if (d < range[0] || d > range[1]) continue;
      float tickX = axisX0 + ganttXFraction(d, range) * axisW;
      this.graphics.strokeWeight(2);
      this.graphics.stroke(200, 120, 0);
      this.graphics.line(tickX, Y_plot, tickX, Y_plot + 5 * this.view_S);
    }
    if (overDays.size() > 0) Y_plot += 9 * this.view_S;

    Y_plot += 6 * this.view_S;
    float asOfLineTop = Y_plot; // the row area's own top - where the As-Of split line (drawn after the row loop below, once its own bottom is known too) actually starts

    float[] rowCenterY = new float[allActivities.num];
    boolean[] rowHasBar = new boolean[allActivities.num];
    // Each Activity's own bar geometry, filled in as the row loop below
    // draws it - kept around afterward so the label pass that follows
    // the loop (this board's own Activity names, now drawn above their
    // bar rather than on/beside it) can check each candidate label
    // against every OTHER Activity's own bar on this whole board, not
    // just rows visited so far.
    float[] barX0 = new float[allActivities.num];
    float[] barX1 = new float[allActivities.num];
    float[] barY0 = new float[allActivities.num];
    float[] barY1 = new float[allActivities.num];
    // Where a label should actually start measuring its own "above" gap
    // from - the bar's own top edge, UNLESS this row also carries a
    // Baseline 2 outline box (drawn directly above the bar itself, see
    // below), in which case it's that box's own top edge instead - so a
    // label never starts out guaranteed to overlap a box this same row
    // already drew for itself.
    float[] barTopForLabel = new float[allActivities.num];

    // plotH, unused everywhere else in this function (this function's
    // own header comment explains why: every OTHER position comes from
    // Y_plot's own running total, not a guessed height) - its one job
    // is this: when a caller actually has a fixed height budget to fit
    // inside (plotH > 0 - setupPlot_schedule()'s own default/non-
    // enlarged case, which keeps plotHourly() fixed in place rather
    // than following this function's own return value the way the
    // enlarged case does), every row/bar/label/connector size below
    // (rowH, barH, every font size, every padding) scales down together
    // by vS in place of this.view_S, so the whole board actually fits
    // that budget instead of running past it - down to a 50% floor, so
    // a very tall project's rows never shrink past legibility. The
    // calendar-strip header above this point is deliberately NOT
    // rescaled - Y_plot already holds exactly how much of plotH that
    // fixed-size header consumed, so what's left (avail) is this budget
    // divided across the rows themselves only.
    // No hard legibility floor here (there used to be one, clamping vS
    // to never go below 50% of this.view_S) - with enough WBS/Activity
    // rows (this layout's own calendar-strip example script, a ~year-
    // long project, builds 22 of them) even that 50%-floor-compressed
    // height still ran well past avail, overflowing out of this budget
    // and over whatever plotHourly() itself draws directly below it
    // (setupPlot_schedule()'s own non-enlarged branch, this file) -
    // exactly the dead giveaway a fixed floor like that always risks:
    // "never shrink past legibility" quietly wins over "actually fit
    // the caller's own budget" once a project has enough rows, instead
    // of failing loudly. Fitting the budget is the whole reason a
    // caller passes plotH>0 in the first place (this function's own
    // header comment), so letting rows shrink as far as actually
    // needed - down to a small nonzero floor purely to keep this
    // division sane, not a legibility target - is what keeps that
    // promise instead of breaking it silently.
    float vS = this.view_S;
    if (plotH > 0 && rows.size() > 0) {
      float avail = plotH - Y_plot;
      float naturalRowH = 24 * this.view_S;
      float fitRowH = avail / rows.size();
      if (avail > 0 && fitRowH < naturalRowH) {
        vS = this.view_S * max(fitRowH / naturalRowH, 0.05);
      }
    }

    float barH = 10 * vS;
    float rowH = 24 * vS; // raised from 20 (now that ganttY, setupPlot_schedule(), reclaims the dead space that used to sit above this whole board) when vS == this.view_S (the enlarged view's own unconstrained case) - scaled down with everything else above via vS when a caller is fitting this into a fixed budget instead

    // Every left-column row label actually drawn below (WBS/bucket rows,
    // plus any Activity with no live bar to put its own name on
    // instead) - kept around the same way the bar geometry above is,
    // so the Activity-name label pass that follows the row loop can
    // avoid colliding with THESE too, not just with other bars: a
    // label placed directly above a bar that sits right under a WBS
    // row would otherwise read right on top of that row's own name.
    int leftLabelCount = 0;
    float[] leftLabelX0 = new float[rows.size()];
    float[] leftLabelX1 = new float[rows.size()];
    float[] leftLabelY0 = new float[rows.size()];
    float[] leftLabelY1 = new float[rows.size()];
    this.graphics.textSize(20 * vS); // every row label and bar label on this board shares this one size, so this single ascent/descent measurement (textLineH, below) holds for all of them
    float textLineH = this.graphics.textAscent() + this.graphics.textDescent();

    CriticalPathResult cp = UI_rollout.criticalPathResult;

    for (ScheduleExplorerRow row : rows) {
      float rowY0 = Y_plot;
      Y_plot += rowH;
      float rowYc = rowY0 + rowH / 2.0;

      float indent = row.depth * 12 * vS;
      // Font size matches every other text on this board (20*view_S -
      // the calendar-strip labels, the date axis, "As-Of") rather than
      // its own smaller size - requested: these were reading small
      // next to the rest. Only WBS/bucket rows are actually drawn in
      // this left-side column now - an Activity's own name moves onto
      // (or beside, when its own bar is too narrow) its bar itself,
      // just below, instead of competing with every WBS name for the
      // same cramped column (requested too: keep the WBS tree on the
      // left, move Activity names onto their own bars).
      if (!row.kind.equals("activity")) {
        this.graphics.fill(color(90));
        this.graphics.textSize(20 * vS);
        // Right-aligned, ending just before the date axis (axisX0),
        // rather than left-aligned starting at this row's own indent -
        // indent sits in the same deeply-negative local-x territory
        // axisX0's own header comment (plotGantt()'s own x_Plot
        // argument, -0.28 of its box width, set in
        // setupPlot_schedule()) explains the whole label column was
        // pushed into to align this board's date axis with the
        // weather panels' above/below it, so text drawn there never
        // reached the actually-visible part of the window at all
        // (confirmed against a rendered frame of this very script: a
        // debug marker at local x=0 never appeared anywhere in the
        // output, while one near axisX0 landed on-screen as expected) -
        // only text ending close to axisX0 itself has any chance of
        // landing in view. Truncated (truncateToWidth(), just above)
        // to roughly the fraction of this whole labelW column that
        // camera actually shows on screen at its own default zoom -
        // about 0.30 of labelW (axisX0's own value), the same rendered
        // frame's own measurement - rather than labelW's own full
        // width, which still overflows well past the window's own
        // left edge even right-aligned (this function has no way to
        // read the camera's own actual zoom/pan to measure this
        // exactly, hence a measured constant rather than a derived
        // one).
        float availLabelW = max(axisX0 * 0.30 - indent, 40 * vS);
        this.graphics.textAlign(RIGHT, CENTER);
        String shownWbs = truncateToWidth(row.label, availLabelW);
        this.graphics.text(shownWbs, axisX0 - 6 * vS - indent, rowYc);
        leftLabelX1[leftLabelCount] = axisX0 - 6 * vS - indent;
        leftLabelX0[leftLabelCount] = leftLabelX1[leftLabelCount] - this.graphics.textWidth(shownWbs);
        leftLabelY0[leftLabelCount] = rowYc - textLineH / 2.0;
        leftLabelY1[leftLabelCount] = rowYc + textLineH / 2.0;
        leftLabelCount++;
        continue;
      }
      int a = row.index;

      // Baseline bars - thin, unfilled outlines behind the live bar.
      // Each one's own x0/x1/y are kept (b1HasBar etc.) so that, once
      // the live bar below is drawn too, a thin horizontal "variance"
      // line can bridge whichever edge (start and/or finish) has
      // actually slipped between the baseline and the live schedule -
      // this layout's own baseline-divergence Activity (Install
      // Hyperboloid Facade Shell, this file's header comment) is
      // exactly the case this is for. Baseline 1 sits UNDER its own
      // row's live bar (requested: baseline reference lines read more
      // naturally directly beneath the activity they belong to than
      // above it) and Baseline 2 above, so the two still stay visually
      // distinct from one another if a row ever carries both at once.
      boolean b1HasBar = false;
      float b1x0 = 0, b1x1 = 0, b1y = 0;
      float b1s = allActivities.getBaseline1Start(a), b1f = allActivities.getBaseline1Finish(a);
      if (!(b1s == 0 && b1f == 0)) {
        b1x0 = axisX0 + ganttXFraction(min(b1s, b1f), range) * axisW;
        b1x1 = axisX0 + ganttXFraction(max(b1s, b1f), range) * axisW;
        b1y = rowYc + barH / 2.0 + 1 * vS; // the baseline rect's own TOP edge - right under the live bar above, so the variance line below reads as belonging to it
        b1HasBar = true;
        this.graphics.strokeWeight(1);
        this.graphics.stroke(150, 150, 220);
        this.graphics.noFill();
        this.graphics.rect(b1x0, b1y, max(b1x1 - b1x0, 1), barH * 0.6);
      }
      boolean b2HasBar = false;
      float b2x0 = 0, b2x1 = 0, b2y = 0;
      float b2s = allActivities.getBaseline2Start(a), b2f = allActivities.getBaseline2Finish(a);
      if (!(b2s == 0 && b2f == 0)) {
        b2x0 = axisX0 + ganttXFraction(min(b2s, b2f), range) * axisW;
        b2x1 = axisX0 + ganttXFraction(max(b2s, b2f), range) * axisW;
        b2y = rowYc - barH / 2.0 - 1 * vS; // the baseline2 rect's own BOTTOM edge - right above the live bar below, so the variance line above reads as belonging to it
        b2HasBar = true;
        this.graphics.strokeWeight(1);
        this.graphics.stroke(150, 200, 150);
        this.graphics.noFill();
        this.graphics.rect(b2x0, b2y - barH * 0.6, max(b2x1 - b2x0, 1), barH * 0.6);
      }

      // Live schedule bar - red when Critical Path flags this Activity,
      // blue otherwise, same as drawScheduleGanttTab()'s own.
      float ss = allActivities.getScheduleStart(a), sf = allActivities.getScheduleFinish(a);
      if (!(ss == 0 && sf == 0)) {
        float x0 = axisX0 + ganttXFraction(min(ss, sf), range) * axisW;
        float x1 = axisX0 + ganttXFraction(max(ss, sf), range) * axisW;
        float w = max(x1 - x0, 2 * vS);

        boolean critical = (cp != null && !cp.hasCycle && a < cp.num && cp.critical[a]);
        this.graphics.strokeWeight(1);
        this.graphics.stroke(0);
        this.graphics.fill(critical ? color(200, 60, 60) : color(90, 140, 210));
        this.graphics.rect(x0, rowYc - barH / 2.0, w, barH);

        float completion = constrain(allActivities.getCompletion(a), 0, 1);
        if (completion > 0) {
          this.graphics.noStroke();
          this.graphics.fill(critical ? color(120, 0, 0) : color(40, 80, 150));
          this.graphics.rect(x0, rowYc - barH / 2.0, w * completion, barH);
        }

        // This Activity's own bar geometry, kept for the dedicated
        // label pass below (run only once every bar on this board is
        // drawn and known) - no label is actually drawn here anymore
        // (requested: stop trying to fit names inside or beside their
        // own bar; place them above it instead, see that pass).
        barX0[a] = x0;
        barX1[a] = x0 + w;
        barY0[a] = rowYc - barH / 2.0;
        barY1[a] = rowYc + barH / 2.0;
        barTopForLabel[a] = b2HasBar ? (b2y - barH * 0.6) : barY0[a];

        // Hover box for this Activity's own live bar - screenX()/
        // screenY() convert its local-space rect corners (the same
        // ones just drawn, above) into this.graphics' own device-pixel
        // space, exactly the way drawProbs()'s own ProbsHoverBox
        // capture does (hoverOnStudyProbs.pde) - studyGanttHover_
        // hitTest() (hoverOnStudyGantt.pde) later converts the live
        // mouse position into that same space to test against it.
        GanttActivityHoverBox ganttBox = new GanttActivityHoverBox();
        ganttBox.screenX1 = this.graphics.screenX(x0, rowYc - barH / 2.0);
        ganttBox.screenY1 = this.graphics.screenY(x0, rowYc - barH / 2.0);
        ganttBox.screenX2 = this.graphics.screenX(x0 + w, rowYc + barH / 2.0);
        ganttBox.screenY2 = this.graphics.screenY(x0 + w, rowYc + barH / 2.0);
        ganttBox.activityName = allActivities.getName(a);
        ganttBox.scheduleStart = min(ss, sf);
        ganttBox.scheduleFinish = max(ss, sf);
        ganttBox.completionFraction = completion;
        ganttBox.critical = critical;
        this.ganttHoverBoxes.add(ganttBox);

        // Baseline variance lines - a single thin horizontal line, at
        // the baseline bar's own height, from whichever of its own
        // edges (start, finish) has actually slipped, over to directly
        // above/below the live bar's corresponding edge - horizontal
        // only, no vertical tick down/up to the live edge (an earlier
        // version drew one, making an "L" shape at a diverging edge;
        // a baseline reference line reads better kept to one direction
        // only), relying on that line's own endpoint already landing
        // at the live edge's own x to read as linked to it. Drawn only
        // where the two edges actually differ (by at least half a
        // day's own pixel width, this layout's own floor - two edges
        // within that are the same date, just carrying ordinary
        // floating-point noise).
        float slipTol = 0.3 * axisW / max(range[1] - range[0], 1);
        if (b1HasBar) {
          float liveStartX = axisX0 + ganttXFraction(min(ss, sf), range) * axisW;
          float liveFinishX = axisX0 + ganttXFraction(max(ss, sf), range) * axisW;
          this.graphics.strokeWeight(2); // thicker than the baseline rect's own 1px outline, so the variance line itself reads clearly rather than looking like the outline just continuing
          this.graphics.stroke(80, 80, 200);
          if (abs(b1x0 - liveStartX) > slipTol) {
            this.graphics.line(b1x0, b1y, liveStartX, b1y);
          }
          if (abs(b1x1 - liveFinishX) > slipTol) {
            this.graphics.line(b1x1, b1y, liveFinishX, b1y);
          }
        }
        if (b2HasBar) {
          float liveStartX = axisX0 + ganttXFraction(min(ss, sf), range) * axisW;
          float liveFinishX = axisX0 + ganttXFraction(max(ss, sf), range) * axisW;
          this.graphics.strokeWeight(2);
          this.graphics.stroke(60, 150, 60);
          if (abs(b2x0 - liveStartX) > slipTol) {
            this.graphics.line(b2x0, b2y, liveStartX, b2y);
          }
          if (abs(b2x1 - liveFinishX) > slipTol) {
            this.graphics.line(b2x1, b2y, liveFinishX, b2y);
          }
        }

        rowCenterY[a] = rowYc;
        rowHasBar[a] = true;
      } else {
        // No live bar to put this Activity's own name on (its own
        // Planned Start/Finish are both unset) - the left-side column
        // is the only place left to show it at all, same truncated/
        // right-aligned treatment the WBS rows above use.
        this.graphics.fill(0);
        this.graphics.textSize(20 * vS);
        float availLabelW = max(axisX0 * 0.30 - indent, 40 * vS);
        this.graphics.textAlign(RIGHT, CENTER);
        String shownNoBar = truncateToWidth(row.label, availLabelW);
        this.graphics.text(shownNoBar, axisX0 - 6 * vS - indent, rowYc);
        leftLabelX1[leftLabelCount] = axisX0 - 6 * vS - indent;
        leftLabelX0[leftLabelCount] = leftLabelX1[leftLabelCount] - this.graphics.textWidth(shownNoBar);
        leftLabelY0[leftLabelCount] = rowYc - textLineH / 2.0;
        leftLabelY1[leftLabelCount] = rowYc + textLineH / 2.0;
        leftLabelCount++;
      }
    }

    // Activity name labels - placed ABOVE each Activity's own bar (and
    // above its own Baseline 2 outline box too, when it has one, via
    // barTopForLabel - so a label never starts out guaranteed to
    // overlap a box its own row already drew for itself), rather than
    // on or beside the bar as before - squeezing a name inside or next
    // to its own bar read as cramped once this board's font size grew
    // to match everything else on it (20*view_S). Run as a pass of its
    // own, now that every bar's own geometry above is fully known, so
    // each label's own collision check can compare against every OTHER
    // Activity's own bar on this whole board, not just rows visited so
    // far in the loop above. A label is simply left off the board
    // entirely - never shrunk, never truncated - whenever its own
    // bounding box would collide with any Activity's own bar: a hidden
    // label like that is meant to stay recoverable later (by zooming
    // into the board, or a future hover tooltip), unlike a truncated
    // name, which would not reliably stay legible either way.
    this.graphics.textSize(20 * vS);
    float labelPad = 4 * vS;
    for (int a = 0; a < allActivities.num; a++) {
      if (!rowHasBar[a]) continue;
      String label = scheduleExplorerActivityLabel(a);
      float nameW = this.graphics.textWidth(label);
      float cx = (barX0[a] + barX1[a]) / 2.0;

      // Centered above the bar by default. When that would run past
      // this plot's own right edge (axisX1) - this script's own last
      // few Activities, whose bars sit hard against it, included - the
      // label is right-aligned to the bar's own right edge instead, so
      // it reads back over the bar (and to its left) rather than
      // spilling past the plotted area.
      boolean rightAligned = (cx + nameW / 2.0 > axisX1);
      float lx0 = rightAligned ? (barX1[a] - nameW) : (cx - nameW / 2.0);
      float lx1 = rightAligned ? barX1[a] : (cx + nameW / 2.0);
      float ly1 = barTopForLabel[a] - labelPad;
      float ly0 = ly1 - textLineH;

      boolean collides = false;
      for (int b = 0; b < allActivities.num; b++) {
        if (b == a || !rowHasBar[b]) continue;
        if (lx0 < barX1[b] && lx1 > barX0[b] && ly0 < barY1[b] && ly1 > barY0[b]) {
          collides = true;
          break;
        }
      }
      // A label floating above a short row can also land squarely on
      // top of the row above's own WBS/no-bar name in the left column
      // (that row's own text, not an Activity bar, so the check above
      // alone misses it) - checked the same way.
      if (!collides) {
        for (int k = 0; k < leftLabelCount; k++) {
          if (lx0 < leftLabelX1[k] && lx1 > leftLabelX0[k] && ly0 < leftLabelY1[k] && ly1 > leftLabelY0[k]) {
            collides = true;
            break;
          }
        }
      }
      if (collides) continue;

      this.graphics.fill(0);
      this.graphics.textAlign(rightAligned ? RIGHT : CENTER, BOTTOM);
      this.graphics.text(label, rightAligned ? lx1 : cx, ly1);
    }

    // As-Of Date line - now that the row loop above has run, Y_plot
    // holds the actual bottom of the last WBS/Activity row, so the
    // line can run the row area's own full height (asOfLineTop,
    // captured just before that loop started) rather than the short
    // tick-mark-only version this used to be - splitting every row's
    // own bar into what's before/after the As-Of date the way the
    // name "As-Of" is meant to read, not just flagging the date along
    // the axis above them.
    if (drawAsOfLine) {
      this.graphics.strokeWeight(1);
      this.graphics.stroke(0, 0, 200);
      this.graphics.line(asOfLineX, asOfLineTop, asOfLineX, Y_plot);
    }

    // Dependency arrows, same as drawScheduleGanttTab()'s own.
    for (int l = 0; l < allLinks.num; l++) {
      int fromAct = allLinks.getFromActivity(l);
      int dest = allLinks.getToActivity(l);
      if (fromAct < 0 || fromAct >= allActivities.num || dest < 0 || dest >= allActivities.num) continue;
      if (!rowHasBar[fromAct] || !rowHasBar[dest]) continue;

      float fromSs = allActivities.getScheduleStart(fromAct), fromSf = allActivities.getScheduleFinish(fromAct);
      float toSs = allActivities.getScheduleStart(dest), toSf = allActivities.getScheduleFinish(dest);
      float fromX = axisX0 + ganttXFraction(max(fromSs, fromSf), range) * axisW;
      float toX = axisX0 + ganttXFraction(min(toSs, toSf), range) * axisW;
      float fromY = rowCenterY[fromAct];
      float toY = rowCenterY[dest];

      // Dependency-arrow connector shape (stub/S-curve/loop/tangent-trim
      // geometry, all of it) lives in scheduleGantt.pde's own
      // computeGanttLinkPath() - shared with uiRollout.pde's
      // drawScheduleGanttTab(), which draws the identical shape
      // straight to the main canvas instead of this offscreen buffer.
      // ah is the arrowhead size, also the length of both straight
      // stubs (always full length, never shrunk for a tight gap); 8*vS
      // is this board's own loop radius - clears barH/2 (5*view_S) with
      // a margin, well inside the half-row-spacing (9*view_S) to the
      // next row.
      float ah = 14 * vS;
      GanttLinkPath linkPath = computeGanttLinkPath(fromX, fromY, toX, toY, ah, 8 * vS);

      // One continuous beginShape()/endShape() path, not several
      // separate line()/bezier() calls - Processing's default
      // strokeCap() is ROUND, so each separately-stroked call would get
      // its own round cap at both of its own endpoints, putting one of
      // those caps at every internal joint too, even where the joints
      // already match position and tangent exactly; a single path has
      // only its own two true end caps, at the bar edges themselves.
      this.graphics.noFill();
      this.graphics.strokeWeight(1);
      this.graphics.stroke(100);
      this.graphics.beginShape();
      this.graphics.vertex(linkPath.startX, linkPath.startY);
      for (GanttLinkSegment seg : linkPath.segments) {
        if (seg.isBezier) {
          this.graphics.bezierVertex(seg.cx1, seg.cy1, seg.cx2, seg.cy2, seg.x, seg.y);
        } else {
          this.graphics.vertex(seg.x, seg.y);
        }
      }
      this.graphics.endShape();
      float ang = linkPath.arrowAngle;

      this.graphics.noStroke();
      this.graphics.fill(100);
      this.graphics.triangle(
        toX, toY,
        toX - ah * cos(ang - PI / 6), toY - ah * sin(ang - PI / 6),
        toX - ah * cos(ang + PI / 6), toY - ah * sin(ang + PI / 6)
      );
    }

    this.graphics.popMatrix();
    return Y_plot; // the bottom of the last row drawn - see this function's own header comment
  }

  // plotLayoutIndex == 0 : the default layout - one impact diagram (or three, split
  // by impactLayerIndex, in the 2-viewport layout) plus a single hourly plot.
  void setupPlot_0 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;
    float sy_Plot = -1.0 * this.verticalUnitScale * this.view_S;

    if (viewLayout == 2) {
      for (int p = 0; p < 3; p++) {
        this.impactLayerIndex = 3 * int(pre_STUDY_impactLayerIndex / 3) + p;
        this.plotImpact(0, (150 - p * 300) * this.view_S, sx_Plot, sy_Plot);
      }
      this.impactLayerIndex = pre_STUDY_impactLayerIndex;
    } else {
      this.plotImpact(0, -150 * this.view_S, sx_Plot, sy_Plot);
    }

    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, sy_Plot);
  }

  // plotLayoutIndex == 1 : direct-normal-radiation focus - urban/global impact
  // diagrams (2-viewport only) plus hourly plots of direct radiation and
  // cloud cover.
  void setupPlot_1 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_impactGraphIndex = this.impactGraphIndex;
    int keep_currentLayerId = currentLayerId;

    if (viewLayout == 2) {
      this.impactGraphIndex = impactGraphIndex_URBAN_ACTIVE;
      this.plotImpact(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      this.impactGraphIndex = impactGraphIndex_GLOBAL_ACTIVE;
      this.plotImpact(0, -150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    changeCurrentLayerTo(LAYER_dirnorrad.id);
    this.plotHourly(0, ((viewLayout == 2) ? 150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    changeCurrentLayerTo(LAYER_cloudcover.id);
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.impactGraphIndex = keep_impactGraphIndex;
    changeCurrentLayerTo(keep_currentLayerId);
  }

  // plotLayoutIndex == 2 : direct-solar-effect focus - urban/global passive-impact
  // diagrams (2-viewport only) plus hourly plots of direct effect and dry
  // bulb temperature.
  void setupPlot_2 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_impactGraphIndex = this.impactGraphIndex;
    int keep_currentLayerId = currentLayerId;

    if (viewLayout == 2) {
      this.impactGraphIndex = impactGraphIndex_URBAN_PASSIVE;
      this.plotImpact(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      this.impactGraphIndex = impactGraphIndex_GLOBAL_PASSIVE;
      this.plotImpact(0, -150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    changeCurrentLayerTo(LAYER_direffect.id);
    this.plotHourly(0, ((viewLayout == 2) ? 150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    changeCurrentLayerTo(LAYER_drybulb.id);
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.impactGraphIndex = keep_impactGraphIndex;
    changeCurrentLayerTo(keep_currentLayerId);
  }

  // plotLayoutIndex == 3 : wind focus - wind-impact diagrams plus hourly plots of
  // dry bulb temperature and wind speed.
  void setupPlot_3 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_impactGraphIndex = this.impactGraphIndex;
    int keep_currentLayerId = currentLayerId;

    if (viewLayout == 2) {
      this.impactGraphIndex = impactGraphIndex_WIND_PASSIVE;
      this.plotImpact(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      changeCurrentLayerTo(LAYER_drybulb.id);
      this.plotHourly(0, -150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    this.impactGraphIndex = impactGraphIndex_WIND_ACTIVE;
    this.plotImpact(0, ((viewLayout == 2) ? 150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    changeCurrentLayerTo(LAYER_windspd.id);
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.impactGraphIndex = keep_impactGraphIndex;
    changeCurrentLayerTo(keep_currentLayerId);
  }

  // plotLayoutIndex == 4 : dry-bulb temperature focus - global passive-impact
  // diagrams plus one hourly plot showing sorted/normal statistics and a
  // second showing raw data/probabilities, for the same layer.
  void setupPlot_4 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_impactLayerIndex = this.impactLayerIndex;
    int keep_impactGraphIndex = this.impactGraphIndex;
    int keep_currentLayerId = currentLayerId;
    boolean keep_showStatisticalRanges = this.showStatisticalRanges;
    boolean keep_showNormalLines = this.showNormalLines;
    boolean keep_showRawLines = this.showRawLines;
    boolean keep_showProbabilities = this.showProbabilities;

    if (viewLayout == 2) {
      this.impactGraphIndex = impactGraphIndex_GLOBAL_PASSIVE;

      this.impactLayerIndex = 3 * int(pre_STUDY_impactLayerIndex / 3);
      this.plotImpact(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      this.impactLayerIndex = 3 * int(pre_STUDY_impactLayerIndex / 3) + 2;
      this.plotImpact(0, -150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    changeCurrentLayerTo(LAYER_drybulb.id);

    this.showStatisticalRanges = true;
    this.showNormalLines = true;
    this.showRawLines = false;
    this.showProbabilities = false;
    this.plotHourly(0, ((viewLayout == 2) ? 150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.showStatisticalRanges = false;
    this.showNormalLines = false;
    this.showRawLines = true;
    this.showProbabilities = true;
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.impactLayerIndex = keep_impactLayerIndex;
    this.impactGraphIndex = keep_impactGraphIndex;
    changeCurrentLayerTo(keep_currentLayerId);
    this.showStatisticalRanges = keep_showStatisticalRanges;
    this.showNormalLines = keep_showNormalLines;
    this.showRawLines = keep_showRawLines;
    this.showProbabilities = keep_showProbabilities;
  }

  // plotLayoutIndex == 5 : dry bulb temperature across all four sky scenarios, one
  // hourly plot per scenario.
  void setupPlot_5 () {
    setupPlot_acrossSkyScenarios(LAYER_drybulb.id);
  }

  // plotLayoutIndex == 6 : wind speed across all four sky scenarios, one hourly
  // plot per scenario. Shares its implementation with setupPlot_5(); only the
  // layer differs.
  void setupPlot_6 () {
    setupPlot_acrossSkyScenarios(LAYER_windspd.id);
  }

  // Shared implementation for setupPlot_5() and setupPlot_6(): plots the
  // given layer across all four sky scenarios, one hourly plot per scenario.
  void setupPlot_acrossSkyScenarios (int layerId) {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_skyScenarioSetting = this.skyScenarioSetting;
    int keep_currentLayerId = currentLayerId;

    changeCurrentLayerTo(layerId);

    if (viewLayout == 2) {
      this.skyScenarioSetting = 1;
      this.plotHourly(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    this.skyScenarioSetting = 4;
    this.plotHourly(0, ((viewLayout == 2) ? -150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    if (viewLayout == 2) {
      this.skyScenarioSetting = 3;
      this.plotHourly(0, 150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    this.skyScenarioSetting = 2;
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.skyScenarioSetting = keep_skyScenarioSetting;
    changeCurrentLayerTo(keep_currentLayerId);
  }

  // plotLayoutIndex == 7 : atmospheric layers - pressure and wind speed (2-viewport
  // only), then relative humidity and dry bulb temperature.
  void setupPlot_7 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_currentLayerId = currentLayerId;

    if (viewLayout == 2) {
      changeCurrentLayerTo(LAYER_pressure.id);
      this.plotHourly(0, -450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      changeCurrentLayerTo(LAYER_windspd.id);
      this.plotHourly(0, -150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    changeCurrentLayerTo(LAYER_relhum.id);
    this.plotHourly(0, ((viewLayout == 2) ? 150 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    changeCurrentLayerTo(LAYER_drybulb.id);
    this.plotHourly(0, ((viewLayout == 2) ? 450 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    changeCurrentLayerTo(keep_currentLayerId);
  }

  // plotLayoutIndex == 8 : solar overview - global passive impact and sun-path
  // diagrams, plus (2-viewport only) hourly plots of direct and diffuse
  // horizontal radiation.
  void setupPlot_8 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;

    int keep_currentLayerId = currentLayerId;

    this.impactGraphIndex = impactGraphIndex_GLOBAL_PASSIVE;
    this.plotImpact(0, ((viewLayout == 2) ? -450 : -150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    this.impactGraphIndex = impactGraphIndex_SUNPATH_PASSIVE;
    this.plotImpact(0, ((viewLayout == 2) ? -150 : 150) * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

    if (viewLayout == 2) {
      changeCurrentLayerTo(LAYER_dirnorrad.id);
      this.plotHourly(0, 150 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));

      changeCurrentLayerTo(LAYER_difhorrad.id);
      this.plotHourly(0, 450 * this.view_S, sx_Plot, (-1.0 * this.verticalUnitScale * this.view_S));
    }

    changeCurrentLayerTo(keep_currentLayerId);
  }

  // Layout 9's piano-roll panel - draws the sonification feature's own
  // melody-per-column pitch data (sonification.pde/exportSonificationMidi.pde)
  // as a vertical piano roll: pitch axis vertical (low at the bottom,
  // high at the top, like a real keyboard), time axis horizontal and
  // sharing the exact same per-hour/per-day column positions
  // plotHourly()/drawTimeGrid() already use (x = (j + (i+0.5)/24.0) *
  // sx_Plot) - so this panel and the weather chart drawn right
  // underneath it (setupPlot_9(), below) stay in sync automatically,
  // the same alignment trick setupPlot_schedule()'s own Gantt board
  // above its own plotHourly() already relies on.
  //
  // (x_Plot, y_Plot, plotH) follow plotGantt()'s own convention (this
  // file): (x_Plot, y_Plot) is this panel's own TOP-LEFT anchor (not a
  // data-area anchor the way plotHourly()'s own y_Plot is), and plotH
  // is a budget to draw into, not returned/measured back out - unlike
  // plotGantt()'s own row count, this panel's own natural height never
  // depends on the data (always exactly the same C0-C8 keyboard), so
  // there's no dynamic-measure-and-reposition step the way
  // setupPlot_schedule()'s enlarged branch needs for the Gantt board;
  // setupPlot_9() below just picks a fixed plotH per view mode
  // instead.
  //
  // Reuses sonificationGatherNormals()/sonificationColumnPitches()
  // (exportSonificationMidi.pde/sonification.pde) directly, column by
  // column, rather than keeping a separate data path in sync with the
  // actual MIDI export - whatever this panel draws is, by
  // construction, exactly what exporting a MIDI file right now would
  // sonify. Draws whichever of sonification.pde's own 4 modes
  // this.sonificationMode currently selects - Absolute (the default)
  // draws every stat on one shared C0-C8 scale, so an interval's
  // normals huddling together actually LOOKS huddled instead of always
  // being stretched across 5 fixed octaves regardless of how close the
  // real values are; Normalized instead shows each stat in its own
  // fixed octave lane (C2-C6); Chord shows only the 3 middle lanes, all
  // at the SAME x position within their column rather than swept across
  // it, since they're sounded together rather than in sequence;
  // Overlaid draws Absolute's and Normalized's own notes at every step
  // together (sonificationVoicesPerStep() == 2 for it alone,
  // sonification.pde) - a filled dot/solid line for the Absolute
  // reading, a hollow ring/thinner line in the same lane color for the
  // Normalized reading right alongside it - matching
  // exportSonificationMidi()'s own mapping and timing for whichever
  // mode is selected. "Sonification Piano-Roll and Hourly
  // Climate/Weather Plots" (actions.pde) cycles this.sonificationMode
  // forward whenever it's re-run while already on this layout, the same
  // persistent-field pattern this.showRawLines and its neighbors above
  // already use for their own toggle actions.
  void plotMusicSheet (float x_Plot, float y_Plot, float sx_Plot, float plotH) {
    this.graphics.pushMatrix();
    this.graphics.translate(x_Plot, y_Plot);

    LAYER currentLayer = allLayers[currentLayerId];
    float[] layerRange = sonificationLayerRange(currentLayer.verticalUnitScale, currentLayer.verticalUnitOffset, currentLayer.verticalNegativePadding);
    float layerRangeLow = layerRange[0];
    float layerRangeHigh = layerRange[1];

    float keyboardSpan = SONIFICATION_C8_MIDI - SONIFICATION_C0_MIDI;

    // Octave gridlines (one every 12 semitones, C0..C8).
    this.graphics.strokeWeight(this.strokeScale * 1);
    for (int pitch = SONIFICATION_C0_MIDI; pitch <= SONIFICATION_C8_MIDI; pitch += 12) {
      float y = plotH * (1.0 - (float(pitch - SONIFICATION_C0_MIDI) / keyboardSpan));

      this.graphics.stroke(0, 63);
      this.graphics.fill(0, 63);
      this.graphics.line(this.startDay * sx_Plot, y, this.endDay * sx_Plot, y);
    }

    // A real vertical piano keyboard, C0 (bottom) to C8 (top), held off
    // to the left of the chart's own y-axis by keyboardGap - one row
    // per semitone along the y-axis (NOT the uneven real-piano key
    // widths - every row here is exactly plotH/keyboardSpan tall along
    // y, so each one lines up pixel-for-pixel with its own pitch's
    // note-head/gridline y position below, the same reason
    // sonifyPitchOptionA()/B() (sonification.pde) treat every semitone
    // as equally spaced to begin with). This y-axis extent is a real
    // piano key's own WIDTH, rotated here to run vertically rather than
    // left-to-right - keyboardLength (the x-axis extent, a real key's
    // own front-to-back HEIGHT, rotated to run horizontally here) is
    // the dimension stretched for legibility (keyboardLengthScale,
    // picked near the middle of the requested 1.5x-2x range) - matching
    // a real key's own long-and-narrow proportions (long reach, thin
    // width) rather than inflating the already-correctly-thin y-axis
    // width into something short and chunky instead. White keys reach
    // the near (right) edge, by the gap, closest to the data; black
    // keys share the same far (left) edge but stop short of it, the
    // same "shorter, doesn't reach the front" relationship a real
    // piano's black keys have to its white keys, just unrolled onto one
    // shared vertical axis instead of two interlocking rows.
    float keyboardLengthScale = 1.75;
    float keyboardLength = 24 * keyboardLengthScale * this.view_S;
    float keyboardGap = 14 * this.view_S;
    float keyboardNearX = (this.startDay * sx_Plot) - keyboardGap;
    float keyboardFarX = keyboardNearX - keyboardLength;
    float blackKeyLength = keyboardLength * 0.6;

    // Keys are filled with no stroke of their own - a per-rect border
    // all but disappears wherever it would sit against a same-colored
    // neighbor (black-key stroke on black-key fill, most of all), so
    // every row boundary is instead drawn once, afterward, as its own
    // explicit, clearly visible line spanning the keyboard's full width
    // - see below.
    this.graphics.noStroke();
    for (int semitone = 0; semitone < keyboardSpan; semitone++) {
      // noteInOctave 0/2/4/5/7/9/11 = C/D/E/F/G/A/B (white); the
      // remaining 1/3/6/8/10 = C#/D#/F#/G#/A# (black) - standard 12-tone
      // keyboard pattern, no black key between E/F or B/C.
      int noteInOctave = semitone % 12;
      boolean isBlack = (noteInOctave == 1) || (noteInOctave == 3) || (noteInOctave == 6) || (noteInOctave == 8) || (noteInOctave == 10);

      float yBottom = plotH * (1.0 - (float(semitone) / keyboardSpan));
      float yTop = plotH * (1.0 - (float(semitone + 1) / keyboardSpan));
      float rowH = yBottom - yTop;

      this.graphics.fill(isBlack ? 0 : 255);
      this.graphics.rect(keyboardFarX, yTop, isBlack ? blackKeyLength : keyboardLength, rowH);
    }

    // The outer border plus one separator line per semitone boundary
    // (keyboardSpan+1 lines total, including both ends) - opaque,
    // noticeably thicker than the hairline this used to rely on each
    // key's own now-removed stroke for.
    this.graphics.stroke(0);
    this.graphics.strokeWeight(this.strokeScale * 1.5);
    for (int boundary = 0; boundary <= keyboardSpan; boundary++) {
      float y = plotH * (1.0 - (float(boundary) / keyboardSpan));
      this.graphics.line(keyboardFarX, y, keyboardNearX, y);
    }
    this.graphics.line(keyboardFarX, 0, keyboardFarX, plotH);
    this.graphics.line(keyboardNearX, 0, keyboardNearX, plotH);

    // A "C<n>" label to the left of the keyboard at each octave
    // boundary - same left-margin axis-label convention drawTimeGrid()
    // (this file) already uses for plotHourly()'s own value axis, just
    // moved further left here to clear the keyboard, and 1.25x that
    // size since this one doubles as the keyboard's own key labeling.
    this.graphics.noStroke();
    this.graphics.fill(0);
    this.graphics.textSize(sx_Plot * 0.150 / this.horizontalUnitScale * 1.25);
    this.graphics.textAlign(RIGHT, CENTER);
    for (int pitch = SONIFICATION_C0_MIDI; pitch <= SONIFICATION_C8_MIDI; pitch += 12) {
      float y = plotH * (1.0 - (float(pitch - SONIFICATION_C0_MIDI) / keyboardSpan));
      this.graphics.text("C" + ((pitch - SONIFICATION_C0_MIDI) / 12), keyboardFarX - 5, y);
    }

    // Shaded band marking the "normal" C2-C7 window (sonification.pde's
    // own header comment) both pitch-mapping options are built around -
    // outside it is overflow margin, same distinction sonification.pde's
    // own comments make.
    float yNormalTop = plotH * (1.0 - (float(SONIFICATION_C7_MIDI - SONIFICATION_C0_MIDI) / keyboardSpan));
    float yNormalBottom = plotH * (1.0 - (float(SONIFICATION_C2_MIDI - SONIFICATION_C0_MIDI) / keyboardSpan));
    this.graphics.noStroke();
    this.graphics.fill(0, 15);
    this.graphics.rect(this.startDay * sx_Plot, yNormalTop, (this.endDay - this.startDay) * sx_Plot, yNormalBottom - yNormalTop);

    // One continuous melodic line per voice for Absolute/Normalized/
    // Overlaid - sonificationLaneOrderForMode()'s own shape for
    // whichever mode is selected (sonification.pde: up from Min to Max
    // and back down for those three, or just the 3 middle lanes
    // together for Chord), its own length in points per column, evenly
    // spaced across that column's own width - plus a small notehead at
    // each step, colored by which lane (reference stat) that step
    // belongs to, so e.g. every Max note reads in the same color
    // wherever it falls in the sweep. For Chord, every step shares the
    // SAME x (the column's own center) instead of being spread across
    // it, since those notes are sounded together rather than swept -
    // matching exportSonificationMidi()'s own simultaneous note-on
    // timing for that mode. For Overlaid, sonificationVoicesPerStep()
    // is 2 (Option B's note and Option A's note, same step/x, different
    // y) rather than 1 - voice 0 (Option B/Absolute) keeps the same
    // filled-dot/solid-line notehead every other mode already uses;
    // voice 1 (Option A/Normalized) is drawn as a hollow ring with a
    // thinner line instead, same lane color either way, so the two
    // readings of the same data stay visually distinct without needing
    // a second color scale. Same accumulate-then-batch-draw idiom
    // plotHourly()'s own Ax_LINES/Ay_LINES/Bx_LINES/By_LINES (this file)
    // already use for its raw-data lines, one segment per step-to-step
    // transition within each voice's own line (including the
    // transition from one column's own last step to the next column's
    // own first) - voices never connect to each other - drawn all at
    // once at the end instead of line-by-line as the loop runs.
    int laneCount = SONIFICATION_STAT_ORDER.length;
    int[] laneOrder = sonificationLaneOrderForMode(this.sonificationMode, this.sonificationMelodyShape);
    int stepsPerColumn = laneOrder.length;
    int voicesPerStep = sonificationVoicesPerStep(this.sonificationMode);
    float columnWidth = sx_Plot / 24.0;
    float stepWidth = columnWidth / stepsPerColumn;

    float[] Ax_STEPS = new float[0];
    float[] Ay_STEPS = new float[0];
    float[] Bx_STEPS = new float[0];
    float[] By_STEPS = new float[0];
    int[] segmentLane_STEPS = new int[0];
    int[] segmentVoice_STEPS = new int[0];

    boolean[] havePreviousStep = new boolean[voicesPerStep];
    float[] previousX = new float[voicesPerStep];
    float[] previousY = new float[voicesPerStep];

    for (int j = this.startDay; j < this.endDay; j++) {
      for (int i = 0; i < 24; i += this.sonificationHourInterval) {
        float[] normals = sonificationGatherNormals(i, j, currentLayerId);

        if (is_defined(normals[STAT_N_Min])) {
          int[] pitches = sonificationColumnPitches(normals, this.sonificationMode, this.sonificationMelodyShape, layerRangeLow, layerRangeHigh);
          float columnStartX = (j + i / 24.0) * sx_Plot;

          for (int step = 0; step < stepsPerColumn; step++) {
            float x = sonificationModeIsChordLike(this.sonificationMode) ? columnStartX + 0.5 * columnWidth : columnStartX + (step + 0.5) * stepWidth;
            int lane = laneOrder[step];
            float[] COL = PAINT.getColorStyle(currentColorStyle, float(lane) / (laneCount - 1));

            for (int voice = 0; voice < voicesPerStep; voice++) {
              float y = plotH * (1.0 - (float(pitches[step * voicesPerStep + voice] - SONIFICATION_C0_MIDI) / keyboardSpan));

              this.graphics.strokeWeight(this.strokeScale * 1.5);
              if (voice == 0) {
                this.graphics.noStroke();
                this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
                this.graphics.ellipse(x, y, 4 * this.view_S, 4 * this.view_S);
              } else {
                this.graphics.noFill();
                this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);
                this.graphics.ellipse(x, y, 6 * this.view_S, 6 * this.view_S);
              }

              // havePreviousStep[voice] is only ever true right after a
              // fully-defined step for that same voice (the "else {
              // havePreviousStep[v] = false; }" below is the only other
              // place it's cleared), so the previous point is always
              // valid here.
              if (havePreviousStep[voice]) {
                Ax_STEPS = append(Ax_STEPS, previousX[voice]);
                Ay_STEPS = append(Ay_STEPS, previousY[voice]);
                Bx_STEPS = append(Bx_STEPS, x);
                By_STEPS = append(By_STEPS, y);
                segmentLane_STEPS = append(segmentLane_STEPS, lane);
                segmentVoice_STEPS = append(segmentVoice_STEPS, voice);
              }

              previousX[voice] = x;
              previousY[voice] = y;
              havePreviousStep[voice] = true;
            }
          }
        } else {
          for (int voice = 0; voice < voicesPerStep; voice++) {
            havePreviousStep[voice] = false;
          }
        }
      }
    }

    for (int seg = 0; seg < Ax_STEPS.length; seg++) {
      float[] COL = PAINT.getColorStyle(currentColorStyle, float(segmentLane_STEPS[seg]) / (laneCount - 1));
      this.graphics.strokeWeight(this.strokeScale * (segmentVoice_STEPS[seg] == 0 ? 2 : 1));
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.line(Ax_STEPS[seg], Ay_STEPS[seg], Bx_STEPS[seg], By_STEPS[seg]);
    }

    this.graphics.popMatrix();
  }

  // plotLayoutIndex == 9 : sonification piano-roll - plotMusicSheet()
  // (same file, just above) on top, a single plotHourly() of whatever
  // parameter is currently selected underneath (the exact same
  // "whatever is selected" convention setupPlot_0()'s own plotHourly()
  // call, and sonification.pde's own header comment, both already
  // rely on) - the two share the exact same sx_Plot/startDay/endDay
  // column positions, so the piano roll's own time axis always lines
  // up with the weather chart right below it with no extra work.
  //
  // Unlike setupPlot_schedule()'s own Gantt board, the piano roll's
  // natural height never depends on the data (always exactly the same
  // C0-C8 keyboard, sonification.pde) - so there's no dynamic-measure-
  // and-reposition step needed here the way that layout's own enlarged
  // branch needs for its Gantt board; plotMusicSheet() is simply handed
  // a bigger FIXED budget in the enlarged view below instead.
  //
  // weather (plotHourly()) keeps the exact same ON-SCREEN position in
  // both views, the same way it already does in every other
  // setupPlot_N() - NOT by using the same local-y value in both modes
  // (an earlier version of this function tried that, on the mistaken
  // assumption that an unchanged local y keeps an unchanged screen
  // position - it doesn't: draw()'s own translate(positionX*-0.425,
  // positionY*0.5) (this file) recenters the whole plot on this.dY*0.5
  // every frame, and this.dY itself doubles in the enlarged view
  // (update_frame_layout(), updateFrameLayout.pde) - so a FIXED local y
  // actually drifts upward on screen by half of pixel_H's worth when
  // switching to the enlarged view, as a screenshot comparison showed).
  // The actual fix is the same +300 default-to-enlarged shift every
  // other setupPlot_N() already applies to its own plotHourly() call
  // (150->450, exactly this file's own convention) - that shift is
  // what cancels the recentering drift and holds plotHourly() still;
  // nothing len-specific to Layout 9 was needed here after all. The
  // freed room an enlarged view provides still goes entirely into
  // growing the piano roll (below) taller, since - unlike every other
  // layout - this one has no second panel above plotHourly() competing
  // for that same freed space.
  void setupPlot_9 () {
    float sx_Plot = 100.0 * this.horizontalUnitScale * this.view_S;
    float sy_Plot = -1.0 * this.verticalUnitScale * this.view_S;

    float hourlyY = ((viewLayout == 2) ? 450 : 150) * this.view_S;
    // Same clearance setupPlot_schedule()'s own hourlyMargin reserves
    // above plotHourly() for drawDayHeader()'s own date/merged-window
    // label rows (viewport2D.pde) - reused as-is here for the same
    // reason, independent of whether this layout's own panel above
    // happens to be the piano roll or a Gantt board.
    float hourlyMargin = (160 + ((this.daysMergedCount > 1) ? 20 : 0)) * this.view_S;

    // Default: -280*view_S, the exact same top-of-pane anchor
    // setupPlot_schedule()'s own ganttY already uses for its own
    // non-enlarged Gantt board (this file) - this layout's own piano
    // roll fills exactly the same vertical territory that board does
    // there, just with a fixed rather than data-dependent height.
    //
    // Enlarged: rather than reusing that same function's own enlarged
    // anchor (-450*view_S) the way an earlier version of this function
    // did, go all the way up to the pane's own actual top edge instead
    // (-0.5*this.dY - the top of the visible canvas, draw()'s own
    // translate(..., this.dY*0.5) this file - minus a small margin) -
    // setupPlot_schedule()'s own -450 was tuned for ITS OWN enlarged
    // view, which still has an extra plotImpact() panel competing for
    // the same freed room above the Gantt board; this layout has
    // nothing else up there, so the piano roll is free to claim all of
    // it, right up to the edge.
    float musicSheetTopMargin = 20 * this.view_S;
    float musicSheetY = (viewLayout == 2) ? (-0.5 * this.dY + musicSheetTopMargin) : (-280 * this.view_S);
    float musicSheetH = (hourlyY - hourlyMargin) - musicSheetY;
    this.plotMusicSheet(0, musicSheetY, sx_Plot, musicSheetH);

    this.plotHourly(0, hourlyY, sx_Plot, sy_Plot);
  }


  float prev_ImageScale = 1;

  void draw () {
    // Same guard draw_WIN3D_layers() already applies to WIN3D.draw() -
    // and for the same reason: a full STUDY redraw paints this whole
    // panel fresh, with no idea an open UI_menuBar dropdown might be
    // sitting on top of part of it, and would happily overwrite it.
    // this.update is deliberately left untouched (not consumed) here, so
    // the pending redraw just waits - it fires on whichever later frame
    // finally finds the menu closed, the same way a baking-in-progress
    // frame defers it today.
    if (UI_menuBar.selected_parent != -1) return;

    showWaitCursor();

    if (this.update) {
      updateImageScale();
      beginFrame();
      renderFrame();
      endFrame();
    }

    this.rawLinesExporter = false;
    this.normalLinesExporter = false;
    this.probabilitiesExporter = false;

    showArrowCursor();
  }

  // Decides this.ImageScale from the current record_PDF / record_JPG /
  // record_PNG / record_TIFF / record_BMP flags. If it changed since
  // last frame, several views need a full redraw because switching
  // resolution loses the GL context.
  void updateImageScale () {
    if (this.record_PDF) this.ImageScale = 1;
    else if (this.record_JPG || this.record_PNG || this.record_TIFF || this.record_BMP) this.ImageScale = 2;
    else this.ImageScale = 1;

    if (prev_ImageScale != this.ImageScale) {
      prev_ImageScale = this.ImageScale;

      reviseAll();
    }
  }

  // Scales the canvas dimensions up by ImageScale (for PDF/high-res export)
  // and opens the right PGraphics context: a PDF recorder, a scaled-up P2D
  // buffer, or the existing on-screen graphics.
  void beginFrame () {
    //////////////////////////////////
    this.dX *= this.ImageScale;
    this.dY *= this.ImageScale;
    this.strokeScale *= this.ImageScale;
    //////////////////////////////////

    if (this.record_PDF) {
      println("PDF:begin");
      this.graphics = createGraphics(this.dX, this.dY, PDF, MAKE_Filename(createStamp(1, CLASS_STAMP)) + ".pdf");
      beginRecord(this.graphics);
    } else if (this.ImageScale != 1) {
      println("IMG:high-res");
      this.graphics = createGraphics(this.dX, this.dY, P2D);
      this.graphics.beginDraw();
    } else {
      this.graphics.beginDraw();
    }
  }

  // The actual drawing pass: refreshes developed data if needed, sets up the
  // canvas (background, blend mode, font), then delegates the plot itself to
  // setupPlot().
  void renderFrame () {
    drawnFrame += 1;
    //println("frame:", drawnFrame);

    this.urbanThumbnailHoverInfo = new ArrayList<UrbanThumbnailHoverInfo>();
    this.globalPoseHoverInfo = new ArrayList<GlobalPoseHoverInfo>();
    this.dayHighlightCandidates = new ArrayList<StudyDayHighlightCandidate>();
    this.sunpathHoverPoints = new ArrayList<SunpathHoverPoint>();
    this.cyclesHoverPoints = new ArrayList<CyclesHoverPoint>();
    this.normalsHoverColumns = new ArrayList<NormalsHoverColumn>();
    this.probsHoverBoxes = new ArrayList<ProbsHoverBox>();
    this.ganttHoverBoxes = new ArrayList<GanttActivityHoverBox>();
    this.paletteSwatchHoverInfo = new ArrayList<PaletteSwatchHoverInfo>();

    if (developDataUpdate) {
      if (currentLayerId == LAYER_developed.id) {
        postProcess_developDATA(currentDataSource);
      }
    }

    this.view_S = (this.dX / 2100.0);
    this.horizontalUnitScale = 18.0 / float(this.endDay - this.startDay);

    this.positionX = -0.333 * this.dX;
    this.positionY = 1.0 * this.dY;

    this.graphics.background(255);

    this.graphics.blendMode(BLEND);

    this.graphics.strokeJoin(ROUND);

    this.graphics.textFont(font);

    this.graphics.strokeWeight(0);

    // userZoom/userPanX/userPanY's own comment (above) explains the
    // push/popMatrix scoping - this guarantees neither this new
    // zoom/pan nor the existing translate-there-and-back pair below it
    // can leak into whatever draws after setupPlot() once this block
    // ends, regardless of whether that pair's own two translate() calls
    // actually cancel out.
    this.graphics.pushMatrix();

    this.graphics.translate(this.userPanX, this.userPanY);
    this.graphics.scale(this.userZoom);

    //this.graphics.translate(this.positionX * -0.25, this.positionY * 0.5);
    this.graphics.translate(this.positionX * -0.425, this.positionY * 0.5);

    this.setupPlot();

    //this.graphics.translate(this.positionX * 0.25, this.positionY * 0.5);
    this.graphics.translate(this.positionX * 0.425, this.positionY * 0.5);

    this.graphics.popMatrix();

    this.graphics.strokeWeight(this.strokeScale * 1);

    this.graphics.stroke(63);
    this.graphics.fill(63);
    this.graphics.textAlign(CENTER, CENTER);

    // NOTE: this caption is built but never actually drawn - the this.graphics.text(txt, ...)
    // call below is commented out in the original source. Preserved as-is (dead code, not
    // functional) rather than removed, in case it's meant to be re-enabled later.
    String txt = "SOLARCHVISION post-processing";

    if (currentDataSource == dataID_climateTypicalYear) txt += " based on typical-year data for Building Energy Simulation";  //"(TMYEPW - U.S. Department of Energy)";
    if (currentDataSource == dataID_climateEngineering) txt += " based on long-term Canadian Weather Energy and Engineering Datasets (CWEEDS - Environment and Climate Change Canada)";
    if (currentDataSource == dataID_climateArchive) txt += " based on Environment and Climate Change Canada's Climate website";
    if (currentDataSource == dataID_ensembleForecast) txt += " based on the North American Ensemble Forecast System (NAEFS - Environment and Climate Change Canada)";
    if (currentDataSource == dataID_ensembleObservation) txt += " based on real-time Surface Weather Observation (SWOB - Environment and Climate Change Canada)";

    //txt += ", www.solarchvision.com";

    this.graphics.textSize(this.dX * 0.01);
    ///this.graphics.text(txt, this.dX * 0.55, this.dY * -0.1666 / this.view_R, 0);
  }

  // Closes out the recording/drawing (writing a PDF or JPEG if requested,
  // otherwise blitting the buffer to screen), then restores the canvas
  // dimensions that beginFrame() scaled up.
  void endFrame () {
    if (this.record_PDF) {
      endRecord();

      String myFile = MAKE_Filename(createStamp(0, CLASS_STAMP)) + ".pdf";
      println("File created:" + myFile);
    } else {
      this.graphics.endDraw();

      if ((this.record_JPG) || (this.record_PNG) || (this.record_TIFF) || (this.record_BMP) || (this.record_AUTO)) {
        String ext = this.record_PNG ? ".png" : this.record_TIFF ? ".tif" : this.record_BMP ? ".bmp" : ".jpg";
        String myFile = MAKE_Filename(createStamp(1, CLASS_STAMP)) + ext;
        this.graphics.save(myFile);
        println("File created:" + myFile);

        // record_PNG is still true here (it isn't reset to false until
        // further down) - checking it directly tells "this particular
        // save" apart from a same-block JPG/TIFF/BMP one, so
        // lastSavedStudyPNG (saveImage.pde) only ever points at an
        // actual .png.
        if (this.record_PNG) lastSavedStudyPNG = myFile;
      }

      imageMode(CORNER);
      image(this.graphics, this.cX, this.cY, this.dX / this.ImageScale, this.dY / this.ImageScale);
    }

    //////////////////////////////////
    this.dX /= this.ImageScale;
    this.dY /= this.ImageScale;
    this.strokeScale /= this.ImageScale;
    //////////////////////////////////

    if ((this.ImageScale != 1) || (this.record_PDF)) {
      this.graphics = createGraphics(this.dX, this.dY, P2D);
    }

    this.renderGeneration += 1;

    this.updated();

    if ((this.record_JPG) || (this.record_AUTO == false)) this.record_JPG = false;
    if ((this.record_PNG) || (this.record_AUTO == false)) this.record_PNG = false;
    if ((this.record_TIFF) || (this.record_AUTO == false)) this.record_TIFF = false;
    if ((this.record_BMP) || (this.record_AUTO == false)) this.record_BMP = false;
  }


  void refreshDateTabs () {
    if ((currentDataSource == dataID_climateEngineering) ||
        (currentDataSource == dataID_climateArchive) ||
        (currentDataSource == dataID_climateTypicalYear)) {

      if (this.dayIncrement == 1) {
        this.dayIncrement = int(366 / float(this.endDay - this.startDay));
      } else {
        this.dayIncrement = 1;
      }
    }
    if (currentDataSource == dataID_ensembleForecast) {
      this.dayIncrement = 1;
    }
    if (currentDataSource == dataID_ensembleObservation) {
      if (this.dayIncrement == 1) {
        this.dayIncrement = int(ensembleObservationMaxDays / float(this.endDay - this.startDay));
      } else {
        this.dayIncrement = 1;
      }
    }
  }



  void plotImpact_wind (int start_k, int end_k, int count_k, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    allWindRoses.resize_Image_array();

    int RES = allWindRoses.imageResolution;

    allWindRoses.renderedResolution = RES;

    if (this.impactGraphIndex == impactGraphIndex_WIND_ACTIVE) this.impactTypeIndex = Impact_ACTIVE;
    if (this.impactGraphIndex == impactGraphIndex_WIND_PASSIVE) this.impactTypeIndex = Impact_PASSIVE;

    float Pa = FLOAT_undefined;
    float Pb = FLOAT_undefined;
    float Pc = FLOAT_undefined;

    float[] values_W_dir;
    float[] values_W_spd;
    float[] values_W_tmp;
    values_W_dir = new float [count_k];
    values_W_spd = new float [count_k];
    values_W_tmp = new float [count_k];

    java.util.Arrays.fill(values_W_dir, FLOAT_undefined);
    java.util.Arrays.fill(values_W_spd, FLOAT_undefined);
    java.util.Arrays.fill(values_W_tmp, FLOAT_undefined);

    int PAL_type = 0;
    int PAL_direction = 1;

    if (this.impactTypeIndex == Impact_ACTIVE) {
      PAL_type = this.activeColorScaleIndex;
      PAL_direction = this.activeColorScaleDirection;
    }
    if (this.impactTypeIndex == Impact_PASSIVE) {
      //PAL_type = this.activeColorScaleIndex; PAL_direction = this.activeColorScaleDirection;
      PAL_type = 12;
      PAL_direction = -1;
    }

    float PAL_multiplier = 1;
    if (this.impactTypeIndex == Impact_ACTIVE) PAL_multiplier = 1.0;
    if (this.impactTypeIndex == Impact_PASSIVE) PAL_multiplier = 1.0 / 30.0;

    for (int j = this.startDay; j < this.endDay; j++) {

      PGraphics WIND_graphics = createGraphics(RES, RES);
      WIND_graphics.beginDraw();
      //WIND_graphics.background(255);
      WIND_graphics.translate(0.5 * RES, 0.5 * RES);

      for (int j_ADD = 0; j_ADD < this.daysMergedCount; j_ADD++) {
        for (int i = 0; i < 24; i++) {
          if (this.isInHourlyRange(i)) {

            java.util.Arrays.fill(values_W_dir, FLOAT_undefined);
            java.util.Arrays.fill(values_W_spd, FLOAT_undefined);
            java.util.Arrays.fill(values_W_tmp, FLOAT_undefined);

            for (int k = 0; k < count_k; k++) {

              int _plot = 1;

              if (_plot == 1) {

                int now_k = k + start_k;
                int now_i = i;
                int now_j = computeWrappedDayIndex(j, j_ADD);

                Pa = getValue_currentDataSource(now_i, now_j, now_k, LAYER_winddir.id);
                Pb = getValue_currentDataSource(now_i, now_j, now_k, LAYER_windspd.id);
                Pc = getValue_currentDataSource(now_i, now_j, now_k, LAYER_drybulb.id);

                if (is_undefined(Pa) || is_undefined(Pb) || is_undefined(Pc)) {
                  values_W_dir[k] = FLOAT_undefined;
                  values_W_spd[k] = FLOAT_undefined;
                  values_W_tmp[k] = FLOAT_undefined;
                } else {
                  boolean isMemberCounted = filter(currentDataSource, LAYER_cloudcover.id, this.temporalFilterSetting, this.skyScenarioSetting, now_i, now_j, now_k);

                  if (isMemberCounted) {

                    values_W_dir[k] = Pa;
                    values_W_spd[k] = Pb;
                    values_W_tmp[k] = Pc;

                    float T = values_W_tmp[k];
                    float teta = values_W_dir[k];
                    float D_teta = 15;
                    float R = (0.5 * RES) * (LAYER_windspd.verticalUnitScale / 2.0) * (values_W_spd[k] / 50.0);

                    float R_in = 0; //0.75 * R;
                    float x1 = R_in * funcs.cos_ang(90 - (teta - 0.5 * D_teta));
                    float y1 = R_in * -funcs.sin_ang(90 - (teta - 0.5 * D_teta));
                    float x2 = R_in * funcs.cos_ang(90 - (teta + 0.5 * D_teta));
                    float y2 = R_in * -funcs.sin_ang(90 - (teta + 0.5 * D_teta));

                    float x4 = R * funcs.cos_ang(90 - (teta - 0.5 * D_teta));
                    float y4 = R * -funcs.sin_ang(90 - (teta - 0.5 * D_teta));
                    float x3 = R * funcs.cos_ang(90 - (teta + 0.5 * D_teta));
                    float y3 = R * -funcs.sin_ang(90 - (teta + 0.5 * D_teta));

                    float _u = 0;

                    if (this.impactTypeIndex == Impact_ACTIVE) {

                      float _s = (this.opacityPercentage / 100) * 255 / (0.333 * count_k);

                      if (this.skyScenarioSetting > 1) _s *= 3; // to improve visibility of those cases.

                      _s /= float(this.daysMergedCount);

                      if (_s < 10) _s = 10;

                      WIND_graphics.stroke(0, _s);
                      WIND_graphics.fill(0, _s);

                      WIND_graphics.strokeWeight(this.strokeScale * 0);
                    }
                    if (this.impactTypeIndex == Impact_PASSIVE) {
                      _u = 0.5 + 0.5 * (PAL_multiplier * T);

                      _u = applyPalDirection(_u, PAL_direction);

                      float[] COL = PAINT.getColorStyle(PAL_type, _u);

                      WIND_graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

                      WIND_graphics.strokeWeight(this.strokeScale * 2);
                      WIND_graphics.noFill();
                    }

                    WIND_graphics.quad(x1, y1, x2, y2, x3, y3, x4, y4);
                  }
                }
              }
            }
          }
        }
      }
      WIND_graphics.endDraw();
      allWindRoses.Image[j + 1] = WIND_graphics;
    }




    PGraphics total_WIND_graphics = createGraphics(RES, RES);
    total_WIND_graphics.beginDraw();
    //total_WIND_graphics.background(255);
    total_WIND_graphics.translate(0.5 * RES, 0.5 * RES);

    for (int j = this.startDay; j < this.endDay; j++) {
      for (int j_ADD = 0; j_ADD < this.daysMergedCount; j_ADD++) {
        for (int i = 0; i < 24; i++) {
          if (this.isInHourlyRange(i)) {

            java.util.Arrays.fill(values_W_dir, FLOAT_undefined);
            java.util.Arrays.fill(values_W_spd, FLOAT_undefined);
            java.util.Arrays.fill(values_W_tmp, FLOAT_undefined);

            for (int k = 0; k < count_k; k++) {

              int _plot = 1;

              if (_plot == 1) {

                int now_k = k + start_k;
                int now_i = i;
                int now_j = computeWrappedDayIndex(j, j_ADD);

                Pa = getValue_currentDataSource(now_i, now_j, now_k, LAYER_winddir.id);
                Pb = getValue_currentDataSource(now_i, now_j, now_k, LAYER_windspd.id);
                Pc = getValue_currentDataSource(now_i, now_j, now_k, LAYER_drybulb.id);

                if (is_undefined(Pa) || is_undefined(Pb) || is_undefined(Pc)) {
                  values_W_dir[k] = FLOAT_undefined;
                  values_W_spd[k] = FLOAT_undefined;
                  values_W_tmp[k] = FLOAT_undefined;
                } else {
                  boolean isMemberCounted = filter(currentDataSource, LAYER_cloudcover.id, this.temporalFilterSetting, this.skyScenarioSetting, now_i, now_j, now_k);

                  if (isMemberCounted) {

                    values_W_dir[k] = Pa;
                    values_W_spd[k] = Pb;
                    values_W_tmp[k] = Pc;

                    float T = values_W_tmp[k];
                    float teta = values_W_dir[k];
                    float D_teta = 15;
                    float R = (0.5 * RES) * (LAYER_windspd.verticalUnitScale / 2.0) * (values_W_spd[k] / 50.0);

                    float R_in = 0; //0.75 * R;
                    float x1 = R_in * funcs.cos_ang(90 - (teta - 0.5 * D_teta));
                    float y1 = R_in * -funcs.sin_ang(90 - (teta - 0.5 * D_teta));
                    float x2 = R_in * funcs.cos_ang(90 - (teta + 0.5 * D_teta));
                    float y2 = R_in * -funcs.sin_ang(90 - (teta + 0.5 * D_teta));

                    float x4 = R * funcs.cos_ang(90 - (teta - 0.5 * D_teta));
                    float y4 = R * -funcs.sin_ang(90 - (teta - 0.5 * D_teta));
                    float x3 = R * funcs.cos_ang(90 - (teta + 0.5 * D_teta));
                    float y3 = R * -funcs.sin_ang(90 - (teta + 0.5 * D_teta));

                    float _u = 0;

                    if (this.impactTypeIndex == Impact_ACTIVE) {

                      float _s = (this.opacityPercentage / 100) * 255 / (0.333 * count_k) / (this.endDay - this.startDay);

                      if (this.skyScenarioSetting > 1) _s *= 3; // to improve visibility of those cases.

                      _s /= float(this.daysMergedCount);

                      if (_s < 10) _s = 10;

                      total_WIND_graphics.stroke(0, _s);
                      total_WIND_graphics.fill(0, _s);

                      total_WIND_graphics.strokeWeight(this.strokeScale * 0);
                    }
                    if (this.impactTypeIndex == Impact_PASSIVE) {
                      _u = 0.5 + 0.5 * (PAL_multiplier * T);

                      _u = applyPalDirection(_u, PAL_direction);

                      float[] COL = PAINT.getColorStyle(PAL_type, _u);
                      total_WIND_graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

                      total_WIND_graphics.strokeWeight(this.strokeScale * 2);
                      total_WIND_graphics.noFill();
                    }

                    total_WIND_graphics.quad(x1, y1, x2, y2, x3, y3, x4, y4);
                  }
                }
              }
            }
          }
        }
      }
    }
    total_WIND_graphics.endDraw();
    allWindRoses.Image[0] = total_WIND_graphics;

    for (int j = this.startDay - 1; j < this.endDay; j++) {
      if ((j != -1) || (this.showImpactSummary)) {
        this.graphics.strokeWeight(this.strokeScale * 0);
        this.graphics.stroke(223);
        this.graphics.fill(223);
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.strokeWeight(this.strokeScale * 2);
        this.graphics.stroke(255);
        this.graphics.noFill();
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.imageMode(CENTER);
        this.graphics.image(allWindRoses.Image[j + 1], (j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0, int((180 * (this.centralGraphScale / 200)) * sx_Plot), int((180 * (this.centralGraphScale / 200)) * sx_Plot));
      }
    }

    this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);

    if (this.showImpactSummary) {
      int j = -1; // << to put the summary graph before the daily graphs

      int keep_STUDY_startDay = this.startDay;
      int keep_STUDY_endDay = this.endDay;
      this.startDay = j;
      this.endDay = j + 1;
      this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);
      this.startDay = keep_STUDY_startDay;
      this.endDay = keep_STUDY_endDay;

      this.graphics.strokeWeight(this.strokeScale * 2);
      this.graphics.stroke(0);
      this.graphics.noFill();
      this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);
    }

    if (this.impactTypeIndex != Impact_ACTIVE) {

      float pal_length = 400;
      float pal_ox = 700;
      float pal_oy = 110;
      for (int q = 0; q < 11; q++) {
        float _u = 0;

        if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.1 * q;

        _u = applyPalDirection(_u, PAL_direction);

        float[] COL = PAINT.getColorStyle(PAL_type, _u);
        this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
        this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

        this.graphics.strokeWeight(0);
        this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

        applyLegendTextStyle(COL);

        this.graphics.textSize(15.0 * this.view_S);
        this.graphics.textAlign(CENTER, CENTER);

        if (this.impactTypeIndex == Impact_PASSIVE) {
          float swatchValue = 0.2 * (q - 5) / PAL_multiplier;
          this.graphics.text(nf(swatchValue, 1, 1), (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

          this.recordPaletteSwatchHover(
            (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
            (pal_length / 11.0) * this.view_S, 20 * this.view_S,
            nf(swatchValue, 1, 1) + " \u00B0C", COL
          );
        }
      }
    }


    if (this.PrintTtitle) {

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(this.strokeScale * 0);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, TOP);
      if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(LEFT, TOP);
      if (this.impactTypeIndex == Impact_ACTIVE) {
        this.graphics.text(("Wind direction and speed"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
      if (this.impactTypeIndex == Impact_PASSIVE) {
        this.graphics.text(("Wind direction and speed with air temperature"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
    }

    if (allWindRoses.displayImage) {
      view_changed();
    }
  }


  void plotImpact_urban (int start_k, int end_k, float sx_Plot) {

    if (this.updateImpactGraph) {
      allSolarImpacts.calculate_Impact_CurrentPreBaked();

      // This call (unlike calculate_ImpactOnSections()'s own call
      // to the exact same function, below) just repainted this.Image[][]
      // for the live camera/viewport, under the "Viewport_" SceneName set
      // immediately above - see win3DOverlay_imageIsFromViewport's own
      // comment (solarImpacts.pde) for what drawViewport3DLayers.pde does
      // with this.
      //
      // Guarded on that same "Viewport_" SceneName now, rather than set
      // unconditionally: this.updateImpactGraph never resets itself back
      // to false (deliberately - see its own field comment), so this
      // whole block can run again well after calculate_ImpactOnSections()
      // last touched SceneName/ResX/ResY/etc. for one of allSections' own
      // cross-sections instead of the viewport - calculate_Impact_
      // CurrentPreBaked() just now would have repainted this.Image[][]
      // from THAT section's own baked files again, not the viewport's,
      // and this flag has no business claiming otherwise just because
      // this particular call site happens to be the one that normally
      // means "viewport". this.sectionType/ResX/ResY/X/Y/Z/etc. are left
      // exactly as calculate_Impact_CurrentPreBaked() used them - nothing
      // about this.Image[][] or this function's own display below
      // changes either way, only whether drawViewport3DLayers.pde is told
      // it may treat this.Image[][] as fresh viewport data for its own,
      // separate full-screen overlay.
      if (SceneName.startsWith("Viewport_")) {
        allSolarImpacts.win3DOverlay_imageIsFromViewport = true;
      }

      int resX = allSolarImpacts.ResX;
      int resY = allSolarImpacts.ResY;

      float sizeX = (180 * (this.centralGraphScale / 200)) * sx_Plot;
      float sizeY = sizeX;
      float aspect = 1.0 * resX / resY;
      if (aspect > 1) {
        sizeY /= aspect;
      } else if (aspect < 1) {
        sizeX *= aspect;
      }

      if (this.impactGraphIndex == impactGraphIndex_URBAN_ACTIVE) this.impactTypeIndex = Impact_ACTIVE;
      if (this.impactGraphIndex == impactGraphIndex_URBAN_PASSIVE) this.impactTypeIndex = Impact_PASSIVE;

      float Pa = FLOAT_undefined;
      float Pb = FLOAT_undefined;
      float Pc = FLOAT_undefined;
      float Pd = FLOAT_undefined;

      float values_R_dir;
      float values_R_dif;

      float values_E_dir;
      float values_E_dif;

      int now_k = 0;
      int now_i = 0;
      int now_j = 0;

      int PAL_type = 0;
      int PAL_direction = 1;
      float PAL_multiplier = 1;

      if (this.impactTypeIndex == Impact_ACTIVE) {
        PAL_type = allFaces.activeColorScaleIndex;
        PAL_direction = allFaces.activeColorScaleDirection;
        PAL_multiplier = allFaces.activeColorScaleFactor;
      }
      if (this.impactTypeIndex == Impact_PASSIVE) {
        PAL_type = allFaces.passiveColorScaleIndex;
        PAL_direction = allFaces.passiveColorScaleDirection;
        PAL_multiplier = allFaces.passiveColorScaleFactor;
      }
      PAL_multiplier = this.paletteColorScaleMultiplier(PAL_multiplier);

      int l = this.impactLayerIndex;

      // The shared width/height every thumbnail this pass is drawn at -
      // safe to just overwrite each call, since all rows in a single
      // render pass share the same centralGraphScale/sx_Plot. The actual
      // per-thumbnail entries append to urbanThumbnailHoverInfo below
      // instead of resetting it, since this function can run more than
      // once per pass (see that field's own comment).
      this.urbanThumbnail_sizeX = sizeX;
      this.urbanThumbnail_sizeY = sizeY;

      for (int j = this.startDay; j < this.endDay; j++) {

        now_j = (j * int(this.dayIncrement) + TIME.beginDay + 366) % 366;

        if (now_j >= 366) {
          now_j = now_j % 366;
        }
        if (now_j < 0) {
          now_j = (now_j + 366) % 366;
        }


        this.graphics.strokeWeight(this.strokeScale * 0);
        this.graphics.stroke(223);
        this.graphics.fill(223);
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.strokeWeight(this.strokeScale * 2);
        this.graphics.stroke(255);
        this.graphics.noFill();
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.imageMode(CENTER);
        this.graphics.image(allSolarImpacts.Image[this.impactTypeIndex][j + 1], (j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0, int(sizeX), int(sizeY));

        if (allSolarImpacts.Matrix_ARGB != null && (j + 1) < allSolarImpacts.Matrix_ARGB.length && allSolarImpacts.Matrix_ARGB[j + 1] != null) {
          UrbanThumbnailHoverInfo info = new UrbanThumbnailHoverInfo();
          info.centerX = this.graphics.screenX((j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0);
          info.centerY = this.graphics.screenY((j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0);
          info.impactTypeIndex = this.impactTypeIndex;
          info.daySnapshot = deepClone4D(allSolarImpacts.Matrix_ARGB[j + 1]);
          info.mul = allSolarImpacts.dayValuesMUL[j + 1];
          this.urbanThumbnailHoverInfo.add(info);
        }

        this.graphics.stroke(0);
        this.graphics.fill(0);
        this.graphics.textAlign(CENTER, CENTER);
        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);

        String scenario_text = "";
        //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
        //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
        //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
        this.graphics.text(scenario_text, (j - ((0 - 12) / 24.0)) * sx_Plot, 0.9 * sx_Plot / this.horizontalUnitScale);
      }

      if (this.showImpactSummary) {
        int j = -1; // << to put the summary graph before the daily graphs

        this.graphics.strokeWeight(this.strokeScale * 0);
        this.graphics.stroke(223);
        this.graphics.fill(223);
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.strokeWeight(this.strokeScale * 2);
        this.graphics.stroke(0);
        this.graphics.noFill();
        this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);

        this.graphics.imageMode(CENTER);
        this.graphics.image(allSolarImpacts.Image[this.impactTypeIndex][0], (j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0, int(sizeX), int(sizeY));

        if (allSolarImpacts.total_Matrix_ARGB != null && (this.endDay - this.startDay) > 0) {
          UrbanThumbnailHoverInfo info = new UrbanThumbnailHoverInfo();
          info.centerX = this.graphics.screenX((j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0);
          info.centerY = this.graphics.screenY((j + 100 * (this.centralGraphScale / 200)) * sx_Plot, 0);
          info.impactTypeIndex = this.impactTypeIndex;
          info.daySnapshot = deepClone4D(allSolarImpacts.total_Matrix_ARGB);
          info.mul = 1.0 / (this.endDay - this.startDay); // win3DOverlay_rawValuesAt()'s own dayIndex==0 divisor, as a multiplier here instead
          this.urbanThumbnailHoverInfo.add(info);
        }

        this.graphics.stroke(0);
        this.graphics.fill(0);
        this.graphics.textAlign(CENTER, CENTER);
        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      }

      String scenario_text = "";
      //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
      //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
      //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
      this.graphics.text(scenario_text, ((this.startDay - 1) - ((0 - 12) / 24.0)) * sx_Plot, 0.9 * sx_Plot / this.horizontalUnitScale);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, CENTER);
      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(0);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, CENTER);
      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(0);

      this.graphics.text(STAT_N_Title[l], -0.3 * sx_Plot / this.horizontalUnitScale, 1.2 * sx_Plot / this.horizontalUnitScale);
      //?? French


      float pal_length = 400;
      float pal_ox = 700;
      float pal_oy = 110;
      for (int q = 0; q < 11; q++) {
        float _u = 0;

        if (this.impactTypeIndex == Impact_ACTIVE) _u = 0.1 * q;
        if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.2 * q - 0.5;

        _u = applyPalDirection(_u, PAL_direction);

        float[] COL = PAINT.getColorStyle(PAL_type, _u);
        this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
        this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

        this.graphics.strokeWeight(0);
        this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

        applyLegendTextStyle(COL);

        this.graphics.textSize(15.0 * this.view_S);
        this.graphics.textAlign(CENTER, CENTER);

        float swatchValue = 0;
        String swatchUnit = "";
        if (this.impactTypeIndex == Impact_ACTIVE) { swatchValue = funcs.roundTo(0.5 * q / PAL_multiplier, 0.1); swatchUnit = " kWh/m\u00B2"; }
        if (this.impactTypeIndex == Impact_PASSIVE) { swatchValue = funcs.roundTo(2.0 * (q - 5) / PAL_multiplier, 0.1); swatchUnit = " %kWh\u00B0C/m\u00B2"; }
        this.graphics.text(nf(swatchValue, 1, 1), (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

        this.recordPaletteSwatchHover(
          (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
          (pal_length / 11.0) * this.view_S, 20 * this.view_S,
          nf(swatchValue, 1, 1) + swatchUnit, COL
        );
      }

      if (this.PrintTtitle) {

        this.graphics.stroke(0);
        this.graphics.fill(0);
        this.graphics.strokeWeight(this.strokeScale * 0);

        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
        this.graphics.textAlign(RIGHT, TOP);
        if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
        if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
        if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);


        String Model_Description = "";


        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
        this.graphics.textAlign(LEFT, TOP);
        if (this.impactTypeIndex == Impact_ACTIVE) {
          this.graphics.text((Model_Description + "Analysis of Active Potentials (kW/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
          //?? French
        }
        if (this.impactTypeIndex == Impact_PASSIVE) {
          this.graphics.text((Model_Description + "Analysis of Passive Potentials (%kW°C/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
          //?? French
        }
      }
    }

    if (allSolarImpacts.displayImage) {
      view_changed();
    }

  }


  void plotImpact_global (int start_k, int end_k, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    if (GlobalSolar_rebuild_array) {
      GlobalSolar_resize_array();
    }

    if (this.impactGraphIndex == impactGraphIndex_GLOBAL_ACTIVE) this.impactTypeIndex = Impact_ACTIVE;
    if (this.impactGraphIndex == impactGraphIndex_GLOBAL_PASSIVE) this.impactTypeIndex = Impact_PASSIVE;

    float values_R_dir;
    float values_R_dif;
    float values_E_dir;
    float values_E_dif;

    int now_i = 0;
    int now_j = 0;

    int PAL_type = 0;
    int PAL_direction = 1;

    if (this.impactTypeIndex == Impact_ACTIVE) {
      PAL_type = this.activeColorScaleIndex;
      PAL_direction = this.activeColorScaleDirection;
    }
    if (this.impactTypeIndex == Impact_PASSIVE) {
      PAL_type = this.passiveColorScaleIndex;
      PAL_direction = this.passiveColorScaleDirection;
    }

    float PAL_multiplier = 1;
    if (this.impactTypeIndex == Impact_ACTIVE) PAL_multiplier = this.activeColorScaleFactor;
    if (this.impactTypeIndex == Impact_PASSIVE) PAL_multiplier = this.passiveColorScaleFactor;
    PAL_multiplier = this.paletteColorScaleMultiplier(PAL_multiplier);


    int l = this.impactLayerIndex;

    float[][] TOTALvaluesSUM_RAD = new float [1 + int(90 / Sky3D.inclinationStep)][1 + int(360 / Sky3D.orientationStep)];
    float[][] TOTALvaluesSUM_EFF_P = new float [1 + int(90 / Sky3D.inclinationStep)][1 + int(360 / Sky3D.orientationStep)];
    float[][] TOTALvaluesSUM_EFF_N = new float [1 + int(90 / Sky3D.inclinationStep)][1 + int(360 / Sky3D.orientationStep)];
    int[][] TOTALvaluesNUM = new int [1 + int(90 / Sky3D.inclinationStep)][1 + int(360 / Sky3D.orientationStep)];

    for (int a = 0; a <= int (90 / Sky3D.inclinationStep); a++) {
      java.util.Arrays.fill(TOTALvaluesSUM_RAD[a], FLOAT_undefined);
      java.util.Arrays.fill(TOTALvaluesSUM_EFF_P[a], FLOAT_undefined);
      java.util.Arrays.fill(TOTALvaluesSUM_EFF_N[a], FLOAT_undefined);
      java.util.Arrays.fill(TOTALvaluesNUM[a], 0);
    }

    for (int j = this.startDay; j < this.endDay; j++) {

      now_j = (j * int(this.dayIncrement) + TIME.beginDay + 366) % 366;

      if (now_j >= 366) {
        now_j = now_j % 366;
      }
      if (now_j < 0) {
        now_j = (now_j + 366) % 366;
      }

      float DATE_ANGLE = (360 * ((286 + now_j) % 366) / 366.0);

      int[] allNk = FIND_SCENARIOS_CLOSE_TO_DAILY_STAT(l, start_k, end_k, j, DATE_ANGLE, this.impactTypeIndex);
      if (allNk.length == 0) continue;

      // One (now_k, now_j) pair per sampled scenario - averagedScenarioHourlyValues()
      // below reads and averages across these instead of a single scenario's
      // own (possibly noisy/extreme) hourly values.
      int[] sampleNowK = new int[allNk.length];
      int[] sampleNowJ = new int[allNk.length];
      for (int s = 0; s < allNk.length; s++) {
        int sample_k = int(allNk[s] / this.daysMergedCount);
        int sample_j_ADD = allNk[s] % this.daysMergedCount;
        sampleNowK[s] = sample_k + start_k;
        sampleNowJ[s] = computeWrappedDayIndex(j, sample_j_ADD);
      }

      // Filled in alongside the quad drawing below, one day's worth at a
      // time - unlike TOTALvaluesSUM_RAD/EFF_P/EFF_N above (which persist
      // across the whole day loop, for the summary dome), valuesSUM_RAD/
      // EFF_P/EFF_N themselves are plain local variables recomputed fresh
      // for every (a,b) wedge, with nothing else capturing a given day's
      // own full grid anywhere else - exactly what a hover lookup, run
      // later on a different frame, needs something to read from.
      float[][] dayHoverRAD = new float [1 + int(90 / Sky3D.inclinationStep)][int(360 / Sky3D.orientationStep)];
      float[][] dayHoverEFF_P = new float [1 + int(90 / Sky3D.inclinationStep)][int(360 / Sky3D.orientationStep)];
      float[][] dayHoverEFF_N = new float [1 + int(90 / Sky3D.inclinationStep)][int(360 / Sky3D.orientationStep)];
      for (int aa = 0; aa < dayHoverRAD.length; aa++) {
        java.util.Arrays.fill(dayHoverRAD[aa], FLOAT_undefined);
        java.util.Arrays.fill(dayHoverEFF_P[aa], FLOAT_undefined);
        java.util.Arrays.fill(dayHoverEFF_N[aa], FLOAT_undefined);
      }

      for (int a = 0; a <= int (90 / Sky3D.inclinationStep); a++) {
        float Alpha = a * Sky3D.inclinationStep;
        for (int b = 0; b < int (360 / Sky3D.orientationStep); b++) {
          float Beta = b * Sky3D.orientationStep;

          float valuesSUM_RAD = 0;
          float valuesSUM_EFF_P = 0;
          float valuesSUM_EFF_N = 0;
          int valuesNUM = 0;


          for (int i = 0; i < 24; i++) {
            if (this.isInHourlyRange(i)) {
              float HOUR_ANGLE = i;
              float[] SunR = funcs.SunPosition(((float) STATION.getLatitude()), DATE_ANGLE, HOUR_ANGLE);

              if (SunR[3] > 0) {

                now_i = i;

                float[] avg = averagedScenarioHourlyValues(now_i, sampleNowK, sampleNowJ, l);

                if (avg == null) {
                  values_R_dir = FLOAT_undefined;
                  values_R_dif = FLOAT_undefined;
                  values_E_dir = FLOAT_undefined;
                  values_E_dif = FLOAT_undefined;
                } else {

                  values_R_dir = avg[0];
                  values_R_dif = avg[1];
                  values_E_dir = avg[2];
                  values_E_dif = avg[3];

                  if (is_undefined(valuesSUM_RAD)) {
                    valuesSUM_RAD = 0;
                    valuesSUM_EFF_P = 0;
                    valuesSUM_EFF_N = 0;
                    valuesNUM = 0;
                  } else {

                    if (values_E_dir < 0) {
                      valuesSUM_EFF_N += -SolarAtSurface(SunR[1], SunR[2], SunR[3], values_E_dir, values_E_dif, Alpha, Beta, globalAlbedo);
                    } else {
                      valuesSUM_EFF_P += SolarAtSurface(SunR[1], SunR[2], SunR[3], values_E_dir, values_E_dif, Alpha, Beta, globalAlbedo);
                    }

                    valuesSUM_RAD += SolarAtSurface(SunR[1], SunR[2], SunR[3], values_R_dir, values_R_dif, Alpha, Beta, globalAlbedo);

                    valuesNUM += 1;
                  }
                }
              }
            }
          }


          if (valuesNUM != 0) {
            //float valuesMUL = funcs.DayTime(((float) STATION.getLatitude()), DATE_ANGLE) / (1.0 * valuesNUM);
            //float valuesMUL = int(funcs.DayTime(((float) STATION.getLatitude()), DATE_ANGLE)) / (1.0 * valuesNUM);
            float valuesMUL = funcs.roundTo(this.effectiveDayTime(((float) STATION.getLatitude()), DATE_ANGLE), 1) / (1.0 * valuesNUM);

            valuesSUM_RAD *= valuesMUL;
            valuesSUM_EFF_P *= valuesMUL;
            valuesSUM_EFF_N *= valuesMUL;

            if (TOTALvaluesNUM[a][b] == 0) {
              TOTALvaluesSUM_RAD[a][b] = 0;
              TOTALvaluesSUM_EFF_P[a][b] = 0;
              TOTALvaluesSUM_EFF_N[a][b] = 0;
            }

            TOTALvaluesSUM_RAD[a][b] += valuesSUM_RAD;
            TOTALvaluesSUM_EFF_P[a][b] += valuesSUM_EFF_P;
            TOTALvaluesSUM_EFF_N[a][b] += valuesSUM_EFF_N;
            TOTALvaluesNUM[a][b] += 1;
          } else {
            valuesSUM_RAD = FLOAT_undefined;
            valuesSUM_EFF_P = FLOAT_undefined;
            valuesSUM_EFF_N = FLOAT_undefined;
          }

          dayHoverRAD[a][b] = valuesSUM_RAD;
          dayHoverEFF_P[a][b] = valuesSUM_EFF_P;
          dayHoverEFF_N[a][b] = valuesSUM_EFF_N;

          float COMPARISON = solarComparisonScore(valuesSUM_EFF_P, valuesSUM_EFF_N);


          float valuesSUM = FLOAT_undefined;
          if (this.impactTypeIndex == Impact_ACTIVE) valuesSUM = valuesSUM_RAD;
          if (this.impactTypeIndex == Impact_PASSIVE) valuesSUM = COMPARISON;

          //if ((Alpha == 90.0) && (Beta == 0.0)) println("SPHERICAL >> valuesSUM_RAD:", valuesSUM_RAD, "COMPARISON:", COMPARISON);

          if (is_defined(valuesSUM)) {

            float _u = 0;

            if (this.impactTypeIndex == Impact_ACTIVE) _u = (0.2 * PAL_multiplier * valuesSUM);
            if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.5 + 0.5 * (0.2 * PAL_multiplier * valuesSUM);

            _u = applyPalDirection(_u, PAL_direction);

            //float[] COL = PAINT.getColorStyle(PAL_type, _u);
            float[] COL = PAINT.getColorStyle(PAL_type, funcs.roundTo(_u, 0.1));
            this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
            this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);


            this.graphics.strokeWeight(0);

            float x1 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y1 = (                         -(90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float x2 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y2 = (                         -(90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;

            float x3 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y3 = (                         -(90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float x4 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y4 = (                         -(90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;

            this.graphics.quad(x1, y1, x2, y2, x3, y3, x4, y4);
          }
        }
      }

      {
        // Center of this dome (Alpha=90, the wedge radius-0 point) and a
        // point exactly 1 degree of radius further out, both run through
        // screenX/screenY while this same transform is still active -
        // measuring the screen-space distance between them, rather than
        // hand-computing a scale factor, means this stays correct
        // whichever setupPlot_N layout is actually positioning this dome.
        float domeCenterLocalX = (j + (this.centralGraphOffsetX + 0.5)) * sx_Plot;
        float oneDegreeLocalX = (j + (this.centralGraphOffsetX + 0.5) + 1 * (this.centralGraphScale / 200)) * sx_Plot;

        GlobalPoseHoverInfo info = new GlobalPoseHoverInfo();
        info.centerX = this.graphics.screenX(domeCenterLocalX, 0);
        info.centerY = this.graphics.screenY(domeCenterLocalX, 0);
        float edgeX = this.graphics.screenX(oneDegreeLocalX, 0);
        float edgeY = this.graphics.screenY(oneDegreeLocalX, 0);
        info.pixelsPerDegree = dist(info.centerX, info.centerY, edgeX, edgeY);
        info.impactTypeIndex = this.impactTypeIndex;
        info.snapshotRAD = dayHoverRAD;
        info.snapshotEFF_P = dayHoverEFF_P;
        info.snapshotEFF_N = dayHoverEFF_N;
        this.globalPoseHoverInfo.add(info);
      }

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);

      String scenario_text = "";
      //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
      //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
      //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
      this.graphics.text(scenario_text, (j - ((0 - 12) / 24.0)) * sx_Plot, 0.95 * sx_Plot / this.horizontalUnitScale);
    }



    if (this.showImpactSummary) {

      int j = -1; // << to put the summary graph before the daily graphs

      for (int a = 0; a <= int (90 / Sky3D.inclinationStep); a++) {
        float Alpha = a * Sky3D.inclinationStep;
        for (int b = 0; b < int (360 / Sky3D.orientationStep); b++) {
          float Beta = b * Sky3D.orientationStep;

          if (TOTALvaluesNUM[a][b] != 0) {
            TOTALvaluesSUM_RAD[a][b] /= 1.0 * TOTALvaluesNUM[a][b];
            TOTALvaluesSUM_EFF_P[a][b] /= 1.0 * TOTALvaluesNUM[a][b];
            TOTALvaluesSUM_EFF_N[a][b] /= 1.0 * TOTALvaluesNUM[a][b];
          } else {
            TOTALvaluesSUM_RAD[a][b] = FLOAT_undefined;
            TOTALvaluesSUM_EFF_P[a][b] = FLOAT_undefined;
            TOTALvaluesSUM_EFF_N[a][b] = FLOAT_undefined;
          }


          float COMPARISON = solarComparisonScore(TOTALvaluesSUM_EFF_P[a][b], TOTALvaluesSUM_EFF_N[a][b]);


          float valuesSUM = FLOAT_undefined;
          if (this.impactTypeIndex == Impact_ACTIVE) valuesSUM = TOTALvaluesSUM_RAD[a][b];
          if (this.impactTypeIndex == Impact_PASSIVE) valuesSUM = COMPARISON;

          //if ((Alpha == 90.0) && (Beta == 0.0)) println("SPHERICAL >> (TOTAL) valuesSUM_RAD:", TOTALvaluesSUM_RAD[a][b], "COMPARISON:", COMPARISON);

          if (is_defined(valuesSUM)) {

            float _u = 0;

            if (this.impactTypeIndex == Impact_ACTIVE) _u = (0.2 * PAL_multiplier * valuesSUM);
            if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.5 + 0.5 * (0.2 * PAL_multiplier * valuesSUM);

            _u = applyPalDirection(_u, PAL_direction);

            //float[] COL = PAINT.getColorStyle(PAL_type, _u);
            float[] COL = PAINT.getColorStyle(PAL_type, funcs.roundTo(_u, 0.1));
            this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
            this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

            this.graphics.strokeWeight(0);

            float x1 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y1 = (                         -(90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float x2 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y2 = (                         -(90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 - 0.5 * Sky3D.orientationStep))) * sx_Plot;

            float x3 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y3 = (                         -(90 - Alpha + 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float x4 = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;
            float y4 = (                         -(90 - Alpha - 0.5 * Sky3D.inclinationStep) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90 + 0.5 * Sky3D.orientationStep))) * sx_Plot;

            this.graphics.quad(x1, y1, x2, y2, x3, y3, x4, y4);
          }
        }
      }

      {
        float domeCenterLocalX = (j + (this.centralGraphOffsetX + 0.5)) * sx_Plot;
        float oneDegreeLocalX = (j + (this.centralGraphOffsetX + 0.5) + 1 * (this.centralGraphScale / 200)) * sx_Plot;

        GlobalPoseHoverInfo info = new GlobalPoseHoverInfo();
        info.centerX = this.graphics.screenX(domeCenterLocalX, 0);
        info.centerY = this.graphics.screenY(domeCenterLocalX, 0);
        float edgeX = this.graphics.screenX(oneDegreeLocalX, 0);
        float edgeY = this.graphics.screenY(oneDegreeLocalX, 0);
        info.pixelsPerDegree = dist(info.centerX, info.centerY, edgeX, edgeY);
        info.impactTypeIndex = this.impactTypeIndex;
        info.snapshotRAD = TOTALvaluesSUM_RAD;
        info.snapshotEFF_P = TOTALvaluesSUM_EFF_P;
        info.snapshotEFF_N = TOTALvaluesSUM_EFF_N;
        this.globalPoseHoverInfo.add(info);
      }

      this.graphics.strokeWeight(this.strokeScale * 2);
      this.graphics.stroke(0);
      this.graphics.noFill();
      this.graphics.rect((j + (this.centralGraphOffsetX + 0.5) - 100 * (this.centralGraphScale / 200)) * sx_Plot, (-100 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot, (200 * (this.centralGraphScale / 200)) * sx_Plot);


      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);

      String scenario_text = "";
      //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
      //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
      //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
      this.graphics.text(scenario_text, (j - ((0 - 12) / 24.0)) * sx_Plot, 0.95 * sx_Plot / this.horizontalUnitScale);

      int keep_STUDY_startDay = this.startDay;
      int keep_STUDY_endDay = this.endDay;
      this.startDay = j;
      this.endDay = j + 1;
      this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);
      this.startDay = keep_STUDY_startDay;
      this.endDay = keep_STUDY_endDay;
    }


    String scenario_text = "";
    //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
    //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
    //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
    this.graphics.text(scenario_text, ((this.startDay - 1) - ((0 - 12) / 24.0)) * sx_Plot, 0.9 * sx_Plot / this.horizontalUnitScale);

    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(RIGHT, CENTER);
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.strokeWeight(0);
    this.graphics.text(STAT_N_Title[l], -0.3 * sx_Plot / this.horizontalUnitScale, 1.2 * sx_Plot / this.horizontalUnitScale);
    //?? French

    float pal_length = 400;
    float pal_ox = 700;
    float pal_oy = 110;
    for (int q = 0; q < 11; q++) {
      float _u = 0;

      if (this.impactTypeIndex == Impact_ACTIVE) _u = 0.1 * q;
      if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.2 * q - 0.5;

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      this.graphics.strokeWeight(0);
      this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

      applyLegendTextStyle(COL);

      this.graphics.textSize(15.0 * this.view_S);
      this.graphics.textAlign(CENTER, CENTER);

      float swatchValue = 0;
      String swatchUnit = "";
      if (this.impactTypeIndex == Impact_ACTIVE) { swatchValue = funcs.roundTo(0.5 * q / PAL_multiplier, 0.1); swatchUnit = " kWh/m\u00B2"; }
      if (this.impactTypeIndex == Impact_PASSIVE) { swatchValue = funcs.roundTo(2.0 * (q - 5) / PAL_multiplier, 0.1); swatchUnit = " %kWh\u00B0C/m\u00B2"; }
      this.graphics.text(nf(swatchValue, 1, 1), (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

      this.recordPaletteSwatchHover(
        (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
        (pal_length / 11.0) * this.view_S, 20 * this.view_S,
        nf(swatchValue, 1, 1) + swatchUnit, COL
      );
    }


    if (this.PrintTtitle) {

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(this.strokeScale * 0);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, TOP);

      if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);


      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(LEFT, TOP);
      if (this.impactTypeIndex == Impact_ACTIVE) {
        this.graphics.text(("Solar radiation on hemisphere (kW/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
      if (this.impactTypeIndex == Impact_PASSIVE) {
        this.graphics.text(("Solar effects on hemisphere (%kW°C/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
    }

    this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);
  }


  void plotImpact_sunpath (int start_k, int end_k, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {
    float savedActiveColorScaleFactor = this.activeColorScaleFactor;
    this.activeColorScaleFactor = 1;

    if (this.impactGraphIndex == impactGraphIndex_SUNPATH_ACTIVE) this.impactTypeIndex = Impact_ACTIVE;
    if (this.impactGraphIndex == impactGraphIndex_SUNPATH_PASSIVE) this.impactTypeIndex = Impact_PASSIVE;

    float values_R_dir;
    float values_R_dif;
    float values_E_dir;
    float values_E_dif;

    int now_i = 0;
    int now_j = 0;

    int PAL_type = 0;
    int PAL_direction = 1;

    if (this.impactTypeIndex == Impact_ACTIVE) {
      PAL_type = this.activeColorScaleIndex;
      PAL_direction = this.activeColorScaleDirection;
    }
    if (this.impactTypeIndex == Impact_PASSIVE) {
      PAL_type = this.passiveColorScaleIndex;
      PAL_direction = this.passiveColorScaleDirection;
    }

    float PAL_multiplier = 1;
    if (this.impactTypeIndex == Impact_ACTIVE) PAL_multiplier = this.activeColorScaleFactor;
    if (this.impactTypeIndex == Impact_PASSIVE) PAL_multiplier = this.passiveColorScaleFactor;

    this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);

    int l = this.impactLayerIndex;

    for (int j = this.startDay; j < this.endDay; j++) {

      now_j = (j * int(this.dayIncrement) + TIME.beginDay + 366) % 366;

      if (now_j >= 366) {
        now_j = now_j % 366;
      }
      if (now_j < 0) {
        now_j = (now_j + 366) % 366;
      }

      float DATE_ANGLE = (360 * ((286 + now_j) % 366) / 366.0);

      int[] allNk = FIND_SCENARIOS_CLOSE_TO_DAILY_STAT(l, start_k, end_k, j, DATE_ANGLE, this.impactTypeIndex);
      if (allNk.length == 0) continue;

      // One (now_k, now_j) pair per sampled scenario - averagedScenarioHourlyValues()
      // below reads and averages across these instead of a single scenario's
      // own (possibly noisy/extreme) hourly values.
      int[] sampleNowK = new int[allNk.length];
      int[] sampleNowJ = new int[allNk.length];
      for (int s = 0; s < allNk.length; s++) {
        int sample_k = int(allNk[s] / this.daysMergedCount);
        int sample_j_ADD = allNk[s] % this.daysMergedCount;
        sampleNowK[s] = sample_k + start_k;
        sampleNowJ[s] = computeWrappedDayIndex(j, sample_j_ADD);
      }

      float valuesSUM_RAD = 0;
      float valuesSUM_EFF = 0;
      int valuesNUM = 0;

      for (int i = 0; i < 24; i++) {
        if (this.isInHourlyRange(i)) {
          float HOUR_ANGLE = i;
          float[] SunR = funcs.SunPosition(((float) STATION.getLatitude()), DATE_ANGLE, HOUR_ANGLE);

          if (SunR[3] > 0) {
            float Alpha = 90 - funcs.acos_ang(SunR[3]);
            float Beta = 180 - funcs.atan2_ang(SunR[1], SunR[2]);

            now_i = i;

            float[] avg = averagedScenarioHourlyValues(now_i, sampleNowK, sampleNowJ, l);

            if (avg == null) {
              values_R_dir = FLOAT_undefined;
              values_R_dif = FLOAT_undefined;
              values_E_dir = FLOAT_undefined;
              values_E_dif = FLOAT_undefined;
            } else {

              values_R_dir = avg[0];
              values_R_dif = avg[1];
              values_E_dir = avg[2];
              values_E_dif = avg[3];

              if (is_undefined(valuesSUM_RAD)) {
                valuesSUM_RAD = 0;
                valuesSUM_EFF = 0;
                valuesNUM = 0;
              } else {
                valuesSUM_RAD = (values_R_dir); // direct beam radiation
                valuesSUM_EFF = (values_E_dir); // direct beam effect
                valuesNUM = 1;
              }
            }

            float valuesSUM = FLOAT_undefined;
            if (this.impactTypeIndex == Impact_ACTIVE) valuesSUM = valuesSUM_RAD;
            if (this.impactTypeIndex == Impact_PASSIVE) valuesSUM = valuesSUM_EFF;

            if (is_defined(valuesSUM)) {

              float _u = 0;

              if (this.impactTypeIndex == Impact_ACTIVE) _u = (PAL_multiplier * valuesSUM);
              if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.5 + 0.5 * (PAL_multiplier * valuesSUM);

              _u = applyPalDirection(_u, PAL_direction);

              float[] COL = PAINT.getColorStyle(PAL_type, _u);
              this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
              this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

              this.graphics.strokeWeight(0);

              float pointLocalX = (j + (this.centralGraphOffsetX + 0.5) + (90 - Alpha) * (this.centralGraphScale / 200) * (funcs.cos_ang(Beta - 90))) * sx_Plot;
              float pointLocalY = -((90 - Alpha) * (this.centralGraphScale / 200) * (funcs.sin_ang(Beta - 90))) * sx_Plot;

              this.graphics.ellipse(pointLocalX, pointLocalY, 0.075 * sx_Plot, 0.075 * sx_Plot);

              {
                SunpathHoverPoint hoverPoint = new SunpathHoverPoint();
                hoverPoint.screenX = this.graphics.screenX(pointLocalX, pointLocalY);
                hoverPoint.screenY = this.graphics.screenY(pointLocalX, pointLocalY);
                float edgeScreenX = this.graphics.screenX(pointLocalX + 0.075 * sx_Plot, pointLocalY);
                float edgeScreenY = this.graphics.screenY(pointLocalX + 0.075 * sx_Plot, pointLocalY);
                hoverPoint.hitRadius = dist(hoverPoint.screenX, hoverPoint.screenY, edgeScreenX, edgeScreenY);
                hoverPoint.Alpha = Alpha;
                hoverPoint.Beta = Beta;
                hoverPoint.valuesSUM = valuesSUM;
                hoverPoint.impactTypeIndex = this.impactTypeIndex;
                hoverPoint.hour = i;
                hoverPoint.calendarDay = j;
                hoverPoint.daysMergedHalf = (this.daysMergedCount > 1) ? int(this.daysMergedCount / 2) : 0;
                this.sunpathHoverPoints.add(hoverPoint);
              }

              applyLegendTextStyle(COL);

              this.graphics.textSize(this.view_S * 4.0 * this.horizontalUnitScale);

              this.graphics.textAlign(CENTER, CENTER);
              if (this.impactTypeIndex == Impact_ACTIVE) this.graphics.text(nf(valuesSUM, 1, 1), pointLocalX, pointLocalY);
              if (this.impactTypeIndex == Impact_PASSIVE) this.graphics.text(nf(valuesSUM, 1, 1), pointLocalX, pointLocalY);
            }
          }
        }
      }

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.textAlign(CENTER, CENTER);
      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);

      String scenario_text = "";
      //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
      //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
      //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
      this.graphics.text(scenario_text, (j - ((0 - 12) / 24.0)) * sx_Plot, 0.95  * sx_Plot / this.horizontalUnitScale);
    }

    String scenario_text = "";
    //if (currentDataSource == dataID_climateEngineering) scenario_text += "Year: " + nf(nk + climateEngineeringStart - 1, 0);
    //if (currentDataSource == dataID_climateArchive) scenario_text += "Year: " + nf(nk + climateArchiveStart - 1, 0);
    //if (currentDataSource == dataID_ensembleForecast) scenario_text += "Member: " + nf(nk, 0);
    this.graphics.text(scenario_text, ((this.startDay - 1) - ((0 - 12) / 24.0)) * sx_Plot, 0.9 * sx_Plot / this.horizontalUnitScale);

    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(RIGHT, CENTER);
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.strokeWeight(0);
    this.graphics.text(STAT_N_Title[l], -0.3 * sx_Plot / this.horizontalUnitScale, 1.2 * sx_Plot / this.horizontalUnitScale);
    //?? French


    float pal_length = 400;
    float pal_ox = 700;
    float pal_oy = 110;
    for (int q = 0; q < 11; q++) {
      float _u = 0;

      if (this.impactTypeIndex == Impact_ACTIVE) _u = 0.1 * q;
      if (this.impactTypeIndex == Impact_PASSIVE) _u = 0.2 * q - 0.5;

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      this.graphics.strokeWeight(0);
      this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

      applyLegendTextStyle(COL);

      this.graphics.textSize(15.0 * this.view_S);
      this.graphics.textAlign(CENTER, CENTER);

      float swatchValue = 0;
      String swatchUnit = "";
      if (this.impactTypeIndex == Impact_ACTIVE) { swatchValue = 0.1 * q / PAL_multiplier; swatchUnit = " kWh/m\u00B2"; }
      if (this.impactTypeIndex == Impact_PASSIVE) { swatchValue = funcs.roundTo(0.4 * (q - 5) / PAL_multiplier, 0.1); swatchUnit = " kWh\u00B0C/m\u00B2"; }
      this.graphics.text(nf(swatchValue, 1, 1), (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

      this.recordPaletteSwatchHover(
        (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
        (pal_length / 11.0) * this.view_S, 20 * this.view_S,
        nf(swatchValue, 1, 1) + swatchUnit, COL
      );
    }


    if (this.PrintTtitle) {

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(this.strokeScale * 0);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, TOP);

      if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);


      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(LEFT, TOP);
      if (this.impactTypeIndex == Impact_ACTIVE) {
        this.graphics.text(("Direct solar radiation (kWh/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
      if (this.impactTypeIndex == Impact_PASSIVE) {
        this.graphics.text(("Direct solar effects (kWh°C/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
        //?? French
      }
    }

    this.activeColorScaleFactor = savedActiveColorScaleFactor;
  }


  void plotImpact_cycles (int start_k, int end_k, float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {
    float savedActiveColorScaleFactor = this.activeColorScaleFactor;
    this.activeColorScaleFactor = 1;

    int l = this.impactLayerIndex;

    int target_window = TypeWindow.STUDY;

    Sun3D.drawPattern(TypeWindow.STUDY, x_Plot, y_Plot, 0, sx_Plot);

    if (this.endDay == 2) {
      for (int j = this.startDay; j < this.endDay; j++) {

        float ox = (j + (this.centralGraphOffsetX + 0.5)) * sx_Plot;

        Sun3D.drawGrid(TypeWindow.STUDY, ox + x_Plot, y_Plot, 0, sx_Plot, j * 180 - 90, j * 180 + 90);

      }
    }

    this.drawPositionGrid(x_Plot, y_Plot, sx_Plot, sy_Plot, 0);

    this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
    this.graphics.textAlign(RIGHT, CENTER);
    this.graphics.stroke(0);
    this.graphics.fill(0);
    this.graphics.strokeWeight(0);
    this.graphics.text(STAT_N_Title[l], -0.3 * sx_Plot / this.horizontalUnitScale, 1.2 * sx_Plot / this.horizontalUnitScale);
    //?? French

    int PAL_type = 0;
    int PAL_direction = 1;

    if (this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) {
      PAL_type = this.activeColorScaleIndex;
      PAL_direction = this.activeColorScaleDirection;
    }
    if (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) {
      PAL_type = this.passiveColorScaleIndex;
      PAL_direction = this.passiveColorScaleDirection;
    }

    float PAL_multiplier = 1;
    if (this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) PAL_multiplier = this.activeColorScaleFactor;
    if (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) PAL_multiplier = this.passiveColorScaleFactor;

    float pal_length = 400;
    float pal_ox = 700;
    float pal_oy = 110;

    if (this.endDay == 2) {
      pal_ox = (viewLayout == 2) ? 700 : 380;
      pal_oy = (viewLayout == 2) ? 375 : -275;
    }

    for (int q = 0; q < 11; q++) {
      float _u = 0;

      if (this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) _u = 0.1 * q;
      if (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) _u = 0.2 * q - 0.5;

      _u = applyPalDirection(_u, PAL_direction);

      float[] COL = PAINT.getColorStyle(PAL_type, _u);
      this.graphics.fill(COL[1], COL[2], COL[3], COL[0]);
      this.graphics.stroke(COL[1], COL[2], COL[3], COL[0]);

      this.graphics.strokeWeight(0);
      this.graphics.rect((pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S, (pal_length / 11.0) * this.view_S, 20 * this.view_S);

      applyLegendTextStyle(COL);

      this.graphics.textSize(15.0 * this.view_S);
      this.graphics.textAlign(CENTER, CENTER);

      float swatchValue = 0;
      String swatchUnit = "";
      if (this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) { swatchValue = 0.1 * q / PAL_multiplier; swatchUnit = " kWh/m\u00B2"; }
      if (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) { swatchValue = funcs.roundTo(0.4 * (q - 5) / PAL_multiplier, 0.1); swatchUnit = " kWh\u00B0C/m\u00B2"; }
      this.graphics.text(nf(swatchValue, 1, 1), (20 + pal_ox + q * (pal_length / 11.0)) * this.view_S, (10 + pal_oy - 0.05 * 20) * this.view_S);

      this.recordPaletteSwatchHover(
        (pal_ox + q * (pal_length / 11.0)) * this.view_S, pal_oy * this.view_S,
        (pal_length / 11.0) * this.view_S, 20 * this.view_S,
        nf(swatchValue, 1, 1) + swatchUnit, COL
      );
    }


    if (this.PrintTtitle) {

      this.graphics.stroke(0);
      this.graphics.fill(0);
      this.graphics.strokeWeight(this.strokeScale * 0);

      this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
      this.graphics.textAlign(RIGHT, TOP);

      if (currentDataSource == dataID_climateEngineering) this.graphics.text(("[" + String.valueOf(start_k + climateEngineeringStart) + "-" + String.valueOf(end_k + climateEngineeringStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_climateArchive) this.graphics.text(("[" + String.valueOf(start_k + climateArchiveStart) + "-" + String.valueOf(end_k + climateArchiveStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);
      if (currentDataSource == dataID_ensembleForecast) this.graphics.text(("[" + String.valueOf(start_k + ensembleForecastStart) + "-" + String.valueOf(end_k + ensembleForecastStart) + "] "), 0, -1.2 * sx_Plot / this.horizontalUnitScale);

      if (this.endDay == 2) {
        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
        this.graphics.textAlign(CENTER, TOP);
        if (this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) {
          this.graphics.text(("Direct solar radiation (kWh/m²)"), (pal_ox + 5 * (pal_length / 11.0)) * this.view_S + (pal_length / 11.0) * this.view_S, pal_oy * this.view_S + 25 * this.view_S);
          //?? French
        }
        if (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) {
          this.graphics.text(("Direct solar effects (kWh°C/m²)"), (pal_ox + 5 * (pal_length / 11.0)) * this.view_S + (pal_length / 11.0) * this.view_S, pal_oy * this.view_S + 25 * this.view_S);
          //?? French
        }
      } else {
        this.graphics.textSize(sx_Plot * 0.250 / this.horizontalUnitScale);
        this.graphics.textAlign(LEFT, TOP);
        if (this.impactTypeIndex == Impact_ACTIVE) {
          this.graphics.text(("Direct solar radiation (kWh/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
          //?? French
        }
        if (this.impactTypeIndex == Impact_PASSIVE) {
          this.graphics.text(("Direct solar effects (kWh°C/m²)"), 0, 1.1 * sx_Plot / this.horizontalUnitScale);
          //?? French
        }
      }
    }

    this.activeColorScaleFactor = savedActiveColorScaleFactor;
  }


  void plotImpact (float x_Plot, float y_Plot, float sx_Plot, float sy_Plot) {

    this.graphics.pushMatrix();
    this.graphics.translate(x_Plot, y_Plot);

    float keep_STUDY_dayIncrement = this.dayIncrement;
    int keep_STUDY_daysMergedCount = this.daysMergedCount;

    if ((currentDataSource == dataID_ensembleForecast) ||
        (currentDataSource == dataID_ensembleObservation)) {

      this.dayIncrement = 1;
      this.daysMergedCount = 1;
    }

    int[] startK_endK = get_startK_endK();
    int start_k = startK_endK[0];
    int end_k = startK_endK[1];
    int count_k = 1 + end_k - start_k;
    if (count_k < 0) count_k = 0;


    if ((this.impactGraphIndex == impactGraphIndex_WIND_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_WIND_PASSIVE)) {
      this.plotImpact_wind(start_k, end_k, count_k, x_Plot, y_Plot, sx_Plot, sy_Plot);
    }




    if ((this.impactGraphIndex == impactGraphIndex_URBAN_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_URBAN_PASSIVE)) {
      this.plotImpact_urban(start_k, end_k, sx_Plot);
    }



    if ((this.impactGraphIndex == impactGraphIndex_GLOBAL_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_GLOBAL_PASSIVE)) {
      this.plotImpact_global(start_k, end_k, x_Plot, y_Plot, sx_Plot, sy_Plot);
    }


    if ((this.impactGraphIndex == impactGraphIndex_SUNPATH_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_SUNPATH_PASSIVE)) {
      this.plotImpact_sunpath(start_k, end_k, x_Plot, y_Plot, sx_Plot, sy_Plot);
    }


    if ((this.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) || (this.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE)) {
      this.plotImpact_cycles(start_k, end_k, x_Plot, y_Plot, sx_Plot, sy_Plot);
    }



    this.drawDailyGrid(x_Plot, y_Plot, sx_Plot, sy_Plot);


    if ((currentDataSource == dataID_ensembleForecast) ||
        (currentDataSource == dataID_ensembleObservation)) {
    } else {
      this.dayIncrement = keep_STUDY_dayIncrement;
      this.daysMergedCount = keep_STUDY_daysMergedCount;
    }


    this.graphics.popMatrix();
  }




  public void to_XML (XML xml) {

    XML parent = xml.addChild(this.CLASS_STAMP);

    XML_setInt(parent, "startHour", this.startHour);
    XML_setInt(parent, "endHour", this.endHour);
    XML_setInt(parent, "startDay", this.startDay);
    XML_setInt(parent, "endDay", this.endDay);
    XML_setFloat(parent, "dayIncrement", this.dayIncrement);
    XML_setInt(parent, "daysMergedCount", this.daysMergedCount);

    XML_setFloat(parent, "strokeScale", this.strokeScale);
    XML_setFloat(parent, "horizontalUnitScale", this.horizontalUnitScale);

    XML_setInt(parent, "skyScenarioSetting", this.skyScenarioSetting);
    XML_setInt(parent, "temporalFilterSetting", this.temporalFilterSetting);

    XML_setBoolean(parent, "rawLinesExporter", this.rawLinesExporter);
    XML_setBoolean(parent, "normalLinesExporter", this.normalLinesExporter);
    XML_setBoolean(parent, "probabilitiesExporter", this.probabilitiesExporter);

    XML_setInt(parent, "statisticalRangesColorScaleIndex", this.statisticalRangesColorScaleIndex);
    XML_setInt(parent, "statisticalRangesColorScaleDirection", this.statisticalRangesColorScaleDirection);
    XML_setFloat(parent, "statisticalRangesColorScaleFactor", this.statisticalRangesColorScaleFactor);

    XML_setInt(parent, "probabilitiesColorScaleIndex", this.probabilitiesColorScaleIndex);
    XML_setInt(parent, "probabilitiesColorScaleDirection", this.probabilitiesColorScaleDirection);
    XML_setFloat(parent, "probabilitiesColorScaleFactor", this.probabilitiesColorScaleFactor);

    XML_setInt(parent, "activeColorScaleIndex", this.activeColorScaleIndex);
    XML_setInt(parent, "activeColorScaleDirection", this.activeColorScaleDirection);
    XML_setFloat(parent, "activeColorScaleFactor", this.activeColorScaleFactor);

    XML_setInt(parent, "passiveColorScaleIndex", this.passiveColorScaleIndex);
    XML_setInt(parent, "passiveColorScaleDirection", this.passiveColorScaleDirection);
    XML_setFloat(parent, "passiveColorScaleFactor", this.passiveColorScaleFactor);

    XML_setFloat(parent, "opacityPercentage", this.opacityPercentage);
    XML_setFloat(parent, "centralGraphScale", centralGraphScale);
    XML_setFloat(parent, "centralGraphOffsetX", this.centralGraphOffsetX);

    XML_setInt(parent, "plotLayoutIndex", this.plotLayoutIndex);
    XML_setInt(parent, "impactTypeIndex", this.impactTypeIndex);
    XML_setInt(parent, "impactLayerIndex", this.impactLayerIndex);
    XML_setInt(parent, "impactGraphIndex", this.impactGraphIndex);
    XML_setBoolean(parent, "updateImpactGraph", this.updateImpactGraph);
    XML_setBoolean(parent, "showImpactSummary", this.showImpactSummary);

    XML_setBoolean(parent, "showRawLines", this.showRawLines);
    XML_setBoolean(parent, "showStatisticalRanges", this.showStatisticalRanges);
    XML_setBoolean(parent, "showNormalLines", this.showNormalLines);
    XML_setBoolean(parent, "showProbabilities", this.showProbabilities);
    XML_setInt(parent, "probabilityWidthInterval", this.probabilityWidthInterval);
    XML_setFloat(parent, "probabilityHeightInterval", this.probabilityHeightInterval);

    // mouseWheel.pde's own handleStudyWheel()/mouseDragged.pde's own
    // handleStudyDrag() - see userZoom's own comment (above) for why
    // these deliberately persist across everything else but a brand
    // new load, the same way WORLD.zoom/panOffsetLon/panOffsetLat do.
    XML_setFloat(parent, "userZoom", this.userZoom);
    XML_setFloat(parent, "userPanX", this.userPanX);
    XML_setFloat(parent, "userPanY", this.userPanY);
  }


  public void from_XML (XML xml) {

    XML parent = xml.getChild(this.CLASS_STAMP);

    this.startHour = XML_getInt(parent, "startHour");
    this.endHour = XML_getInt(parent, "endHour");
    this.startDay = XML_getInt(parent, "startDay");
    this.endDay = XML_getInt(parent, "endDay");
    this.dayIncrement = XML_getFloat(parent, "dayIncrement");
    this.daysMergedCount = XML_getInt(parent, "daysMergedCount");

    this.strokeScale = XML_getFloat(parent, "strokeScale");
    this.horizontalUnitScale = XML_getFloat(parent, "horizontalUnitScale");

    this.skyScenarioSetting = XML_getInt(parent, "skyScenarioSetting");
    this.temporalFilterSetting = XML_getInt(parent, "temporalFilterSetting");

    this.rawLinesExporter = XML_getBoolean(parent, "rawLinesExporter");
    this.normalLinesExporter = XML_getBoolean(parent, "normalLinesExporter");
    this.probabilitiesExporter = XML_getBoolean(parent, "probabilitiesExporter");

    this.statisticalRangesColorScaleIndex = XML_getInt(parent, "statisticalRangesColorScaleIndex");
    this.statisticalRangesColorScaleDirection = XML_getInt(parent, "statisticalRangesColorScaleDirection");
    this.statisticalRangesColorScaleFactor = XML_getFloat(parent, "statisticalRangesColorScaleFactor");

    this.probabilitiesColorScaleIndex = XML_getInt(parent, "probabilitiesColorScaleIndex");
    this.probabilitiesColorScaleDirection = XML_getInt(parent, "probabilitiesColorScaleDirection");
    this.probabilitiesColorScaleFactor = XML_getFloat(parent, "probabilitiesColorScaleFactor");

    this.activeColorScaleIndex = XML_getInt(parent, "activeColorScaleIndex");
    this.activeColorScaleDirection = XML_getInt(parent, "activeColorScaleDirection");
    this.activeColorScaleFactor = XML_getFloat(parent, "activeColorScaleFactor");

    this.passiveColorScaleIndex = XML_getInt(parent, "passiveColorScaleIndex");
    this.passiveColorScaleDirection = XML_getInt(parent, "passiveColorScaleDirection");
    this.passiveColorScaleFactor = XML_getFloat(parent, "passiveColorScaleFactor");


    this.opacityPercentage = XML_getFloat(parent, "opacityPercentage");
    this.centralGraphScale = XML_getFloat(parent, "centralGraphScale");
    this.centralGraphOffsetX = XML_getFloat(parent, "centralGraphOffsetX");

    this.plotLayoutIndex = XML_getInt(parent, "plotLayoutIndex");
    this.impactTypeIndex = XML_getInt(parent, "impactTypeIndex");
    this.impactLayerIndex = XML_getInt(parent, "impactLayerIndex");
    this.impactGraphIndex = XML_getInt(parent, "impactGraphIndex");
    this.updateImpactGraph = XML_getBoolean(parent, "updateImpactGraph");
    this.showImpactSummary = XML_getBoolean(parent, "showImpactSummary");

    this.showRawLines = XML_getBoolean(parent, "showRawLines");
    this.showStatisticalRanges = XML_getBoolean(parent, "showStatisticalRanges");
    this.showNormalLines = XML_getBoolean(parent, "showNormalLines");
    this.showProbabilities = XML_getBoolean(parent, "showProbabilities");
    this.probabilityWidthInterval = XML_getInt(parent, "probabilityWidthInterval");
    this.probabilityHeightInterval = XML_getFloat(parent, "probabilityHeightInterval");

    // userZoom's own default (1, not 0) matters here specifically: an
    // older save file, from before this field existed, has no
    // "userZoom" attribute at all - XML_getFloat(parent, "userZoom")
    // alone would silently read that as 0 (a zero-scale, invisible
    // graph) instead of "never zoomed". userPanX/userPanY don't need
    // the same treatment - 0 is already the correct "never panned"
    // fallback, same value XML_getFloat's own bare overload already
    // defaults a missing attribute to.
    this.userZoom = XML_getFloat(parent, "userZoom", 1);
    this.userPanX = XML_getFloat(parent, "userPanX");
    this.userPanY = XML_getFloat(parent, "userPanY");
  }


  void revise () {
    this.update = true;
  }
  void updated () {
    this.update = false;
  }
}

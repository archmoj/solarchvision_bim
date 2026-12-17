class UI_caseBar {

  final static String CLASS_STAMP = "uiCaseBar";

  boolean update = true;
  float tab;

  String[][] Items = {
    {"Hours"},
    {"Days"},
    {"Scenario"}
  };

  // ---------------------------------------------------------------------
  // Entry point
  // ---------------------------------------------------------------------

  void draw () {
    if (!this.update) return;

    this.updated();
    this.tab = pixel_C / float(this.Items.length);

    drawTrackBackground();
    drawSkyScenarioSelector();
    drawImpactControlsSelector();
    drawTabs();
    drawImpactLayerIndexSelector();

    X_clicked = -1;
    Y_clicked = -1;
  }

  void revise () {
    this.update = true;
    if (Sun3D != null) Sun3D.winCache_dataGeneration++;
  }

  void updated () {
    this.update = false;
  }

  // ---------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------

  // Maps a click's x-position within [x1, x2] onto an integer "index" scaled
  // to `count` buckets, with an optional offset applied before rounding.
  // (Hours/Scenario pass offset -0.5 so the click lands mid-bucket; Days
  // passes 0, matching the original per-tab formulas.)
  int scaledIndexFromClick (float clickX, float x1, float x2, float count, float offset) {
    return int(funcs.roundTo(count * (clickX - x1) / (x2 - x1) + offset, 1));
  }

  // Draws a rect from x_start to x_end that may wrap around the [x1, x2]
  // track. `notWrapped` is passed in explicitly rather than inferred from
  // x_start/x_end because the original code sometimes tests the underlying
  // integer indices instead of the pixel positions (Hours tab) and sometimes
  // tests the pixel positions themselves (Days tab) - those aren't always
  // equivalent at the boundary, so each caller supplies the right test.
  void drawWrappedRect (boolean notWrapped, float x_start, float x_end, float x1, float x2, float y1, float y2) {
    if (notWrapped) {
      rect(x_start, y1, x_end - x_start, y2 - y1);
    } else {
      rect(x1, y1, x_end - x1, y2 - y1);
      rect(x_start, y1, x2 - x_start, y2 - y1);
    }
  }

  // ---------------------------------------------------------------------
  // Tab track (background + per-item dispatch)
  // ---------------------------------------------------------------------

  void drawTrackBackground () {
    fill(191);
    noStroke();
    rect(0, pixel_A + pixel_B + 2 * pixel_H, width, pixel_C);
  }

  void drawTabs () {
    float displayBarHeight = MessageSize;
    float displayBarWidth = 2 * pixel_W;

    X_control = 0.5 * displayBarWidth;
    Y_control = pixel_A + pixel_B + 2 * pixel_H + 0.5 * this.tab;

    for (int i = 0; i < this.Items.length; i++) {
      float x1 = X_control - 0.2 * displayBarWidth;
      float x2 = X_control + 0.5 * displayBarWidth;
      float y1 = Y_control - 0.45 * displayBarHeight;
      float y2 = Y_control + 0.45 * displayBarHeight;

      fill(127);
      noStroke();
      rect(x1, y1, x2 - x1, y2 - y1);

      textAlign(RIGHT, CENTER);
      stroke(0);
      fill(0);
      textSize(1.0 * MessageSize);
      text(this.Items[i][0] + ": ", x1, Y_control - 0.125 * MessageSize);

      String item = this.Items[i][0];
      if (item.equals("Hours")) {
        drawHoursTab(x1, y1, x2, y2);
      } else if (item.equals("Days")) {
        drawDaysTab(x1, y1, x2, y2);
      } else if (item.equals("Scenario")) {
        drawScenarioTab(x1, y1, x2, y2);
      }

      Y_control += this.tab;
    }
  }

  // ---------------------------------------------------------------------
  // "Hours" tab
  // ---------------------------------------------------------------------

  // Shares scaledIndexFromClick's -0.5 offset with Scenario below (click
  // lands mid-bucket), unlike Days (handleDaysClick), which passes 0.
  void handleHoursClick (float x1, float y1, float x2, float y2) {
    if (!isInside(X_clicked, Y_clicked, x1, y1, x2, y2)) return;

    int selectedValue = scaledIndexFromClick(X_clicked, x1, x2, 24.0, -0.5);
    if (mouseButton == LEFT) runScriptLine("Start Hour " + selectedValue);
    if (mouseButton == RIGHT) runScriptLine("End Hour " + selectedValue);
  }

  void drawHoursTab (float x1, float y1, float x2, float y2) {
    handleHoursClick(x1, y1, x2, y2);

    float x_start = x1 + (x2 - x1) * (STUDY.startHour) / 24.0;
    float x_end = x1 + (x2 - x1) * (STUDY.endHour + 1) / 24.0;

    fill(0, 191, 0, 191);
    noStroke();
    drawWrappedRect(STUDY.startHour <= STUDY.endHour, x_start, x_end, x1, x2, y1, y2);

    textAlign(CENTER, CENTER);
    stroke(0);
    fill(0);
    textSize(MessageSize);
    for (int j = 0; j < 24; j++) {
      text(nf(j, 0), x1 + (x2 - x1) * (j + 0.5) / 24.0, Y_control);
    }
  }

  // ---------------------------------------------------------------------
  // "Days" tab
  // ---------------------------------------------------------------------

  void drawDaysTab (float x1, float y1, float x2, float y2) {
    handleDaysClick(x1, y1, x2, y2);

    float keep_STUDY_dayIncrement = STUDY.dayIncrement;
    int keep_STUDY_daysMergedCount = STUDY.daysMergedCount;
    if ((currentDataSource == dataID_ensembleForecast) ||
        (currentDataSource == dataID_ensembleObservation)) {
      STUDY.dayIncrement = 1;
      STUDY.daysMergedCount = 1;
    }

    drawDaysBands(x1, x2, y1, y2);
    drawDaysMonthLabels(x1, x2);

    STUDY.dayIncrement = keep_STUDY_dayIncrement;
    STUDY.daysMergedCount = keep_STUDY_daysMergedCount;
  }

  // Shared by both mouse buttons: maps the click x-position to a day-of-year.
  int dayOfYearFromClick (float clickX, float x1, float x2) {
    return (scaledIndexFromClick(clickX, x1, x2, 366.0, 0) + 286) % 366;
  }

  void handleDaysClick (float x1, float y1, float x2, float y2) {
    if (!isInside(X_clicked, Y_clicked, x1, y1, x2, y2)) return;

    if (mouseButton == LEFT) {
      float keep_TIME_Date = TIME.date;
      runScriptLine("Date " + dayOfYearFromClick(X_clicked, x1, x2));

      int newBeginDay = int(TIME.beginDay + (TIME.date - keep_TIME_Date) + 366) % 366;
      runScriptLine("Begin Day " + newBeginDay);
    }

    if (mouseButton == RIGHT) {
      float _DATE2 = dayOfYearFromClick(X_clicked, x1, x2);
      if (TIME.date > _DATE2) _DATE2 += 366;

      // drawDaysBands centers group j's band at j * dayIncrement + beginDay
      // (STUDY.startDay is a hardcoded 0, so the first drawn group, j ==
      // STUDY.startDay, is centered at beginDay alone - which left-click
      // keeps equal to TIME.date, landing the clicked start day in the
      // middle of the first band). The last group actually drawn is
      // j == STUDY.endDay - 1 (drawDaysBands loops j < STUDY.endDay), so
      // there are only (STUDY.endDay - STUDY.startDay - 1) dayIncrement
      // steps between the first group's center and the last group's -
      // one fewer than the (STUDY.endDay - STUDY.startDay) group count
      // itself. Dividing by the step count, not the group count, is what
      // places the last group's center exactly on the clicked end day,
      // the same way the first group's center sits on the start day.
      int daySteps = STUDY.endDay - STUDY.startDay - 1;
      if (daySteps < 1) daySteps = 1;
      float selectedValue = funcs.roundTo((_DATE2 - TIME.date) / float(daySteps), 0.5);
      if (selectedValue < 1) selectedValue = 1;
      runScriptLine("Day Increment " + selectedValue);

      // Keep daysMergedCount in step with that same spacing so adjacent
      // bands tile the period without a gap between them. selectedValue
      // was just snapped to the nearest 0.5 above, so it only ever lands
      // on a whole number or a whole number plus exactly .5 - round()
      // (ties up), not truncation, gives an exact match in the former
      // case and rounds up (a bounded, predictable half-day overlap) in
      // the latter, rather than always falling short.
      int bestFitDaysMergedCount = round(selectedValue);
      if (bestFitDaysMergedCount < 1) bestFitDaysMergedCount = 1;
      if (bestFitDaysMergedCount > 183) bestFitDaysMergedCount = 183; // half of the 366-day generic year
      if (bestFitDaysMergedCount != STUDY.daysMergedCount) {
        runScriptLine("Days Merged Count " + bestFitDaysMergedCount);
      }
    }
  }

  void drawDaysBands (float x1, float x2, float y1, float y2) {
    for (int j = STUDY.startDay; j < STUDY.endDay; j++) {
      float first_x_start = -1;
      float last_x_end = -1;

      for (int j_ADD = 0; j_ADD < STUDY.daysMergedCount; j_ADD++) {
        int now_j = int(j * STUDY.dayIncrement + (j_ADD - int(funcs.roundTo(0.5 * STUDY.daysMergedCount, 1))) + TIME.beginDay + 366) % 366;
        if (now_j >= 366) now_j = now_j % 366;
        if (now_j < 0) now_j = (now_j + 366) % 366;

        float x_start = x1 + (x2 - x1) * ((now_j) % 366) / 366.0;
        float x_end = x1 + (x2 - x1) * ((now_j + 1) % 366) / 366.0;

        if (j_ADD == 0) first_x_start = x_start;
        if (j_ADD == STUDY.daysMergedCount - 1) last_x_end = x_end;

        float q = 1.0 * (j - STUDY.startDay) / (STUDY.endDay - STUDY.startDay);
        fill(255 * (1 - q), 63, 255 * q, 127);
        noStroke();
        drawWrappedRect(x_start <= x_end, x_start, x_end, x1, x2, y1, y2);
      }

      strokeWeight(2);
      stroke(255);
      noFill();
      drawWrappedRect(first_x_start <= last_x_end, first_x_start, last_x_end, x1, x2, y1, y2);
      strokeWeight(0);
    }
  }

  void drawDaysMonthLabels (float x1, float x2) {
    textAlign(CENTER, CENTER);
    noStroke();
    fill(0);
    textSize(1.0 * MessageSize);
    for (int j = 0; j < 12; j++) {
      String txt = TIME.namesOfMonths[j][activeLanguage];
      text("[" + txt + "]", x1 + (x2 - x1) * (j + 0.5) / 12.0, Y_control);
    }
    strokeWeight(0);
  }

  // ---------------------------------------------------------------------
  // "Scenario" tab
  // ---------------------------------------------------------------------

  // n1/n2 (scenarioRange(currentDataSource)'s own result) are passed in
  // rather than recomputed here, so the caller's single scenarioRange()
  // call (also needed for drawing the tick labels below) is reused
  // rather than duplicated.
  void handleScenarioClick (float x1, float y1, float x2, float y2, int n1, int n2) {
    if (!isInside(X_clicked, Y_clicked, x1, y1, x2, y2)) return;

    int selectedValue = n1 + scaledIndexFromClick(X_clicked, x1, x2, n2 - n1 + 1, -0.5);
    if (mouseButton == LEFT) {
      if (currentDataSource == dataID_climateEngineering || currentDataSource == dataID_climateArchive) {
        runScriptLine("Sample Year Start " + selectedValue);
      } else if (currentDataSource == dataID_ensembleForecast) {
        runScriptLine("Sample Member Start " + selectedValue);
      } else if (currentDataSource == dataID_ensembleObservation) {
        runScriptLine("Sample Station Start " + selectedValue);
      }
    }
    if (mouseButton == RIGHT) {
      if (currentDataSource == dataID_climateEngineering || currentDataSource == dataID_climateArchive) {
        runScriptLine("Sample Year End " + selectedValue);
      } else if (currentDataSource == dataID_ensembleForecast) {
        runScriptLine("Sample Member End " + selectedValue);
      } else if (currentDataSource == dataID_ensembleObservation) {
        runScriptLine("Sample Station End " + selectedValue);
      }
    }
  }

  void drawScenarioTab (float x1, float y1, float x2, float y2) {
    int[] range = scenarioRange(currentDataSource);
    int n1 = range[0];
    int n2 = range[1];

    handleScenarioClick(x1, y1, x2, y2, n1, n2);

    int[] current = scenarioCurrentValues(currentDataSource);
    float V_start = current[0];
    float V_end = current[1];

    float x_start = x1 + (x2 - x1) * (V_start - n1) / float(n2 - n1 + 1);
    float x_end = x1 + (x2 - x1) * (V_end - n1 + 1) / float(n2 - n1 + 1);

    fill(191, 191, 0, 191);
    noStroke();
    if (x_start <= x_end) {
      rect(x_start, y1, x_end - x_start, y2 - y1);
    }

    textAlign(CENTER, CENTER);
    stroke(0);
    fill(0);
    textSize(MessageSize);

    int count = n2 - n1 + 1;
    int labelStride = scenarioTickLabelStrideForDraw(currentDataSource, n1, n2, (x2 - x1) / float(count));
    for (int j = 0; j < count; j++) {
      String txt = scenarioTickLabel(currentDataSource, j, n1, labelStride);
      text(txt, x1 + (x2 - x1) * (j + 0.5) / float(count), Y_control - 0.1 * MessageSize);
    }
  }

  // climateEngineering/climateArchive's range is a fixed 1950-2050 (101
  // entries) and already only prints a real label every 10th tick
  // (scenarioTickLabel below) - tuned once for that fixed size and not
  // the bug being fixed here. ensembleForecast/ensembleObservation have
  // no such fixed size: ensembleForecast's own range grows every time
  // "Use Collection of Forecasts" appends new member slots
  // (loadGribForecast.pde's own "first come, first served" growth, no
  // upper bound), and ensembleObservation's station count is whatever
  // was downloaded - either can grow past the point where printing every
  // single index's full label still fits the track's own pixel width,
  // which is what was making consecutive numbers overlap and print on
  // top of each other on the yellow selection band.
  //
  // Takes the widest label's already-measured pixel width rather than
  // measuring it itself, the same way queueHoverBox() (hover.pde) takes
  // an already-measured boxW/boxH instead of calling textWidth() itself -
  // textWidth() needs a live font/graphics context that doesn't exist in
  // the unit tests, so the actual measuring happens in
  // scenarioTickLabelStrideForDraw() below (not unit-tested) and only
  // this pure stride math is.
  int scenarioTickLabelStride (int dataSource, float widestLabelWidth, float tickSpacing) {
    if (dataSource != dataID_ensembleForecast && dataSource != dataID_ensembleObservation) return 1;

    // A little breathing room beyond the bare text width, so adjacent
    // labels get real gaps between them rather than just touching.
    float neededWidth = widestLabelWidth * 1.5;
    return max(1, int(ceil(neededWidth / tickSpacing)));
  }

  // Live-graphics half of the split described above: works out which
  // label this data source could print that's widest (n2's own decimal
  // string for ensembleForecast, since n2 is the largest index in
  // [n1, n2]; the longest station code actually in use for
  // ensembleObservation), measures it with the real, currently-active
  // font via textWidth(), and hands off to scenarioTickLabelStride() for
  // the actual thinning decision. Not called from the unit tests for the
  // same reason queueHover() itself (as opposed to queueHoverBox()) isn't.
  int scenarioTickLabelStrideForDraw (int dataSource, int n1, int n2, float tickSpacing) {
    String widest = "";
    if (dataSource == dataID_ensembleForecast) {
      widest = nf(n2, 0);
    } else if (dataSource == dataID_ensembleObservation) {
      for (int j = 0; j <= n2 - n1; j++) {
        String code = ensembleObservationCoordinates[ensembleObservationNearestStationIndex[j]].getCode();
        if (code.length() > widest.length()) widest = code;
      }
    } else {
      return 1;
    }
    return scenarioTickLabelStride(dataSource, textWidth(widest), tickSpacing);
  }

  int[] scenarioRange (int dataSource) {
    if (dataSource == dataID_climateEngineering ||
        dataSource == dataID_climateArchive ||
        dataSource == dataID_climateTypicalYear) {
      return new int[]{1950, 2050};
    }
    if (dataSource == dataID_ensembleForecast) {
      return new int[]{ensembleForecastStart, ensembleForecastEnd};
    }
    if (dataSource == dataID_ensembleObservation) {
      return new int[]{ensembleObservationStart, ensembleObservationEnd};
    }
    return new int[]{0, 1};
  }

  int[] scenarioCurrentValues (int dataSource) {
    if (dataSource == dataID_climateEngineering || dataSource == dataID_climateArchive) {
      return new int[]{sampleYearStart, sampleYearEnd};
    }
    if (dataSource == dataID_ensembleForecast) {
      return new int[]{sampleMemberStart, sampleMemberEnd};
    }
    if (dataSource == dataID_ensembleObservation) {
      return new int[]{sampleStationStart, sampleStationEnd};
    }
    return new int[]{0, 0};
  }

  String scenarioTickLabel (int dataSource, int j, int n1, int labelStride) {
    String txt = (j % 5 == 0) ? "|" : ".";
    if ((dataSource == dataID_climateEngineering || dataSource == dataID_climateArchive) && (j % 10 == 5)) {
      txt = nf(j - 5 + n1, 0) + "s";
    } else if (dataSource == dataID_ensembleForecast && (j % labelStride == 0)) {
      txt = nf(j + n1, 0);
    } else if (dataSource == dataID_ensembleObservation && (j % labelStride == 0)) {
      txt = ensembleObservationCoordinates[ensembleObservationNearestStationIndex[j]].getCode();
    }
    return txt;
  }

  // ---------------------------------------------------------------------
  // Impact layer selector (3x3 grid)
  // ---------------------------------------------------------------------

  void drawImpactLayerIndexSelector () {
    float displayBarWidth = UI_rollout.dX;
    float displayBarHeight = 4.5 * MessageSize;
    float offsetX = UI_rollout.cX + 0.5 * displayBarWidth;
    float offsetY = pixel_A + pixel_B + 2 * pixel_H + 0.5 * displayBarHeight;

    handleImpactLayerIndexClicks(offsetX, offsetY, displayBarWidth, displayBarHeight);
    renderImpactLayerIndexGrid(offsetX, offsetY, displayBarWidth, displayBarHeight);
  }

  // Bounds of grid cell n (0..8) as {x1, x2, y1, y2}.
  float[] impactCellBounds (int n, float offsetX, float offsetY, float w, float h) {
    int i = 2 - n / 3;
    int j = 2 - n % 3;
    float rx = (i + 0.5) / 3.0 - 0.5;
    float ry = (j + 0.5) / 3.0 - 0.5;
    float x1 = offsetX + (rx - 0.16) * w;
    float x2 = offsetX + (rx + 0.16) * w;
    float y1 = offsetY + (ry - 0.15) * h;
    float y2 = offsetY + (ry + 0.15) * h;
    return new float[]{x1, x2, y1, y2};
  }

  void handleImpactLayerIndexClicks (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 9; n++) {
      float[] b = impactCellBounds(n, offsetX, offsetY, w, h);
      if (isInside(X_clicked, Y_clicked, b[0], b[2], b[1], b[3])) {
        runScriptLine("Impact Layer Index " + n);
      }
    }
  }

  void renderImpactLayerIndexGrid (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 9; n++) {
      float[] b = impactCellBounds(n, offsetX, offsetY, w, h);
      float x1 = b[0], x2 = b[1], y1 = b[2], y2 = b[3];

      if (n == STUDY.impactLayerIndex) {
        fill(255, 127, 0);
      } else if (n / 3 == STUDY.impactLayerIndex / 3) {
        fill(127, 63, 0);
      } else {
        fill(127);
      }
      noStroke();
      rect(x1, y1, x2 - x1, y2 - y1);

      textAlign(CENTER, CENTER);
      if (n == STUDY.impactLayerIndex) {
        stroke(0);
        fill(0);
      } else if (n / 3 == STUDY.impactLayerIndex / 3) {
        stroke(191);
        fill(191);
      } else {
        stroke(255);
        fill(255);
      }
      textSize(1.0 * MessageSize);
      text(STAT_N_Title[n], 0.5 * (x1 + x2), 0.5 * (y1 + y2));
    }
  }

  // ---------------------------------------------------------------------
  // Sky scenario selector (1x4 grid, STUDY.skyScenarioSetting)
  // ---------------------------------------------------------------------

  String[] skyScenarioButton_Title = {
    "All", "Cloudy", "Partly", "Sunny"
  };

  void drawSkyScenarioSelector () {
    float displayBarWidth = 7.5 * MessageSize;
    float displayBarHeight = 4.5 * MessageSize;
    float offsetX = 0.5 * displayBarWidth;
    float offsetY = pixel_A + pixel_B + 2 * pixel_H + 0.5 * displayBarHeight;

    handleSkyScenarioClicks(offsetX, offsetY, displayBarWidth, displayBarHeight);
    renderSkyScenarioGrid(offsetX, offsetY, displayBarWidth, displayBarHeight);
  }

  float[] skyScenarioCellBounds (int n, float offsetX, float offsetY, float w, float h) {
    // position in the 2x5 grid
    n += 6;
    int col = n % 5;
    int row = n / 5;
    float rx = (col + 0.5) / 2.0 - 0.5;
    float ry = (row + 0.5) / 2.0 - 0.5;
    float x1 = offsetX + (rx - 0.225) * w;
    float x2 = offsetX + (rx + 0.225) * w;
    float y1 = offsetY + (ry - 0.2) * h;
    float y2 = offsetY + (ry + 0.2) * h;
    return new float[]{x1, x2, y1, y2};
  }

  void handleSkyScenarioClicks (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 4; n++) {
      float[] b = skyScenarioCellBounds(n, offsetX, offsetY, w, h);
      if (isInside(X_clicked, Y_clicked, b[0], b[2], b[1], b[3])) {
        runScriptLine("Sky Scenario Setting " + (n + 1));
      }
    }
  }

  void renderSkyScenarioGrid (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 4; n++) {
      float[] b = skyScenarioCellBounds(n, offsetX, offsetY, w, h);
      float x1 = b[0], x2 = b[1], y1 = b[2], y2 = b[3];

      if (n + 1 == STUDY.skyScenarioSetting) {
        fill(255, 127, 0);
      } else {
        fill(127);
      }
      noStroke();
      rect(x1, y1, x2 - x1, y2 - y1);

      textAlign(CENTER, CENTER);
      if (n + 1 == STUDY.skyScenarioSetting) {
        stroke(0);
        fill(0);
      } else {
        stroke(255);
        fill(255);
      }
      textSize(1.0 * MessageSize);
      text(skyScenarioButton_Title[n], 0.5 * (x1 + x2), 0.5 * (y1 + y2));
    }
  }

  // ---------------------------------------------------------------------
  // Impact controls (1x4 grid: Impact Type [Active, Passive] + Impact
  // Day [Next, Previous]) - same keys as WIN3D's 'a'/'A' ("Toggle Impact
  // Type") and 'd'/'D' ("Next"/"Previous Impact Day"), but Active/Passive
  // are buttons that set a specific side rather than toggle, using the
  // "Active Shade"/"Passive Shade" actions (actions.pde) that
  // "Toggle Impact Type" itself just alternates between.
  // ---------------------------------------------------------------------

  // Deliberately NOT sharing offsetX/offsetY/w/h or cell-bounds code
  // with drawSkyScenarioSelector() - kept numerically aligned with it
  // (same width/height/offsetX/offsetY, only ry below differs: top row
  // here vs. bottom row there) only so the two currently read as one
  // 2-row block; moving this block later shouldn't require touching
  // drawSkyScenarioSelector() at all, or vice versa.
  String[] impactControlsButton_Title = {
    "Active",
    "|<<", // rewind day
    "<",   // previous hour
    ">",   // next hour
    ">>|", // forward day
    "Passive"
  };

  void drawImpactControlsSelector () {
    float displayBarWidth = 7.5 * MessageSize;
    float displayBarHeight = 4.5 * MessageSize;
    float offsetX = 0.5 * displayBarWidth;
    float offsetY = pixel_A + pixel_B + 2 * pixel_H + 0.5 * displayBarHeight;

    handleImpactControlsClicks(offsetX, offsetY, displayBarWidth, displayBarHeight);
    renderImpactControlsGrid(offsetX, offsetY, displayBarWidth, displayBarHeight);
  }

  float[] impactControlsCellBounds (int n, float offsetX, float offsetY, float w, float h) {
    // position in the 2x5 grid
    int col = n % 5;
    int row = n / 5;
    float rx = (col + 0.5) / 2.0 - 0.5;
    float ry = (row + 0.5) / 2.0 - 0.5;
    float x1 = offsetX + (rx - 0.225) * w;
    float x2 = offsetX + (rx + 0.225) * w;
    float y1 = offsetY + (ry - 0.2) * h;
    float y2 = offsetY + (ry + 0.2) * h;
    return new float[]{x1, x2, y1, y2};
  }

  void handleImpactControlsClicks (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 6; n++) {
      float[] b = impactControlsCellBounds(n, offsetX, offsetY, w, h);
      if (!isInside(X_clicked, Y_clicked, b[0], b[2], b[1], b[3])) continue;

      if (n == 0) {
        if (STUDY.plotLayoutIndex == 0) {
          if (STUDY.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_CYCLES_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_SUNPATH_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_SUNPATH_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_GLOBAL_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_GLOBAL_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_CYCLES_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_CYCLES_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_WIND_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_WIND_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_URBAN_PASSIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_URBAN_ACTIVE;
            STUDY.revise();
            UI_caseBar.revise();
          }
        } else if (STUDY.plotLayoutIndex == -1) {
          STUDY.plotLayoutIndex = -2;
          STUDY.revise();
          UI_caseBar.revise();
        } else if (STUDY.plotLayoutIndex == 2) {
          STUDY.plotLayoutIndex = 1;
          STUDY.revise();
          UI_caseBar.revise();
        }

        callAction("Active Shade");
      }
      else if (n == 5) {
        if (STUDY.plotLayoutIndex == 0) {
          if (STUDY.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_CYCLES_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_SUNPATH_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_SUNPATH_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_GLOBAL_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_GLOBAL_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_CYCLES_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_CYCLES_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_WIND_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_WIND_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          } else if (STUDY.impactGraphIndex == impactGraphIndex_URBAN_ACTIVE) {
            STUDY.impactGraphIndex = impactGraphIndex_URBAN_PASSIVE;
            STUDY.revise();
            UI_caseBar.revise();
          }
        } else if (STUDY.plotLayoutIndex == -2) {
          STUDY.plotLayoutIndex = -1;
          STUDY.revise();
          UI_caseBar.revise();
        } else if (STUDY.plotLayoutIndex == 1) {
          STUDY.plotLayoutIndex = 2;
          STUDY.revise();
          UI_caseBar.revise();
        }

        callAction("Passive Shade");
      }
      else if (n == 1) callAction("Previous Impact Day");
      else if (n == 2) callAction("Shade Previous Hour");
      else if (n == 3) callAction("Shade Next Hour");
      else if (n == 4) callAction("Next Impact Day");
    }
  }

  void renderImpactControlsGrid (float offsetX, float offsetY, float w, float h) {
    for (int n = 0; n < 6; n++) {
      float[] b = impactControlsCellBounds(n, offsetX, offsetY, w, h);
      float x1 = b[0], x2 = b[1], y1 = b[2], y2 = b[3];

      // Active/Passive reflect WIN3D.impactTypeIndex (the same field
      // "Toggle Impact Type" alternates); Next/Previous are one-shot
      // steps with no persistent "current" state to highlight.
      boolean highlighted = (
        (n == 0 && WIN3D.impactTypeIndex == Impact_ACTIVE && STUDY.impactTypeIndex == Impact_ACTIVE) ||
        (n == 5 && WIN3D.impactTypeIndex == Impact_PASSIVE && STUDY.impactTypeIndex == Impact_PASSIVE)
      );

      if (highlighted) {
        fill(255, 127, 0);
      } else {
        fill(127);
      }
      noStroke();
      rect(x1, y1, x2 - x1, y2 - y1);

      textAlign(CENTER, CENTER);
      if (highlighted) {
        stroke(0);
        fill(0);
      } else {
        stroke(255);
        fill(255);
      }
      textSize(1.0 * MessageSize);
      text(impactControlsButton_Title[n], 0.5 * (x1 + x2), 0.5 * (y1 + y2));
    }
  }
}

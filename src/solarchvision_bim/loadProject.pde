void load_project (String myFile) {

  // See isFileOperationInProgress's own comment (globalFunctions.pde)
  // for why - bare statement; this function has no early-return exit
  // points (continue_process == false just skips the big if-block
  // below rather than returning), so this is cleared once, at this
  // function's own end. Covers every caller the same way:
  // _fileSelected_Open() ("Open"), fetchProject() ("Fetch"), and
  // extraCommands.pde's own console "open" command.
  isFileOperationInProgress = true;

  myFile = myFile.replace(char(92), '/');


  boolean continue_process = true;

  XML xml = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");

  try {
    // loadXML() doesn't throw for every failure: a genuinely missing/
    // inaccessible path makes its own createReader() log a warning and
    // return null, and loadXML() just passes that null straight back
    // instead of throwing - only a file that exists but fails to parse
    // (bad XML) actually throws. Left unchecked, continue_process would
    // stay true with a null xml, and parse_XML_variables(xml, ...)
    // below would NPE on it - escaping uncaught (its own retry-with-
    // logging hits that same NPE from inside its own catch block),
    // skipping isFileOperationInProgress = false at this function's own
    // end entirely. So treat a null result the same as a thrown
    // exception here, routing both through the one catch below.
    XML loaded = loadXML(myFile);
    if (loaded == null) {
      throw new java.io.IOException("loadXML() returned null for: " + myFile);
    }
    xml = loaded;
  }
  catch (Exception e) {
    println("Can't read:", myFile);
    continue_process = false;
  }

  if (continue_process) {

    // parse_XML_variables() reaches beginScene3DChange()/endScene3DChange()
    // repeatedly on its own (several classes' from_XML() -> makeEmpty(),
    // each now its own complete begin/end pair - see those classes' own
    // comments), the exact same cascade undoRedo.pde's
    // restoreProjectScene3DSnapshot() already guards against with
    // isRestoringScene3DSnapshot - but this function is Open/Fetch's own
    // "restore everything from XML" path, not that one, and had no
    // equivalent guard: opening or fetching ANY project was recording
    // several spurious, partially-loaded undo-history entries, one per
    // class's own makeEmpty() call, exactly the kind of corruption
    // isRestoringScene3DSnapshot exists to prevent - just via a different
    // caller than the one it was first written for.
    isRestoringScene3DSnapshot = true;
    try {
      try {
        parse_XML_variables(xml, false, true); // first try: loading without printing logs
      }
      catch (Exception e) {
        println("Problem loading variables:", myFile);

        parse_XML_variables(xml, true, true); // second try with printing logs
        System.exit(1);
      }
    } finally {
      isRestoringScene3DSnapshot = false;
    }

    // The actual climate/forecast data arrays (climateTypicalYearValues,
    // climateEngineeringValues, climateArchiveValues, ensembleObservationValues,
    // ensembleForecastValues - what "weather graphs" are drawn from, and what
    // Calendars.buildClimateMask() reads) are never written into the project
    // XML themselves - only the lightweight config parse_XML_variables() just
    // restored above is: STATION's own filenames (via STATION.from_XML(),
    // called from inside parse_XML_variables()), the sample/engineering/
    // typical-year/archive/forecast ranges, currentDataSource, and these five
    // *ShouldLoad flags. Nothing else re-runs the matching update_X() loader
    // after that restore, so without this, a freshly-started app loading a
    // project saved with, say, climateEngineeringShouldLoad == true would
    // bring the FLAG back but leave climateEngineeringValues null - exactly
    // the reported bug: running calendar_season_schedule.svs's own commands
    // works, and saving right after still works, because each "Use X" console
    // action (actions.pde) calls its own update_X() in the same breath as
    // setting that flag; only a save-then-fresh-reload skipped this call
    // entirely, so the forecast/weather graphs (and anything computed from
    // them, like a climate-generated CalendarSeason's live chart) came back
    // empty even though the season's own persisted mask/forecastOverride
    // (calendars.pde's to_XML/from_XML) was and still is restored correctly.
    //
    // applyRolloutUpdate.pde's own pre_X/X diff (lines ~205-209 there) can't
    // be relied on to do this instead: it resets pre_X to the CURRENT X as
    // literally its first statement every call, so it only ever reacts to a
    // flag flipped mid-frame by the rollout panel's own draw() call (a
    // checkbox click), never to one that arrives already-true straight out
    // of this parse.
    //
    // ensembleObservationShouldLoad/naefsForecastShouldLoad's own reload
    // calls use TIME.year/month/day/hour exactly like "Use Ensemble
    // Observation"/"Use NAEFS Forecast" already do (actions.pde) - TIME
    // itself is a live "what moment is the schedule being viewed as of"
    // setting, intentionally not part of the saved project (no TIME.to_XML/
    // from_XML exists), so this correctly asks for an observation/forecast
    // as of whatever moment is current right now, not whatever moment was
    // current when the project was saved. A script that wants a specific
    // bundled ensemble-forecast fixture back after reload (rather than
    // today's real one) needs to set Year/Month/Day/Hour or RUN.STAMP/
    // RUN.NOW to that fixture's own date again after Open/Fetch, exactly as
    // it did before the original "Use NAEFS Forecast" call.
    if (climateTypicalYearShouldLoad) update_climateTypicalYear();
    if (climateEngineeringShouldLoad) update_climateEngineering();
    if (climateArchiveShouldLoad) updateClimateArchive();
    if (ensembleObservationShouldLoad) update_ensembleObservation(TIME.year, TIME.month, TIME.day, TIME.hour);
    if (naefsForecastShouldLoad) update_NAEFS(TIME.year, TIME.month, TIME.day, TIME.hour);
    // gribForecastShouldLoad's own reload differs from the two calls above:
    // it has no "as of TIME.year/month/day/hour" notion to re-derive a path
    // from, because "Use Collection of Forecasts" is handed an explicit
    // filename rather than a fixed per-station/per-date name - so the
    // filename itself has to be the thing persisted and replayed here.
    if (gribForecastShouldLoad && !gribForecastFilename.isEmpty()) load_gribForecast(gribForecastFilename);

    // loading only weather data //
    update_station(1);
    update_station(2);
    update_station(3);
    update_station(4);
    ///////////////////////////////

    addNewSelectionToPreviousSelection = 0;

    addToLastGroup = false;

    UI_setTo_Create_Nothing();

    WORLD.autoView = true;

    WORLD.VIEW_id = WORLD.FindGoodViewport((float) locationLongitude, (float) locationLatitude);

    update_frame_layout();

    UI_rollout.revise();
    WORLD.revise();
    STUDY.revise();
    UI_menuBar.revise();
    UI_toolBar.revise();
    UI_caseBar.revise();
    view_changed();


    allSolarImpacts.rebuild_Image_array = true;
    allWindRoses.rebuild_Image_array = true;

    find_which_bakings_to_regenerate();

    VertexSolar_resize_array();
    GlobalSolar_resize_array();


    modify_Viewport_Title();

    // Resolves undoRedo.pde's own previously-open question ("should
    // New/Open/Fetch clear and reseed this history") - now that a
    // different project's own content just fully replaced whatever was
    // live before, the undo history needs to start fresh from exactly
    // this state, not keep referring to the previous project's: without
    // this, pressing Ctrl+Z right after opening a different file could
    // try to restore a snapshot that belongs to the project that was
    // open before it.
    seedScene3DHistory();

    // Same reasoning, Viewport3D's own side: Open/Fetch also swaps in a
    // whole different (or freshly reset) camera/view, via WORLD.autoView/
    // FindGoodViewport() above, so the viewport undo history needs to
    // start fresh from exactly that state too - see
    // undoRedoViewport3D.pde's own comment on seedViewport3DHistory().
    seedViewport3DHistory();

    // Same reasoning, STATION's own side: parse_XML_variables() above
    // already replaced STATION wholesale too (via its own
    // STATION.from_XML() call), so the station undo history needs to
    // start fresh from exactly that state as well - see
    // undoRedoStation.pde's own comment on seedStationHistory().
    seedStationHistory();

    // Same reasoning, STUDY's (Viewport2D's) own side:
    // parse_XML_variables() above already replaced STUDY wholesale too
    // (via its own STUDY.from_XML() call), so the Viewport2D undo
    // history needs to start fresh from exactly that state as well -
    // see undoRedoViewport2D.pde's own comment on
    // seedViewport2DHistory().
    seedViewport2DHistory();

    // Same reasoning, the Schedule's own side: parse_XML_variables()
    // above already replaced WbsNodes/Activities/Links wholesale too
    // (via its own allWbsNodes/allActivities/allLinks.from_XML() calls,
    // or makeEmpty(0) for an older file with no "schedule" group at
    // all), so this history needs to start fresh from exactly that
    // state too - see undoRedoSchedule.pde's own comment on
    // seedScheduleHistory().
    seedScheduleHistory();
  }

  isFileOperationInProgress = false;
}

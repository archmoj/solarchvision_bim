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
    // each now its own complete begin/end pair) - the exact same cascade
    // undoRedo.pde's restoreProjectScene3DSnapshot() already guards against
    // with isRestoringScene3DSnapshot, but this function is Open/Fetch's
    // own "restore everything from XML" path and had no equivalent guard:
    // without it, opening or fetching ANY project recorded several
    // spurious, partially-loaded undo-history entries, one per class's own
    // makeEmpty() call.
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
    // restored above is: STATION's own filenames, the sample/engineering/
    // typical-year/archive/forecast ranges, currentDataSource, and these five
    // *ShouldLoad flags. Nothing else re-runs the matching update_X() loader
    // after that restore, so without this, loading a project saved with, say,
    // climateEngineeringShouldLoad == true would bring the FLAG back but
    // leave climateEngineeringValues null - each "Use X" console action
    // (actions.pde) calls its own update_X() in the same breath as setting
    // that flag; only a save-then-fresh-reload skips this call entirely.
    //
    // applyRolloutUpdate.pde's own pre_X/X diff can't be relied on to do
    // this instead: it resets pre_X to the CURRENT X as literally its first
    // statement every call, so it only ever reacts to a flag flipped
    // mid-frame by the rollout panel's own draw() call (a checkbox click),
    // never to one that arrives already-true straight out of this parse.
    //
    // ensembleObservationShouldLoad/naefsForecastShouldLoad's own reload
    // calls used to read TIME.year/month/day/hour here, back when
    // TIME.to_XML()/from_XML() were dead code and those fields always
    // held whatever real date the TIME object was constructed on (or
    // whatever a user had since typed into Year/Month/Day) - never the
    // date the project was actually saved with. That accident is what
    // let this ask for an observation/forecast "as of whatever moment is
    // current right now" rather than "as of whenever the project was
    // saved", same as "Use Ensemble Observation"/"Use NAEFS Forecast"
    // (actions.pde) do for a live menu click. Now that saveProject.pde's
    // own TIME.to_XML(xml) call (and this file's matching from_XML
    // restore, parseXmlVariables.pde) makes TIME.year/month/day/hour
    // part of the saved project again - fixing the real bug that a
    // reloaded scene's own rendered date/sun-position silently drifted
    // to "today" instead of reproducing whatever date was showing when
    // it was saved - reading TIME here would have switched this to "as
    // of the saved date" too, changing this call's own long-documented
    // behavior as a side effect of fixing something else entirely. year()/
    // month()/day()/hour() (Processing's own real-wall-clock builtins,
    // the same ones time.pde's own "int year = year();" field
    // initializers use for a freshly-constructed TIME) keep this exactly
    // what it always was: today's real date, independent of whatever
    // TIME now holds. A script that wants a specific bundled
    // ensemble-forecast fixture back after reload (rather than today's
    // real one) still needs to set Year/Month/Day/Hour or RUN.STAMP/
    // RUN.NOW to that fixture's own date again after Open/Fetch.
    if (climateTypicalYearShouldLoad) update_climateTypicalYear();
    if (climateEngineeringShouldLoad) update_climateEngineering();
    if (climateArchiveShouldLoad) updateClimateArchive();
    if (ensembleObservationShouldLoad) update_ensembleObservation(year(), month(), day(), hour());
    if (naefsForecastShouldLoad) update_NAEFS(year(), month(), day(), hour());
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

    // Now that a different project's own content just fully replaced
    // whatever was live before, every undo history needs to start fresh
    // from exactly this state, not keep referring to the previous
    // project's - without this, pressing Ctrl+Z right after opening a
    // different file could try to restore a snapshot that belongs to the
    // project that was open before it. Scene3D, Viewport3D (whose camera/
    // view WORLD.autoView/FindGoodViewport() above also just swapped in),
    // STATION, STUDY (Viewport2D) and the Schedule (WbsNodes/Activities/
    // Links) were all just replaced wholesale by parse_XML_variables()
    // above, so each gets its own history reseeded here.
    seedScene3DHistory();
    seedViewport3DHistory();
    seedStationHistory();
    seedViewport2DHistory();
    seedScheduleHistory();
  }

  isFileOperationInProgress = false;
}

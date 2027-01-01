// restoreViewport controls one line below: WIN3D.from_XML(xml) - the
// viewport's own live camera position/orientation/zoom, active tool,
// and shading-display settings (see viewport3D.pde's own to_XML()/
// from_XML() for the exact field list). true for Open/Fetch (restoring
// a project should bring back the view it was saved with) - both of
// load_project()'s own two call sites (loadProject.pde) pass true, so
// false is currently unreachable in production, not just the less
// common branch. The name and the original intent are still accurate
// (restore everything EXCEPT the viewport, for a caller that wants the
// person navigating right now to stay looking wherever they're
// currently looking rather than get snapped back to wherever the
// camera happened to be at some earlier/other state) - undo/redo was
// the case this was written for, but undoRedoScene3D.pde's own header
// comment confirms undo/redo deliberately bypasses parse_XML_variables()
// entirely via its own separate snapshot mechanism (restoreScene3DSnapshot())
// that never includes WIN3D's own state in the first place, so there's
// nothing for it to call this with false for. This flag is here for
// whatever future caller DOES want that behavior through this
// function specifically (a future undo/redo rewrite, say) - see
// ParseXmlVariablesTest.java's own restoreViewportFalse_... test, which
// is the only thing currently exercising this branch at all. Everything
// else parse_XML_variables() restores either way - in particular
// allCameras.from_XML() (actual camera OBJECTS placed in the scene,
// legitimate modeling content) is a completely separate call,
// unaffected by this flag.
void parse_XML_variables (XML xml, boolean desired_diag, boolean restoreViewport) {

  diag_XML_input = desired_diag;

  XML parent = xml.getChild("variable");

  // Matches buildProjectSnapshot()'s own three named sub-elements of
  // "variable" (saveProject.pde) - climate/weather data-source config,
  // develop-layer analysis settings, and display/rendering options,
  // kept apart instead of every one of these ~35 unrelated settings
  // sitting as a flat sibling of every other one. A "variable" block
  // written before this grouping existed has none of these three
  // children - every setting below sat directly on "variable" itself,
  // exactly where XML_getXxx(parent, ...) still looks when the more
  // specific child isn't there. Falling back to "parent" for any
  // missing sub-element reproduces that old flat lookup exactly, so an
  // old file's real settings are still found and restored rather than
  // reset to their defaults.
  XML climate = parent.getChild("climate");
  if (climate == null) climate = parent;
  XML layer = parent.getChild("layer");
  if (layer == null) layer = parent;
  XML display = parent.getChild("display");
  if (display == null) display = parent;

  SceneName = XML_getString(parent, "sceneName");

  currentObjectCategory = XML_getInt(display, "currentObjectCategory"); // see note above - confirm separately

  globalAlbedo = XML_getFloat(display, "globalAlbedo");
  interpolationWeight = XML_getFloat(display, "interpolationWeight");

  climateBasedSolarForecast = XML_getInt(climate, "climateBasedSolarForecast");
  climateBasedWeatherForecast = XML_getInt(climate, "climateBasedWeatherForecast");

  climateTypicalYearStart = XML_getInt(climate, "climateTypicalYearStart");
  climateTypicalYearEnd = XML_getInt(climate, "climateTypicalYearEnd");
  climateEngineeringStart = XML_getInt(climate, "climateEngineeringStart");
  climateEngineeringEnd = XML_getInt(climate, "climateEngineeringEnd");
  climateArchiveStart = XML_getInt(climate, "climateArchiveStart");
  climateArchiveEnd = XML_getInt(climate, "climateArchiveEnd");
  ensembleForecastStart = XML_getInt(climate, "ensembleForecastStart");
  ensembleForecastEnd = XML_getInt(climate, "ensembleForecastEnd");
  ensembleForecastMaxDays = XML_getInt(climate, "ensembleForecastMaxDays");
  ensembleObservationMaxDays = XML_getInt(climate, "ensembleObservationMaxDays");
  nearestWeatherStationCount = XML_getInt(climate, "nearestWeatherStationCount");
  ensembleObservationStart = XML_getInt(climate, "ensembleObservationStart");
  ensembleObservationEnd = XML_getInt(climate, "ensembleObservationEnd");
  sampleYearStart = XML_getInt(climate, "sampleYearStart");
  sampleYearEnd = XML_getInt(climate, "sampleYearEnd");
  sampleMemberStart = XML_getInt(climate, "sampleMemberStart");
  sampleMemberEnd = XML_getInt(climate, "sampleMemberEnd");
  sampleStationStart = XML_getInt(climate, "sampleStationStart");
  sampleStationEnd = XML_getInt(climate, "sampleStationEnd");
  climateTypicalYearShouldLoad = XML_getBoolean(climate, "climateTypicalYearShouldLoad");
  climateEngineeringShouldLoad = XML_getBoolean(climate, "climateEngineeringShouldLoad");
  climateArchiveShouldLoad = XML_getBoolean(climate, "climateArchiveShouldLoad");
  naefsForecastShouldLoad = XML_getBoolean(climate, "naefsForecastShouldLoad");
  ensembleObservationShouldLoad = XML_getBoolean(climate, "ensembleObservationShouldLoad");
  gribForecastShouldLoad = XML_getBoolean(climate, "gribForecastShouldLoad");
  gribForecastFilename = XML_getString(climate, "gribForecastFilename", "");
  developLayerOption = XML_getInt(layer, "developLayerOption");
  developLayerInterval = XML_getInt(layer, "developLayerInterval");
  //developDataUpdate = XML_getBoolean(layer, "developDataUpdate");
  developLayerAngleInclination = XML_getFloat(layer, "developLayerAngleInclination");
  developLayerAngleOrientation = XML_getFloat(layer, "developLayerAngleOrientation");
  developLayerId = XML_getInt(layer, "developLayerId"); // see note above - confirm separately

  changeCurrentLayerTo(XML_getInt(layer, "currentLayerId"));

  currentColorStyle = XML_getInt(display, "currentColorStyle");
  colorStyleCount = XML_getInt(display, "colorStyleCount");

  currentDataSource = XML_getInt(climate, "currentDataSource");

  celestialMagnification = XML_getFloat(display, "celestialMagnification");

  cameraIndex = XML_getInt(display, "cameraIndex");

  allMaterials.Selection = XML_getInt(display, "materialSelection");
  overallScale = XML_getFloat(display, "overallScale");
  // Unlike every other display.getXxx() call here, this one is a
  // brand new attribute - no file saved before this setting existed
  // ever had it under any name, old-flat-"variable" layout included
  // (unlike this session's earlier renames/regroupings, where the
  // value genuinely was always there, just differently named/nested).
  // XML_getFloat()'s own xml.getFloat(tag) (xmlHelpers.pde) returns a
  // bare 0 for a tag that isn't present, which would silently zero out
  // this lift (and bring back the z-fighting FACE_TO_SECTION_LIFT
  // exists to prevent) on every project saved before this change. Its
  // own 2-argument overload takes an explicit fallback instead - used
  // directly here, bypassing the XML_getFloat() wrapper (and its
  // diag_XML_input logging) for this one call - with
  // FACE_TO_SECTION_LIFT's own compiled-in default (faceToSection.pde)
  // as that fallback, so an old file keeps that default instead of
  // silently losing the lift entirely.
  FACE_TO_SECTION_LIFT = display.getFloat("faceToSectionLift", FACE_TO_SECTION_LIFT);

  viewLayout = XML_getInt(display, "viewLayout");
  activeLanguage = XML_getInt(parent, "activeLanguage");

  impactDisplayDay = XML_getInt(display, "impactDisplayDay");

  String new_currentFont = XML_getString(parent, "currentFont");
  if (currentFont.equals(new_currentFont)) {
  } else {
    currentFont = new_currentFont;
    loadCurrentFontStyle();
  }


  // Matches buildProjectSnapshot()'s own four named groups
  // (saveProject.pde) - every file this writes from here on has all
  // four, every time. A file with none of them (each affected class's
  // own CLASS_STAMP child sitting directly on the document root instead)
  // falls back to the bare root xml for any group that isn't found:
  // each class's own from_XML() still just does
  // xml.getChild(this.CLASS_STAMP) against whatever "xml" it's handed,
  // so an old file's actual saved geometry/environment/view/impacts data
  // is found and restored rather than silently reset to defaults. See
  // buildProjectSnapshot()'s matching comment for call order.
  XML geometryGroup = xml.getChild("geometry");
  if (geometryGroup == null) geometryGroup = xml;
  XML environmentGroup = xml.getChild("environment");
  if (environmentGroup == null) environmentGroup = xml;
  XML viewGroup = xml.getChild("view");
  if (viewGroup == null) viewGroup = xml;
  XML impactsGroup = xml.getChild("impacts");
  if (impactsGroup == null) impactsGroup = xml;

  // Unlike the four groups above, "schedule" has no older flat location
  // to fall back to - WbsNodes/Activities/Links never existed before
  // this group did, so a file written before it existed has no
  // "wbsNode"/"activity"/"link" children anywhere at all, not even
  // directly on xml. Each class's own from_XML() expects to find its
  // own CLASS_STAMP child under whatever it's handed and would throw
  // reaching for "ni" on a null parent otherwise - so for that specific
  // case, skip from_XML() entirely and just reset all three to empty,
  // same end state a brand new project already starts from.
  XML scheduleGroup = xml.getChild("schedule");

  STATION.from_XML(xml);

  // locationLongitude/locationLatitude (globalVariables.pde) - the
  // geometric site reference every geo:1 conversion and REANCHORGROUP
  // uses - are deliberately NOT part of STATION and have never had
  // their own saved entry either; the only thing that has ever synced
  // them from a loaded STATION is update_station(0), and that only
  // ever runs once, at the app's own first-launch startup sequence
  // (drawInitialFrames.pde, frameCount==12) - never again on a later
  // Open/Fetch of a different project mid-session. allGeoRefs.from_XML()
  // restores both this project's own full site-reference history and
  // the live globals themselves (saved explicitly, not inferred from
  // the array - see that function's own comment on why); the fallback
  // below only ever fires for a file saved before this history
  // existed at all (num stays 0, nothing to restore from), and covers
  // it the same way update_station(0) itself would have.
  allGeoRefs.from_XML(xml);
  if (allGeoRefs.num == 0) {
    locationLongitude = ((float) STATION.getLongitude());
    locationLatitude = ((float) STATION.getLatitude());
    allGeoRefs.recordPosition((float) locationLongitude, (float) locationLatitude);
  }

  allPoints.from_XML(geometryGroup);

  allPolylines.from_XML(geometryGroup);

  allFaces.from_XML(geometryGroup);

  allCameras.from_XML(viewGroup);

  allSolids.from_XML(geometryGroup);

  allSections.from_XML(geometryGroup);

  allModel1Ds.from_XML(geometryGroup);

  allModel2Ds.from_XML(geometryGroup);

  allGroups.from_XML(geometryGroup); // Note: Groups should be inputted after Faces, Polylines, Model1Ds, Model2Ds, etc.

  if (scheduleGroup != null) {
    // Same "no CLASS_STAMP child to find" problem the "schedule" group
    // itself solves for above, one level down: a file saved between
    // Reschedule and Calendars existing has a "schedule" group but no
    // "calendar" child inside it, and Calendars.from_XML() would throw
    // reaching for "ni" on that null child the same way allWbsNodes'
    // own from_XML() would have on a missing "schedule" group entirely.
    if (scheduleGroup.getChild(allCalendars.CLASS_STAMP) != null) {
      allCalendars.from_XML(scheduleGroup);
    } else {
      allCalendars.makeEmpty(0);
    }
    allWbsNodes.from_XML(scheduleGroup);
    allActivities.from_XML(scheduleGroup); // after allWbsNodes/allCalendars, same reason as saveProject.pde's own call-order comment
    allLinks.from_XML(scheduleGroup); // after allActivities, same reason

    // Same "no CLASS_STAMP child to find" problem Calendars' own guard
    // just above solves, one step later in the project's own history -
    // a file saved between Critical Path and Resources/ResourceAssignments
    // existing has a "schedule" group but no "resource"/
    // "resourceAssignment" child inside it yet.
    if (scheduleGroup.getChild(allResources.CLASS_STAMP) != null) {
      allResources.from_XML(scheduleGroup);
    } else {
      allResources.makeEmpty(0);
    }
    if (scheduleGroup.getChild(allResourceAssignments.CLASS_STAMP) != null) {
      allResourceAssignments.from_XML(scheduleGroup); // after allActivities/allResources, same reason as saveProject.pde's own call-order comment
    } else {
      allResourceAssignments.makeEmpty(0);
    }

    scheduleAsOfDate = XML_getFloat(scheduleGroup, "asOfDate", 0); // absent (a file saved before this existed) reads back as 0, same "not set" default a brand new project already starts from
    allDefaultCalendarIndex = XML_getInt(scheduleGroup, "defaultCalendarIndex", -1); // absent reads back as -1, same "none chosen yet" default a brand new project already starts from

    scheduleProductionRateM2PerDay = XML_getFloat(scheduleGroup, "productionRateM2PerDay", 10); // absent (a file saved before this existed) reads back as this same default a brand new project already starts from
    scheduleProductionRateMPerDay = XML_getFloat(scheduleGroup, "productionRateMPerDay", 50); // absent (a file saved before this existed) reads back as this same default a brand new project already starts from
    clashClearanceDefault = XML_getFloat(scheduleGroup, "clashClearanceDefault", 1); // absent (a file saved before this existed) reads back as this same default a brand new project already starts from
    clashVerticalClearanceDefault = XML_getFloat(scheduleGroup, "clashVerticalClearanceDefault", 1); // absent (a file saved before the horizontal/vertical split existed) reads back as this same default a brand new project already starts from
    clashUseTessellatedCurves = XML_getInt(scheduleGroup, "clashUseTessellatedCurves", 0) != 0; // absent reads back as false (0), same default a brand new project already starts from
    scheduleDraftScheduleSequential = XML_getInt(scheduleGroup, "draftScheduleSequential", 1) != 0; // absent reads back as sequential (1), same default a brand new project already starts from
  } else {
    allCalendars.makeEmpty(0);
    allWbsNodes.makeEmpty(0);
    allActivities.makeEmpty(0);
    allLinks.makeEmpty(0);
    allResources.makeEmpty(0);
    allResourceAssignments.makeEmpty(0);
    scheduleAsOfDate = 0;
    allDefaultCalendarIndex = -1;
    scheduleProductionRateM2PerDay = 10;
    scheduleProductionRateMPerDay = 50;
    clashClearanceDefault = 1;
    clashVerticalClearanceDefault = 1;
    clashUseTessellatedCurves = false;
    scheduleDraftScheduleSequential = true;
  }

  Terrain.from_XML(environmentGroup);

  Earth3D.from_XML(environmentGroup);

  Sky3D.from_XML(environmentGroup);

  Tropo3D.from_XML(environmentGroup);

  Moon3D.from_XML(environmentGroup);

  Sun3D.from_XML(environmentGroup);

  AllPlanets3D.from_XML(environmentGroup);

  if (restoreViewport) WIN3D.from_XML(viewGroup);

  User3D.from_XML(viewGroup);

  Select3D.from_XML(viewGroup);

  WORLD.from_XML(xml);

  STUDY.from_XML(xml);

  // saveProject.pde's own matching TIME.to_XML(xml) call comment covers
  // why this needs to happen at all. Guarded the same "no CLASS_STAMP
  // child to find" way allCalendars/allResources/allResourceAssignments
  // already are just above: every file saved before this fix has no
  // "time" element at all, and TIME.from_XML() would NPE reaching
  // xml.getChild(this.CLASS_STAMP) == null's own getInt() calls the same
  // way those classes' from_XML() would have on their own missing
  // child - leaving TIME untouched here reproduces exactly the existing
  // "whatever real date the TIME object already holds" behavior for
  // those older files, which is no worse than what every file has
  // always done.
  if (xml.getChild(TIME.CLASS_STAMP) != null) {
    TIME.from_XML(xml);
  }

  hoverPoints_from_XML(viewGroup);

  allWindRoses.from_XML(impactsGroup);

  allWindFlows.from_XML(impactsGroup);

  allSolidImpacts.from_XML(impactsGroup);

  allSolarImpacts.from_XML(impactsGroup);

  for (int i = 0; i < allLayers.length; i++) {
    allLayers[i].from_XML(geometryGroup);
  }

  println("End of loading XML");
}

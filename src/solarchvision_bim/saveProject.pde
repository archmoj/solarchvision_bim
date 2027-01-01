void saveProject (String myFile) {

  // See isFileOperationInProgress's own comment (globalFunctions.pde)
  // for why - bare statement (this function has only the one exit
  // point below, so nothing further to guard); cleared at this
  // function's own end. Covers every caller the same way: the "Save"
  // action, holdProject() ("Hold", and "New"'s own pre-clear backup),
  // _fileSelected_SaveAs() ("Save As"), and extraCommands.pde's own
  // console "save" command.
  isFileOperationInProgress = true;

  myFile = myFile.replace(char(92), '/');

  // "." (the current/sketch directory) is the correct fallback for a
  // bare filename with no "/" at all (lastIndexOf returns -1): it's what
  // every relative, no-directory path on disk already resolves against.
  int lastSlash = myFile.lastIndexOf("/");
  save_folder = (lastSlash >= 0) ? myFile.substring(0, lastSlash) : ".";

  XML xml = buildProjectSnapshot(true);

  saveXML(xml, myFile);

  println("End of saving XML:", myFile);

  isFileOperationInProgress = false;
}

// Builds the exact same XML tree saveProject() writes to disk, entirely
// in memory - the one shared list of "everything that makes up a
// project" that every full-state consumer goes through: file Save (via
// saveProject() above) and Hold/Fetch (via saveProject() too). The
// undo/redo snapshot stack (undoRedo.pde) deliberately does NOT go
// through this - it only ever needs the 3D-modeling content itself, a
// narrower list that undoRedo.pde's own buildUndoSnapshot() keeps
// separately; see that function's own comment for why.
//
// copyTexturesAlongside is passed straight through to Terrain.to_XML() -
// see that method's own comment; every other class's to_XML() is pure
// serialization and takes no such flag.
XML buildProjectSnapshot (boolean copyTexturesAlongside) {

  XML xml = parseXML("<?xml version='1.0' encoding='UTF-8'?>" + char(13) + "<empty>" + char(13) + "</empty>");

  xml.setName("solarchvisionV" + version);

  {
    // Three named sub-elements collect "variable"'s own settings by kind
    // - climate/weather data-source config, the develop-layer analysis
    // settings, and ordinary display/rendering options; a handful of
    // true scene-identity settings (the project's own name, its active
    // UI language, its current font) stay directly on "variable" itself.
    // See parse_XML_variables()'s matching comment for how an older,
    // pre-grouping file (no climate/layer/display children under its own
    // "variable" at all) still loads correctly.
    XML parent = xml.addChild("variable");
    XML climate = parent.addChild("climate");
    XML layer = parent.addChild("layer");
    XML display = parent.addChild("display");

    XML_setString(parent, "sceneName", SceneName);
    XML_setInt(parent, "activeLanguage", activeLanguage);
    XML_setString(parent, "currentFont", currentFont);

    XML_setInt(display, "currentObjectCategory", currentObjectCategory);

    XML_setFloat(display, "globalAlbedo", globalAlbedo);
    XML_setFloat(display, "interpolationWeight", interpolationWeight);

    XML_setInt(climate, "climateBasedSolarForecast", climateBasedSolarForecast);
    XML_setInt(climate, "climateBasedWeatherForecast", climateBasedWeatherForecast);

    XML_setInt(climate, "climateTypicalYearStart", climateTypicalYearStart);
    XML_setInt(climate, "climateTypicalYearEnd", climateTypicalYearEnd);
    XML_setInt(climate, "climateEngineeringStart", climateEngineeringStart);
    XML_setInt(climate, "climateEngineeringEnd", climateEngineeringEnd);
    XML_setInt(climate, "climateArchiveStart", climateArchiveStart);
    XML_setInt(climate, "climateArchiveEnd", climateArchiveEnd);
    XML_setInt(climate, "ensembleForecastStart", ensembleForecastStart);
    XML_setInt(climate, "ensembleForecastEnd", ensembleForecastEnd);
    XML_setInt(climate, "ensembleForecastMaxDays", ensembleForecastMaxDays);
    XML_setInt(climate, "ensembleObservationMaxDays", ensembleObservationMaxDays);
    XML_setInt(climate, "nearestWeatherStationCount", nearestWeatherStationCount);
    XML_setInt(climate, "ensembleObservationStart", ensembleObservationStart);
    XML_setInt(climate, "ensembleObservationEnd", ensembleObservationEnd);
    XML_setInt(climate, "sampleYearStart", sampleYearStart);
    XML_setInt(climate, "sampleYearEnd", sampleYearEnd);
    XML_setInt(climate, "sampleMemberStart", sampleMemberStart);
    XML_setInt(climate, "sampleMemberEnd", sampleMemberEnd);
    XML_setInt(climate, "sampleStationStart", sampleStationStart);
    XML_setInt(climate, "sampleStationEnd", sampleStationEnd);
    XML_setBoolean(climate, "climateTypicalYearShouldLoad", climateTypicalYearShouldLoad);
    XML_setBoolean(climate, "climateEngineeringShouldLoad", climateEngineeringShouldLoad);
    XML_setBoolean(climate, "climateArchiveShouldLoad", climateArchiveShouldLoad);
    XML_setBoolean(climate, "naefsForecastShouldLoad", naefsForecastShouldLoad);
    XML_setBoolean(climate, "ensembleObservationShouldLoad", ensembleObservationShouldLoad);
    XML_setBoolean(climate, "gribForecastShouldLoad", gribForecastShouldLoad);
    XML_setString(climate, "gribForecastFilename", gribForecastFilename);
    XML_setInt(climate, "currentDataSource", currentDataSource);

    XML_setInt(layer, "developLayerOption", developLayerOption);
    XML_setInt(layer, "developLayerInterval", developLayerInterval);
    XML_setBoolean(layer, "developDataUpdate", developDataUpdate);

    XML_setFloat(layer, "developLayerAngleInclination", developLayerAngleInclination);
    XML_setFloat(layer, "developLayerAngleOrientation", developLayerAngleOrientation);
    XML_setInt(layer, "developLayerId", developLayerId);
    XML_setInt(layer, "currentLayerId", currentLayerId);

    XML_setInt(display, "currentColorStyle", currentColorStyle);
    XML_setInt(display, "colorStyleCount", colorStyleCount);



    XML_setFloat(display, "celestialMagnification", celestialMagnification);


    //XML_setInt(display, "cameraIndex", cameraIndex);

    XML_setInt(display, "materialSelection", allMaterials.Selection);
    XML_setFloat(display, "overallScale", overallScale);
    XML_setFloat(display, "faceToSectionLift", FACE_TO_SECTION_LIFT);

    XML_setInt(display, "viewLayout", viewLayout);

    XML_setInt(display, "impactDisplayDay", impactDisplayDay);
  }


  // Four named group elements collect the ~25 top-level siblings by what
  // they actually are, instead of every class landing as an unrelated
  // sibling of every other one directly under the document root. Each
  // group is created unconditionally, every save, and handed to its
  // members' own to_XML(xml) - no class's own to_XML() needs to know
  // which XML node it's told to add its own CLASS_STAMP child(ren)
  // under. Call ORDER below matters (e.g. allCameras must run between
  // allFaces and allSolids - groups.pde's own "Groups should be inputted
  // after Faces, Polylines, ..." note, in particular), independent of
  // which group each call's destination argument points at. See
  // parse_XML_variables()'s matching comment for how an older,
  // pre-grouping save file still loads correctly despite never having
  // these four elements at all.
  XML geometryGroup = xml.addChild("geometry");
  XML environmentGroup = xml.addChild("environment");
  XML viewGroup = xml.addChild("view");
  XML impactsGroup = xml.addChild("impacts");

  // A fifth named group, added alongside the four above rather than
  // folded into geometryGroup - WBS/Activities/Links are project
  // structure, not 3D modeling content (they're not part of
  // undoRedoScene3D.pde's own Scene3DSnapshot either - see
  // undoRedoSchedule.pde's own header comment for why they get an
  // entirely separate undo history). A save file written before this
  // group existed has none of it at all; parse_XML_variables()'s own
  // matching comment covers how that's handled on load (makeEmpty(0)
  // for all three, same as a brand new project).
  XML scheduleGroup = xml.addChild("schedule");

  STATION.to_XML(xml);

  allGeoRefs.to_XML(xml);

  allPoints.to_XML(geometryGroup);

  allPolylines.to_XML(geometryGroup);

  allFaces.to_XML(geometryGroup);

  allCameras.to_XML(viewGroup);

  allSolids.to_XML(geometryGroup);

  allSections.to_XML(geometryGroup);

  allModel1Ds.to_XML(geometryGroup);

  allModel2Ds.to_XML(geometryGroup);

  allGroups.to_XML(geometryGroup);

  allCalendars.to_XML(scheduleGroup); // before allWbsNodes/allActivities/allLinks below - Activities reference a Calendar by index (activities.pde's own calendarIndex), same "referenced class first" ordering Groups follows relative to Faces/Polylines/... - even though Calendars itself sits outside the Schedule undo-history snapshot (calendars.pde's own header comment)

  allWbsNodes.to_XML(scheduleGroup);

  allActivities.to_XML(scheduleGroup); // after allWbsNodes/allCalendars - Activities reference a WbsNode and a Calendar by index

  allLinks.to_XML(scheduleGroup); // after allActivities - Links reference two Activities by index (links.pde)

  allResources.to_XML(scheduleGroup); // master data, like allCalendars above - resources.pde's own header comment on why it (unlike allResourceAssignments just below) sits outside the Schedule undo-history snapshot

  allResourceAssignments.to_XML(scheduleGroup); // after allActivities/allResources - references an Activity and a Resource by index (resources.pde)

  XML_setFloat(scheduleGroup, "asOfDate", scheduleAsOfDate); // globalVariables.pde's own scalar, not any one class's own field - see that declaration's own comment

  XML_setInt(scheduleGroup, "defaultCalendarIndex", allDefaultCalendarIndex); // globalVariables.pde's own scalar, same reasoning as asOfDate just above

  XML_setFloat(scheduleGroup, "productionRateM2PerDay", scheduleProductionRateM2PerDay); // globalVariables.pde's own scalar, same reasoning as asOfDate just above

  XML_setFloat(scheduleGroup, "productionRateMPerDay", scheduleProductionRateMPerDay); // globalVariables.pde's own scalar, same reasoning as asOfDate just above - kept as its own tag, not reused from productionRateM2PerDay, since the two are different units (m vs m²)
  XML_setFloat(scheduleGroup, "clashClearanceDefault", clashClearanceDefault); // globalVariables.pde's own scalar, same reasoning as asOfDate just above
  XML_setFloat(scheduleGroup, "clashVerticalClearanceDefault", clashVerticalClearanceDefault); // the vertical counterpart to clashClearanceDefault just above (globalVariables.pde's own comment on the horizontal/vertical split)
  XML_setInt(scheduleGroup, "clashUseTessellatedCurves", clashUseTessellatedCurves ? 1 : 0); // stored as 0/1, same "no XML_getBoolean absent-default" reasoning draftScheduleSequential just below already gives

  XML_setInt(scheduleGroup, "draftScheduleSequential", scheduleDraftScheduleSequential ? 1 : 0); // stored as 0/1, not XML_setBoolean - XML_getBoolean below has no "absent" default of its own to fall back on, unlike XML_getInt

  Terrain.to_XML(environmentGroup, copyTexturesAlongside);

  Earth3D.to_XML(environmentGroup);

  Sky3D.to_XML(environmentGroup);

  Tropo3D.to_XML(environmentGroup);

  Moon3D.to_XML(environmentGroup);

  Sun3D.to_XML(environmentGroup);

  AllPlanets3D.to_XML(environmentGroup);

  WIN3D.to_XML(viewGroup);

  User3D.to_XML(viewGroup);

  Select3D.to_XML(viewGroup);

  WORLD.to_XML(xml);

  STUDY.to_XML(xml);

  // TIME's own (year, month, day, hour, beginDay, date) - the real-date
  // anchor impactDayToEpochDay()/sync_SHADE_DATE_ANGLE() (shadeViewport3D.pde)
  // resolve "impactDisplayDay N" against to get an actual calendar date
  // and, from that, the rendered scene's own sun position. Until now this
  // was never written here at all (TIME.to_XML() itself has existed,
  // fully implemented and unit-tested in isolation - TIMETest.java's own
  // toXMLThenFromXML_roundTripsEveryField() - but was dead code, called
  // by nothing), even though impactDisplayDay right above it IS saved.
  // That split meant a saved project's rendered date wasn't reproducible
  // on reload: TIME.year/month/day defaults to the REAL calendar date
  // the TIME object happened to be constructed on (time.pde's own "int
  // year = year();" field initializer) unless a user explicitly set it
  // via the rollout panel's Year/Month/Day controls, so opening a saved
  // project - especially in a fresh run, on a different real-world day -
  // silently re-anchored every impactDisplayDay slot to a different
  // actual date than whatever was showing when the project was saved,
  // even though the impactDisplayDay index itself came back unchanged.
  // See loadProject.pde's own matching restore and its comment on why
  // the ensembleObservation/naefsForecast reload calls there now use the
  // real wall clock directly instead of TIME's own fields.
  TIME.to_XML(xml);

  hoverPoints_to_XML(viewGroup);

  allWindRoses.to_XML(impactsGroup);

  allWindFlows.to_XML(impactsGroup);

  allSolidImpacts.to_XML(impactsGroup);

  allSolarImpacts.to_XML(impactsGroup);

  for (int i = 0; i < allLayers.length; i++) {
    allLayers[i].to_XML(geometryGroup);
  }

  return xml;
}


String save_folder = "";

void holdProject () {

  HoldStamp = nf(millis(), 0);

  String myFile = Folder_Project + "/Temp/" + ProjectName + "_tmp" + HoldStamp + ".xml";

  saveProject(myFile);
}

void fetchProject () {

  String myFile = Folder_Project + "/Temp/" + ProjectName + "_tmp" + HoldStamp + ".xml";

  // HoldStamp defaults to "" (globalVariables.pde) until holdProject()
  // first runs, so a Fetch with no prior Hold - same as any Fetch whose
  // held file has since been moved/deleted - points at a file that
  // simply isn't there yet. Checking that up front, rather than letting
  // load_project() -> loadXML() discover it, avoids handing an empty/
  // missing file to the XML parser: Processing's own loadXML() already
  // logs a "file is missing or inaccessible" warning straight to the
  // console for that case, and the SAX parser then throws its own
  // "Content is not allowed in prolog" on top trying to parse nothing -
  // both are harmless (the catch below has always handled it the same
  // way), but they're pure console noise for an entirely expected case.
  // This keeps that exact same fallback behavior (same message, no
  // throw) without ever reaching loadXML() in the first place.
  if (!new File(myFile).isFile()) {
    println("Cannot find the hold file:", myFile);
    return;
  }

  try {
    load_project(myFile);
  }
  catch (Exception e) {
    println("Cannot find the hold file:", myFile);
  }
}

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.BeforeEach;
import static org.junit.jupiter.api.Assertions.*;
import java.io.File;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

// SaveProjectTest.java already covers holdProject()/fetchProject() (built
// on saveProject()/load_project()) for faces/groups/points, and
// FileSelectedTest.java covers the same round trip through
// _fileSelected_SaveAs()/_fileSelected_Open(). This file calls
// saveProject()/load_project() directly instead, to cover the rest of
// what buildProjectSnapshot() actually writes - polylines, STATION, and
// a handful of the flat "variable" scalars - plus a few load_project()/
// saveProject() behaviors neither of those files touches at all: a
// missing/corrupt file on load, and saveProject()'s own backslash-path
// handling.
//
// Every load_project() call below hits the exact same known
// update_frame_layout() -> createGraphics() NullPointerException
// FileSelectedTest.java's own class comment documents (a real sketch
// surface is needed only past that point) - confirmed by hand, same as
// that file, that everything load_project() does first (XML parsing,
// every from_XML(), all four update_station() calls) completes before
// it, so each test here catches that same exception and asserts what
// had already happened by then.
class LoadProjectTest {

  private solarchvision_bim app;

  @BeforeEach
  void setUp () throws java.io.IOException {
    app = new solarchvision_bim();
    app.Terrain.Mesh = new float[app.Terrain.rowCount][app.Terrain.columnCount][3];
    // See Earth3DTest.java's own comment on why this isn't
    // app.locateBaseFolder().
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath(); // side effect: lazily caches into PApplet's own sketchPath field, which loadStrings()/loadImage()/createInput() check directly - without this they throw "Files must be loaded inside setup() or after it has been called." even though BaseFolder above is already set
    app.reset_project_folder_to_default(); // Folder_Project is null until this runs - update_project_folders() itself no longer sets it (updateFolders.pde's own fix)
    app.update_project_folders(); // Folder_Project is null until this runs
    // See SaveProjectTest.java's own identical comment: load_project()'s
    // own update_station(1..4) needs Folder_climateTypicalYear/.../
    // Folder_ensembleObservation, which only update_input_folders() ever
    // sets.
    app.update_input_folders();
  }

  private Path saveToTempFile (String prefix) throws IOException {
    Path saved = Files.createTempFile(prefix, ".xml");
    Files.delete(saved); // only the containing directory needs to pre-exist - see
                          // FileSelectedTest.java's own identical reasoning.
    app.saveProject(saved.toString());
    return saved;
  }

  private void loadExpectingTheKnownFrameLayoutNPE (Path file) {
    Throwable thrown = null;
    try {
      app.load_project(file.toString());
    } catch (Throwable t) {
      thrown = t;
    }
    assertNotNull(thrown, "update_frame_layout()'s createGraphics() call is expected to still throw here");
    assertInstanceOf(NullPointerException.class, thrown);
  }

  // ================= saveProject() / load_project() round trip =========

  @Test
  void loadProject_roundTripsAPolyline_includingItsMaterialAndCloseFlag () throws IOException {
    int p0 = app.allPoints.create(0, 0, 0);
    int p1 = app.allPoints.create(5, 0, 0);
    int p2 = app.allPoints.create(5, 5, 0);
    int line = app.allPolylines.create(new int[]{ p0, p1, p2 });
    app.allPolylines.setMaterial(line, 3);
    app.allPolylines.setClose(line, 1);

    Path saved = saveToTempFile("load-project-polyline-test");

    // Wipe the in-memory geometry first, so a pass below can only mean
    // load_project() actually restored it from the file - same
    // reasoning as SaveProjectTest.java's own
    // fetchProject_afterHoldProject_restoresTheHeldGeometry().
    app.allPolylines.makeEmpty(0);
    app.allPoints.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allPolylines.nodes.length);
    assertArrayEquals(new int[]{ 0, 1, 2 }, app.allPolylines.nodes[0]);
    assertEquals(3, app.allPolylines.getMaterial(0));
    assertEquals(1, app.allPolylines.getClose(0));
    assertEquals(3, app.allPoints.getLength());
    assertEquals(5f, app.allPoints.getX(1), 0.001f);
    assertEquals(5f, app.allPoints.getY(2), 0.001f);
  }

  @Test
  void loadProject_roundTripsStationLatitudeAndLongitude () throws IOException {
    app.STATION.setLatitude(45.5f);
    app.STATION.setLongitude(-73.6f);

    Path saved = saveToTempFile("load-project-station-test");

    app.STATION.setLatitude(0);
    app.STATION.setLongitude(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(45.5f, app.STATION.getLatitude(), 0.001f);
    assertEquals(-73.6f, app.STATION.getLongitude(), 0.001f);
  }

  @Test
  void loadProject_roundTripsTopLevelScalarProjectVariables () throws IOException {
    // A handful of the flat "variable" children buildProjectSnapshot()
    // writes directly (not through any class's own to_XML()) - picked
    // because each has an easy-to-check, non-default value and none of
    // them is touched by update_station(1..4) (the only production code
    // that runs between parse_XML_variables() and the known NPE above).
    app.SceneName = "My Test Scene";
    app.globalAlbedo = 42.5f;
    app.impactDisplayDay = 7;

    Path saved = saveToTempFile("load-project-scalars-test");

    app.SceneName = "";
    app.globalAlbedo = 0;
    app.impactDisplayDay = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals("My Test Scene", app.SceneName);
    assertEquals(42.5f, app.globalAlbedo, 0.001f);
    assertEquals(7, app.impactDisplayDay);
  }

  // saveProject.pde's own TIME.to_XML(xml) call comment (and
  // parseXmlVariables.pde's matching guarded from_XML restore) covers the
  // real bug this fixes: TIME.to_XML()/from_XML() themselves were already
  // implemented and unit-tested in isolation (TIMETest.java's own
  // toXMLThenFromXML_roundTripsEveryField()), but neither was ever called
  // from the actual save/load pipeline - so a saved project's own
  // impactDisplayDay came back unchanged on reload, but the real calendar
  // date it resolved to (impactDayToEpochDay()/sync_SHADE_DATE_ANGLE(),
  // shadeViewport3D.pde, which anchor off TIME.year/month/day) silently
  // drifted to whatever real date TIME happened to hold at load time
  // instead. This exercises the actual saveProject()/load_project() round
  // trip (TIMETest.java's own test only calls to_XML()/from_XML()
  // directly), the level this bug actually lived at.
  @Test
  void loadProject_roundTripsTimesOwnDateFields () throws IOException {
    app.TIME.modelRun = 6;
    app.TIME.year = 2024;
    app.TIME.month = 7;
    app.TIME.day = 15;
    app.TIME.hour = 14;
    app.TIME.beginDay = 200;
    app.TIME.date = 123.5f;

    Path saved = saveToTempFile("load-project-time-test");

    app.TIME.modelRun = 0;
    app.TIME.year = 1999;
    app.TIME.month = 1;
    app.TIME.day = 1;
    app.TIME.hour = 0;
    app.TIME.beginDay = 0;
    app.TIME.date = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(6, app.TIME.modelRun);
    assertEquals(2024, app.TIME.year);
    assertEquals(7, app.TIME.month);
    assertEquals(15, app.TIME.day);
    assertEquals(14, app.TIME.hour);
    assertEquals(200, app.TIME.beginDay);
    assertEquals(123.5f, app.TIME.date, 0.0001f);
  }

  // parseXmlVariables.pde's own guard on this restore (mirroring
  // allCalendars'/allResources' own "no CLASS_STAMP child to find"
  // guards just above it) - a file saved before this fix has no "time"
  // element under its root at all, so loading it must leave whatever
  // TIME already holds untouched rather than NPE reaching into a null
  // child, the same "older file, compiled default wins" contract
  // parseXmlVariables_keepsFaceToSectionLiftsCompiledDefault_onAFileSavedBeforeItExisted
  // below already covers for a different field.
  @Test
  void parseXmlVariables_leavesTimeUntouched_onAFileSavedBeforeItExisted () throws IOException {
    app.impactDisplayDay = 7; // a sibling flat "variable" scalar, to confirm the rest of the file still loads normally

    Path saved = saveToTempFile("load-project-time-missing-test");

    // Simulates a pre-fix save file: strips the "time" element
    // TIME.to_XML(xml) just added, the same way
    // parseXmlVariables_keepsFaceToSectionLiftsCompiledDefault_onAFileSavedBeforeItExisted
    // below simulates a missing attribute - by editing the file on disk
    // rather than by not calling to_XML() in the first place, since
    // buildProjectSnapshot() always calls it unconditionally now.
    String xmlText = new String(Files.readAllBytes(saved));
    int timeStart = xmlText.indexOf("<time ");
    assertTrue(timeStart >= 0, "test precondition: saveProject() actually wrote a <time> element");
    int timeEnd = xmlText.indexOf("/>", timeStart) + "/>".length();
    String withoutTime = xmlText.substring(0, timeStart) + xmlText.substring(timeEnd);
    Files.write(saved, withoutTime.getBytes());

    app.TIME.year = 2024;
    app.TIME.beginDay = 42;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(2024, app.TIME.year, "TIME should be left exactly as it was - not reset to any default - when the file has no <time> element to restore from");
    assertEquals(42, app.TIME.beginDay);
    assertEquals(7, app.impactDisplayDay, "sanity check: the rest of the file still loaded normally");
  }

  @Test
  void loadProject_roundTripsFaceToSectionLift () throws IOException {
    app.FACE_TO_SECTION_LIFT = 0.25f;

    Path saved = saveToTempFile("load-project-facetosectionlift-test");

    app.FACE_TO_SECTION_LIFT = 0.01f;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(0.25f, app.FACE_TO_SECTION_LIFT, 0.001f);
  }

  @Test
  void parseXmlVariables_keepsFaceToSectionLiftsCompiledDefault_onAFileSavedBeforeItExisted () {
    // parse_XML_variables()'s own display.getFloat("faceToSectionLift",
    // FACE_TO_SECTION_LIFT) fallback (see its own comment) - a file
    // saved before this setting existed has no "faceToSectionLift"
    // attribute on "display" at all, so loading it should keep
    // whatever FACE_TO_SECTION_LIFT already was, not silently zero it
    // out the way a bare xml.getFloat() would. processing.data.XML has
    // no removeAttribute(), so simulating "this attribute was never
    // written" means rebuilding "display" without it, the same way
    // the geometry/climate pre-grouping tests above rebuild without a
    // whole child element.
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML variable = xml.getChild("variable");
    processing.data.XML oldDisplay = variable.getChild("display");

    processing.data.XML newDisplay = new processing.data.XML("display");
    for (String attribute : oldDisplay.listAttributes()) {
      if (!attribute.equals("faceToSectionLift")) {
        newDisplay.setString(attribute, oldDisplay.getString(attribute));
      }
    }
    variable.removeChild(oldDisplay);
    variable.addChild(newDisplay);

    assertFalse(variable.getChild("display").hasAttribute("faceToSectionLift"), "sanity check: the pre-existing-setting layout really is what this test is exercising");

    app.FACE_TO_SECTION_LIFT = 0.01f; // sanity: still the compiled default from faceToSection.pde

    app.parse_XML_variables(xml, false, true);

    assertEquals(0.01f, app.FACE_TO_SECTION_LIFT, 0.0001f);
  }

  // The three tests below exercise the other groups the earlier
  // grouping changes introduced (environment/view/impacts at the
  // document root, climate/layer inside "variable") through the real
  // saveProject()/load_project() disk round trip, the same way the
  // three tests above already cover geometry (polylines), STATION, and
  // "display"/ungrouped variable scalars (globalAlbedo/impactDisplayDay,
  // SceneName). Each picks one plain, easy-to-check field from a class
  // nobody else here already round-trips, specifically so a save/load
  // mismatch in any one of these five groups would show up as a
  // failure of its own test, not get masked by a passing one elsewhere.

  @Test
  void loadProject_roundTripsAnEnvironmentSetting () throws IOException {
    // Earth3D.to_XML()/from_XML() themselves are unit-tested on their
    // own (Earth3DTest.java); this confirms the setting still comes
    // back correctly once Earth3D is one of several classes sharing
    // the "environment" group rather than sitting alone on the root.
    app.Earth3D.displaySurface = false;

    Path saved = saveToTempFile("load-project-environment-test");

    app.Earth3D.displaySurface = true;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertFalse(app.Earth3D.displaySurface);
  }

  @Test
  void loadProject_roundTripsAViewSetting () throws IOException {
    // Same reasoning as the environment test above, for the "view"
    // group - User3D is normally tested on its own.
    app.User3D.creatorMaterial = 3;

    Path saved = saveToTempFile("load-project-view-test");

    app.User3D.creatorMaterial = 7;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(3, app.User3D.creatorMaterial);
  }

  @Test
  void loadProject_roundTripsAnImpactsSetting () throws IOException {
    // Same reasoning again, for the "impacts" group - allWindRoses is
    // normally tested on its own.
    app.allWindRoses.imageResolution = 777;

    Path saved = saveToTempFile("load-project-impacts-test");

    app.allWindRoses.imageResolution = 400;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(777, app.allWindRoses.imageResolution);
  }

  @Test
  void loadProject_roundTripsAClimateVariable () throws IOException {
    // Covers the "climate" sub-element of "variable" - the scalars
    // test above only exercises "display" and the ungrouped scalars.
    app.climateBasedSolarForecast = 42;

    Path saved = saveToTempFile("load-project-climate-test");

    app.climateBasedSolarForecast = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(42, app.climateBasedSolarForecast);
  }

  @Test
  void loadProject_reloadsClimateEngineeringDataArray_afterARealSaveAndLoadRoundTrip () throws IOException {
    // Regression test for the reported bug: saving a project with climate
    // engineering data active, then closing the app and loading the file
    // back into a genuinely fresh instance, used to restore
    // climateEngineeringShouldLoad (the flag, STATION's own filename, and
    // the sample range) correctly, but nothing then re-called
    // update_climateEngineering() (the loader) the way "Use Climate
    // Engineering" (actions.pde) does right after setting that same flag -
    // so climateEngineeringValues, and the weather graphs it drives, stayed
    // null/empty after a real reload even though every bit of config
    // needed to rebuild it had come back fine. See loadProject.pde's own
    // comment on this fix for the full reasoning.
    // update_input_folders() (this class's own setUp()) derives
    // Folder_climateEngineering from the per-test isolated BaseFolder
    // above, which has no bundled CWEEDS file under it - pointing it at
    // the real project input folder instead (same absolute folder
    // LoadClimateEngineeringTest.java's own realCweedsPath() resolves
    // into) is what makes the real file findable from this class's own
    // otherwise-isolated temp BaseFolder, on both app instances below.
    String realCweedsFolder = System.getProperty("user.dir") + "/input/climate/CWEEDS";

    app.Folder_climateEngineering = realCweedsFolder;
    app.STATION.setClimateEngineeringFilename("CAN_ON_TORONTO-INTL-A_6158731_CWEEDS2011_1998-2017");
    app.currentDataSource = app.dataID_climateEngineering;
    app.climateEngineeringShouldLoad = true;
    app.update_climateEngineering(); // same as the real "Use Climate Engineering" action - populates the array once so the save below actually captures a loaded state, and sets sampleYearStart/End to match

    assertEquals(1004.5f, app.climateEngineeringValues[0][app.TIME.convert2Date(1, 1)][app.LAYER_pressure.id][1998 - app.climateEngineeringStart], 0.01f, "sanity check: the real file really did load before saving - not the point of this test, but a prerequisite for it to mean anything");

    Path saved = saveToTempFile("load-project-climate-engineering-reload-test");

    // A genuinely fresh app instance - not just wiping one array on the
    // same instance - to match "close the app and start fresh" exactly.
    app = new solarchvision_bim();
    app.Terrain.Mesh = new float[app.Terrain.rowCount][app.Terrain.columnCount][3];
    app.BaseFolder = java.nio.file.Files.createTempDirectory("solarchvision-bim-test").toString();
    app.sketchPath();
    app.reset_project_folder_to_default();
    app.update_project_folders();
    app.update_input_folders();
    app.Folder_climateEngineering = realCweedsFolder; // same reasoning as above - this fresh instance's own BaseFolder is a different, also-fixture-less temp directory

    assertNull(app.climateEngineeringValues, "sanity check: a brand new app instance has not loaded any climate engineering data yet");

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertNotNull(app.climateEngineeringValues, "load_project() itself should repopulate the raw data array, not leave it null until the user re-clicks Use Climate Engineering");

    int i = 0; // hour 1 -> index 0
    int j = app.TIME.convert2Date(1, 1); // January 1st -> day-of-year index 0
    int k = 1998 - app.climateEngineeringStart;
    // Same real CWEEDS first-data-line value LoadClimateEngineeringTest.java
    // checks directly against load_climateEngineering() - read back here
    // through the full save/load round trip instead.
    assertEquals(1004.5f, app.climateEngineeringValues[i][j][app.LAYER_pressure.id][k], 0.01f);
  }

  @Test
  void loadProject_roundTripsScheduleAsOfDate () throws IOException {
    // scheduleAsOfDate (globalVariables.pde) - a plain global, not part
    // of any of the "schedule" group's own three classes (WbsNodes/
    // Activities/Links, each already round-tripped on their own in
    // ScheduleTest.java), written directly against the "schedule" XML
    // group the same way globalAlbedo/impactDisplayDay are written
    // directly against "display" (the scalars test above).
    app.scheduleAsOfDate = app.allActivities.daysFromYMD(2027, 6, 15);

    Path saved = saveToTempFile("load-project-scheduleasofdate-test");

    app.scheduleAsOfDate = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals((float) app.allActivities.daysFromYMD(2027, 6, 15), app.scheduleAsOfDate, 0.0001f);
  }

  @Test
  void parseXmlVariables_scheduleAsOfDate_defaultsToZero_onAFileSavedBeforeItExisted () {
    // Same "absent means not set" fallback as
    // parseXmlVariables_keepsFaceToSectionLiftsCompiledDefault... above,
    // but for the whole "schedule" group being absent outright (a file
    // saved before the Schedule feature existed at all) rather than one
    // missing attribute within a group that is present - exercises
    // parse_XML_variables()'s own "else" branch for scheduleAsOfDate.
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML scheduleGroup = xml.getChild("schedule");
    assertNotNull(scheduleGroup, "sanity check: a current save really does have a schedule group");
    xml.removeChild(scheduleGroup);

    app.scheduleAsOfDate = 12345; // sanity: a clearly-non-default value before parsing the schedule-less file

    app.parse_XML_variables(xml, false, true);

    assertEquals(0f, app.scheduleAsOfDate, 0.0001f);
  }

  @Test
  void loadProject_roundTripsCalendarsAndDefaultCalendarIndex () throws IOException {
    // allCalendars (calendars.pde) and allDefaultCalendarIndex
    // (globalVariables.pde) - Calendars itself round-trips through its
    // own to_XML()/from_XML() (also covered directly in
    // ScheduleTest.java), written into the same "schedule" XML group
    // as WbsNodes/Activities/Links; defaultCalendarIndex is a plain
    // scalar against that group, same pattern as scheduleAsOfDate just
    // above.
    int c = app.allCalendars.create("Night Shift");
    app.allCalendars.setWorkingDaysMask(c, 0x7F);
    app.allCalendars.addExceptionDay(c, 10);
    app.allDefaultCalendarIndex = c;

    Path saved = saveToTempFile("load-project-calendars-test");

    app.allCalendars.makeEmpty(0);
    app.allDefaultCalendarIndex = -1;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allCalendars.num);
    assertEquals("Night Shift", app.allCalendars.getName(0));
    assertEquals(0x7F, app.allCalendars.getWorkingDaysMask(0));
    assertTrue(app.allCalendars.isExceptionDay(0, 10));
    assertEquals(0, app.allDefaultCalendarIndex);
  }

  @Test
  void parseXmlVariables_calendars_defaultEmpty_onAFileSavedBeforeCalendarsExisted () {
    // Same "no CLASS_STAMP child to find" case
    // parseXmlVariables.pde's own comment on this describes - a file
    // saved between Reschedule and Calendars existing has a "schedule"
    // group (so WbsNodes/Activities/Links parse normally) but no
    // "calendar" child inside it yet.
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML scheduleGroup = xml.getChild("schedule");
    assertNotNull(scheduleGroup, "sanity check: a current save really does have a schedule group");
    processing.data.XML calendarChild = scheduleGroup.getChild(app.allCalendars.CLASS_STAMP);
    assertNotNull(calendarChild, "sanity check: a current save really does have a calendar child");
    scheduleGroup.removeChild(calendarChild);

    app.allCalendars.create("Should be wiped by the load below");
    app.allDefaultCalendarIndex = 12345; // sanity: a clearly-non-default value before parsing

    app.parse_XML_variables(xml, false, true);

    assertEquals(0, app.allCalendars.num);
    assertEquals(-1, app.allDefaultCalendarIndex);
  }

  @Test
  void loadProject_roundTripsResourcesAndResourceAssignments () throws IOException {
    // allResources (outside the Schedule undo-history snapshot, like
    // allCalendars above) and allResourceAssignments (inside it, like
    // allLinks) - both resources.pde's own classes, written into the
    // same "schedule" XML group, same pattern as Calendars above.
    int a = app.allActivities.create("Pour Footings", -1);
    int r = app.allResources.create("Crew A");
    app.allResources.setMaxAvailability(r, 4);
    app.allResourceAssignments.create(a, r, 2.5f);

    Path saved = saveToTempFile("load-project-resources-test");

    app.allResources.makeEmpty(0);
    app.allResourceAssignments.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allResources.num);
    assertEquals("Crew A", app.allResources.getName(0));
    assertEquals(4f, app.allResources.getMaxAvailability(0), 0.0001f);
    assertEquals(1, app.allResourceAssignments.num);
    assertEquals(a, app.allResourceAssignments.getActivityIndex(0));
    assertEquals(r, app.allResourceAssignments.getResourceIndex(0));
    assertEquals(2.5f, app.allResourceAssignments.getUnits(0), 0.0001f);
  }

  @Test
  void parseXmlVariables_resources_defaultEmpty_onAFileSavedBeforeResourcesExisted () {
    // Same "no CLASS_STAMP child to find" case the Calendars test above
    // covers, one step later in the project's own history - a file
    // saved between Critical Path and Resources existing has a
    // "schedule" group but no "resource"/"resourceAssignment" child
    // inside it yet.
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML scheduleGroup = xml.getChild("schedule");
    assertNotNull(scheduleGroup, "sanity check: a current save really does have a schedule group");
    processing.data.XML resourceChild = scheduleGroup.getChild(app.allResources.CLASS_STAMP);
    assertNotNull(resourceChild, "sanity check: a current save really does have a resource child");
    scheduleGroup.removeChild(resourceChild);
    processing.data.XML assignmentChild = scheduleGroup.getChild(app.allResourceAssignments.CLASS_STAMP);
    assertNotNull(assignmentChild, "sanity check: a current save really does have a resourceAssignment child");
    scheduleGroup.removeChild(assignmentChild);

    app.allResources.create("Should be wiped by the load below");
    int a = app.allActivities.create("Should also be wiped", -1);
    app.allResourceAssignments.create(a, 0, 1);

    app.parse_XML_variables(xml, false, true);

    assertEquals(0, app.allResources.num);
    assertEquals(0, app.allResourceAssignments.num);
  }

  @Test
  void loadProject_roundTripsALayerVariable () throws IOException {
    // Covers the "layer" sub-element of "variable".
    app.developLayerOption = 2;

    Path saved = saveToTempFile("load-project-layer-test");

    app.developLayerOption = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(2, app.developLayerOption);
  }

  // Rounding out the matrix: one real disk round trip per remaining
  // member of each of the four groups, so a wiring mistake specific to
  // any one of them (the wrong group argument passed in
  // saveProject.pde/parseXmlVariables.pde) would fail its own test
  // rather than go unnoticed because only one sibling per group was
  // ever exercised through a real file.

  // ----- geometry (solid, section, model1D, model2D, layer) -----

  @Test
  void loadProject_roundTripsASolid () throws IOException {
    app.allSolids.create(0, 0, 0, 8, 1, 1, 1, 1, 1, 0, 0, 0, 0); // powX == 8

    Path saved = saveToTempFile("load-project-solid-test");

    app.allSolids.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allSolids.DEF.length);
    assertEquals(8f, app.allSolids.get_powX(0), 0.0001f);
  }

  @Test
  void loadProject_roundTripsASection () throws IOException {
    app.allSections.create(0, 0, 0, 5, 1, 1, 6, 6); // resX == resY == 6

    Path saved = saveToTempFile("load-project-section-test");

    app.allSections.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allSections.num);
    assertEquals(6, app.allSections.get_resX(0));
    assertEquals(6, app.allSections.get_resY(0));
  }

  @Test
  void loadProject_roundTripsAModel1D () throws IOException {
    app.allModel1Ds.create(0, 0, 12, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0); // degreeMax == 12

    Path saved = saveToTempFile("load-project-model1d-test");

    app.allModel1Ds.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allModel1Ds.num);
  }

  @Test
  void loadProject_roundTripsAModel2D () throws IOException {
    app.allModel2Ds.create("TREES", 2, 0, 0, 0, 1); // local file index 2

    Path saved = saveToTempFile("load-project-model2d-test");

    app.allModel2Ds.makeEmpty(0);

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.allModel2Ds.num);
  }

  @Test
  void loadProject_roundTripsALayerField () throws IOException {
    // Not a structural existence check like
    // parseXmlVariables_stillLoadsGeometry_fromAPreGroupingSaveFile
    // above - this confirms an actual LAYER field survives the real
    // saveProject()/load_project() disk round trip under the new
    // shared "layer" wrapper inside "geometry".
    app.allLayers[0].name = "Round Trip Layer";

    Path saved = saveToTempFile("load-project-layer-field-test");

    app.allLayers[0].name = "";

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals("Round Trip Layer", app.allLayers[0].name);
  }

  // ----- environment (terrain, sky3D, tropo3D, moon3D, sun3D) -----

  @Test
  void loadProject_roundTripsATerrainSetting () throws IOException {
    app.Terrain.loadTexture = true;

    Path saved = saveToTempFile("load-project-terrain-test");

    app.Terrain.loadTexture = false;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertTrue(app.Terrain.loadTexture);
  }

  @Test
  void loadProject_roundTripsASky3DSetting () throws IOException {
    app.Sky3D.displayTessellation = 6;

    Path saved = saveToTempFile("load-project-sky3d-test");

    app.Sky3D.displayTessellation = 3;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(6, app.Sky3D.displayTessellation);
  }

  @Test
  void loadProject_roundTripsATropo3DSetting () throws IOException {
    app.Tropo3D.displaySurface = true;

    Path saved = saveToTempFile("load-project-tropo3d-test");

    app.Tropo3D.displaySurface = false;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertTrue(app.Tropo3D.displaySurface);
  }

  @Test
  void loadProject_roundTripsAMoon3DSetting () throws IOException {
    // displayShadow (unlike this field) isn't actually written by
    // Moon3D's own to_XML() - it's a runtime-only setting, not
    // persisted at all, so it wouldn't be a valid round-trip target.
    app.Moon3D.displaySurface = false;

    Path saved = saveToTempFile("load-project-moon3d-test");

    app.Moon3D.displaySurface = true;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertFalse(app.Moon3D.displaySurface);
  }

  @Test
  void loadProject_roundTripsASun3DSetting () throws IOException {
    app.Sun3D.activeColorScaleIndex = 9;

    Path saved = saveToTempFile("load-project-sun3d-test");

    app.Sun3D.activeColorScaleIndex = 15;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(9, app.Sun3D.activeColorScaleIndex);
  }

  // ----- view (camera, viewport3D, select3D) -----

  @Test
  void loadProject_roundTripsACameraSetting () throws IOException {
    app.allCameras.displayAll = false;

    Path saved = saveToTempFile("load-project-camera-test");

    app.allCameras.displayAll = true;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertFalse(app.allCameras.displayAll);
  }

  @Test
  void loadProject_roundTripsAViewport3DSetting () throws IOException {
    app.WIN3D.cameraFieldOfView = 55.5f;

    Path saved = saveToTempFile("load-project-viewport3d-test");

    app.WIN3D.cameraFieldOfView = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(55.5f, app.WIN3D.cameraFieldOfView, 0.001f);
  }

  @Test
  void loadProject_roundTripsASelect3DSetting () throws IOException {
    app.Select3D.positionVectorIndex = 1;

    Path saved = saveToTempFile("load-project-select3d-test");

    app.Select3D.positionVectorIndex = 2;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(1, app.Select3D.positionVectorIndex);
  }

  // ----- impacts (windFlow, solidImpact, solarImpact) -----

  @Test
  void loadProject_roundTripsAWindFlowSetting () throws IOException {
    app.allWindFlows.displayAll = true;

    Path saved = saveToTempFile("load-project-windflow-test");

    app.allWindFlows.displayAll = false;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertTrue(app.allWindFlows.displayAll);
  }

  @Test
  void loadProject_roundTripsASolidImpactSetting () throws IOException {
    app.allSolidImpacts.rotX = 15;

    Path saved = saveToTempFile("load-project-solidimpact-test");

    app.allSolidImpacts.rotX = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(15f, app.allSolidImpacts.rotX, 0.001f);
  }

  @Test
  void loadProject_roundTripsASolarImpactSetting () throws IOException {
    app.allSolarImpacts.rotX = 20;

    Path saved = saveToTempFile("load-project-solarimpact-test");

    app.allSolarImpacts.rotX = 0;

    loadExpectingTheKnownFrameLayoutNPE(saved);

    assertEquals(20f, app.allSolarImpacts.rotX, 0.001f);
  }

  // ================= load_project() with a missing/unreadable file =====

  @Test
  void loadProject_withAMissingFile_doesNotThrow_andLeavesTheModelUntouched () {
    // Previously: a file that's simply not there made Processing's own
    // loadXML() log its "missing or inaccessible" warning and return
    // null without throwing - so load_project()'s own try/catch around
    // loadXML() never fired, continue_process stayed true, and xml was
    // null going into parse_XML_variables(). That threw its own
    // NullPointerException, which the retry (parse_XML_variables(xml,
    // true, true), inside the catch block) hit again with xml still
    // null - uncaught this time, since it's thrown from inside the
    // catch rather than another try - so it escaped load_project()
    // entirely, skipping System.exit(1) and every bit of code after it,
    // including the "isFileOperationInProgress = false" at this
    // function's own very end.
    //
    // load_project() now treats a null loadXML() result the same as a
    // thrown exception (see loadProject.pde's own comment on this), so
    // a missing file behaves just like the corrupt-file case below:
    // continue_process is set to false up front, the whole restore
    // block is skipped, and load_project() reaches its own normal
    // closing reset. fetchProject() is additionally unaffected because
    // it checks File.isFile() itself first and never reaches
    // load_project() at all for this exact case (see fetchProject()'s
    // own comment) - but any OTHER caller of load_project() with a
    // missing path (the console's own "open" command, in particular)
    // goes through this same fixed path now.
    Path missing = Path.of(app.BaseFolder, "this-file-does-not-exist.xml");
    assertFalse(Files.exists(missing), "sanity check, not the point of this test");
    assertFalse(app.isFileOperationInProgress, "sanity check, not the point of this test");

    assertDoesNotThrow(() -> app.load_project(missing.toString()));

    assertEquals(0, app.allGroups.num, "the model itself is untouched - nothing got as far as restoring it");
    assertEquals(0, app.allFaces.nodes.length);
    assertFalse(app.isFileOperationInProgress, "this path now reaches the normal closing reset, same as the corrupt-file case below");
  }

  @Test
  void loadProject_withACorruptXmlFile_doesNotThrow_andLeavesTheModelUntouched () throws IOException {
    // Unlike the missing-file case just above: genuinely malformed
    // content makes loadXML() itself throw ("Content is not allowed in
    // prolog"), which load_project()'s own try/catch around loadXML()
    // DOES catch, setting continue_process = false - so the entire
    // restore block (parse_XML_variables(), every update_station() call,
    // and the update_frame_layout() NPE every round-trip test in this
    // file hits) is skipped outright, and load_project() reaches its own
    // final "isFileOperationInProgress = false" normally.
    Path corrupt = Files.createTempFile("load-project-corrupt-test", ".xml");
    Files.writeString(corrupt, "this is not XML at all <<<");

    assertDoesNotThrow(() -> app.load_project(corrupt.toString()));

    assertEquals(0, app.allGroups.num);
    assertEquals(0, app.allFaces.nodes.length);
    assertFalse(app.isFileOperationInProgress, "this path DOES reach the normal closing reset, unlike the missing-file case above");
  }

  // ================= saveProject() path handling =========================

  @Test
  void saveProject_convertsBackslashesInTheGivenPath_beforeComputingSaveFolder () throws IOException {
    // saveProject() runs myFile.replace(char(92), '/') before deriving
    // save_folder from it (myFile.substring(0, myFile.lastIndexOf("/")))
    // - a path given with backslashes (as Processing's own native file
    // dialog would hand back on Windows) should still end up with a
    // forward-slash save_folder, not one still containing a literal
    // backslash or - worse - lastIndexOf("/") finding none at all.
    Path dir = Files.createTempDirectory("save-project-backslash-test");
    String backslashPath = dir.toString().replace('/', '\\') + "\\project.xml";

    app.saveProject(backslashPath);

    assertEquals(dir.toString().replace('\\', '/'), app.save_folder);
    assertTrue(Files.exists(dir.resolve("project.xml")), "the file should still have been written, despite the backslash path");
  }

  @Test
  void saveProject_clearsIsFileOperationInProgress_afterWriting () throws IOException {
    Path target = Files.createTempFile("save-project-flag-test", ".xml");
    Files.delete(target);

    app.saveProject(target.toString());

    assertFalse(app.isFileOperationInProgress);
  }

  // ================= buildProjectSnapshot() (in-memory, no disk I/O) =====

  @Test
  void buildProjectSnapshot_returnsXmlNamedWithTheCurrentVersion () {
    // saveProject() itself is just "build the snapshot, then write it" -
    // this confirms the in-memory snapshot buildProjectSnapshot() hands
    // back (also used, unwritten, by anything that only needs an
    // in-memory diff/comparison rather than a real file) carries the
    // same root element name saveXML() would otherwise persist.
    processing.data.XML xml = app.buildProjectSnapshot(true);

    assertEquals("solarchvisionV" + app.version, xml.getName());
  }

  @Test
  void buildProjectSnapshot_nestsGeometryClasses_underAGeometryGroup () {
    // Faces and Polylines (along with Points, Solids, Sections,
    // Model1Ds, Model2Ds, Groups and Layers) no longer land as their
    // own unrelated siblings directly on the document root - see
    // saveProject.pde's own comment on buildProjectSnapshot() for why.
    // They're still found by their usual CLASS_STAMP name, just one
    // level down, under a shared "geometry" element.
    processing.data.XML xml = app.buildProjectSnapshot(true);

    processing.data.XML geometry = xml.getChild("geometry");
    assertNotNull(geometry, "a geometry group should exist on a freshly-built snapshot");
    assertNull(xml.getChild(app.allFaces.CLASS_STAMP), "face should no longer sit directly on the root");
    assertNull(xml.getChild(app.allPolylines.CLASS_STAMP), "polyline should no longer sit directly on the root");
    assertNotNull(geometry.getChild(app.allFaces.CLASS_STAMP));
    assertNotNull(geometry.getChild(app.allPolylines.CLASS_STAMP));
  }

  @Test
  void parseXmlVariables_stillLoadsGeometry_fromAPreGroupingSaveFile () {
    // A file saved before this grouping existed never had a "geometry"
    // element at all - its own "face"/"polyline"/etc. elements sit
    // directly on the root, exactly where buildProjectSnapshot() used
    // to put them. parse_XML_variables() falls back to the bare root
    // whenever a named group is missing, so that old, ungrouped layout
    // still loads correctly instead of silently coming back empty.
    processing.data.XML xml = app.buildProjectSnapshot(true);

    // Simulate a pre-grouping file: hoist "geometry"'s own children
    // back up to the root, then remove the now-empty "geometry"
    // wrapper, so nothing below this point can see a "geometry"
    // element anywhere in the tree.
    processing.data.XML geometry = xml.getChild("geometry");
    processing.data.XML[] geometryChildren = geometry.getChildren();
    for (processing.data.XML child : geometryChildren) {
      xml.addChild(child);
    }
    xml.removeChild(geometry);

    assertNull(xml.getChild("geometry"));
    assertNotNull(xml.getChild(app.allFaces.CLASS_STAMP), "sanity check: the ungrouped layout really is what this test is exercising");

    // Should not throw, and should still find Faces/Polylines/etc. by
    // falling back to the root.
    app.parse_XML_variables(xml, false, true);
  }

  @Test
  void buildProjectSnapshot_nestsClimateSettings_underAClimateGroupInsideVariable () {
    // Same grouping fix as "geometry" above, one level further down:
    // the ~35 previously-flat attributes on "variable" (climate/
    // weather data-source config, develop-layer analysis settings,
    // and display/rendering options) are now split into named
    // sub-elements of "variable" instead of all sitting as its own
    // flat, unrelated siblings. sceneName/activeLanguage/currentFont
    // stay directly on "variable" - true scene-identity, not a
    // setting belonging to any one of those three categories.
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML variable = xml.getChild("variable");

    processing.data.XML climate = variable.getChild("climate");
    assertNotNull(climate, "a climate group should exist on a freshly-built snapshot");
    assertNull(variable.getString("climateBasedSolarForecast"), "climateBasedSolarForecast should no longer sit directly on variable");
    assertNotNull(climate.getString("climateBasedSolarForecast"));

    assertNotNull(variable.getChild("layer"), "a layer group should exist on a freshly-built snapshot");
    assertNotNull(variable.getChild("display"), "a display group should exist on a freshly-built snapshot");
    assertNotNull(variable.getString("sceneName"), "sceneName is scene identity, not a climate/layer/display setting - it stays directly on variable");
  }

  @Test
  void parseXmlVariables_stillLoadsClimateSettings_fromAPreGroupingSaveFile () {
    // Mirrors parseXmlVariables_stillLoadsGeometry_fromAPreGroupingSaveFile
    // above, one level down: a "variable" block saved before this
    // grouping existed has none of "climate"/"layer"/"display" - every
    // setting sat directly on "variable" itself, exactly where
    // parse_XML_variables() falls back to when the more specific child
    // isn't there.
    app.climateBasedSolarForecast = 42;
    processing.data.XML xml = app.buildProjectSnapshot(true);
    processing.data.XML variable = xml.getChild("variable");

    // Simulate a pre-grouping "variable" block: hoist "climate"'s own
    // attributes back up onto "variable" directly, then remove the
    // now-empty "climate" wrapper.
    processing.data.XML climate = variable.getChild("climate");
    String[] climateAttributeNames = climate.listAttributes();
    for (String attributeName : climateAttributeNames) {
      variable.setString(attributeName, climate.getString(attributeName));
    }
    variable.removeChild(climate);

    assertNull(variable.getChild("climate"));
    assertNotNull(variable.getString("climateBasedSolarForecast"), "sanity check: the ungrouped layout really is what this test is exercising");

    app.climateBasedSolarForecast = 0; // clobber the in-memory value so the assertion below can only pass by actually reading it back
    app.parse_XML_variables(xml, false, true);

    assertEquals(42, app.climateBasedSolarForecast);
  }

  // ================= locationLongitude/locationLatitude (geoReferences.pde, new this session) =====

  @Test
  void parseXmlVariables_restoresLocationLongitudeLatitude_fromSavedGeoReferenceHistory () {
    // Before this fix, locationLongitude/locationLatitude were never
    // part of the saved project at all - the only thing that ever
    // synced them from a loaded STATION was update_station(0), and
    // that only ever ran once, at the app's own first-launch startup.
    // Opening a second project mid-session left them exactly where
    // the previous project (or whatever was live before) had left
    // them. allGeoRefs.to_XML()/from_XML() (saveProject.pde/
    // parseXmlVariables.pde) close that gap.
    app.locationLongitude = -79.37f;
    app.locationLatitude = 43.65f;
    app.currentGeoRefId(); // records this position into allGeoRefs

    processing.data.XML xml = app.buildProjectSnapshot(true);

    // Simulate "a different project (or nothing) was live before this
    // Open/Fetch" - without the fix, this is exactly what would have
    // been left behind for the file being opened to silently inherit.
    app.locationLongitude = 11.11f;
    app.locationLatitude = 22.22f;

    app.parse_XML_variables(xml, false, true);

    assertEquals(-79.37f, app.locationLongitude, 0.0001f);
    assertEquals(43.65f, app.locationLatitude, 0.0001f);
  }

  @Test
  void parseXmlVariables_noGeoReferencesChildAtAll_fallsBackToStationsOwnLatLon () {
    // An older save file, written before this history existed, has no
    // "geoReferences" child anywhere - from_XML() leaves the history
    // empty, and parse_XML_variables() should fall back to whatever
    // STATION's own lat/lon (already restored just above it) is, the
    // same value update_station(0) itself would have derived.
    app.STATION.setLongitude(-79.50f);
    app.STATION.setLatitude(43.70f);

    processing.data.XML xml = app.buildProjectSnapshot(true);
    xml.removeChild(xml.getChild("geoReferences"));
    assertNull(xml.getChild("geoReferences"), "sanity check: the pre-history layout really is what this test is exercising");

    app.locationLongitude = 11.11f; // clobber so the assertion can only pass by actually reading STATION
    app.locationLatitude = 22.22f;

    app.parse_XML_variables(xml, false, true);

    assertEquals(-79.50f, app.locationLongitude, 0.0001f);
    assertEquals(43.70f, app.locationLatitude, 0.0001f);
  }

  @Test
  void parseXmlVariables_restoresTheWholeGeoReferenceHistory_notJustTheLatestEntry () {
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f;
    app.currentGeoRefId(); // ref 1
    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f;
    app.currentGeoRefId(); // ref 2

    processing.data.XML xml = app.buildProjectSnapshot(true);

    app.allGeoRefs = app.new GeoReferences(); // clobber - fresh, empty history
    app.locationLongitude = 0;
    app.locationLatitude = 0;

    app.parse_XML_variables(xml, false, true);

    assertEquals(2, app.allGeoRefs.num);
    assertEquals(-79.30f, app.allGeoRefs.getLon(1), 0.0001f);
    assertEquals(43.60f, app.allGeoRefs.getLat(1), 0.0001f);
    assertEquals(-79.40f, app.allGeoRefs.getLon(2), 0.0001f);
    assertEquals(43.70f, app.allGeoRefs.getLat(2), 0.0001f);
    // And the live globals come back at whatever was current at save
    // time - here that's ref 2, the last one set, but (see the test
    // right below) that's not a general rule once reuse exists.
    assertEquals(-79.40f, app.locationLongitude, 0.0001f);
    assertEquals(43.70f, app.locationLatitude, 0.0001f);
  }

  @Test
  void parseXmlVariables_currentPositionSurvivesSaveLoad_evenWhenItsNotTheLastEntryRecorded () {
    // geoReferences.pde's own record() reuses an earlier id's position
    // instead of appending a duplicate when the site moves back to it -
    // so "current" can end up pointing at an array slot earlier than
    // the last one. This confirms that survives a full save/load
    // through the public parse_XML_variables() path, not just
    // GeoReferences' own to_XML/from_XML in isolation.
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f; // ref 1
    app.currentGeoRefId();
    app.locationLongitude = -79.40f;
    app.locationLatitude = 43.70f; // ref 2
    app.currentGeoRefId();
    app.locationLongitude = -79.30f;
    app.locationLatitude = 43.60f; // back to ref 1 - reused, no ref 3
    app.currentGeoRefId();

    processing.data.XML xml = app.buildProjectSnapshot(true);

    app.allGeoRefs = app.new GeoReferences(); // clobber - fresh, empty history
    app.locationLongitude = 0;
    app.locationLatitude = 0;

    app.parse_XML_variables(xml, false, true);

    assertEquals(2, app.allGeoRefs.num); // still only 2 distinct positions ever recorded
    assertEquals(-79.30f, app.locationLongitude, 0.0001f); // current is ref 1, not ref 2 (the last slot)
    assertEquals(43.60f, app.locationLatitude, 0.0001f);
  }
}

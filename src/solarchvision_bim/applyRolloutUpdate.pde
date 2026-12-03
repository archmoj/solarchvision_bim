void applyRolloutUpdate() {
  if (!UI_rollout.include || !UI_rollout.update) return;

  UI_rollout.updated();

  pre_sampleYearStart = sampleYearStart;
  pre_sampleYearEnd = sampleYearEnd;
  pre_sampleMemberStart = sampleMemberStart;
  pre_sampleMemberEnd = sampleMemberEnd;
  pre_sampleStationStart = sampleStationStart;
  pre_sampleStationEnd = sampleStationEnd;
  pre_STUDY_daysMergedCount = STUDY.daysMergedCount;
  pre_STUDY_startHour = STUDY.startHour;
  pre_STUDY_endHour = STUDY.endHour;
  pre_STUDY_endDay = STUDY.endDay;
  pre_STUDY_dayIncrement = STUDY.dayIncrement;
  pre_impactDisplayDay = impactDisplayDay;

  pre_STUDY_Setup = STUDY.plotLayoutIndex;
  pre_currentDataSource = currentDataSource;
  pre_TIME_Year = TIME.year;
  pre_TIME_Month = TIME.month;
  pre_TIME_Day = TIME.day;
  pre_TIME_Date = TIME.date;
  pre_TIME_Hour = TIME.hour;
  pre_climateBasedSolarForecast = climateBasedSolarForecast;
  pre_climateBasedWeatherForecast = climateBasedWeatherForecast;

  pre_climateTypicalYearShouldLoad = climateTypicalYearShouldLoad;
  pre_climateEngineeringShouldLoad = climateEngineeringShouldLoad;
  pre_climateArchiveShouldLoad = climateArchiveShouldLoad;
  pre_ensembleForecastShouldLoad = ensembleForecastShouldLoad;
  pre_ensembleObservationShouldLoad = ensembleObservationShouldLoad;

  pre_locationLatitude = (float) locationLatitude;
  pre_locationLongitude = (float) locationLongitude;

  pre_WORLD_autoView = WORLD.autoView;

  pre_TerrainLoadMesh = Terrain.loadMesh;
  pre_TerrainLoadTextures = Terrain.loadTexture;

  pre_allSolids_ColorScaleIndex = allSolids.colorScaleIndex;
  pre_allSolids_ColorScaleDirection = allSolids.colorScaleDirection;
  pre_allSolids_ColorScaleFactor = allSolids.colorScaleFactor;

  pre_USER_createUniformSuperellipsoidPower = User3D.creatorUniformSuperellipsoidPower;

  pre_allSolidImpacts_horizontalUnitScale = allSolidImpacts.getSizeX();
  pre_allSolidImpacts_verticalUnitScale = allSolidImpacts.getSizeY();

  pre_allSolidImpacts_sU_offset = allSolidImpacts.X;
  pre_allSolidImpacts_sverticalUnitOffset = allSolidImpacts.Y;

  pre_allSolidImpacts_Grade = allSolidImpacts.Grade;
  pre_allSolidImpacts_Power = allSolidImpacts.Power;
  pre_allSolidImpacts_Rotation = allSolidImpacts.rotX;
  pre_allSolidImpacts_Elevation = allSolidImpacts.Z;

  pre_allSolidImpacts_Wspd = allSolidImpacts.WindSpeed;
  pre_allSolidImpacts_Wdir = allSolidImpacts.WindDirection;

  pre_allSolidImpacts_Process_subDivisions = allSolidImpacts.Process_subDivisions;

  pre_allSolidImpacts_displayPoints = allSolidImpacts.displayPoints;
  pre_allSolidImpacts_displayLines = allSolidImpacts.displayLines;

  pre_WindFlow_display = allWindFlows.displayAll;

  pre_Selection_solidDisplayEdges = Select3D.solidDisplayEdges;

  pre_Selection_sectionDisplayEdges = Select3D.sectionDisplayEdges;

  pre_Selection_cameraDisplayFrustum = Select3D.cameraDisplayFrustum;

  pre_Selection_terrainDisplayVertices = Select3D.terrainDisplayVertices;

  pre_Selection_model1DDisplayBounds = Select3D.model1DDisplayBounds;
  pre_Selection_model2DDisplayBounds = Select3D.model2DDisplayBounds;
  pre_allPoints_displayAll = allPoints.displayAll;
  pre_allFaces_displayEdges = allFaces.displayEdges;
  pre_allFaces_showNormalLines = allFaces.showNormalLines;

  pre_Selection_softSelectionFalloffPower = Select3D.softSelectionFalloffPower;
  pre_Selection_softSelectionFalloffRadius = Select3D.softSelectionFalloffRadius;

  pre_Selection_position = Select3D.position;
  pre_Selection_rotation = Select3D.rotation;
  pre_Selection_scale = Select3D.scale;

  pre_Selection_pivotAlignmentX = Select3D.pivotAlignmentX;
  pre_Selection_pivotAlignmentY = Select3D.pivotAlignmentY;
  pre_Selection_pivotAlignmentZ = Select3D.pivotAlignmentZ;

  pre_Selection_pivotDisplayReference = Select3D.pivotDisplayReference;

  pre_Selection_groupDisplayPivot = Select3D.groupDisplayPivot;
  pre_Selection_groupDisplayEdges = Select3D.groupDisplayEdges;
  pre_Selection_groupDisplayBox = Select3D.groupDisplayBox;

  pre_Selection_faceDisplayEdges = Select3D.faceDisplayEdges;
  pre_Selection_faceDisplayVertexSelection = Select3D.faceDisplayVertexSelection;
  pre_Selection_polylineDisplayVertexSelection = Select3D.polylineDisplayVertexSelection;
  pre_Selection_vertexDisplayMarkers = Select3D.vertexDisplayMarkers;
  pre_Selection_polylineDisplayVertices = Select3D.polylineDisplayVertices;

  pre_WIN3D_currentCameraIndex = WIN3D.currentCameraIndex;

  pre_WIN3D_shadingMode = WIN3D.shadingMode;

  pre_Create3D_Tessellation = allFaces.displayTessellation;

  pre_STUDY_impactLayerIndex = STUDY.impactLayerIndex;

  pre_developLayerOption = developLayerOption;

  pre_STUDY_currentLayerId = currentLayerId;

  pre_STUDY_SkyScenario = STUDY.skyScenarioSetting;

  pre_STUDY_impactGraphIndex = STUDY.impactGraphIndex;

  UI_rollout.draw();

  // The panel's very first post-initialization draw() reliably renders
  // blank/gray, even though every input it reads (cX/cY/dX/dY/view_S,
  // parent/child) is byte-identical to a later, correctly-rendering
  // call - confirmed by logging that exact state frame-by-frame: frame
  // 23's own first call and a much later call (triggered by a user
  // click) printed the same cX/cY/dX/dY/view_S, parent=0, child=1 both
  // times, with nothing printed to console (no exception) either time.
  // That rules out every logic-level cause reachable from here - a
  // stale/uninitialized layout field, an exception, this very
  // include/update gate, and any async load/bake gate (isInProgress())
  // reproduces even on a blank scene with nothing loading - and points
  // at a one-time rendering/presentation quirk on this sketch's very
  // first real UI_rollout.draw() call specifically (P2D/JOGL are known
  // to have this class of issue on a freshly created surface). Not
  // something fixable by changing what draw() itself computes, since
  // what it computes is already correct the first time too.
  //
  // What IS confirmed to fix it, every time, is simply calling
  // UI_rollout.draw() a second time - that's all a click on the panel
  // (or anywhere else that happens to call UI_rollout.revise(), e.g.
  // uiToolBar.pde) actually does. So rather than depend on the user
  // clicking the right thing before they can trust what the panel shows,
  // force exactly one extra automatic redraw right after the very first
  // one, using that same mechanism: set update back to true so next
  // frame's applyRolloutUpdate() call runs normally again, with nothing
  // about THIS frame skipped or duplicated.
  if (!UI_rollout_hasDrawnOnceSinceSurfaceCreated) {
    UI_rollout_hasDrawnOnceSinceSurfaceCreated = true;
    UI_rollout.revise();
  }

  if (pre_STUDY_impactGraphIndex != STUDY.impactGraphIndex) {
    STUDY.revise();

    view_changed();
  }

  react.applyCaseBarAndBake.run(pre_sampleYearStart, sampleYearStart);
  react.applyCaseBarAndBake.run(pre_sampleYearEnd, sampleYearEnd);

  react.applyCaseBarAndBake.run(pre_sampleMemberStart, sampleMemberStart);

  react.applyCaseBarAndBake.run(pre_sampleMemberEnd, sampleMemberEnd);

  react.applyCaseBarAndBake.run(pre_sampleStationStart, sampleStationStart);

  react.applyCaseBarAndBake.run(pre_sampleStationEnd, sampleStationEnd);

  react.applyCaseBarAndBake.run(pre_STUDY_daysMergedCount, STUDY.daysMergedCount);

  react.applyCaseBarAndBake.run(pre_STUDY_startHour, STUDY.startHour);

  react.applyCaseBarAndBake.run(pre_STUDY_endHour, STUDY.endHour);

  react.applyCaseBarAndBake.run(pre_STUDY_endDay, STUDY.endDay);

  react.applyCaseBarAndBake.run(pre_STUDY_dayIncrement, STUDY.dayIncrement);

  react.caseBarOnly.run(pre_impactDisplayDay, impactDisplayDay);

  if (pre_TIME_Date != TIME.date) {
    UI_caseBar.revise();

    react.applyTimeDate.run(pre_TIME_Date, TIME.date);
    UI_rollout.draw();
  }

  if ((pre_TIME_Year != TIME.year) ||
      (pre_TIME_Month != TIME.month) ||
      (pre_TIME_Day != TIME.day) ||
      (pre_TIME_Hour != TIME.hour) ||
      (pre_climateBasedSolarForecast != climateBasedSolarForecast) ||
      (pre_climateBasedWeatherForecast != climateBasedWeatherForecast)) {

    UI_caseBar.revise();

    react.applyTimeChange.run(pre_TIME_Year, TIME.year);
    UI_rollout.draw();
  }

  if (pre_climateTypicalYearShouldLoad != climateTypicalYearShouldLoad) update_climateTypicalYear();
  if (pre_climateEngineeringShouldLoad != climateEngineeringShouldLoad) update_climateEngineering();
  if (pre_climateArchiveShouldLoad != climateArchiveShouldLoad) updateClimateArchive();
  if (pre_ensembleObservationShouldLoad != ensembleObservationShouldLoad) update_ensembleObservation(TIME.year, TIME.month, TIME.day, TIME.hour);
  if (pre_ensembleForecastShouldLoad != ensembleForecastShouldLoad) update_ensembleForecast(TIME.year, TIME.month, TIME.day, TIME.hour);

  if (pre_WORLD_autoView != WORLD.autoView) {
    WORLD.VIEW_id = WORLD.FindGoodViewport((float) locationLongitude, (float) locationLatitude);
  }

  if ((pre_locationLatitude != locationLatitude) ||
      (pre_locationLongitude != locationLongitude)) {

    react.applyLocationChange.run(pre_locationLatitude, (float) locationLatitude);
  }

  react.applyLandLoadMesh.run(pre_TerrainLoadMesh ? 1 : 0, Terrain.loadMesh ? 1 : 0);

  react.applyLandLoadTextures.run(pre_TerrainLoadTextures ? 1 : 0, Terrain.loadTexture ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_cameraDisplayFrustum ? 1 : 0, Select3D.cameraDisplayFrustum ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_sectionDisplayEdges ? 1 : 0, Select3D.sectionDisplayEdges ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_solidDisplayEdges ? 1 : 0, Select3D.solidDisplayEdges ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_terrainDisplayVertices ? 1 : 0, Select3D.terrainDisplayVertices ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_model1DDisplayBounds ? 1 : 0, Select3D.model1DDisplayBounds ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_model2DDisplayBounds ? 1 : 0, Select3D.model2DDisplayBounds ? 1 : 0);

  react.softSelectionChanged.run(pre_Selection_softSelectionFalloffPower, Select3D.softSelectionFalloffPower);

  react.softSelectionChanged.run(pre_Selection_softSelectionFalloffRadius, Select3D.softSelectionFalloffRadius);

  react.selectionChangedOnly.run(pre_Selection_pivotAlignmentX, Select3D.pivotAlignmentX);

  react.selectionChangedOnly.run(pre_Selection_pivotAlignmentY, Select3D.pivotAlignmentY);

  react.selectionChangedOnly.run(pre_Selection_pivotAlignmentZ, Select3D.pivotAlignmentZ);

  react.applyPosValue.run(pre_Selection_position, Select3D.position);
  react.applyRotValue.run(pre_Selection_rotation, Select3D.rotation);
  react.applyScaleValue.run(pre_Selection_scale, Select3D.scale);

  react.viewChangedOnly.run(pre_Selection_pivotDisplayReference ? 1 : 0, Select3D.pivotDisplayReference ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_groupDisplayPivot ? 1 : 0, Select3D.groupDisplayPivot ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_groupDisplayEdges ? 1 : 0, Select3D.groupDisplayEdges ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_groupDisplayBox ? 1 : 0, Select3D.groupDisplayBox ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_faceDisplayEdges ? 1 : 0, Select3D.faceDisplayEdges ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_faceDisplayVertexSelection ? 1 : 0, Select3D.faceDisplayVertexSelection ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_polylineDisplayVertexSelection ? 1 : 0, Select3D.polylineDisplayVertexSelection ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_vertexDisplayMarkers ? 1 : 0, Select3D.vertexDisplayMarkers ? 1 : 0);

  react.viewChangedOnly.run(pre_Selection_polylineDisplayVertices ? 1 : 0, Select3D.polylineDisplayVertices ? 1 : 0);

  react.applyCurrentCamera.run(pre_WIN3D_currentCameraIndex, WIN3D.currentCameraIndex);

  if (pre_WIN3D_shadingMode != WIN3D.shadingMode) {
    view_changed();
  }

  react.viewChangedOnly.run(pre_Create3D_Tessellation, allFaces.displayTessellation);

  react.applyCreatePowAll.run(pre_USER_createUniformSuperellipsoidPower, User3D.creatorUniformSuperellipsoidPower);

  react.recalcImpact.run(pre_allSolids_ColorScaleIndex, allSolids.colorScaleIndex);
  react.recalcImpact.run(pre_allSolids_ColorScaleDirection, allSolids.colorScaleDirection);
  react.recalcImpact.run(pre_allSolids_ColorScaleFactor, allSolids.colorScaleFactor);

  react.recalcImpact.run(pre_allSolidImpacts_Grade, allSolidImpacts.Grade);
  react.recalcImpact.run(pre_allSolidImpacts_Power, allSolidImpacts.Power);
  react.recalcImpact.run(pre_allSolidImpacts_Rotation, allSolidImpacts.rotX);
  react.recalcImpact.run(pre_allSolidImpacts_Elevation, allSolidImpacts.Z);

  react.recalcImpact.run(pre_allSolidImpacts_horizontalUnitScale, allSolidImpacts.getSizeX());
  react.recalcImpact.run(pre_allSolidImpacts_verticalUnitScale, allSolidImpacts.getSizeY());
  react.recalcImpact.run(pre_allSolidImpacts_sU_offset, allSolidImpacts.X);
  react.recalcImpact.run(pre_allSolidImpacts_sverticalUnitOffset, allSolidImpacts.Y);

  react.recalcImpact.run(pre_allSolidImpacts_Wspd, allSolidImpacts.WindSpeed);
  react.recalcImpact.run(pre_allSolidImpacts_Wdir, allSolidImpacts.WindDirection);

  react.recalcImpact.run(pre_allSolidImpacts_Process_subDivisions, allSolidImpacts.Process_subDivisions);

  react.viewChangedOnly.run(pre_allSolidImpacts_displayPoints ? 1 : 0, allSolidImpacts.displayPoints ? 1 : 0);

  react.viewChangedOnly.run(pre_allSolidImpacts_displayLines ? 1 : 0, allSolidImpacts.displayLines ? 1 : 0);

  react.viewChangedOnly.run(pre_allPoints_displayAll ? 1 : 0, allPoints.displayAll ? 1 : 0);

  react.viewChangedOnly.run(pre_allFaces_displayEdges ? 1 : 0, allFaces.displayEdges ? 1 : 0);

  react.viewChangedOnly.run(pre_allFaces_showNormalLines ? 1 : 0, allFaces.showNormalLines ? 1 : 0);

  react.viewChangedOnly.run(pre_WindFlow_display ? 1 : 0, allWindFlows.displayAll ? 1 : 0);

  react.impactsUpdateFlag.run(pre_STUDY_Setup, STUDY.plotLayoutIndex);

  react.impactsUpdateFlag.run(pre_currentDataSource, currentDataSource);
}

float pre_TIME_Date;
int pre_TIME_Hour;
int pre_TIME_Day;
int pre_TIME_Month;
int pre_TIME_Year;

int pre_sampleYearStart;
int pre_sampleYearEnd;
int pre_sampleMemberStart;
int pre_sampleMemberEnd;
int pre_sampleStationStart;
int pre_sampleStationEnd;

int pre_STUDY_daysMergedCount;
int pre_STUDY_startHour;
int pre_STUDY_endHour;
int pre_STUDY_endDay;
float pre_STUDY_dayIncrement;

int pre_STUDY_Setup;

int pre_impactDisplayDay;
int pre_currentDataSource;

int pre_climateBasedSolarForecast;
int pre_climateBasedWeatherForecast;

boolean pre_climateTypicalYearShouldLoad;
boolean pre_climateEngineeringShouldLoad;
boolean pre_climateArchiveShouldLoad;
boolean pre_ensembleForecastShouldLoad;
boolean pre_ensembleObservationShouldLoad;

boolean pre_TerrainLoadMesh;
boolean pre_TerrainLoadTextures;

float pre_locationLatitude;
float pre_locationLongitude;

boolean pre_WORLD_autoView;

boolean pre_Selection_model1DDisplayBounds;
boolean pre_Selection_model2DDisplayBounds;

boolean pre_Selection_solidDisplayEdges;
boolean pre_Selection_sectionDisplayEdges;
boolean pre_Selection_cameraDisplayFrustum;

boolean pre_Selection_terrainDisplayVertices;

float pre_Selection_softSelectionFalloffPower;
float pre_Selection_softSelectionFalloffRadius;

float pre_Selection_position;
float pre_Selection_rotation;
float pre_Selection_scale;

int pre_Selection_pivotAlignmentX;
int pre_Selection_pivotAlignmentY;
int pre_Selection_pivotAlignmentZ;

boolean pre_Selection_pivotDisplayReference;

boolean pre_Selection_groupDisplayPivot;
boolean pre_Selection_groupDisplayEdges;
boolean pre_Selection_groupDisplayBox;

boolean pre_Selection_faceDisplayEdges;
boolean pre_Selection_faceDisplayVertexSelection;
boolean pre_Selection_polylineDisplayVertexSelection;
boolean pre_Selection_vertexDisplayMarkers;
boolean pre_Selection_polylineDisplayVertices;

int pre_WIN3D_currentCameraIndex;

int pre_WIN3D_shadingMode;

int pre_Create3D_Tessellation;

boolean pre_allPoints_displayAll;
boolean pre_allFaces_displayEdges;
boolean pre_allFaces_showNormalLines;

int pre_developLayerOption;

int pre_STUDY_impactLayerIndex;
int pre_STUDY_currentLayerId;

int pre_STUDY_SkyScenario;
int pre_STUDY_impactGraphIndex;

int pre_allSolids_ColorScaleIndex;
int pre_allSolids_ColorScaleDirection;
float pre_allSolids_ColorScaleFactor;

float pre_allSolidImpacts_Grade;
float pre_allSolidImpacts_Power;
float pre_allSolidImpacts_Rotation = 0;
float pre_allSolidImpacts_Elevation = 0;
float pre_allSolidImpacts_horizontalUnitScale = 0;
float pre_allSolidImpacts_verticalUnitScale = 0;
float pre_allSolidImpacts_sU_offset = 0;
float pre_allSolidImpacts_sverticalUnitOffset = 0;

float pre_allSolidImpacts_Wspd;
float pre_allSolidImpacts_Wdir;

boolean pre_allSolidImpacts_displayPoints;
boolean pre_allSolidImpacts_displayLines;

int pre_allSolidImpacts_Process_subDivisions;

boolean pre_WindFlow_display;

float pre_USER_createUniformSuperellipsoidPower;

PImage pre_screen;

// See applyRolloutUpdate()'s own use of this, right after its main
// UI_rollout.draw() call, for why it exists - forces exactly one
// automatic extra redraw right after the panel's very first draw() call
// against a given WIN3D/WORLD/STUDY PGraphics surface, which otherwise
// reliably renders blank/gray for a reason that isn't a logic bug
// reachable from this sketch's own code (see that comment for what was
// actually ruled out). Not just a once-per-session flag: the same
// freshly-created-surface quirk resurfaces every time
// update_frame_layout() calls createGraphics(...) again (e.g. "Enlarge
// 3D/Time/Map Viewport", "Display All Viewports"), so update_frame_layout()
// sets this back to false to re-arm the extra redraw for the new
// surface, rather than only firing it once ever at startup.
boolean UI_rollout_hasDrawnOnceSinceSurfaceCreated = false;

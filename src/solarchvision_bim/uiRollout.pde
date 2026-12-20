int calcRolloutWidth () {
  return int(27 * MessageSize);
}

// Getter/setter pairs for UI_rollout's own modifySelectedIntField()/
// modifySelectedFloatField() (used by drawPropertiesModifySelectedTab(),
// below) - same FloatGetter/FloatSetter reasoning as actions.pde's own
// pair (an existing field plugged into generic, reusable machinery),
// just indexed by entity rather than bound to one fixed field, and an
// int flavor added alongside since most of the fields below are
// integers, not floats. Declared at file scope (same as actions.pde's
// own interfaces) rather than nested inside the UI_rollout class itself:
// UI_rollout is a non-static inner class of the sketch's own main class,
// and a member interface (implicitly static) can't be declared inside a
// non-static inner class.
interface IntFieldGetter { int get (int index); }
interface IntFieldSetter { void set (int index, int value); }
interface FloatFieldGetter { float get (int index); }
interface FloatFieldSetter { void set (int index, float value); }

// Same file-scope reasoning as the 4 interfaces just above, for
// scheduleModifyActivityDateField() (further down this file) - singular
// (no entity index), since that helper only ever edits ONE Activity's
// own day-count field at a time (this.currentActivityIndex), not a
// multi-entity Scene3D selection.
interface ActivityDateSetter { void set (int days); }

class UI_rollout {

  final static String CLASS_STAMP = "uiRollout";

  int cX = 2 * pixel_W;
  int cY = pixel_A + pixel_B + 0;
  int dX = calcRolloutWidth();
  int dY = 2 * pixel_H;
  float view_R = float(dY) / float(dX);
  float view_S = MessageSize / 12;

  boolean update = true;
  boolean include = true;

  // Spinner text-edit state: which spinner (identified by its caption) is
  // currently accepting keyboard input, and the value being typed so far.
  boolean editActive = false;
  String editCaption = "";
  String editText = "";
  int editCursor = 0;
  boolean editCommit = false;
  boolean editStateChanged = false;

  // Which keys keyPressed()'s own '-'/default cases (below) accept while
  // editActive: false for the numeric Spinner()/_Spinner() family
  // (digits and a single '.', '-' only as the first character), true for
  // the text-row _SpinnerText() family (PARENT_EXTRA_PARAMS, below) -
  // any printable character, since a text row's commit takes editText
  // verbatim rather than Float.parseFloat()'ing it. Set by
  // beginSpinnerEdit()/beginSpinnerTextEdit() respectively - every
  // edit-entry point in this file goes through one of those two, so
  // there's nowhere else this needs setting.
  boolean editIsText = false;

  // Set by _Spinner() when the mouse rests on, or the user is actively
  // editing (click or Tab/Shift+Tab), a spinner whose caption has a help
  // description in valueModifierHelp (valueModifierHelp.pde) - see
  // _Spinner's own "Help text on hover/edit" comment. Consumed once, at
  // the very end of draw() (showOrClearSpinnerHelpHint(), called from
  // this same method's own tail), which either shows it in the console
  // bar's hint line or - if nothing matched this pass - blanks it, but
  // only if WE were the one showing it (see rolloutHintCurrentlyShown,
  // just below - same ownership rule uiMenuBar.pde's own
  // hintCurrentlyShown/clearMenuItemHintIfShown() already uses, so this
  // never clobbers an unrelated hint or a real command's own directive
  // line). Reset to null at the very top of draw() (see its own comment
  // there), so a hint never lingers once nothing matches any spinner.
  String pendingSpinnerHintText = null;

  // True only while OUR hint - not some unrelated real command's own
  // directive line, or a menu-item hint - is the one currently shown in
  // the console bar's hint line. Mirrors uiMenuBar.pde's own
  // hintCurrentlyShown exactly, and for the same reason: so clearing a
  // hint once the mouse/edit focus moves off every spinner only ever
  // clears a hint we put up ourselves.
  boolean rolloutHintCurrentlyShown = false;

  // Captions of every spinner drawn on the current page, in on-screen
  // order, rebuilt each drawView() pass. Used by Tab / Shift+Tab to know
  // which spinner comes next/previous.
  ArrayList<String> spinnerOrderThisPass = new ArrayList<String>();

  // Set by Tab / Shift+Tab to request that a specific spinner (identified
  // by caption) become the new edit target. The actual switch happens once
  // that spinner's own _Spinner() call is reached, since only there is its
  // live value known (needed to seed the typed text).
  String editPendingCaption = null;

  // --- Side scroll for the current tab's own content ----------------------
  // Some tabs (a long Scene Explorer tree, Bulk Edit with many keys, ...)
  // draw taller than the space between the parent/child tab-selector grid
  // and the two pinned "SOLARCHVISION ..." buttons at the panel's bottom
  // (draw(), further below, clips and offsets that content by
  // rolloutScrollY so it can be scrolled rather than running under those
  // buttons - see draw()'s own comment at the point it does so). These
  // fields are all set/read there and by the scrollbar's own methods
  // further below (drawRolloutScrollbar() and friends).
  float rolloutScrollY = 0;          // current scroll offset into this tab's content, 0 = top
  float rolloutContentHeight = 0;    // this tab's own unscrolled content height, measured fresh each draw()
  float rolloutContentTopY = 0;      // absolute screen Y where the scrollable area begins, set each draw()
  float rolloutContentBottomY = 0;   // absolute screen Y where the scrollable area ends, set each draw()

  // Which parent/child this.rolloutScrollY was last measured against - a
  // leftover scroll offset from a much taller tab would otherwise
  // misalign (or entirely hide) a much shorter one, so switching tabs
  // resets it back to the top (see draw()'s own check against these).
  int _rolloutScrollParent = -1;
  int _rolloutScrollChild = -1;

  boolean rolloutScrollThumbDragging = false;
  float rolloutScrollDrag_startMouseY = 0;
  float rolloutScrollDrag_startScrollY = 0;

  // --- Properties > Defaults: tracked Pick operations ----------------------
  // A "Pick *" menu item (UI_menuBar.runSelectedItem()'s own separate
  // interception) has nothing of its own to stage before running - it arms
  // immediately, same as always, and the actual read happens on
  // whatever the user clicks next in the viewport
  // (mouseClicked.pde's pickOrAssignFaceProperty()/
  // pickOrAssignModel1DProperty()). trackedPickActionKey is that same
  // lowercase key, remembered purely so this tab knows which field(s)
  // to show once a pick actually lands; trackedPickHasHappened stays
  // false from the moment the tool arms until notePickCompleted()
  // reports a matching pick, which is exactly the point - this tab
  // must never show a picked value before a pick has actually
  // happened, only after.
  String trackedPickActionKey = null;
  boolean trackedPickHasHappened = false;

  // --- Properties > Defaults: last-selected Create/Modify operation --------
  // null until the first Create/Modify menu item with its own curated
  // field set (hasOwnDefaultsFields(), below) is selected; from then on,
  // the lowercase allActions key of whichever one ran most recently -
  // see drawPropertiesDefaultsTab()'s own comment for the whole design.
  String lastSelectedOperationActionKey = null;

  void buildAllRollouts () {

    PARENT_LOCATION = pushParent("Location & Data");
    CHILD_LOCATION_POINT = pushChild("Station");
    CHILD_LOCATION_STATIONS = pushChild("Data Points");

    PARENT_ILLUSTRATION = pushParent("Visualization Options");
    CHILD_ILLUSTRATION_2D_LAYERS = pushChild("2D Layout");
    CHILD_ILLUSTRATION_VISIBILITY = pushChild("Visibility");
    CHILD_ILLUSTRATION_SELECTION = pushChild("Selection");
    CHILD_ILLUSTRATION_2D_COLORS = pushChild("2D Palette");
    CHILD_ILLUSTRATION_3D_SPATIAL = pushChild("Spatial Palette");
    CHILD_ILLUSTRATION_3D_SOLAR = pushChild("Solar Palette");


    PARENT_PERIOD_SCENARIOS = pushParent("Time & Scenarios");
    CHILD_PERIOD_TIME = pushChild("Time");
    CHILD_PERIOD_RANGES = pushChild("Ranges");
    CHILD_PERIOD_FILTERS = pushChild("Filters");

    PARENT_POSTPROCESS = pushParent("Assessment Options");
    CHILD_POSTPROCESS_INTERPOLATION = pushChild("Interpolation");
    CHILD_POSTPROCESS_DEVELOPED = pushChild("Derived Data");
    CHILD_POSTPROCESS_SIMULATION = pushChild("Simulation");


    PARENT_GEOMETRY = pushParent("Geometry & Space");
    CHILD_GEOMETRY_FORM = pushChild("Form");
    CHILD_GEOMETRY_FIGURE = pushChild("Figure");
    CHILD_GEOMETRY_ENTOURAGE = pushChild("Entourage");

    CHILD_GEOMETRY_REFORM = pushChild("Reform");
    CHILD_GEOMETRY_DEFORM = pushChild("Deform");
    CHILD_GEOMETRY_TRANSFORM = pushChild("Transform");

    CHILD_GEOMETRY_LAND = pushChild("Land");
    CHILD_GEOMETRY_SKY = pushChild("Sky");
    CHILD_GEOMETRY_SOLARSYSTEM = pushChild("Solar System");

    CHILD_GEOMETRY_VIEWPORT = pushChild("View");
    CHILD_GEOMETRY_SOLIDS = pushChild("Solids");
    CHILD_GEOMETRY_WINDROSE = pushChild("Windrose");

    PARENT_EXPORT = pushParent("Export Options");
    CHILD_EXPORT_MODEL = pushChild("Model");
    CHILD_EXPORT_DATA = pushChild("Data");
    CHILD_EXPORT_CONTENT = pushChild("Content");

    PARENT_PROPERTIES = pushParent("Properties");
    CHILD_PROPERTIES_MODIFY_SELECTED = pushChild("Modify Selected");
    CHILD_PROPERTIES_DEFAULTS = pushChild("Defaults");

    PARENT_EXTRA_PARAMS = pushParent("Extra Params");
    CHILD_EXTRA_PARAMS_SELECTED_ENTITY = pushChild("Selected Entity");
    CHILD_EXTRA_PARAMS_BULK_EDIT = pushChild("Bulk Edit");
    CHILD_EXTRA_PARAMS_ASSIGN_MISSING = pushChild("Assign Missing");

    PARENT_SCENE_EXPLORER = pushParent("Scene Explorer");
    CHILD_SCENE_EXPLORER_SELECT = pushChild("Select");
    CHILD_SCENE_EXPLORER_ISOLATE = pushChild("Isolate");
    CHILD_SCENE_EXPLORER_LOOK_AT = pushChild("Look At");

    // Phase A (read-only tree) of the Activities-picker plan - see
    // scheduleExplorer.pde's own header comment. "Selected Activity"
    // detail editing (Phase B) and WBS/Activity create, tombstone and
    // the separate, explicit Purge action (Phase C) are later children
    // of this same PARENT_SCHEDULE tab, added on top of this one
    // unchanged, not a replacement for it.
    PARENT_SCHEDULE = pushParent("Schedule");
    CHILD_SCHEDULE_ACTIVITIES = pushChild("Activities");
    // Phase B - editable fields for whichever Activity the Activities
    // tab's own tree last selected (currentActivityIndex), and the
    // object<->Activity linking panel (scheduleLinking.pde) for it.
    // Relationship (Links) creation between two Activities is
    // deliberately NOT here yet - held off per discussion, a later
    // increment on top of this same tab, not a blocker for it.
    CHILD_SCHEDULE_SELECTED_ACTIVITY = pushChild("Selected Activity");
    CHILD_SCHEDULE_LINK_SELECTION = pushChild("Link Selection");
    // "Calendars -> Critical Path -> Resource Overallocation" step 1
    // (design discussion before this was built) - create/rename/toggle
    // working days/add exception days for every Calendar, and pick the
    // project's own default, from one project-wide tab, same reason
    // "New Root WBS"/"Purge Deleted Activities" live on the
    // project-wide Activities tab rather than the per-Activity detail
    // tab.
    CHILD_SCHEDULE_CALENDARS = pushChild("Calendars");
    // "Calendars -> Critical Path -> Resource Overallocation" step 2
    // (design discussion before this was built) - one explicit "Compute
    // Critical Path" trigger and, once run, its own read-only results
    // list, from a project-wide tab, same reason Calendars (just above)
    // lives on its own project-wide tab rather than the per-Activity
    // detail one.
    CHILD_SCHEDULE_CRITICAL_PATH = pushChild("Critical Path");
    // Alongside Critical Path just above, same project-wide-tab
    // reasoning: one explicit "Select Likely Spatio-Temporal Clashes"
    // trigger and,
    // once run, its own read-only results list - the third of the
    // "split activity / parallelize activity / clash detection"
    // follow-up ideas from the original design discussion, scoped to
    // Polylines only (attemptClashDetection.pde's own header comment
    // has the full design).
    CHILD_SCHEDULE_CLASH_DETECTION = pushChild("Clash Detection");
    // "Calendars -> Critical Path -> Resource Overallocation" step 3 -
    // the Resources master list (create/rename/set max availability)
    // and the one-shot "Check Resource Overallocation" trigger/results,
    // from one project-wide tab, same reason Calendars/Critical Path
    // just above each have their own project-wide tab rather than
    // living on the per-Activity detail one. Assigning a Resource TO a
    // specific Activity (resources.pde's own ResourceAssignments) lives
    // on the Selected Activity tab instead, alongside that Activity's
    // own Links list - the same "acts on the selected Activity" split
    // that tab's own Links section already follows.
    CHILD_SCHEDULE_RESOURCES = pushChild("Resources");
    // A project-wide, read-only timeline over every non-deleted
    // Activity at once - one shared date axis, a bar per Activity
    // (grouped by WBS the same way the Activities tab's own tree is,
    // but always fully expanded - see scheduleGantt.pde's own
    // buildGanttRows() comment for why there's no collapse state here),
    // baseline bars behind the live one, Critical Path coloring and
    // Link dependency arrows when those results are available, and
    // Resource Overallocation day-ticks on the axis itself when that
    // result is available. Lives on its own project-wide tab, same
    // reason Calendars/Critical Path/Resources each have their own
    // rather than being folded into the Activities tree or the Selected
    // Activity detail tab.
    CHILD_SCHEDULE_GANTT = pushChild("Gantt");
  }

  int PARENT_PERIOD_SCENARIOS;
  int CHILD_PERIOD_TIME;
  int CHILD_PERIOD_RANGES;
  int CHILD_PERIOD_FILTERS;

  int PARENT_LOCATION;
  int CHILD_LOCATION_POINT;
  int CHILD_LOCATION_STATIONS;

  int PARENT_GEOMETRY;
  int CHILD_GEOMETRY_FORM;
  int CHILD_GEOMETRY_FIGURE;
  int CHILD_GEOMETRY_REFORM;
  int CHILD_GEOMETRY_DEFORM;
  int CHILD_GEOMETRY_TRANSFORM;
  int CHILD_GEOMETRY_SOLIDS;
  int CHILD_GEOMETRY_ENTOURAGE;
  int CHILD_GEOMETRY_VIEWPORT;
  int CHILD_GEOMETRY_WINDROSE;
  int CHILD_GEOMETRY_SKY;
  int CHILD_GEOMETRY_LAND;
  int CHILD_GEOMETRY_SOLARSYSTEM;

  int PARENT_ILLUSTRATION;
  int CHILD_ILLUSTRATION_2D_LAYERS;
  int CHILD_ILLUSTRATION_2D_COLORS;
  int CHILD_ILLUSTRATION_3D_SOLAR;
  int CHILD_ILLUSTRATION_3D_SPATIAL;
  int CHILD_ILLUSTRATION_SELECTION;
  int CHILD_ILLUSTRATION_VISIBILITY;

  int PARENT_POSTPROCESS;
  int CHILD_POSTPROCESS_INTERPOLATION;
  int CHILD_POSTPROCESS_DEVELOPED;
  int CHILD_POSTPROCESS_SIMULATION;

  int PARENT_EXPORT;
  int CHILD_EXPORT_MODEL;
  int CHILD_EXPORT_DATA;
  int CHILD_EXPORT_CONTENT;

  int PARENT_PROPERTIES;
  int CHILD_PROPERTIES_MODIFY_SELECTED;
  int CHILD_PROPERTIES_DEFAULTS;

  int PARENT_EXTRA_PARAMS;
  int CHILD_EXTRA_PARAMS_SELECTED_ENTITY;
  int CHILD_EXTRA_PARAMS_BULK_EDIT;
  int CHILD_EXTRA_PARAMS_ASSIGN_MISSING;

  int PARENT_SCENE_EXPLORER;
  int CHILD_SCENE_EXPLORER_SELECT;
  int CHILD_SCENE_EXPLORER_ISOLATE;
  int CHILD_SCENE_EXPLORER_LOOK_AT;

  int PARENT_SCHEDULE;
  int CHILD_SCHEDULE_ACTIVITIES;
  int CHILD_SCHEDULE_SELECTED_ACTIVITY;
  int CHILD_SCHEDULE_LINK_SELECTION;
  int CHILD_SCHEDULE_CALENDARS;
  int CHILD_SCHEDULE_CRITICAL_PATH;
  int CHILD_SCHEDULE_CLASH_DETECTION;
  int CHILD_SCHEDULE_RESOURCES;
  int CHILD_SCHEDULE_GANTT;

  ArrayList<ArrayList<String>> allRollouts = new ArrayList<ArrayList<String>>();
  int _lastParentIndex = -1; // which category pushChild() appends into
  int parent;
  int child;
  int[] selectedChildForParent;
  final static int FIRST_CHILD = 1;

  public UI_rollout () {
    buildAllRollouts();
    parent = PARENT_LOCATION; // default parent
    child = CHILD_LOCATION_POINT; // default child

    selectedChildForParent = new int[allRollouts.size()];
    for (int i = 0; i < selectedChildForParent.length; i++) {
      selectedChildForParent[i] = FIRST_CHILD;
    }
  }

  int pushParent (String label) {
    ArrayList<String> category = new ArrayList<String>();
    category.add(label); // index 0 holds the category's own display label
    allRollouts.add(category);

    _lastParentIndex = allRollouts.size() - 1;
    return _lastParentIndex;
  }

  int pushChild (String label) {
    ArrayList<String> category = allRollouts.get(_lastParentIndex);
    category.add(label);

    return category.size() - 1;
  }

  // Registers command-line equivalents of this rollout's spinners into
  // allActions, so they can be driven from runScript.pde (e.g. "start_day
  // 15") the same way menu items are. This lives outside of draw()'s
  // this.child == ... condition blocks: it is called once, from
  // build_allActions() in actions.pde, after allActions has been created -
  // not once per frame/spinner-draw.
  //
  // Each registration mirrors one this.Spinner(...) call: same min/max/step
  // and the same update1/update2/update3 flags (which of STUDY, WIN3D,
  // WORLD get revised when the value actually changes).
  void registerSpinnerActions () {

    // One vm.<name>(0) call per valueModifier.pde method - see that file
    // for each one's caption, bounds, update flags and (where relevant)
    // OnChange follow-up.

    vm.endDay(0);
    vm.dayIncrement(0);
    vm.daysMergedCount(0);
    vm.date(0);
    vm.beginDay(0);
    vm.day(0);
    vm.month(0);
    vm.year(0);
    vm.hour(0);
    vm.startHour(0);
    vm.endHour(0);
    vm.sampleYearStart(0);
    vm.sampleYearEnd(0);
    vm.sampleMemberStart(0);
    vm.sampleMemberEnd(0);
    vm.sampleStationStart(0);
    vm.sampleStationEnd(0);
    vm.ensembleObservationMaxDays(0);
    vm.skyScenarioSetting(0);
    vm.temporalFilterSetting(0);
    vm.locationLatitude(0);
    vm.locationLongitude(0);
    vm.climateTypicalYearDisplayAll(0);
    vm.climateTypicalYearDisplayNear(0);
    vm.climateEngineeringDisplayAll(0);
    vm.climateEngineeringDisplayNear(0);
    vm.climateArchiveDisplayAll(0);
    vm.climateArchiveDisplayNear(0);
    vm.ensembleObservationDisplayAll(0);
    vm.ensembleObservationDisplayNear(0);
    vm.naefsForecastDisplayAll(0);
    vm.naefsForecastDisplayNear(0);
    vm.addToLastGroup(0);
    vm.creatorMaterial(0);
    vm.creatorTessellation(0);
    vm.creatorLayer(0);
    vm.creatorVisibility(0);
    vm.creatorWeight(0);
    vm.creatorClosed(0);
    vm.creatorOrientation(0);
    vm.creatorLength(0);
    vm.creatorWidth(0);
    vm.creatorHeight(0);
    vm.creatorVolume(0);
    vm.creatorSnapModeIndex(0);
    vm.creatorSphereDegree(0);
    vm.creatorCylinderDegree(0);
    vm.creatorConeDegree(0);
    vm.creatorPolygonDegree(0);
    vm.creatorParametricTypeIndex(0);
    vm.creatorTorusOuterRadius(0);
    vm.creatorTorusInnerRadius(0);
    vm.creatorParametricStepsU(0);
    vm.creatorParametricStepsV(0);
    vm.creatorPersonTypeIndex(0);
    vm.creatorPlantTypeIndex(0);
    vm.modifierOpeningDepth(0);
    vm.modifierOpeningArea(0);
    vm.modifierOpeningDeviation(0);
    vm.modifierTessellateRows(0);
    vm.modifierTessellateColumns(0);
    vm.tileEdgeSize(0);
    vm.tileRotation(0);
    vm.tileStarSpikeAngle(0);
    vm.modifierOffsetAmount(0);
    vm.modifierInsetDepth(0);
    vm.modifierRelaxAmount(0);
    vm.modifierSkewXY(0);
    vm.modifierSkewXZ(0);
    vm.modifierSkewYZ(0);
    vm.modifierTwistX(0);
    vm.modifierTwistY(0);
    vm.modifierTwistZ(0);
    vm.modifierBendXY(0);
    vm.modifierBendXZ(0);
    vm.modifierBendYZ(0);
    vm.modifierPassiveSolarTouchStep(0);
    vm.modifierPassiveSolarTouchAngle(0);
    vm.modifierPassiveSolarInsetDepth(0);
    vm.modifierPassiveSolarInsetStep(0);
    vm.modifierWeldThreshold(0);
    vm.modifierCorrugateBumpAmount(0);
    vm.softSelectionFalloffPower(0);
    vm.softSelectionFalloffRadius(0);
    vm.positionVectorIndex(0);
    vm.rotationVectorIndex(0);
    vm.scaleVectorIndex(0);
    vm.positionSelection(0);
    vm.rotationSelection(0);
    vm.scaleSelection(0);
    vm.pivotAlignmentX(0);
    vm.pivotAlignmentY(0);
    vm.pivotAlignmentZ(0);
    vm.creatorUniformSuperellipsoidPower(0);
    vm.creatorSuperellipsoidPowerX(0);
    vm.creatorSuperellipsoidPowerY(0);
    vm.creatorSuperellipsoidPowerZ(0);
    vm.creatorBoxPowerX(0);
    vm.creatorBoxPowerY(0);
    vm.creatorBoxPowerZ(0);
    vm.creatorOctahedronPowerX(0);
    vm.creatorOctahedronPowerY(0);
    vm.creatorOctahedronPowerZ(0);
    vm.creatorSpherePowerX(0);
    vm.creatorSpherePowerY(0);
    vm.creatorSpherePowerZ(0);
    vm.creatorCylinderPowerX(0);
    vm.creatorCylinderPowerY(0);
    vm.creatorCylinderPowerZ(0);
    vm.creatorCushionPowerX(0);
    vm.creatorCushionPowerY(0);
    vm.creatorCushionPowerZ(0);
    vm.creatorModel1DTypeIndex(0);
    vm.creatorModel1DDegreeMax(0);
    vm.creatorModel1DSeed(0);
    vm.creatorModel1DTrunkSize(0);
    vm.creatorModel1DLeafSize(0);
    vm.creatorModel1DBranchTilt(0);
    vm.creatorModel1DBranchTwist(0);
    vm.creatorModel1DBranchRatio(0);
    vm.creatorModel1DTreeBase(0);
    vm.TerrainLoadTextures(0);
    vm.TerrainLoadMesh(0);
    vm.TerrainSkipStart(0);
    vm.TerrainSkipEnd(0);
    vm.TerrainDisplaySurface(0);
    vm.TerrainDisplayTexture(0);
    vm.TerrainDisplayPoints(0);
    vm.TerrainDisplayDepth(0);
    vm.Model2DsDisplayAll(0);
    vm.Model1DsDisplayAll(0);
    vm.Model1DsDisplayLeaves(0);
    vm.PolylinesDisplayAll(0);
    vm.FacesDisplayAll(0);
    vm.SolidsDisplayAll(0);
    vm.SectionsDisplayAll(0);
    vm.WindRoseDisplayImage(0);
    vm.WindRosePlaneSize(0);
    vm.Sky3DDisplaySurface(0);
    vm.Sky3DDisplayStarsTexture(0);
    vm.Sun3DDisplayPath(0);
    vm.Sun3DDisplayPattern(0);
    vm.currentCameraIndex(0);
    vm.selectActivityIndex(0);
    vm.selectWbsNodeIndex(0);
    vm.cameraClipNear(0);
    vm.cameraClipFar(0);
    vm.Create3DDisplayVertices(0);
    vm.Create3DDisplayEdges(0);
    vm.Create3DDisplayNormals(0);
    vm.CamerasDisplayAll(0);
    vm.impactDisplayDay(0);
    vm.SolarImpactsDisplayImage(0);
    vm.SolidImpactsDisplayImage(0);
    vm.SolarImpacts_sectionType(0);
    vm.SolidImpacts_sectionType(0);
    vm.SolidImpacts_grade(0);
    vm.SolidImpacts_power(0);
    vm.SolidImpacts_rotX(0);
    vm.SolidImpacts_z(0);
    vm.SolidImpacts_positionStep(0);
    vm.SolidImpacts_sizeX(0);
    vm.SolidImpacts_sizeY(0);
    vm.SolidImpacts_x(0);
    vm.SolidImpacts_y(0);
    vm.SolidImpacts_windSpeed(0);
    vm.SolidImpacts_windDirection(0);
    vm.SolidImpacts_processSubDivisions(0);
    vm.SolidImpactsDisplayPoints(0);
    vm.SolidImpactsDisplayLines(0);
    vm.WindFlowsDisplayAll(0);
    vm.Create3DDisplayTessellation(0);
    vm.TerrainDisplayTessellation(0);
    vm.Sky3DDisplayTessellation(0);
    vm.Sky3DRadius(0);
    vm.Tropo3DDisplaySurface(0);
    vm.Tropo3DDisplayTexture(0);
    vm.Earth3DDisplaySurface(0);
    vm.Earth3DDisplayTexture(0);
    vm.Earth3DLevelOfDetail(0);
    vm.Moon3DDisplaySurface(0);
    vm.Moon3DDisplayTexture(0);
    vm.Moon3DFitInSkyDome(0);
    vm.Sun3DDisplaySurface(0);
    vm.Sun3DDisplayTexture(0);
    vm.Sun3DFitInSkyDome(0);
    vm.AllPlanets3DDisplay(0);
    vm.celestialMagnification(0);
    vm.overallScale(0);
    vm.faceToSectionLift(0);
    vm.plotLayoutIndex(0);
    vm.sonificationHourInterval(0);
    vm.verticalUnitScale(0);
    vm.showRawLines(0);
    vm.showStatisticalRanges(0);
    vm.showStatistics(0);
    vm.showProbabilities(0);
    vm.probabilityWidthInterval(0);
    vm.probabilityHeightInterval(0);
    vm.Study_activeColorScaleIndex(0);
    vm.Study_activeColorScaleDirection(0);
    vm.Study_activeColorScaleFactor(0);
    vm.Study_passiveColorScaleIndex(0);
    vm.Study_passiveColorScaleDirection(0);
    vm.Study_passiveColorScaleFactor(0);
    vm.statisticalRangesColorScaleIndex(0);
    vm.statisticalRangesColorScaleDirection(0);
    vm.statisticalRangesColorScaleFactor(0);
    vm.probabilitiesColorScaleIndex(0);
    vm.probabilitiesColorScaleDirection(0);
    vm.probabilitiesColorScaleFactor(0);
    vm.opacityPercentage(0);
    vm.Faces_activeColorScaleIndex(0);
    vm.Faces_activeColorScaleDirection(0);
    vm.Faces_activeColorScaleFactor(0);
    vm.Faces_passiveColorScaleIndex(0);
    vm.Faces_passiveColorScaleDirection(0);
    vm.Faces_passiveColorScaleFactor(0);
    vm.Sky3D_activeColorScaleIndex(0);
    vm.Sky3D_activeColorScaleDirection(0);
    vm.Sky3D_activeColorScaleFactor(0);
    vm.Sky3D_passiveColorScaleIndex(0);
    vm.Sky3D_passiveColorScaleDirection(0);
    vm.Sky3D_passiveColorScaleFactor(0);
    vm.Sun3D_activeColorScaleIndex(0);
    vm.Sun3D_activeColorScaleDirection(0);
    vm.Sun3D_activeColorScaleFactor(0);
    vm.Sun3D_passiveColorScaleIndex(0);
    vm.Sun3D_passiveColorScaleDirection(0);
    vm.Sun3D_passiveColorScaleFactor(0);
    vm.SolidsColorScaleIndex(0);
    vm.SolidsColorScaleDirection(0);
    vm.SolidsColorScaleFactor(0);
    vm.TerrainColorScaleIndex(0);
    vm.TerrainColorScaleDirection(0);
    vm.TerrainColorScaleFactor(0);
    vm.Faces_areaColorScaleIndex(0);
    vm.Faces_areaColorScaleDirection(0);
    vm.Faces_areaColorScaleFactor(0);
    vm.Faces_phaseRatioColorScaleIndex(0);
    vm.Faces_phaseRatioColorScaleDirection(0);
    vm.Faces_phaseRatioColorScaleFactor(0);
    vm.WindFlowsColorScaleIndex(0);
    vm.WindFlowsColorScaleDirection(0);
    vm.WindFlowsColorScaleFactor(0);
    vm.groupDisplayPivot(0);
    vm.pivotDisplayReference(0);
    vm.groupDisplayBox(0);
    vm.groupDisplayEdges(0);
    vm.faceDisplayEdges(0);
    vm.faceDisplayVertexSelection(0);
    vm.polylineDisplayVertexSelection(0);
    vm.vertexDisplayMarkers(0);
    vm.polylineDisplayVertices(0);
    vm.model2DDisplayBounds(0);
    vm.model1DDisplayBounds(0);
    vm.solidDisplayEdges(0);
    vm.sectionDisplayEdges(0);
    vm.cameraDisplayFrustum(0);
    vm.terrainDisplayVertices(0);
    vm.interpolationWeight(0);
    vm.climateBasedSolarForecast(0);
    vm.climateBasedWeatherForecast(0);
    vm.developLayerOption(0);
    vm.developLayerInterval(0);
    vm.developLayerAngleInclination(0);
    vm.developLayerAngleOrientation(0);
    vm.currentDataSource(0);
    vm.impactLayerIndex(0);
    vm.rawLinesExporter(0);
    vm.normalLinesExporter(0);
    vm.probabilitiesExporter(0);
    vm.exporterScale(0);
    vm.exporterYaxisUp(0);
    vm.exporterPrecisionVertex(0);
    vm.exporterPrecisionVertexTexture(0);
    vm.exporterMaintainPolygons(0);
    vm.exporterMaterialLibrary(0);
    vm.exporterDoubleSided(0);
    vm.exporterExtraParams(0);
    vm.exporterColorScaleResolution(0);
    vm.Record_SolidImpact_in_JPG(0);
    vm.Record_SolidImpact_in_PDF(0);
    vm.Record_Solar_Analysis_in_JPG(0);
    vm.WindRoseImageResolution(0);
  }

  void draw () {

    this.editStateChanged = false;
    this.spinnerOrderThisPass.clear();
    this.textEditJustCommitted = false;
    this.pendingSpinnerHintText = null; // re-armed by _Spinner() below, each pass, while a spinner is hovered or being edited

    stroke(255);
    fill(255);
    strokeWeight(0);
    rect(this.cX, this.cY, this.dX, this.dY);


    float h = 20 * this.view_S;

    X_control = this.cX;
    Y_control = this.cY;

    X_control += 307.5 * this.view_S;
    Y_control += 7.5 * this.view_S;

    if (this.parent >= allRollouts.size()) {
      this.parent = allRollouts.size() - 1;
    }

    if (this.child >= allRollouts.get(this.parent).size()) {
      this.child = allRollouts.get(this.parent).size() - 1;
    }

    if (this.parent < allRollouts.size()) {

      for (int i = 0; i < allRollouts.size(); i++) {

        float cx = this.cX + (170 * (i % 2) + 5) * this.view_S;
        float cy = Y_control;
        float cr = 6.75 * this.view_S;

        textAlign(LEFT, CENTER);

        if (!this.editActive && isInside(X_clicked, Y_clicked, cx, cy - cr, cx + 150 * this.view_S, cy + cr)) {
          this.parent = i;
          this.child = selectedChildForParent[i];

          this.revise();
        }

        if (i == this.parent) {
          strokeWeight(2);
          stroke(63);
          fill(191);
          rect(
            cx - 2.5 * this.view_S, cy - 5 * this.view_S - 1,
            150 * this.view_S, 2 * 7.5 * this.view_S
          );
          strokeWeight(0);

          stroke(0);
          fill(0);
          textSize(12.5 * this.view_S);
        } else {
          stroke(127);
          fill(127);
          textSize(12.5 * this.view_S);
        }

        text(allRollouts.get(i).get(0), cx, cy);

        if (i % 2 == 1) Y_control += 15 * this.view_S;
      }

      // The loop above only bumps Y_control once a ROW of 2 is complete
      // (i % 2 == 1) - fine while allRollouts.size() was always even (8
      // parents, 4 full rows), but with PARENT_EXTRA_PARAMS added as a
      // 9th, the last row holds a single, lone tab (i = 8, i % 2 == 0),
      // whose row the loop never accounts for. Without this, the child-
      // tab background/grid below would start drawing at that same row's
      // own y, overlapping the 9th parent tab instead of landing below
      // it. Same odd/incomplete-last-row correction the child grid below
      // already does for its own count via "% 3 != 1" - this is that
      // same fix, just for the parent grid's "% 2" instead.
      if (allRollouts.size() % 2 == 1) Y_control += 15 * this.view_S;

      noStroke();
      fill(127);
      rect(this.cX, Y_control, this.dX, 17.5 * ceil((allRollouts.get(this.parent).size() - 1) / 3.0) * this.view_S);

      Y_control += 5 * this.view_S;

      for (int i = 1; i < allRollouts.get(this.parent).size(); i++) {

        float cr = 6.75 * this.view_S;
        float cx = this.cX + (100 * ((i - 1) % 3) + 10) * this.view_S;
        float cy = Y_control + 0.5 * cr;

        textAlign(LEFT, CENTER);

        if (!this.editActive && isInside(X_clicked, Y_clicked, cx, cy - cr, cx + 100 * this.view_S, cy + cr)) {
          this.child = i;
          selectedChildForParent[this.parent] = i; // remember this choice for next time this category is opened

          this.revise();
        }

        if (i == this.child) {
          noStroke();
          fill(63);
          rect(cx, cy - cr, 100 * this.view_S, cr * 2);

          stroke(255, 0, 0);
          fill(255, 127, 0);
          textSize(12.5 * this.view_S);
        } else {
          stroke(255);
          fill(255);
          textSize(11 * this.view_S);
        }

        text(" " + allRollouts.get(this.parent).get(i), cx, cy);

        if (i % 3 == 0) Y_control += 15 * this.view_S;
      }

      if (allRollouts.get(this.parent).size() % 3 != 1) Y_control += 15 * this.view_S;

      Y_control += 15 * this.view_S;
    }

    // Switching tabs resets the scroll back to the top - see this.
    // rolloutScrollY's own comment, above.
    if ((this.parent != this._rolloutScrollParent) || (this.child != this._rolloutScrollChild)) {
      this.rolloutScrollY = 0;
      this._rolloutScrollParent = this.parent;
      this._rolloutScrollChild = this.child;
    }

    // The scrollable area for whichever tab's content follows: from here
    // (just below the parent/child tab-selector grid above) down to just
    // above the two pinned "SOLARCHVISION ..." buttons
    // (renderSectionsButtonBounds(), further below - the first/topmost of
    // the two, so this never has to care that there's a second one
    // stacked under it). clip() keeps that content from drawing over
    // those buttons once it's scrolled; the Y_control offset is what
    // actually scrolls it. Both are undone (noClip(), Y_control put back)
    // right after the content dispatch below - this.drawRolloutScrollbar()
    // itself must run unclipped and unoffset, since it's the control FOR
    // this offset, not part of the content being offset.
    //
    // Y_control at this exact point is where the FIRST row's own y will
    // land (e.g. the first this.Spinner(...) call in whichever tab's
    // content follows) - and every row is drawn CENTERED on its own y,
    // not top-aligned to it (_Spinner()'s own rect(x.., y - (h/2) - o, ..)
    // above). Clipping starting exactly at Y_control therefore cut the
    // first row's own top half clean off (its box/arrows draw from
    // y - 8.5*view_S up to y + 8.5*view_S, and the clip rect's top edge
    // sat right at that center). Backing the clip's top edge up by that
    // same half-row margin - this.rolloutScrollbarWidth()'s own 8.5*view_S
    // (its own comment notes it already matches _Spinner()'s half-height
    // on purpose) - gives the first row room to draw whole, the same way
    // every row after it already had room below it from the next row's
    // own margin. rolloutContentHeight (just below, in
    // applyRolloutUpdate.pde's own per-frame diff) and every scrollbar
    // computation derived from rolloutContentTopY grow by this same
    // fixed amount on both the "content" and "visible" side at once, so
    // the gap between them - what actually decides whether a scrollbar
    // appears, and the thumb's own proportions - is unchanged.
    this.rolloutContentTopY = Y_control - this.rolloutScrollbarWidth();
    this.rolloutContentBottomY = this.renderSectionsButtonBounds()[2] - 3 * this.view_S;

    Y_control -= this.rolloutScrollY;

    clip(this.cX, this.rolloutContentTopY, this.dX, this.rolloutContentBottomY - this.rolloutContentTopY);

    if (this.parent == PARENT_PERIOD_SCENARIOS) {

      if (this.child == CHILD_PERIOD_TIME) {
        STUDY.endDay = vm.endDay(1);
        STUDY.dayIncrement = vm.dayIncrement(1);
        STUDY.daysMergedCount = vm.daysMergedCount(1);
        TIME.date = vm.date(1);

        TIME.day = vm.day(1);
        TIME.month = vm.month(1);
        TIME.year = vm.year(1);
      }

      if (this.child == CHILD_PERIOD_RANGES) {
        STUDY.startHour = vm.startHour(1);
        STUDY.endHour = vm.endHour(1);
        sampleYearStart = vm.sampleYearStart(1);
        sampleYearEnd = vm.sampleYearEnd(1);
        sampleMemberStart = vm.sampleMemberStart(1);
        sampleMemberEnd = vm.sampleMemberEnd(1);
        sampleStationStart = vm.sampleStationStart(1);
        sampleStationEnd = vm.sampleStationEnd(1);
        ensembleObservationMaxDays = vm.ensembleObservationMaxDays(1);
      }

      if (this.child == CHILD_PERIOD_FILTERS) {

        STUDY.skyScenarioSetting = vm.skyScenarioSetting(1);
        STUDY.temporalFilterSetting = vm.temporalFilterSetting(1);
      }
    } else if (this.parent == PARENT_LOCATION) {


      if (this.child == CHILD_LOCATION_POINT) {
        locationLatitude = vm.locationLatitude(1);
        locationLongitude = vm.locationLongitude(1);
      }

      if (this.child == CHILD_LOCATION_STATIONS) {

        WORLD.climateTypicalYearDisplayAll = vm.climateTypicalYearDisplayAll(1);
        WORLD.climateTypicalYearDisplayNear = vm.climateTypicalYearDisplayNear(1);
        WORLD.climateEngineeringDisplayAll = vm.climateEngineeringDisplayAll(1);
        WORLD.climateEngineeringDisplayNear = vm.climateEngineeringDisplayNear(1);
        WORLD.climateArchiveDisplayAll = vm.climateArchiveDisplayAll(1);
        WORLD.climateArchiveDisplayNear = vm.climateArchiveDisplayNear(1);
        WORLD.ensembleObservationDisplayAll = vm.ensembleObservationDisplayAll(1);
        WORLD.ensembleObservationDisplayNear = vm.ensembleObservationDisplayNear(1);
        WORLD.naefsForecastDisplayAll = vm.naefsForecastDisplayAll(1);
        WORLD.naefsForecastDisplayNear = vm.naefsForecastDisplayNear(1);
        currentDataSource = vm.currentDataSource(1);
      }
    } else if (this.parent == PARENT_GEOMETRY) {
      // Create's original single panel mixed two different kinds of
      // default: parameters that define the new object's own shape
      // (its dimensions, segment counts, orientation, open/closed
      // state) versus parameters about how it then sits in the scene
      // (material, tessellation quality, layer, visibility, weight,
      // grouping) - same "everything piled into one place" pattern
      // already split for Modify (Reform/Deform/Transform) and
      // Environment (Sky/Land). Form keeps the shape/geometry fields;
      // Figure keeps the object/scene-appearance fields.
      if (this.child == CHILD_GEOMETRY_FORM) {

        User3D.creatorClosed = vm.creatorClosed(1);
        User3D.creatorOrientation = vm.creatorOrientation(1);
        User3D.creatorLength = vm.creatorLength(1);
        User3D.creatorWidth = vm.creatorWidth(1);
        User3D.creatorHeight = vm.creatorHeight(1);
        User3D.creatorVolume = vm.creatorVolume(1);
        User3D.creatorSnapModeIndex = vm.creatorSnapModeIndex(1);
        User3D.creatorSphereDegree = vm.creatorSphereDegree(1);
        User3D.creatorCylinderDegree = vm.creatorCylinderDegree(1);
        User3D.creatorConeDegree = vm.creatorConeDegree(1);
        User3D.creatorPolygonDegree = vm.creatorPolygonDegree(1);
        User3D.creatorParametricTypeIndex = vm.creatorParametricTypeIndex(1);
        User3D.creatorTorusOuterRadius = vm.creatorTorusOuterRadius(1);
        User3D.creatorTorusInnerRadius = vm.creatorTorusInnerRadius(1);
        User3D.creatorParametricStepsU = vm.creatorParametricStepsU(1);
        User3D.creatorParametricStepsV = vm.creatorParametricStepsV(1);

        // Each of these 8 shapes' own extra knob(s) only show up here
        // while that shape is the currently-selected parametric type -
        // unlike TorusOuterRadius/TorusInnerRadius above (always shown
        // regardless of n), so this already-dense tab doesn't pile on
        // 12 more spinners that are irrelevant to whatever shape is
        // actually selected.
        if (User3D.creatorParametricTypeIndex == 9) { // Paraboloid Dome
          User3D.creatorParaboloidDomeDepthScale = vm.creatorParaboloidDomeDepthScale(1);
        } else if (User3D.creatorParametricTypeIndex == 10) { // Hyperboloid of Revolution
          User3D.creatorHyperboloidHeightScale = vm.creatorHyperboloidHeightScale(1);
        } else if (User3D.creatorParametricTypeIndex == 11) { // Helicoid
          User3D.creatorHelicoidTurns = vm.creatorHelicoidTurns(1);
        } else if (User3D.creatorParametricTypeIndex == 12) { // Catenoid
          User3D.creatorCatenoidHeightScale = vm.creatorCatenoidHeightScale(1);
        } else if (User3D.creatorParametricTypeIndex == 14) { // Tractricoid
          User3D.creatorTractricoidTMax = vm.creatorTractricoidTMax(1);
        } else if (User3D.creatorParametricTypeIndex == 16) { // Scherk's Surface
          User3D.creatorScherkHalfWidth = vm.creatorScherkHalfWidth(1);
        } else if (User3D.creatorParametricTypeIndex == 17) { // Dini's Surface
          User3D.creatorDiniTMax = vm.creatorDiniTMax(1);
          User3D.creatorDiniTwistPitch = vm.creatorDiniTwistPitch(1);
        } else if (User3D.creatorParametricTypeIndex == 18) { // Seashell
          User3D.creatorSeashellTurns = vm.creatorSeashellTurns(1);
          User3D.creatorSeashellGrowth = vm.creatorSeashellGrowth(1);
          User3D.creatorSeashellHeightScale = vm.creatorSeashellHeightScale(1);
          User3D.creatorSeashellOuterRadius = vm.creatorSeashellOuterRadius(1);
          User3D.creatorSeashellInnerRadius = vm.creatorSeashellInnerRadius(1);
        } else if (User3D.creatorParametricTypeIndex == 1) { // Dome Surface
          User3D.creatorDomeFrequency = vm.creatorDomeFrequency(1);
        } else if (User3D.creatorParametricTypeIndex == 2) { // Egg-Crate Surface
          User3D.creatorEggCrateAmplitude = vm.creatorEggCrateAmplitude(1);
        } else if (User3D.creatorParametricTypeIndex == 15) { // Monkey Saddle
          User3D.creatorMonkeySaddleCoefficient = vm.creatorMonkeySaddleCoefficient(1);
        } else if (User3D.creatorParametricTypeIndex == 13) { // Conoid
          User3D.creatorConoidLineY = vm.creatorConoidLineY(1);
          User3D.creatorConoidArchY = vm.creatorConoidArchY(1);
        } else if (User3D.creatorParametricTypeIndex == 19) { // Torus Knot
          User3D.creatorTorusKnotP = vm.creatorTorusKnotP(1);
          User3D.creatorTorusKnotQ = vm.creatorTorusKnotQ(1);
          User3D.creatorTorusKnotOuterRadius = vm.creatorTorusKnotOuterRadius(1);
          User3D.creatorTorusKnotInnerRadius = vm.creatorTorusKnotInnerRadius(1);
          User3D.creatorTorusKnotTubeRadius = vm.creatorTorusKnotTubeRadius(1);
        } else if (User3D.creatorParametricTypeIndex == 20) { // Supertoroid
          User3D.creatorSupertoroidOuterRadius = vm.creatorSupertoroidOuterRadius(1);
          User3D.creatorSupertoroidInnerRadius = vm.creatorSupertoroidInnerRadius(1);
          User3D.creatorSupertoroidTubeRoundness = vm.creatorSupertoroidTubeRoundness(1);
          User3D.creatorSupertoroidRingRoundness = vm.creatorSupertoroidRingRoundness(1);
        } else if (User3D.creatorParametricTypeIndex == 21) { // Enneper Surface
          User3D.creatorEnneperExtent = vm.creatorEnneperExtent(1);
        }
      }

      if (this.child == CHILD_GEOMETRY_FIGURE) {

        addToLastGroup = vm.addToLastGroup(1);
        User3D.creatorMaterial = vm.creatorMaterial(1);
        User3D.creatorTessellation = vm.creatorTessellation(1);
        User3D.creatorLayer = vm.creatorLayer(1);
        User3D.creatorVisibility = vm.creatorVisibility(1);
        User3D.creatorWeight = vm.creatorWeight(1);

        // Face-to-section turns a selected face into a new arbitrary-
        // section object (see faceToSection.pde) - that's creating a new
        // object, not reforming an existing one, so this lift amount
        // (how far the new section is nudged off the source face's
        // plane, to avoid z-fighting) belongs here with Figure's other
        // scene-appearance defaults for newly created objects, rather
        // than Reform's face/mesh-editing tools.
        FACE_TO_SECTION_LIFT = vm.faceToSectionLift(1);
      }

      if (this.child == CHILD_GEOMETRY_REFORM) {

        User3D.modifierOpeningDepth = vm.modifierOpeningDepth(1);
        User3D.modifierOpeningArea = vm.modifierOpeningArea(1);
        User3D.modifierOpeningDeviation = vm.modifierOpeningDeviation(1);
        User3D.modifierTessellateRows = vm.modifierTessellateRows(1);
        User3D.modifierTessellateColumns = vm.modifierTessellateColumns(1);
        User3D.tileEdgeSize = vm.tileEdgeSize(1);
        User3D.tileRotation = vm.tileRotation(1);
        User3D.tileStarSpikeAngle = vm.tileStarSpikeAngle(1);
        User3D.modifierOffsetAmount = vm.modifierOffsetAmount(1);
        User3D.modifierInsetDepth = vm.modifierInsetDepth(1);
        User3D.modifierWeldThreshold = vm.modifierWeldThreshold(1);
        User3D.modifierCorrugateBumpAmount = vm.modifierCorrugateBumpAmount(1);
      }

      // Split out of CHILD_GEOMETRY_REFORM above: the Relax/Skew/Twist/
      // Bend vertex-deformer trio (9 fields) grew into its own cohesive
      // feature set (see modify3D.pde's relaxVertices_Selection()/
      // skewVertices_Selection()/twistVertices_Selection()/
      // bendVertices_Selection()) and was crowding that one column
      // alongside unrelated face/mesh-editing and selection-transform
      // tools - same "everything piled into one place" pattern already
      // fixed for the Modify *menu* (see uiMenuBar.pde's own Visibility
      // split). Registration (the vm.xxx(0) calls above) is flat and
      // child-agnostic, so only this draw/read-back half needed to move.
      // Soft-selection falloff (power/radius) is drawn FIRST here, ahead
      // of the four deformers themselves - it's a setting that decides
      // how far each one's effect spreads from the pivot before any of
      // them runs, not a deformation in its own right, so it reads as
      // "set the spread, then deform" rather than one more item in the
      // Relax/Skew/Twist/Bend list.
      if (this.child == CHILD_GEOMETRY_DEFORM) {

        Select3D.softSelectionFalloffPower = vm.softSelectionFalloffPower(1);
        Select3D.softSelectionFalloffRadius = vm.softSelectionFalloffRadius(1);
        User3D.modifierRelaxAmount = vm.modifierRelaxAmount(1);
        User3D.modifierSkewXY = vm.modifierSkewXY(1);
        User3D.modifierSkewXZ = vm.modifierSkewXZ(1);
        User3D.modifierSkewYZ = vm.modifierSkewYZ(1);
        User3D.modifierTwistX = vm.modifierTwistX(1);
        User3D.modifierTwistY = vm.modifierTwistY(1);
        User3D.modifierTwistZ = vm.modifierTwistZ(1);
        User3D.modifierBendXY = vm.modifierBendXY(1);
        User3D.modifierBendXZ = vm.modifierBendXZ(1);
        User3D.modifierBendYZ = vm.modifierBendYZ(1);
        User3D.modifierPassiveSolarTouchStep = vm.modifierPassiveSolarTouchStep(1);
        User3D.modifierPassiveSolarTouchAngle = vm.modifierPassiveSolarTouchAngle(1);
        User3D.modifierPassiveSolarInsetDepth = vm.modifierPassiveSolarInsetDepth(1);
        User3D.modifierPassiveSolarInsetStep = vm.modifierPassiveSolarInsetStep(1);
      }

      // The other half of Reform's original (pre-split) content: these
      // are all Select3D fields driving the current selection's own
      // pivot and its position/rotation/scale (command/README.md
      // already documents them separately, under "Selection tools
      // (3D-select)", not "Modify tools (3D-modify)") - they never
      // belonged alongside the face/mesh-editing tools Reform keeps,
      // they just ended up there historically. Pivot alignment is drawn
      // first, since it decides the point position/rotation/scale
      // themselves pivot around - a setting the other three read, the
      // same reasoning that put falloff first in Deform above. Each of
      // position/rotation/scale is then its own pair: the axis picker
      // immediately followed by the matching delta field it feeds,
      // rather than all three pickers grouped before all three deltas.
      if (this.child == CHILD_GEOMETRY_TRANSFORM) {

        Select3D.pivotAlignmentX = vm.pivotAlignmentX(1);
        Select3D.pivotAlignmentY = vm.pivotAlignmentY(1);
        Select3D.pivotAlignmentZ = vm.pivotAlignmentZ(1);
        Select3D.positionVectorIndex = vm.positionVectorIndex(1);
        Select3D.position = vm.positionSelection(1);
        Select3D.rotationVectorIndex = vm.rotationVectorIndex(1);
        Select3D.rotation = vm.rotationSelection(1);
        Select3D.scaleVectorIndex = vm.scaleVectorIndex(1);
        Select3D.scale = vm.scaleSelection(1);
      }

      if (this.child == CHILD_GEOMETRY_SOLIDS) {
        User3D.creatorUniformSuperellipsoidPower = vm.creatorUniformSuperellipsoidPower(1);
        User3D.creatorSuperellipsoidPowerX = vm.creatorSuperellipsoidPowerX(1);
        User3D.creatorSuperellipsoidPowerY = vm.creatorSuperellipsoidPowerY(1);
        User3D.creatorSuperellipsoidPowerZ = vm.creatorSuperellipsoidPowerZ(1);
      }


      if (this.child == CHILD_GEOMETRY_ENTOURAGE) {
        User3D.creatorPersonTypeIndex = vm.creatorPersonTypeIndex(1);
        User3D.creatorPlantTypeIndex = vm.creatorPlantTypeIndex(1);

        User3D.creatorModel1DTypeIndex = vm.creatorModel1DTypeIndex(1);
        User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
        User3D.creatorModel1DSeed = vm.creatorModel1DSeed(1);
        User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
        User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
        User3D.creatorModel1DBranchTilt = vm.creatorModel1DBranchTilt(1);
        User3D.creatorModel1DBranchTwist = vm.creatorModel1DBranchTwist(1);
        User3D.creatorModel1DBranchRatio = vm.creatorModel1DBranchRatio(1);
        User3D.creatorModel1DTreeBase = vm.creatorModel1DTreeBase(1);
      }

      if (this.child == CHILD_GEOMETRY_VIEWPORT) {

        WIN3D.currentCameraIndex = vm.currentCameraIndex(1);
        WIN3D.cameraClipNear = vm.cameraClipNear(1);
        WIN3D.cameraClipFar = vm.cameraClipFar(1);
        overallScale = vm.overallScale(1);
      }


      if (this.child == CHILD_GEOMETRY_WINDROSE) {
        allWindRoses.displayImage = vm.WindRoseDisplayImage(1);
        allWindRoses.planeSize = vm.WindRosePlaneSize(1);
        allWindRoses.imageResolution = vm.WindRoseImageResolution(1);
      }

      if (this.child == CHILD_GEOMETRY_SOLARSYSTEM) {
        celestialMagnification = vm.celestialMagnification(1);
        Sun3D.displayPath = vm.Sun3DDisplayPath(1);
        Sun3D.displayPattern = vm.Sun3DDisplayPattern(1);
        Sun3D.displaySurface = vm.Sun3DDisplaySurface(1);
        Sun3D.displayTexture = vm.Sun3DDisplayTexture(1);
        Sun3D.fitInSkyDome = vm.Sun3DFitInSkyDome(1);
        Moon3D.displaySurface = vm.Moon3DDisplaySurface(1);
        Moon3D.displayTexture = vm.Moon3DDisplayTexture(1);
        Moon3D.fitInSkyDome = vm.Moon3DFitInSkyDome(1);
        AllPlanets3D.display = vm.AllPlanets3DDisplay(1);
      }

      // Split out of the old CHILD_GEOMETRY_ENVIRONMENT: that one panel
      // mixed the sky/atmosphere trio (Sky3D + Tropo3D) with the
      // ground/terrain trio (Earth3D + Terrain) under a single
      // "Environment" label that didn't distinguish them - same
      // "everything piled into one place" pattern already split for
      // Modify (now Reform/Deform/Transform). Sky3D and Tropo3D are
      // both things overhead; Earth3D and Terrain are both the ground
      // plane, so each now gets its own tab.
      if (this.child == CHILD_GEOMETRY_SKY) {
        Sky3D.displaySurface = vm.Sky3DDisplaySurface(1);
        Sky3D.displayStarsTexture = vm.Sky3DDisplayStarsTexture(1);
        Sky3D.displayTessellation = vm.Sky3DDisplayTessellation(1);
        Sky3D.radius = vm.Sky3DRadius(1);
        Tropo3D.displaySurface = vm.Tropo3DDisplaySurface(1);
        Tropo3D.displayTexture = vm.Tropo3DDisplayTexture(1);
      }

      if (this.child == CHILD_GEOMETRY_LAND) {
        Earth3D.displaySurface = vm.Earth3DDisplaySurface(1);
        Earth3D.displayTexture = vm.Earth3DDisplayTexture(1);
        Earth3D.levelOfDetail = vm.Earth3DLevelOfDetail(1);
        Earth3D.recomputeLevelOfDetailDependents();

        Terrain.loadMesh = vm.TerrainLoadMesh(1);
        Terrain.loadTexture = vm.TerrainLoadTextures(1);
        Terrain.displaySurface = vm.TerrainDisplaySurface(1);
        Terrain.displayTexture = vm.TerrainDisplayTexture(1);
        Terrain.displayTessellation = vm.TerrainDisplayTessellation(1);
        Terrain.displayPoints = vm.TerrainDisplayPoints(1);
        Terrain.skipStart = vm.TerrainSkipStart(1);
        Terrain.skipEnd = vm.TerrainSkipEnd(1);
        Terrain.displayDepth = vm.TerrainDisplayDepth(1);
      }

    } else if (this.parent == PARENT_ILLUSTRATION) {

      if (this.child == CHILD_ILLUSTRATION_2D_LAYERS) {
        STUDY.plotLayoutIndex = vm.plotLayoutIndex(1);
        STUDY.sonificationHourInterval = vm.sonificationHourInterval(1);
        STUDY.verticalUnitScale = vm.verticalUnitScale(1);
        STUDY.showRawLines = vm.showRawLines(1);
        STUDY.showStatisticalRanges = vm.showStatisticalRanges(1);
        STUDY.showNormalLines = vm.showStatistics(1);
        STUDY.showProbabilities = vm.showProbabilities(1);
        STUDY.probabilityWidthInterval = vm.probabilityWidthInterval(1);
        STUDY.probabilityHeightInterval = vm.probabilityHeightInterval(1);
      }

      if (this.child == CHILD_ILLUSTRATION_2D_COLORS) {

        STUDY.activeColorScaleIndex = vm.Study_activeColorScaleIndex(1);
        STUDY.activeColorScaleDirection = vm.Study_activeColorScaleDirection(1);
        STUDY.activeColorScaleFactor = vm.Study_activeColorScaleFactor(1);
        STUDY.passiveColorScaleIndex = vm.Study_passiveColorScaleIndex(1);
        STUDY.passiveColorScaleDirection = vm.Study_passiveColorScaleDirection(1);
        STUDY.passiveColorScaleFactor = vm.Study_passiveColorScaleFactor(1);
        STUDY.statisticalRangesColorScaleIndex = vm.statisticalRangesColorScaleIndex(1);
        STUDY.statisticalRangesColorScaleDirection = vm.statisticalRangesColorScaleDirection(1);
        STUDY.statisticalRangesColorScaleFactor = vm.statisticalRangesColorScaleFactor(1);
        STUDY.probabilitiesColorScaleIndex = vm.probabilitiesColorScaleIndex(1);
        STUDY.probabilitiesColorScaleDirection = vm.probabilitiesColorScaleDirection(1);
        STUDY.probabilitiesColorScaleFactor = vm.probabilitiesColorScaleFactor(1);
        STUDY.opacityPercentage = vm.opacityPercentage(1);
      }

      if (this.child == CHILD_ILLUSTRATION_3D_SOLAR) {

        allFaces.activeColorScaleIndex = vm.Faces_activeColorScaleIndex(1);
        allFaces.activeColorScaleDirection = vm.Faces_activeColorScaleDirection(1);
        allFaces.activeColorScaleFactor = vm.Faces_activeColorScaleFactor(1);
        allFaces.passiveColorScaleIndex = vm.Faces_passiveColorScaleIndex(1);
        allFaces.passiveColorScaleDirection = vm.Faces_passiveColorScaleDirection(1);
        allFaces.passiveColorScaleFactor = vm.Faces_passiveColorScaleFactor(1);
        Sky3D.activeColorScaleIndex = vm.Sky3D_activeColorScaleIndex(1);
        Sky3D.activeColorScaleDirection = vm.Sky3D_activeColorScaleDirection(1);
        Sky3D.activeColorScaleFactor = vm.Sky3D_activeColorScaleFactor(1);
        Sky3D.passiveColorScaleIndex = vm.Sky3D_passiveColorScaleIndex(1);
        Sky3D.passiveColorScaleDirection = vm.Sky3D_passiveColorScaleDirection(1);
        Sky3D.passiveColorScaleFactor = vm.Sky3D_passiveColorScaleFactor(1);
        Sun3D.activeColorScaleIndex = vm.Sun3D_activeColorScaleIndex(1);
        Sun3D.activeColorScaleDirection = vm.Sun3D_activeColorScaleDirection(1);
        Sun3D.activeColorScaleFactor = vm.Sun3D_activeColorScaleFactor(1);
        Sun3D.passiveColorScaleIndex = vm.Sun3D_passiveColorScaleIndex(1);
        Sun3D.passiveColorScaleDirection = vm.Sun3D_passiveColorScaleDirection(1);
        Sun3D.passiveColorScaleFactor = vm.Sun3D_passiveColorScaleFactor(1);
      }




      if (this.child == CHILD_ILLUSTRATION_3D_SPATIAL) {

        allSolids.colorScaleIndex = vm.SolidsColorScaleIndex(1);
        allSolids.colorScaleDirection = vm.SolidsColorScaleDirection(1);
        allSolids.colorScaleFactor = vm.SolidsColorScaleFactor(1);
        Terrain.colorScaleIndex = vm.TerrainColorScaleIndex(1);
        Terrain.colorScaleDirection = vm.TerrainColorScaleDirection(1);
        Terrain.colorScaleFactor = vm.TerrainColorScaleFactor(1);
        allFaces.areaColorScaleIndex = vm.Faces_areaColorScaleIndex(1);
        allFaces.areaColorScaleDirection = vm.Faces_areaColorScaleDirection(1);
        allFaces.areaColorScaleFactor = vm.Faces_areaColorScaleFactor(1);
        allFaces.phaseRatioColorScaleIndex = vm.Faces_phaseRatioColorScaleIndex(1);
        allFaces.phaseRatioColorScaleDirection = vm.Faces_phaseRatioColorScaleDirection(1);
        allFaces.phaseRatioColorScaleFactor = vm.Faces_phaseRatioColorScaleFactor(1);
        allWindFlows.colorScaleIndex = vm.WindFlowsColorScaleIndex(1);
        allWindFlows.colorScaleDirection = vm.WindFlowsColorScaleDirection(1);
        allWindFlows.colorScaleFactor = vm.WindFlowsColorScaleFactor(1);
      }


      if (this.child == CHILD_ILLUSTRATION_SELECTION) {

        Select3D.groupDisplayPivot = vm.groupDisplayPivot(1);
        Select3D.pivotDisplayReference = vm.pivotDisplayReference(1);
        Select3D.groupDisplayBox = vm.groupDisplayBox(1);
        Select3D.groupDisplayEdges = vm.groupDisplayEdges(1);
        Select3D.faceDisplayEdges = vm.faceDisplayEdges(1);
        Select3D.faceDisplayVertexSelection = vm.faceDisplayVertexSelection(1);
        Select3D.polylineDisplayVertexSelection = vm.polylineDisplayVertexSelection(1);
        Select3D.vertexDisplayMarkers = vm.vertexDisplayMarkers(1);
        Select3D.polylineDisplayVertices = vm.polylineDisplayVertices(1);
        Select3D.model2DDisplayBounds = vm.model2DDisplayBounds(1);
        Select3D.model1DDisplayBounds = vm.model1DDisplayBounds(1);
        Select3D.solidDisplayEdges = vm.solidDisplayEdges(1);
        Select3D.sectionDisplayEdges = vm.sectionDisplayEdges(1);
        Select3D.cameraDisplayFrustum = vm.cameraDisplayFrustum(1);
        Select3D.terrainDisplayVertices = vm.terrainDisplayVertices(1);
      }

      if (this.child == CHILD_ILLUSTRATION_VISIBILITY) {

        // Every plain "show/hide this category of object" toggle that has
        // no other configuration of its own (a setting that comes WITH other
        // related settings - e.g. SolidImpacts.displayPoints, which lives
        // alongside that simulation's many other parameters, or WindRose's
        // displayImage, which lives alongside its planeSize/imageResolution -
        // stays with those siblings instead of being pulled in here).
        allModel2Ds.displayAll = vm.Model2DsDisplayAll(1);
        allModel1Ds.displayAll = vm.Model1DsDisplayAll(1);
        allModel1Ds.displayLeaves = vm.Model1DsDisplayLeaves(1);
        allPolylines.displayAll = vm.PolylinesDisplayAll(1);
        allFaces.displayAll = vm.FacesDisplayAll(1);
        allSolids.displayAll = vm.SolidsDisplayAll(1);
        allSections.displayAll = vm.SectionsDisplayAll(1);
        allPoints.displayAll = vm.Create3DDisplayVertices(1);
        allFaces.displayEdges = vm.Create3DDisplayEdges(1);
        allFaces.showNormalLines = vm.Create3DDisplayNormals(1);
        allFaces.displayTessellation = vm.Create3DDisplayTessellation(1);
        allCameras.displayAll = vm.CamerasDisplayAll(1);
        allWindFlows.displayAll = vm.WindFlowsDisplayAll(1);
      }
    } else if (this.parent == PARENT_POSTPROCESS) {

      if (this.child == CHILD_POSTPROCESS_INTERPOLATION) {

        interpolationWeight = vm.interpolationWeight(1);
        climateBasedSolarForecast = vm.climateBasedSolarForecast(1);
        climateBasedWeatherForecast = vm.climateBasedWeatherForecast(1);
      }
      if (this.child == CHILD_POSTPROCESS_DEVELOPED) {
        developLayerOption = vm.developLayerOption(1);
        developLayerInterval = vm.developLayerInterval(1);
        developLayerAngleInclination = vm.developLayerAngleInclination(1);
        developLayerAngleOrientation = vm.developLayerAngleOrientation(1);
      }
      if (this.child == CHILD_POSTPROCESS_SIMULATION) {

        STUDY.impactLayerIndex = vm.impactLayerIndex(1);
        impactDisplayDay = vm.impactDisplayDay(1);
        allSolarImpacts.displayImage = vm.SolarImpactsDisplayImage(1);
        allSolidImpacts.displayImage = vm.SolidImpactsDisplayImage(1);
        allSolarImpacts.sectionType = vm.SolarImpacts_sectionType(1);
        allSolidImpacts.sectionType = vm.SolidImpacts_sectionType(1);
        allSolidImpacts.Grade = vm.SolidImpacts_grade(1);
        allSolidImpacts.Power = vm.SolidImpacts_power(1);
        allSolidImpacts.rotX = vm.SolidImpacts_rotX(1);
        allSolidImpacts.Z = vm.SolidImpacts_z(1);
        allSolidImpacts.positionStep = vm.SolidImpacts_positionStep(1);
        allSolidImpacts.setSizeX(vm.SolidImpacts_sizeX(1));
        allSolidImpacts.setSizeY(vm.SolidImpacts_sizeY(1));
        allSolidImpacts.X = vm.SolidImpacts_x(1);
        allSolidImpacts.Y = vm.SolidImpacts_y(1);
        allSolidImpacts.WindSpeed = vm.SolidImpacts_windSpeed(1);
        allSolidImpacts.WindDirection = vm.SolidImpacts_windDirection(1);
        allSolidImpacts.Process_subDivisions = vm.SolidImpacts_processSubDivisions(1);
        allSolidImpacts.displayPoints = vm.SolidImpactsDisplayPoints(1);
        allSolidImpacts.displayLines = vm.SolidImpactsDisplayLines(1);
      }
    } else if (this.parent == PARENT_EXPORT) {

      if (this.child == CHILD_EXPORT_DATA) {

        STUDY.rawLinesExporter = vm.rawLinesExporter(1);
        STUDY.normalLinesExporter = vm.normalLinesExporter(1);
        STUDY.probabilitiesExporter = vm.probabilitiesExporter(1);
      }

      if (this.child == CHILD_EXPORT_MODEL) {

        User3D.exporterScale = vm.exporterScale(1);
        User3D.exporterYaxisUp = vm.exporterYaxisUp(1);
        User3D.exporterPrecisionVertex = vm.exporterPrecisionVertex(1);
        User3D.exporterPrecisionVertexTexture = vm.exporterPrecisionVertexTexture(1);
        User3D.exporterMaintainPolygons = vm.exporterMaintainPolygons(1);
        User3D.exporterMaterialLibrary = vm.exporterMaterialLibrary(1);
        User3D.exporterDoubleSided = vm.exporterDoubleSided(1);
        User3D.exporterExtraParams = vm.exporterExtraParams(1);
        User3D.exporterColorScaleResolution = vm.exporterColorScaleResolution(1);
      }

      if (this.child == CHILD_EXPORT_CONTENT) {

        allSolidImpacts.record_IMG = vm.Record_SolidImpact_in_JPG(1);
        allSolidImpacts.record_PDF = vm.Record_SolidImpact_in_PDF(1);
        allSolarImpacts.record_IMG = vm.Record_Solar_Analysis_in_JPG(1);
      }

    } else if (this.parent == PARENT_PROPERTIES) {

      if (this.child == CHILD_PROPERTIES_MODIFY_SELECTED) {
        this.drawPropertiesModifySelectedTab();
      } else if (this.child == CHILD_PROPERTIES_DEFAULTS) {
        this.drawPropertiesDefaultsTab();
      }
    } else if (this.parent == PARENT_EXTRA_PARAMS) {

      if (this.child == CHILD_EXTRA_PARAMS_SELECTED_ENTITY) {
        this.drawExtraParamsSelectedEntityTab();
      } else if (this.child == CHILD_EXTRA_PARAMS_BULK_EDIT) {
        this.drawExtraParamsBulkEditTab();
      } else if (this.child == CHILD_EXTRA_PARAMS_ASSIGN_MISSING) {
        this.drawExtraParamsAssignMissingTab();
      }
    } else if (this.parent == PARENT_SCENE_EXPLORER) {

      if (this.child == CHILD_SCENE_EXPLORER_SELECT) {
        this.drawSceneExplorerSelectTab();
      } else if (this.child == CHILD_SCENE_EXPLORER_ISOLATE) {
        this.drawSceneExplorerIsolateTab();
      } else if (this.child == CHILD_SCENE_EXPLORER_LOOK_AT) {
        this.drawSceneExplorerLookAtTab();
      }
    } else if (this.parent == PARENT_SCHEDULE) {

      if (this.child == CHILD_SCHEDULE_ACTIVITIES) {
        this.drawScheduleActivitiesTab();
      } else if (this.child == CHILD_SCHEDULE_SELECTED_ACTIVITY) {
        this.drawScheduleSelectedActivityTab();
      } else if (this.child == CHILD_SCHEDULE_LINK_SELECTION) {
        this.drawScheduleLinkSelectionTab();
      } else if (this.child == CHILD_SCHEDULE_CALENDARS) {
        this.drawScheduleCalendarsTab();
      } else if (this.child == CHILD_SCHEDULE_CRITICAL_PATH) {
        this.drawScheduleCriticalPathTab();
      } else if (this.child == CHILD_SCHEDULE_CLASH_DETECTION) {
        this.drawScheduleClashDetectionTab();
      } else if (this.child == CHILD_SCHEDULE_RESOURCES) {
        this.drawScheduleResourcesTab();
      } else if (this.child == CHILD_SCHEDULE_GANTT) {
        this.drawScheduleGanttTab();
      }
    }

    // End of this tab's own (possibly clipped/offset) content - see this
    // same method's own comment where rolloutContentTopY/
    // rolloutContentBottomY were set, above. Measuring the content's real
    // (unscrolled) height here needs Y_control's offset added back first
    // (it was subtracted, not added, right before the content above) -
    // this is the same "undo scrollY" the Y_control reassignment just
    // below also does, just done once more here first since this line
    // needs the IN-BETWEEN (still-offset) value for nothing else.
    noClip();

    this.rolloutContentHeight = (Y_control + this.rolloutScrollY) - this.rolloutContentTopY;

    float rolloutVisibleHeight = this.rolloutContentBottomY - this.rolloutContentTopY;
    float rolloutMaxScroll = max(0, this.rolloutContentHeight - rolloutVisibleHeight);
    this.rolloutScrollY = constrain(this.rolloutScrollY, 0, rolloutMaxScroll);

    this.drawRolloutScrollbar();

    Y_control += this.rolloutScrollY; // put back to the unoffset value, for whatever (if anything) runs after this

    if (this.include) {
      this.drawRenderSectionsButton();
      this.drawRenderViewportButton();

      if (isInside(X_clicked, Y_clicked, this.cX, this.cY, this.cX + this.dX, this.cY + this.dY)) {
        X_clicked = -1;
        Y_clicked = -1;
      }
    }

    if (this.editStateChanged) {
      this.draw();
    } else {
      // Only when NOT about to recurse: the recursive this.draw() call
      // above resets and re-populates pendingSpinnerHintText itself (see
      // draw()'s own top and _Spinner's "Help text on hover/edit"), and
      // reaches this same tail on ITS OWN pass once editStateChanged is
      // false again - calling this here too, unconditionally, would just
      // redraw (or re-clear) the same console-bar line twice in that case.
      this.showOrClearSpinnerHelpHint();
    }
  }

  // "SOLARCHVISION current viewport": one persistent button pinned to the
  // bottom of the rollout panel (this.cY + this.dY, bottom-anchored so it
  // stays put regardless of how much content the current parent/child
  // page above it has), drawn and click-checked on every page rather
  // than being part of any one PARENT_*/CHILD_* branch above - a
  // one-click "prep and show the render" shortcut, not a per-page
  // setting.
  //
  // renderViewportButtonBounds()/handleRenderViewportButtonClick() are split out of
  // drawRenderViewportButton() itself, rather than inlined together the way the
  // tab-selector loop earlier in draw() mixes its own hit-testing and
  // drawing - this way the click logic (the part actually worth testing)
  // stays free of any rect()/fill()/text() graphics calls, directly
  // callable headless, the same separation uiCaseBar.pde's own
  // handleImpactControlsClicks()/renderImpactControlsGrid() already keep.
  float[] renderViewportButtonBounds () {
    float x1 = this.cX + 5 * this.view_S;
    float x2 = this.cX + this.dX - 5 * this.view_S;
    float y2 = this.cY + this.dY - 5 * this.view_S;
    float y1 = y2 - 25 * this.view_S;
    return new float[]{x1, x2, y1, y2};
  }

  void handleRenderViewportButtonClick () {
    if (this.editActive) return;

    float[] b = renderViewportButtonBounds();
    if (!isInside(X_clicked, Y_clicked, b[0], b[2], b[1], b[3])) return;

    // Bake first (so the viewport has something fresh to show)...
    callAction("Prebake Viewport");
    // ...drop the sticky shaded-viewport preview if it's currently on top
    // (WIN3D.showShading - see its own comment, viewport3D.pde) - a render
    // should show the actual model, not a leftover grayscale shading
    // overlay sitting over it...
    if (WIN3D.showShading) callAction("Unshade Viewport");
    // ...then jump straight to the Skin Potential graph matching
    // whichever impact type (Active/Passive) is currently selected,
    // rather than always picking one regardless of the study's own
    // current setting.
    callAction(STUDY.impactTypeIndex == Impact_ACTIVE ? "Skin Potential (Active)" : "Skin Potential (Passive)");

    // Consumes its own click, same as the generic rollout-wide catch-all
    // right after this call in draw() - checked first, so a click here
    // never also falls through to that catch-all.
    X_clicked = -1;
    Y_clicked = -1;
  }

  void drawRenderViewportButton () {
    this.handleRenderViewportButtonClick();

    float[] b = renderViewportButtonBounds();

    strokeWeight(2);
    stroke(0);
    fill(255, 204, 0); // bold amber/gold - deliberately stands out against the panel's own plain white/gray
    rect(b[0], b[2], b[1] - b[0], b[3] - b[2]);
    strokeWeight(0);

    fill(0);
    textAlign(CENTER, CENTER);
    textSize(14 * this.view_S);
    text("SOLARCHVISION current viewport", 0.5 * (b[0] + b[1]), 0.5 * (b[2] + b[3]));
  }

  // "SOLARCHVISION all sections": a second persistent button, stacked
  // directly above "SOLARCHVISION current viewport" (same pinned-to-the-
  // bottom reasoning as that button's own comment above, just offset up
  // by its own height plus the same 5 * view_S margin that button uses
  // against the panel's own bottom edge) - a one-click "bake and process
  // every section" shortcut, regardless of whatever subset (if any) of
  // allSections is actually selected right now.
  //
  // render_ShadowsOnSections()/calculate_ImpactOnSections()
  // (solarImpacts.pde) both now take their section ids as an explicit
  // argument, rather than always reading Select3D.sectionSelection
  // directly - so this just builds "every section" (Select3D.
  // rangeIds(allSections.num)) and passes it straight in, with no need
  // to touch the real selection (Select3D.sectionSelection), let alone
  // selectAllOfCategory()/switch_category() and its currentObjectCategory
  // side effect, at all. A genuine one-shot, scope-contained "render
  // everything" action, not a selection change of any kind.
  float[] renderSectionsButtonBounds () {
    float[] viewportButton = renderViewportButtonBounds();
    float x1 = viewportButton[0];
    float x2 = viewportButton[1];
    float y2 = viewportButton[2] - 5 * this.view_S; // same margin renderViewportButtonBounds() itself uses against cY + dY, just stacked against that button's own y1 instead
    float y1 = y2 - 25 * this.view_S;
    return new float[]{x1, x2, y1, y2};
  }

  void handleRenderSectionsButtonClick () {
    if (this.editActive) return;

    float[] b = renderSectionsButtonBounds();
    if (!isInside(X_clicked, Y_clicked, b[0], b[2], b[1], b[3])) return;

    // Every section, built directly - Select3D.sectionSelection itself
    // is never read or written here, so whatever's actually selected
    // right now (if anything) is completely unaffected by this click.
    int[] everySection = Select3D.rangeIds(allSections.num);

    allSolarImpacts.render_ShadowsOnSections(everySection);

    boolean active = STUDY.impactTypeIndex == Impact_ACTIVE;
    STUDY.impactGraphIndex = active ? impactGraphIndex_URBAN_ACTIVE : impactGraphIndex_URBAN_PASSIVE;
    allSolarImpacts.calculate_ImpactOnSections(everySection);

    // Consumes its own click, same as handleRenderViewportButtonClick()'s own
    // identical reasoning above.
    X_clicked = -1;
    Y_clicked = -1;
  }

  void drawRenderSectionsButton () {
    this.handleRenderSectionsButtonClick();

    float[] b = renderSectionsButtonBounds();

    strokeWeight(2);
    stroke(0);
    fill(191);
    rect(b[0], b[2], b[1] - b[0], b[3] - b[2]);
    strokeWeight(0);

    fill(0);
    textAlign(CENTER, CENTER);
    textSize(14 * this.view_S);
    text("SOLARCHVISION all sections", 0.5 * (b[0] + b[1]), 0.5 * (b[2] + b[3]));
  }

  // --- Side scroll for the current tab's own content -----------------------
  // A narrow vertical scrollbar, pinned to the panel's right edge, for
  // whichever tab's content (draw(), above) is currently taller than
  // rolloutContentTopY..rolloutContentBottomY. Drawn as an overlay (on
  // top of, not beside, that content - the same reasoning as a browser's
  // own overlay scrollbars: reworking every tab's own row-width math
  // across this whole file to leave room beside it isn't worth it for a
  // strip this narrow, and this file's own widest rows already leave a
  // few view_S of margin at the panel's right edge for exactly this -
  // see rolloutScrollbarWidth()'s own comment). Same two-tier "arrow vs
  // track vs thumb-drag" click vocabulary as mouseClicked.pde's own
  // StationPicker scrollbar (handleTrackClick()/handleScrollDrag() there),
  // plus the up/down step buttons that one doesn't have.

  // Narrow: the same square _Spinner()'s own up/down arrow buttons use -
  // 0.5 * (h + 2*o) with h = 13*view_S, o = 2*view_S (see _Spinner(),
  // above) - so this sits flush with that same visual scale rather than
  // introducing its own.
  float rolloutScrollbarWidth () {
    return 8.5 * this.view_S;
  }

  // Outer bounds of the whole bar (up button + track + thumb + down
  // button together), right-aligned a small margin in from the panel's
  // own right edge.
  float[] rolloutScrollbarOuterRect () {
    float w = this.rolloutScrollbarWidth();
    float x = this.cX + this.dX - w - 2 * this.view_S;
    float y = this.rolloutContentTopY;
    float h = this.rolloutContentBottomY - this.rolloutContentTopY;
    return new float[]{ x, y, w, h };
  }

  float[] rolloutScrollUpButtonRect () {
    float[] bar = this.rolloutScrollbarOuterRect();
    return new float[]{ bar[0], bar[1], bar[2], bar[2] }; // square: side length == bar width
  }

  float[] rolloutScrollDownButtonRect () {
    float[] bar = this.rolloutScrollbarOuterRect();
    float side = bar[2];
    return new float[]{ bar[0], bar[1] + bar[3] - side, side, side };
  }

  // The draggable/clickable track, i.e. the bar minus the up/down
  // buttons at either end.
  float[] rolloutScrollTrackRect () {
    float[] bar = this.rolloutScrollbarOuterRect();
    float side = bar[2];
    return new float[]{ bar[0], bar[1] + side, bar[2], max(0, bar[3] - 2 * side) };
  }

  float[] rolloutScrollThumbRect () {
    float[] track = this.rolloutScrollTrackRect();

    float visibleH = this.rolloutContentBottomY - this.rolloutContentTopY;
    float maxScroll = max(1, this.rolloutContentHeight - visibleH);

    float thumbH = min(track[3], max(20 * this.view_S, track[3] * (visibleH / this.rolloutContentHeight)));
    float travel = track[3] - thumbH;
    float thumbY = track[1] + travel * (this.rolloutScrollY / maxScroll);

    return new float[]{ track[0], thumbY, track[2], thumbH };
  }

  boolean rolloutNeedsScrollbar () {
    return this.rolloutContentHeight > (this.rolloutContentBottomY - this.rolloutContentTopY) + 0.5;
  }

  // A plain click on either arrow steps by roughly one row's worth - the
  // same 24*view_S pitch most rows in this file use for their own row
  // height (e.g. drawSceneExplorerRow()'s own h, or close to _Spinner()'s
  // own 20*view_S line pitch).
  void handleRolloutScrollButtonClicks (float[] up, float[] down) {
    if (this.editActive) return;

    float step = 24 * this.view_S;
    float visibleH = this.rolloutContentBottomY - this.rolloutContentTopY;
    float maxScroll = max(0, this.rolloutContentHeight - visibleH);

    if (isInside(X_clicked, Y_clicked, up[0], up[1], up[0] + up[2], up[1] + up[3])) {
      this.rolloutScrollY = constrain(this.rolloutScrollY - step, 0, maxScroll);
      X_clicked = -1;
      Y_clicked = -1;
      this.revise();
    } else if (isInside(X_clicked, Y_clicked, down[0], down[1], down[0] + down[2], down[1] + down[3])) {
      this.rolloutScrollY = constrain(this.rolloutScrollY + step, 0, maxScroll);
      X_clicked = -1;
      Y_clicked = -1;
      this.revise();
    }
  }

  // A click on the track above/below the thumb (not directly on it -
  // that's a drag start, left alone here and handled by
  // handleScrollDrag(), below) pages by one screenful - same "track vs
  // thumb" split as the StationPicker scrollbar's own handleTrackClick()
  // (mouseClicked.pde).
  void handleRolloutScrollTrackClick (float[] track, float[] thumb) {
    if (this.editActive) return;
    if (!isInside(X_clicked, Y_clicked, track[0], track[1], track[0] + track[2], track[1] + track[3])) return;
    if ((Y_clicked >= thumb[1]) && (Y_clicked <= thumb[1] + thumb[3])) return; // on the thumb itself

    float visibleH = this.rolloutContentBottomY - this.rolloutContentTopY;
    float maxScroll = max(0, this.rolloutContentHeight - visibleH);
    float page = max(1, visibleH - 24 * this.view_S);

    if (Y_clicked < thumb[1]) {
      this.rolloutScrollY = constrain(this.rolloutScrollY - page, 0, maxScroll);
    } else {
      this.rolloutScrollY = constrain(this.rolloutScrollY + page, 0, maxScroll);
    }

    X_clicked = -1;
    Y_clicked = -1;
    this.revise();
  }

  // Drags the scrollbar thumb - called directly from mouseDragged.pde
  // (mirroring handlePickListScrollDrag()'s own call there for the
  // StationPicker scrollbar's thumb), ahead of WIN3D/WORLD/STUDY's own
  // drag handling, so the same drag gesture is never also read as e.g.
  // panning WORLD underneath. Returns true if this drag is (or just
  // became) a thumb drag.
  boolean handleScrollDrag () {
    if (!this.include) return false;
    if (!this.rolloutNeedsScrollbar()) return false;

    if (!this.rolloutScrollThumbDragging) {
      if (dragging_started != 0) return false; // some other drag already claimed this gesture

      float[] thumb = this.rolloutScrollThumbRect();
      if (!isInside(pmouseX, pmouseY, thumb[0], thumb[1], thumb[0] + thumb[2], thumb[1] + thumb[3])) return false;

      this.rolloutScrollThumbDragging = true;
      dragging_started = 1;
      X_click1 = pmouseX;
      Y_click1 = pmouseY;
      this.rolloutScrollDrag_startMouseY = pmouseY;
      this.rolloutScrollDrag_startScrollY = this.rolloutScrollY;
    }

    float[] track = this.rolloutScrollTrackRect();
    float[] thumb = this.rolloutScrollThumbRect();

    float travel = track[3] - thumb[3];
    if (travel > 0) {
      float visibleH = this.rolloutContentBottomY - this.rolloutContentTopY;
      float maxScroll = max(1, this.rolloutContentHeight - visibleH);
      float scrollPerPixel = maxScroll / travel;

      float deltaY = mouseY - this.rolloutScrollDrag_startMouseY;
      float newScroll = this.rolloutScrollDrag_startScrollY + deltaY * scrollPerPixel;

      this.rolloutScrollY = constrain(newScroll, 0, maxScroll);
    }

    this.revise();
    return true;
  }

  // Scrolls in response to the mouse wheel, if this tab's content
  // actually needs scrolling and the mouse is over the panel - called
  // from mouseWheel.pde's own handleRolloutWheel(). Returns true if it
  // consumed the event, the same "did this claim it" convention as
  // StationPicker.handleWheel() (mouseClicked.pde).
  boolean handleWheel (float wheelValue) {
    if (!this.include) return false;
    if (!this.rolloutNeedsScrollbar()) return false;
    if (!isInside(X_clicked, Y_clicked, this.cX, this.rolloutContentTopY, this.cX + this.dX, this.rolloutContentBottomY)) return false;

    float visibleH = this.rolloutContentBottomY - this.rolloutContentTopY;
    float maxScroll = max(0, this.rolloutContentHeight - visibleH);
    if (maxScroll <= 0) return false;

    float step = 24 * this.view_S;
    this.rolloutScrollY = constrain(this.rolloutScrollY + ((wheelValue > 0) ? step : -step), 0, maxScroll);

    this.revise();
    return true;
  }

  // One arrow button's background + triangle - shared by the up and down
  // buttons (drawRolloutScrollbar(), below), which differ only in which
  // way the triangle points.
  void drawRolloutScrollArrowButton (float[] b, boolean pointingUp) {
    float bx = b[0], by = b[1], bw = b[2], bh = b[3];

    stroke(0);
    strokeWeight(1);
    fill(255);
    rect(bx, by, bw, bh);

    noStroke();
    fill(80);
    float cx = bx + 0.5 * bw;
    float pad = 0.25 * bw;
    if (pointingUp) {
      triangle(cx, by + pad, bx + pad, by + bh - pad, bx + bw - pad, by + bh - pad);
    } else {
      triangle(cx, by + bh - pad, bx + pad, by + pad, bx + bw - pad, by + pad);
    }
  }

  // Draws (and, like drawRenderViewportButton()/drawRenderSectionsButton()
  // just above, does its own click hit-testing inline) the whole
  // scrollbar - a no-op whenever the current tab's content fits without
  // scrolling, so it's simply not there the rest of the time. Must be
  // called unclipped and at Y_control's own unoffset value (draw() calls
  // this right after noClip() and right before undoing its own
  // Y_control -= rolloutScrollY, above) - this bar is the control FOR
  // that clip/offset, not part of the content it applies to.
  void drawRolloutScrollbar () {
    if (!this.rolloutNeedsScrollbar()) return;

    float[] up = this.rolloutScrollUpButtonRect();
    float[] down = this.rolloutScrollDownButtonRect();
    float[] track = this.rolloutScrollTrackRect();

    this.handleRolloutScrollButtonClicks(up, down);
    // Re-fetch the thumb AFTER the button clicks above (if any) have had
    // their chance to move rolloutScrollY, so a track click right below
    // judges "is this on the thumb" against where the thumb actually is
    // this frame, not where it was before those buttons ran.
    float[] thumb = this.rolloutScrollThumbRect();
    this.handleRolloutScrollTrackClick(track, thumb);
    thumb = this.rolloutScrollThumbRect(); // and again, in case the track click just moved it too

    pushStyle();

    this.drawRolloutScrollArrowButton(up, true);
    this.drawRolloutScrollArrowButton(down, false);

    noStroke();
    fill(230, 230);
    rect(track[0], track[1], track[2], track[3]);

    stroke(0);
    strokeWeight(1);
    fill(160);
    rect(thumb[0], thumb[1], thumb[2], thumb[3]);

    popStyle();
  }

  boolean Spinner (float x, float y, int update1, int update2, int update3, String caption, boolean v) {
    int min_v = 0;
    int max_v = 1;
    int stp_v = 1;
    int roundStep = Math.abs(stp_v);
    float newValue = (
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, v ? 1.0 : 0.0, (float) min_v, (float) max_v, (float) stp_v),
        roundStep
      )
    );
    if(v != (newValue > 0.5)) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue > 0.5;
  }

  int Spinner (float x, float y, int update1, int update2, int update3, String caption, int v) {
    int min_v = 0;
    int max_v = 1;
    int stp_v = 1;
    int roundStep = Math.abs(stp_v);
    int newValue = int(
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, (float) v, (float) min_v, (float) max_v, (float) stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  int Spinner (float x, float y, int update1, int update2, int update3, String caption, int v, int min_v, int max_v, int stp_v) {
    int roundStep = Math.abs(stp_v);
    int newValue = int(
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, (float) v, (float) min_v, (float) max_v, (float) stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  int Spinner (float x, float y, int update1, int update2, int update3, String caption, int v, int min_v, int max_v, int stp_v, int roundStep) {
    int newValue = int(
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, (float) v, (float) min_v, (float) max_v, (float) stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  int Spinner (float x, float y, int update1, int update2, int update3, String caption, float v, int min_v, int max_v, int stp_v, int roundStep) {
    int newValue = int(
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, v, (float) min_v, (float) max_v, (float) stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  float Spinner (float x, float y, int update1, int update2, int update3, String caption, float v, float min_v, float max_v, float stp_v, float roundStep) {
    float newValue = (
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, v, min_v, max_v, stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  float Spinner (float x, float y, int update1, int update2, int update3, String caption, float v, float min_v, float max_v, float stp_v) {
    float roundStep = Math.abs(stp_v);
    float newValue = (
      funcs.roundTo(
        this._Spinner(x, y, update1, update2, update3, caption, v, min_v, max_v, stp_v),
        roundStep
      )
    );
    if(v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  // Double-precision counterpart of the float Spinner(...) overloads
  // above, built for exactly two fields (valueModifier.pde's Location
  // Latitude/Longitude - see xmlHelpers.pde's XML_setLatLon header
  // comment for why those two need double at all) rather than by
  // promoting _Spinner() itself: _Spinner's own click/drag/button math
  // is inherently mouse-pixel/stp_v-grained, so it never needed more
  // than float, and reworking it in double would ripple into every
  // other numeric field in the app that reuses it. The one real
  // precision hazard this exists to close is architectural, not
  // _Spinner's fault: uiRollout.pde's own PARENT_LOCATION block calls
  // vm.locationLatitude(1)/vm.locationLongitude(1) and reassigns their
  // return straight back into the double locationLatitude/
  // locationLongitude globals EVERY FRAME the Location tab is drawn -
  // including frames where nothing was clicked, dragged, or typed. A
  // plain `(float) v` in, float Spinner(...) call, double-widen-back-
  // out round trip would silently re-truncate those globals to float
  // precision on every such idle frame, permanently erasing whatever
  // extra precision SETLATLON/double STATION storage just preserved -
  // this is exactly the bug the diagnostic round-trip test caught.
  //
  // The fix: only ever let a float-precision value escape this function
  // on a frame that actually changed something through the float-based
  // widget (a text-edit commit, a drag, a +/- button, or a bar click);
  // every other frame - the overwhelming majority - returns the
  // caller's own `v` completely untouched, so the per-frame reassignment
  // above is a true no-op rather than a creeping precision leak.
  //
  // - A text-edit commit is intercepted BEFORE calling _Spinner (which
  //   would otherwise Float.parseFloat() the typed text itself): the
  //   raw editText is captured here and re-parsed with
  //   Double.parseDouble, so typing "12.3456789" keeps all of it
  //   (xmlHelpers.pde's own 7-decimal scope) rather than whatever
  //   _Spinner's internal float parse would have kept.
  // - A drag/button/bar-click change (detected as "_Spinner's own
  //   float result differs from the float-narrowed v it was given")
  //   is inherently only as precise as a mouse pixel or stp_v step
  //   already was, so there's nothing extra to preserve there - it's
  //   widened back to double as-is, same as any other float Spinner.
  // - Rounding uses funcs.roundTo(double,double) (functions.pde), not
  //   the float roundTo the plain Spinner(...) overloads use, so a
  //   drag's landing value doesn't get re-truncated right back down
  //   either.
  //
  // Known, accepted minor gap: beginSpinnerEdit() (called from inside
  // _Spinner on first click into the box) still seeds the edit text
  // from formatSpinnerValue(float) - a 5-decimal display string, same
  // as every other field - so clicking in and committing with NO edit
  // at all re-commits that rounded text, same as it always would have.
  // Actually changing any digit and committing is unaffected: this
  // function always re-parses the CURRENT editText at commit time, not
  // whatever beginSpinnerEdit originally seeded it with.
  double SpinnerDouble (float x, float y, int update1, int update2, int update3, String caption, double v, double min_v, double max_v, double stp_v) {
    double roundStep = Math.abs(stp_v);

    boolean editingThisBefore = this.editActive && this.editCaption.equals(caption);
    boolean committingThisFrame = editingThisBefore && this.editCommit;
    String capturedEditText = committingThisFrame ? this.editText : null;

    float vAsFloat = (float) v;
    float floatResult = this._Spinner(x, y, update1, update2, update3, caption, vAsFloat, (float) min_v, (float) max_v, (float) stp_v);

    double newValue;

    if (committingThisFrame) {
      double typed = v;
      try {
        typed = Double.parseDouble(capturedEditText);
      }
      catch (Exception ex) {
        typed = v;
      }
      if (typed < min_v) typed = min_v;
      if (typed > max_v) typed = max_v;
      newValue = funcs.roundTo(typed, roundStep);
    } else if (floatResult == vAsFloat) {
      // Nothing changed this frame (the overwhelmingly common case,
      // including every idle frame the panel is just sitting open) -
      // echo the caller's own double back untouched rather than
      // _Spinner's necessarily float-narrowed copy of it.
      newValue = v;
    } else {
      // An actual drag/button/bar-click moved the value this frame -
      // only ever float-grained to begin with, nothing extra to keep.
      newValue = funcs.roundTo((double) floatResult, roundStep);
    }

    if (v != newValue) displayDirective(ACTION_HEAD + caption + " " + newValue);
    return newValue;
  }

  DecimalFormat df = new DecimalFormat("0.#####");

  String formatSpinnerValue (float value) {
    return df.format(value);
  }

  void beginSpinnerEdit (String caption, float value) {
    this.editActive = true;
    this.editCaption = caption;
    this.editText = this.formatSpinnerValue(value);
    this.editCursor = this.editText.length();
    this.editCommit = false;
    this.editIsText = false; // numeric - keyPressed()'s default/'-' cases restrict typed characters accordingly
    this.editStateChanged = true;
  }

  // Text-row counterpart of beginSpinnerEdit() above, used by
  // _SpinnerText() (below) instead - the only difference keyPressed()
  // actually cares about is editIsText, which is what lets it accept
  // letters/spaces/punctuation for a text row while keeping the numeric
  // Spinner()/_Spinner() family above digits-and-one-decimal-point-only.
  void beginSpinnerTextEdit (String caption, String value) {
    this.editActive = true;
    this.editCaption = caption;
    this.editText = value;
    this.editCursor = this.editText.length();
    this.editCommit = false;
    this.editIsText = true;
    this.editStateChanged = true;
  }

  float _Spinner (float x, float y, int update1, int update2, int update3, String caption, float v, float min_v, float max_v, float stp_v) {

    float new_value = v;

    if (new_value < min_v) new_value = min_v;
    if (new_value > max_v) new_value = max_v;

    float cx, cy, cr;
    float w1, w2, h, o, t_oW, t_oH;

    //w1 = 32.5 * UI_rollout.view_S;
    //w2 = 142.5 * UI_rollout.view_S;

    w1 = 100 * UI_rollout.view_S;
    w2 = 200 * UI_rollout.view_S;

    h = 13 * UI_rollout.view_S;
    o = 2 * UI_rollout.view_S;
    t_oW = h * UI_rollout.view_S / 8.0;
    t_oH = t_oW - 3; // move text 3 pixels down to display nicely

    Y_control += 20 * UI_rollout.view_S; //(h + 2 * o) * 1.25;

    this.spinnerOrderThisPass.add(caption);

    // --- Spinner text-edit -------------------------------------------------
    // Clicking the gray caption area on the left of the spinner (the part of
    // the control not covered by the white value box) enables direct
    // keyboard entry of this spinner's value. Only one spinner can be in
    // edit mode at a time; it is tracked by its caption string.
    boolean editingThis = this.editActive && this.editCaption.equals(caption);

    if (editingThis && this.editCommit) {

      float typed_value = v;
      try {
        typed_value = Float.parseFloat(this.editText);
      }
      catch (Exception ex) {
        typed_value = v;
      }

      new_value = typed_value;
      if (new_value < min_v) new_value = min_v;
      if (new_value > max_v) new_value = max_v;

      this.editActive = false;
      this.editCaption = "";
      this.editText = "";
      this.editCursor = 0;
      this.editCommit = false;

      editingThis = false;

      this.editStateChanged = true;

      UI_rollout.revise();
    }

    // Tab / Shift+Tab requested this spinner become the new edit target.
    if ((this.editPendingCaption != null) && this.editPendingCaption.equals(caption) && !editingThis) {

      this.beginSpinnerEdit(caption, new_value);
      this.editPendingCaption = null;

      editingThis = true;
    }

    if ((!this.editActive || editingThis) && (
      isInside(X_clicked, Y_clicked, x - w1 - w2 - o, y - (h / 2) - o, x - w1, y + (h / 2) + o) || // gray area
      isInside(X_clicked, Y_clicked, x - w1,          y - (h / 2), x,          y + (h / 2))        // bar area
    )) {
      if (mouseButton == LEFT) {
        if (!editingThis) {
          this.beginSpinnerEdit(caption, new_value);
          editingThis = true;
        }

        X_clicked = -1;
        Y_clicked = -1;
      }
    }
    // -------------------------------------------------------------------

    // --- Help text on hover/edit -----------------------------------------
    // valueModifierHelp (valueModifierHelp.pde) is keyed by this exact
    // spinner's own caption - the same string that identifies this
    // command when it's registered (valueModifier.pde's created == 0
    // branch). Shown in two cases:
    //   - editingThis: this spinner is the one currently being edited,
    //     whether that started by clicking it (just above) or by
    //     Tab/Shift+Tab focusing it (editPendingCaption, higher up this
    //     same method) - both routes set editingThis the same way, so
    //     checking it alone covers either. Not gated on mouse position at
    //     all, since Tab/Shift+Tab never moves the mouse.
    //   - otherwise, a plain hover: checked against the real mouse
    //     position (mouseX/mouseY), not X_clicked/Y_clicked - those track
    //     a not-yet-consumed click, reset to -1 once handled just above,
    //     and wouldn't reflect the mouse merely resting over the
    //     control. Covers the same combined gray-area+bar-area bounds as
    //     the edit-click check above, since the whole control (caption
    //     label included) is one spinner either way. Suppressed while a
    //     DIFFERENT spinner is being edited (!this.editActive), same as
    //     before - only one "what is this" conversation at a time.
    // valueModifierHelp can be null for the first few frames, before
    // build_valueModifierHelp() runs (drawInitialFrames.pde) - checked
    // defensively rather than assuming draw() is never reached before it.
    if (valueModifierHelp != null && valueModifierHelp.containsKey(caption) && (
      editingThis ||
      (!this.editActive && (
        isInside(mouseX, mouseY, x - w1 - w2 - o, y - (h / 2) - o, x - w1, y + (h / 2) + o) ||
        isInside(mouseX, mouseY, x - w1,          y - (h / 2), x,          y + (h / 2))
      ))
    )) {
      // Bounds appended from min_v/max_v - this exact call's own spinner
      // parameters, not a separately-authored fact - so they can never
      // drift from what the spinner itself actually clamps to and what
      // the matching command-line action actually validates against
      // (both ultimately the same s1/s2 literals in valueModifier.pde).
      // "to", not an en/em dash, since several commands have a negative
      // min_v (e.g. Longitude's -180) - a dash there would read as part
      // of the number ("-180–180"), not a separator. formatSpinnerValue()
      // is the same formatter the spinner's own displayed value uses, so
      // the bounds match its formatting (int vs. decimal) exactly.
      this.pendingSpinnerHintText = valueModifierHelp.get(caption) +
        " (" + this.formatSpinnerValue(min_v) + " to " + this.formatSpinnerValue(max_v) + ")";
    }
    // -------------------------------------------------------------------

    strokeWeight(0);
    stroke(0);
    fill(0);
    rect(x + o, y - (h / 2) - o, 0.5 * (h + 2 * o), 0.5 * (h + 2 * o));
    rect(x + o, y - (h / 2) - o + 0.5 * (h + 2 * o), 0.5 * (h + 2 * o), 0.5 * (h + 2 * o));
    stroke(255);
    fill(255);
    cx = x + o + 0.25 * (h + 2 * o);
    cy = y - (h / 2) - o + 0.25 * (h + 2 * o);
    cr = 0.25 * (h + 2 * o);
    triangle(cx + cr * funcs.cos_ang(270), cy + 0.75 * cr * funcs.sin_ang(270), cx + 0.75 * cr * funcs.cos_ang(30), cy + 0.75 * cr * funcs.sin_ang(30), cx + 0.75 * cr * funcs.cos_ang(150), cy + 0.75 * cr * funcs.sin_ang(150));

    if (!this.editActive && isInside(X_clicked, Y_clicked, cx - cr, cy - cr, cx + cr, cy + cr)) {
      if (mouseButton == LEFT) {

        if (stp_v < 0) {
          new_value *= abs(stp_v);
        } else {
          new_value += abs(stp_v);
        }
      } else if (mouseButton == RIGHT) {

        new_value = max_v;
      }
    }

    cy += 2 * cr;
    triangle(cx + cr * funcs.cos_ang(90), cy + 0.75 * cr * funcs.sin_ang(90), cx + 0.75 * cr * funcs.cos_ang(210), cy + 0.75 * cr * funcs.sin_ang(210), cx + 0.75 * cr * funcs.cos_ang(330), cy + 0.75 * cr * funcs.sin_ang(330));

    if (!this.editActive && isInside(X_clicked, Y_clicked, cx - cr, cy - cr, cx + cr, cy + cr)) {

      if (mouseButton == LEFT) {

        if (stp_v < 0) {
          new_value /= abs(stp_v);
        } else {
          new_value -= abs(stp_v);
        }
      } else if (mouseButton == RIGHT) {

        new_value = min_v;
      }
    }

    if (new_value < min_v) new_value = min_v;
    if (new_value > max_v) new_value = max_v;



    strokeWeight(0);
    if (editingThis) {
      stroke(255, 127, 0);
      fill(255, 127, 0);
    } else {
      stroke(191);
      fill(191);
    }
    rect(x - (w1 + w2) - o, y - (h / 2) - o, (w1 + w2) + 2 * o, h + 2 * o);

    stroke(255);
    fill(255);
    rect(x - w1, y - (h / 2), w1, h);

    float q = 0;

    if (max_v - min_v > 0.001) {
      q = (new_value - min_v) / (max_v - min_v);
    }

    if (!this.editActive && isInside(X_clicked, Y_clicked, x - w1, y - (h / 2), x, y + (h / 2))) {
      if (mouseButton == RIGHT) { // change value by right click over the bar
        q = 1;

        if (max_v - min_v > 0.001) {
          q = (X_clicked - (x - w1)) / w1;
        }

        new_value = min_v + q * (max_v - min_v);

        if (new_value < min_v) new_value = max_v;
        if (new_value > max_v) new_value = min_v;

        UI_rollout.revise();
      }
    }

    strokeWeight(0);
    stroke(191, 255, 191);
    fill(191, 255, 191);
    rect(x - w1, y - (h / 2), q * w1, h);


    strokeWeight(2);
    stroke(0);
    noFill();
    rect(x - w1, y - (h / 2), w1, h);

    strokeWeight(0);
    stroke(0);
    fill(0);
    textSize(1.0 * h);

    if (editingThis) {

      textAlign(LEFT, CENTER);
      String textWithCursor = this.editText.substring(0, this.editCursor) + "|" + this.editText.substring(this.editCursor);
      text(textWithCursor, x - w1 + t_oW, y - t_oH);
    } else {

      textAlign(RIGHT, CENTER);
      text(this.formatSpinnerValue(new_value), x - t_oW, y - t_oH);
    }


    strokeWeight(0);
    stroke(0);
    fill(0);
    //textSize(1.0 * h);
    textSize(0.85 * h);
    //textAlign(RIGHT, CENTER); text(caption + ":", x - w1 - t_oW, y - t_oH);
    textAlign(LEFT, CENTER);
    text(caption + ":", x - w1 - w2 + t_oW, y - t_oH);

    if (new_value != v) {
      reviseByUpdateFlags(update1, update2, update3);
    }

    return new_value;
  }

  // Shows valueModifier.pde's help text (valueModifierHelp.pde) in the
  // console bar's own hint line for whichever spinner was hovered or
  // being edited during THIS draw() pass, if any - see _Spinner's own
  // "Help text on hover/edit" comment, which sets pendingSpinnerHintText.
  // Called once, from draw()'s own tail. Mirrors uiMenuBar.pde's own
  // showMenuItemHint()/clearMenuItemHintIfShown() pair exactly, for the
  // same two reasons documented there:
  //   - pushStyle()/popStyle() around UI_consoleBar.drawDirective()/
  //     drawEmptyDirective(), since both set the hint line's textSize/
  //     textAlign/fill and never restore them themselves - without this,
  //     the console bar's own (larger) hint textSize would leak into
  //     whatever this panel draws next, compounding on every hover.
  //   - no UI_consoleBar.revise() anywhere here: applyRolloutUpdate()
  //     (this class's own caller) runs before draw_UI_layers() within
  //     the same frame, so marking the console bar for update here would
  //     just have its own draw() repaint over this immediately after,
  //     same reasoning showMenuItemHint() gives for omitting it there.
  //   - rolloutHintCurrentlyShown tracks whether the line currently
  //     showing is ours, so the "nothing matched this pass" branch only
  //     ever blanks a hint we put up - never a real command's own
  //     directive line (runScript.pde) or a menu-item hint, whichever
  //     happened to already be showing.
  //
  // One more thing this has to do: UI_rollout.draw() (this method's own
  // caller, by way of draw()'s tail) only ever runs when applyRolloutUpdate()
  // finds this.update already true (see that file's own guard), and plain
  // mouse hover never sets it - confirmed against mouseMoved.pde, which
  // only ever revises UI_menuBar. So a long enough hint's horizontal
  // auto-scroll (UI_consoleBar.drawDirective()'s own "Horizontal
  // auto-scroll" comment) would freeze mid-cycle the instant nothing
  // else happens to revise() this panel - looking broken, not paused.
  // this.revise(), guarded by UI_consoleBar.isScrollAnimating(), re-arms
  // exactly one more frame for exactly as long as that scroll is still
  // actually in progress (the initial pause included) - never once it's
  // finished holding at the end, and never at all for a hint that
  // already fit on one line to begin with.
  void showOrClearSpinnerHelpHint () {
    if (this.pendingSpinnerHintText != null) {
      pushStyle();
      UI_consoleBar.drawDirective(this.pendingSpinnerHintText, false);
      popStyle();
      this.rolloutHintCurrentlyShown = true;
      if (UI_consoleBar.isScrollAnimating()) this.revise();
    } else if (this.rolloutHintCurrentlyShown) {
      pushStyle();
      UI_consoleBar.drawEmptyDirective();
      popStyle();
      this.rolloutHintCurrentlyShown = false;
    }
  }

  // ===================================================================
  // PARENT_EXTRA_PARAMS - view/edit the single currently-selected
  // entity's extraParams (extraParamsHelpers.pde/extraParamsPath.pde/
  // extraParamsSelection.pde). See that planning discussion for the
  // locked shape of this: single-entity scope, one row per top-level key,
  // a per-row level control (reusing the plain int Spinner() below
  // unmodified) that reveals an object-valued key's own children as
  // further rows capped at that one extra level, and a remove button per
  // row styled like hover.pde's own pinned-hover-box close button.
  // Every edit is dispatched as EXTRAPARAMS.SET/EXTRAPARAMS.REMOVE
  // through runScriptLine() - the same command a user could type by hand
  // - rather than writing into extraParams directly from here, so the
  // console log/history always shows a faithful record of every edit
  // made through this panel too.
  // ===================================================================

  // Text-edit commit flag for _SpinnerText() below - set at most once
  // per draw() pass (reset at its top, alongside editStateChanged/
  // spinnerOrderThisPass), read and cleared immediately by whichever
  // drawExtraParams*() call just drew the row that committed. Carries
  // the committed text itself, verbatim - no float parsing, unlike
  // _Spinner()'s own editCommit handling.
  boolean textEditJustCommitted = false;
  String textEditCommittedValue = "";

  // Wraps text into however many lines fit within maxWidth, appending
  // each line's text to outLines and that line's own start offset
  // (within the ORIGINAL, unwrapped string) to outStarts in lockstep -
  // the offsets are what let _SpinnerText() below place its "|" cursor
  // marker on the right wrapped line while editing, not just at the end.
  // A real embedded newline (a decoded JSON "\n") always starts a fresh
  // line of its own first; within each such segment, text is then
  // character-wrapped (not word-wrapped) to fit maxWidth, since a
  // compact JSON blob - this widget's single longest-running case,
  // PARENT_EXTRA_PARAMS's own object-valued rows - has no spaces at all
  // for a word-wrap to ever break on.
  void wrapTextLines (String text, float maxWidth, ArrayList<String> outLines, ArrayList<Integer> outStarts) {
    String[] rawLines = text.split("\n", -1);
    int globalOffset = 0;
    for (String raw : rawLines) {
      if (raw.length() == 0) {
        outLines.add("");
        outStarts.add(globalOffset);
      } else {
        int start = 0;
        while (start < raw.length()) {
          int end = start + 1;
          while (end <= raw.length() && textWidth(raw.substring(start, end)) <= maxWidth) end++;
          end--; // step back to the last length that still fit
          if (end <= start) end = start + 1; // always make progress, even if a single character alone is wider than maxWidth
          if (end > raw.length()) end = raw.length();
          outLines.add(raw.substring(start, end));
          outStarts.add(globalOffset + start);
          start = end;
        }
      }
      globalOffset += raw.length() + 1; // +1 for the "\n" this rawLine was split off of (harmless once past the real string's own length - nothing reads an offset that far)
    }
    if (outLines.size() == 0) { outLines.add(""); outStarts.add(0); }
  }

  // Finds which wrapped line a character offset (an editCursor position
  // into the ORIGINAL unwrapped string) falls on, given that line's own
  // wrapTextLines() output - shared by _SpinnerText() (to place the "|"
  // marker) and dispatchEditKey()'s Up/Down handling (to know which line
  // the cursor is leaving and compute its column within it).
  //
  // Every line's own end position matches inclusively (cursor <= lineEnd),
  // not just the overall-last line's. wrapTextLines() consumes each real
  // "\n" as a 1-character gap between two lines - it belongs to neither
  // line's own text, so a cursor sitting exactly on it (reachable by
  // ordinary Left/Right movement, not just Up/Down, any time the value
  // has an embedded newline) falls in the gap between lineEnd of the
  // line before it and lineStart of the line after, which is 1 higher.
  // Matching only the LAST line inclusively left every such gap
  // unmatched, falling through to the wrong line entirely and handing
  // back a column that could be deeply negative - the direct cause of a
  // StringIndexOutOfBoundsException two frames down this function's
  // callers. Matching every line inclusively closes every gap (a cursor
  // on a wrap boundary between two sub-lines of the same source line,
  // where lineEnd(i) == lineStart(i+1), now simply resolves to the
  // earlier of the two - an ordinary, harmless rendering choice, not a
  // second gap, since that boundary carries no consumed character).
  int spinnerTextLineIndexForCursor (ArrayList<Integer> lineStarts, ArrayList<String> lines, int cursor) {
    int idx = lines.size() - 1;
    for (int li = 0; li < lines.size(); li++) {
      int lineStart = lineStarts.get(li);
      int lineEnd = lineStart + lines.get(li).length();
      if (cursor >= lineStart && cursor <= lineEnd) {
        idx = li;
        break;
      }
    }
    return idx;
  }

  // At most this many wrapped lines are ever drawn for one _SpinnerText()
  // row at once; a longer value scrolls within that window instead of
  // growing the row without bound. 3 keeps a handful of rows, and their
  // remove buttons and level controls, all visible together on one
  // screen even when several hold long JSON blobs.
  int spinnerTextMaxVisibleLines = 3;

  // Per-row (keyed by caption, same key _SpinnerText()'s caller already
  // uses for extraParamsRowLevel) first-visible-wrapped-line index, so
  // each row remembers its own scroll position across frames
  // independently of whichever row is currently being edited.
  HashMap<String,Integer> spinnerTextScroll = new HashMap<String,Integer>();

  // _SpinnerText()'s own fixed line height and the pixel width its value
  // text wraps within - factored out so dispatchEditKey()'s Up/Down
  // handling (below) can re-wrap this.editText itself, from scratch,
  // every time it needs to know which line the cursor is on. An earlier
  // version instead cached _SpinnerText()'s own wrap for dispatchEditKey
  // to reuse, but that cache was only refreshed when a row actually drew
  // itself in edit mode - stale for the rest of the very frame a click
  // first put a (possibly much shorter) row into edit mode, since the
  // click is handled further down in the same _SpinnerText() call than
  // where the wrap/cache used to be computed. An Up/Down press in that
  // window reused a previous row's offsets against the new row's text
  // and could send editCursor miles outside it. Recomputing fresh here
  // is a little more work per keypress, but it can never disagree with
  // the text it's actually moving a cursor through.
  float spinnerTextLineHeight () {
    return 13 * UI_rollout.view_S;
  }

  float spinnerTextWrapWidth () {
    float w1 = 100 * UI_rollout.view_S;
    float lineH = spinnerTextLineHeight();
    float t_oW = lineH * UI_rollout.view_S / 8.0;
    return w1 - 2 * t_oW;
  }

  // The first wrapped line's own vertical center, for whichever row
  // _SpinnerText() (below) just drew - read by drawExtraParamsSelectedEntityTab()/
  // drawExtraParamsBulkEditPanel() right after each call to align that row's remove button (and, for
  // an object-valued row, the level-control Spinner right after it)
  // with the row's TOP line, regardless of how many further lines a
  // long value wrapped into beneath it. Same single-flag-per-call shape
  // textEditJustCommitted already uses, just read unconditionally
  // instead of only on a commit.
  float lastSpinnerTextRowFirstLineY = 0;

  // The "text" sibling to the numeric Spinner()/_Spinner() family above:
  // same shared click-to-edit state (editActive/editCaption/editText/
  // editCursor/editCommit), so Tab/Shift+Tab/Esc/Enter (keyPressed(),
  // above) already work on it unmodified - but none of _Spinner()'s
  // numeric-only machinery (no min/max clamping, no DecimalFormat, no
  // Float.parseFloat on commit), and, unlike _Spinner(), a variable
  // number of wrapped display lines capped at spinnerTextMaxVisibleLines
  // and scrollable (mouse-wheel-style up/down arrows, reusing _Spinner's
  // own triangle-button look) rather than a single fixed-height one - a
  // long value (a compact JSON blob especially) would otherwise run off
  // the edge of the box, or grow the row without bound and push every
  // row below it off-screen. caption doubles as both the Tab-order key
  // and, for every PARENT_EXTRA_PARAMS row, the exact dotted path
  // EXTRAPARAMS.SET/REMOVE would also take for that same row - so what's
  // shown here is always what could be typed on the command line too.
  String _SpinnerText (float x, float topY, String caption, String v) {
    return this._SpinnerText(x, topY, caption, v, false);
  }

  // darker: true for a row drawn as one of an expanded PARENT_EXTRA_PARAMS
  // key's own children - same gray as extraParamsLevelToggle()'s own row
  // above them, so the toggle and the child rows it reveals read as one
  // visually grouped cluster rather than each blending into the plain
  // top-level rows around them.
  String _SpinnerText (float x, float topY, String caption, String v, boolean darker) {
    return this._SpinnerText(x, topY, caption, v, darker, null);
  }

  // placeholder: shown in place of the (otherwise blank) value box, in
  // gray rather than this row's usual black text, whenever the row is
  // both empty and not currently being edited - a hint at the format to
  // type, same idea as an HTML input's own placeholder text. Clicking in
  // to edit still starts from the real (empty) v, same as always, not
  // from this text - it is purely a display-time stand-in, never part of
  // the actual value or of what beginSpinnerTextEdit() starts editing
  // from.
  String _SpinnerText (float x, float topY, String caption, String v, boolean darker, String placeholder) {
    return this._SpinnerText(x, topY, caption, v, darker, false, placeholder);
  }

  // green: this row's own caption/value background uses the same light
  // green (191, 255, 191) extraParamsLevelToggle()'s own value-fill bar
  // does, instead of the plain 191/140 gray every other row gets - for
  // the "+ Add" row specifically, to set it apart as the one row here
  // that creates something rather than showing/editing an existing key.
  String _SpinnerText (float x, float topY, String caption, String v, boolean darker, boolean green, String placeholder) {

    float w1 = 100 * UI_rollout.view_S;
    float w2 = 200 * UI_rollout.view_S;
    float lineH = this.spinnerTextLineHeight();
    float lineGap = 2 * UI_rollout.view_S;
    float o = 2 * UI_rollout.view_S;
    float t_oW = lineH * UI_rollout.view_S / 8.0;
    float t_oH = t_oW - 3;
    float wrapWidth = this.spinnerTextWrapWidth();

    this.spinnerOrderThisPass.add(caption);

    boolean editingThis = this.editActive && this.editCaption.equals(caption);
    String displayValue = v;

    if (editingThis && this.editCommit) {

      this.textEditJustCommitted = true;
      this.textEditCommittedValue = this.editText;

      this.editActive = false;
      this.editCaption = "";
      this.editText = "";
      this.editCursor = 0;
      this.editCommit = false;

      editingThis = false;
      this.editStateChanged = true;

      UI_rollout.revise();
    }

    if ((this.editPendingCaption != null) && this.editPendingCaption.equals(caption) && !editingThis) {
      this.beginSpinnerTextEdit(caption, v);
      this.editPendingCaption = null;
      editingThis = true;
    }

    String liveText = editingThis ? this.editText : v;

    textSize(1.0 * lineH); // textWidth() below measures against whatever size is currently set - match the size actually drawn further down
    ArrayList<String> lines = new ArrayList<String>();
    ArrayList<Integer> lineStarts = new ArrayList<Integer>();
    wrapTextLines(liveText, wrapWidth, lines, lineStarts);
    int totalLines = lines.size();

    // Which wrapped line the cursor currently falls in, and at what
    // offset within that line's own text, so the "|" marker lands in
    // the right place once the value wraps across more than one line -
    // not just always at the end.
    int cursorLineIndex = totalLines - 1;
    int cursorLocalOffset = lines.get(cursorLineIndex).length();
    if (editingThis) {
      cursorLineIndex = spinnerTextLineIndexForCursor(lineStarts, lines, this.editCursor);
      cursorLocalOffset = this.editCursor - lineStarts.get(cursorLineIndex);
    }

    // Cap the drawn window to spinnerTextMaxVisibleLines, scrolling
    // instead of growing the row without bound. A row currently being
    // edited auto-scrolls to keep the cursor's own line in view; any row
    // (editing or not) also remembers a scroll position a person set
    // with the up/down arrow buttons below.
    int maxScroll = max(0, totalLines - this.spinnerTextMaxVisibleLines);
    int scrollOffset = this.spinnerTextScroll.containsKey(caption) ? this.spinnerTextScroll.get(caption) : 0;
    if (scrollOffset > maxScroll) scrollOffset = maxScroll;
    if (scrollOffset < 0) scrollOffset = 0;
    if (editingThis) {
      if (cursorLineIndex < scrollOffset) scrollOffset = cursorLineIndex;
      else if (cursorLineIndex > scrollOffset + this.spinnerTextMaxVisibleLines - 1) scrollOffset = cursorLineIndex - this.spinnerTextMaxVisibleLines + 1;
    }

    int visibleCount = min(totalLines, this.spinnerTextMaxVisibleLines);
    float boxHeight = visibleCount * lineH + (visibleCount - 1) * lineGap;
    this.lastSpinnerTextRowFirstLineY = topY + o + lineH / 2.0;

    Y_control = topY + boxHeight + 2 * o + 7 * UI_rollout.view_S; // the 7*view_S breathing-room term matches the old fixed single-line pitch (20*view_S total) when there's exactly one visible line

    if ((!this.editActive || editingThis) && (
      isInside(X_clicked, Y_clicked, x - w1 - w2 - o, topY, x - w1, topY + boxHeight + 2 * o) ||
      isInside(X_clicked, Y_clicked, x - w1,          topY, x,     topY + boxHeight + 2 * o)
    )) {
      if (mouseButton == LEFT) {
        if (!editingThis) {
          this.beginSpinnerTextEdit(caption, v);
          editingThis = true;
        }
        X_clicked = -1;
        Y_clicked = -1;
      }
    }

    strokeWeight(0);
    if (editingThis) {
      stroke(255, 127, 0);
      fill(255, 127, 0);
    } else if (green) {
      stroke(191, 255, 191);
      fill(191, 255, 191);
    } else if (darker) {
      stroke(140);
      fill(140);
    } else {
      stroke(191);
      fill(191);
    }
    rect(x - (w1 + w2) - o, topY, (w1 + w2) + 2 * o, boxHeight + 2 * o);

    stroke(255);
    fill(255);
    rect(x - w1, topY + o, w1, boxHeight);

    strokeWeight(2);
    stroke(0);
    noFill();
    rect(x - w1, topY + o, w1, boxHeight);

    // Up/down scroll arrow buttons, drawn and hit-tested exactly like
    // _Spinner()'s own value-stepper arrows (same stacked-square-plus-
    // triangle look, same position just right of the value box at
    // x+o), only shown once the value actually has more wrapped lines
    // than fit in the window. Sized to one line's own height - same
    // scale _Spinner() uses regardless of how many lines are showing -
    // not the whole (up to spinnerTextMaxVisibleLines-tall) box, which
    // would blow the buttons up to several times that size. Centered on
    // the box's own middle line rather than pinned to its top: the
    // remove "x" button (drawExtraParamsRemoveButton(), called by the
    // caller right after this) is itself centered on the row's FIRST
    // line, so a top-anchored pair of arrows would sit right on top of
    // it; the middle line is clear of that.
    if (totalLines > this.spinnerTextMaxVisibleLines) {
      float arrSize = lineH + 2 * o;
      float ax = x + o;
      float ay = topY + o + (boxHeight / 2.0) - (arrSize / 2.0);

      strokeWeight(0);
      stroke(0);
      fill(0);
      rect(ax, ay, 0.5 * arrSize, 0.5 * arrSize);
      rect(ax, ay + 0.5 * arrSize, 0.5 * arrSize, 0.5 * arrSize);

      stroke(255);
      fill(255);
      float acx = ax + 0.25 * arrSize;
      float acyUp = ay + 0.25 * arrSize;
      float acr = 0.25 * arrSize;
      triangle(acx + acr * funcs.cos_ang(270), acyUp + 0.75 * acr * funcs.sin_ang(270), acx + 0.75 * acr * funcs.cos_ang(30), acyUp + 0.75 * acr * funcs.sin_ang(30), acx + 0.75 * acr * funcs.cos_ang(150), acyUp + 0.75 * acr * funcs.sin_ang(150));

      float acyDown = acyUp + 0.5 * arrSize;
      triangle(acx + acr * funcs.cos_ang(90), acyDown + 0.75 * acr * funcs.sin_ang(90), acx + 0.75 * acr * funcs.cos_ang(210), acyDown + 0.75 * acr * funcs.sin_ang(210), acx + 0.75 * acr * funcs.cos_ang(330), acyDown + 0.75 * acr * funcs.sin_ang(330));

      if (isInside(X_clicked, Y_clicked, ax, ay, ax + 0.5 * arrSize, ay + 0.5 * arrSize) && (mouseButton == LEFT)) {
        if (scrollOffset > 0) scrollOffset--;
        X_clicked = -1;
        Y_clicked = -1;
      } else if (isInside(X_clicked, Y_clicked, ax, ay + 0.5 * arrSize, ax + 0.5 * arrSize, ay + arrSize) && (mouseButton == LEFT)) {
        if (scrollOffset < maxScroll) scrollOffset++;
        X_clicked = -1;
        Y_clicked = -1;
      }
    }

    this.spinnerTextScroll.put(caption, scrollOffset);

    strokeWeight(0);
    stroke(0);
    fill(0);
    textSize(1.0 * lineH);
    textAlign(LEFT, CENTER);

    for (int vi = 0; vi < visibleCount; vi++) {
      int li = scrollOffset + vi;
      float lineCenterY = topY + o + vi * (lineH + lineGap) + lineH / 2.0;
      String lineText = lines.get(li);
      if (editingThis && li == cursorLineIndex) {
        lineText = lineText.substring(0, cursorLocalOffset) + "|" + lineText.substring(cursorLocalOffset);
      }
      text(lineText, x - w1 + t_oW, lineCenterY - t_oH);
    }

    // v is empty (so the loop above drew nothing) and this row isn't
    // being edited - show the placeholder, in gray rather than this
    // row's usual black, as a hint at what to type rather than an
    // actual value. v itself - what editing would actually start
    // from - is untouched.
    if (!editingThis && v.equals("") && placeholder != null && !placeholder.equals("")) {
      strokeWeight(0);
      stroke(127);
      fill(127);
      textSize(1.0 * lineH);
      textAlign(LEFT, CENTER);
      text(placeholder, x - w1 + t_oW, this.lastSpinnerTextRowFirstLineY - t_oH);
    }

    if (editingThis) displayValue = this.editText;

    strokeWeight(0);
    stroke(0);
    fill(0);
    textSize(0.85 * lineH);
    textAlign(LEFT, CENTER);
    text(caption + ":", x - w1 - w2 + t_oW, this.lastSpinnerTextRowFirstLineY - t_oH);

    return displayValue;
  }

  // {x,y,w,h} of a row's remove ("x") button - same look hover.pde's own
  // pinned-hover-box close button uses (drawHoverCloseButton(), and that
  // file's own hoverCloseButtonSize/hoverCloseButtonGap constants). x is
  // the row's own left-anchor x (the same value passed as _SpinnerText()'s
  // own x parameter), so the button lands in the SAME column as that
  // row's up/down scroll arrows (just right of the value box, at x+o,
  // _SpinnerText()'s own arrow placement) rather than off on the panel's
  // far right edge - stacked directly above them instead of nowhere near
  // them. One function for both drawing and hit-testing, same reasoning
  // as hover.pde's own hoverCloseButtonRect(): the drawn button and the
  // clickable area can never drift apart.
  float[] extraParamsRemoveButtonRect (float x, float y) {
    float size = hoverCloseButtonSize;
    float o = 2 * this.view_S; // matches _SpinnerText()'s own "o" - the gap its scroll arrows sit at (x+o) too
    float bx = x + o;
    float yy = y - size / 2;
    return new float[]{ bx, yy, size, size };
  }

  void drawExtraParamsRemoveButton (float x, float y) {
    float[] btn = extraParamsRemoveButtonRect(x, y);
    float bx = btn[0], by = btn[1], bw = btn[2], bh = btn[3];

    stroke(0);
    strokeWeight(1);
    fill(63, 191, 63); // same green hover.pde's drawHoverCloseButton() uses
    rect(bx, by, bw, bh);

    float pad = bw * 0.25;
    strokeWeight(3);
    stroke(255); // white "x", same as hover.pde's own close button
    line(bx + pad, by + pad, bx + bw - pad, by + bh - pad);
    line(bx + bw - pad, by + pad, bx + pad, by + bh - pad);
  }

  // Checked by drawExtraParamsSelectedEntityTab()/drawExtraParamsBulkEditPanel()
  // BEFORE handing that row's click to
  // _SpinnerText() - same ordering mouseClicked.pde's own check against
  // hover.pde's hoverPointAtCloseButton() keeps ahead of placing a new
  // hover pin, so a click meant to remove a row can never be misread as
  // a click into the text field sitting right behind it.
  boolean extraParamsRemoveButtonClicked (float x, float y) {
    float[] btn = extraParamsRemoveButtonRect(x, y);
    return isInside(X_clicked, Y_clicked, btn[0], btn[1], btn[0] + btn[2], btn[1] + btn[3]);
  }

  // A lightweight 0/1 toggle for PARENT_EXTRA_PARAMS's own per-row
  // expand/collapse control (extraParamsRowLevel, below) - same
  // caption/value-box look _Spinner() uses (and, like it, Tab/Shift+Tab/
  // Esc/Enter-editable and typeable via the shared numeric keyPressed()
  // path - beginSpinnerEdit() leaves editIsText false), but with only
  // ONE arrow button, at the exact size and position of _Spinner()'s own
  // down arrow (the bottom half of its usual stacked up/down pair) -
  // nothing is drawn where the up arrow would otherwise go, above it. A
  // control that only ever holds two values doesn't need separate
  // increment/decrement buttons, since there's nowhere else for either
  // one to go but the other value; a right-click, like _Spinner()'s own
  // down arrow, also just flips it - there's no separate "jump to
  // minimum" distinct from that here.
  int extraParamsLevelToggle (float x, float y, String caption, int level) {

    float w1 = 100 * UI_rollout.view_S;
    float w2 = 200 * UI_rollout.view_S;
    float h = 13 * UI_rollout.view_S;
    float o = 2 * UI_rollout.view_S;
    float t_oW = h * UI_rollout.view_S / 8.0;
    float t_oH = t_oW - 3;

    Y_control += 20 * UI_rollout.view_S;

    this.spinnerOrderThisPass.add(caption);

    int newLevel = level;

    boolean editingThis = this.editActive && this.editCaption.equals(caption);

    if (editingThis && this.editCommit) {

      int typedValue = level;
      try {
        typedValue = Math.round(Float.parseFloat(this.editText));
      } catch (Exception ex) {
        typedValue = level;
      }
      newLevel = typedValue;

      this.editActive = false;
      this.editCaption = "";
      this.editText = "";
      this.editCursor = 0;
      this.editCommit = false;

      editingThis = false;
      this.editStateChanged = true;

      UI_rollout.revise();
    }

    if ((this.editPendingCaption != null) && this.editPendingCaption.equals(caption) && !editingThis) {
      this.beginSpinnerEdit(caption, level);
      this.editPendingCaption = null;
      editingThis = true;
    }

    if ((!this.editActive || editingThis) && (
      isInside(X_clicked, Y_clicked, x - w1 - w2 - o, y - (h / 2) - o, x - w1, y + (h / 2) + o) ||
      isInside(X_clicked, Y_clicked, x - w1,          y - (h / 2), x,          y + (h / 2))
    )) {
      if (mouseButton == LEFT) {
        if (!editingThis) {
          this.beginSpinnerEdit(caption, level);
          editingThis = true;
        }
        X_clicked = -1;
        Y_clicked = -1;
      }
    }

    // _Spinner()'s own value bar accepts a right click anywhere over it,
    // not just on its arrows ("change value by right click over the
    // bar"), landing on whatever value the click's own position along
    // the bar works out to (q = fraction across the bar, 0 at the left
    // edge to 1 at the right) - this mirrors that for the value box
    // here, since "right click on the right half of the level spinner"
    // (the original ask) reads as this box, the control's visually
    // obvious right side, not the much smaller arrow button further
    // right still. This toggle only has the two states 0/1 rather than
    // a continuous range, so instead of _Spinner()'s own proportional
    // q * (max_v - min_v) it just splits the box at its own midpoint:
    // right click on the left half sets 0, right click on the right
    // half sets 1 - same two-way split q itself would land on here.
    if (!this.editActive && isInside(X_clicked, Y_clicked, x - w1, y - (h / 2), x, y + (h / 2))) {
      if (mouseButton == RIGHT) {
        newLevel = (X_clicked < x - w1 / 2.0) ? 0 : 1;
        X_clicked = -1;
        Y_clicked = -1;
      }
    }

    // Same size and position as _Spinner()'s own down arrow (the bottom
    // half of its stacked up/down pair, below) - just that one square,
    // with nothing drawn above it where the up arrow would otherwise go.
    strokeWeight(0);
    stroke(0);
    fill(0);
    rect(x + o, y - (h / 2) - o + 0.5 * (h + 2 * o), 0.5 * (h + 2 * o), 0.5 * (h + 2 * o));

    stroke(255);
    fill(255);
    float cx = x + o + 0.25 * (h + 2 * o);
    float cy = y - (h / 2) - o + 0.75 * (h + 2 * o);
    float cr = 0.25 * (h + 2 * o);
    triangle(cx + cr * funcs.cos_ang(90), cy + 0.75 * cr * funcs.sin_ang(90), cx + 0.75 * cr * funcs.cos_ang(210), cy + 0.75 * cr * funcs.sin_ang(210), cx + 0.75 * cr * funcs.cos_ang(330), cy + 0.75 * cr * funcs.sin_ang(330));

    if (!this.editActive && isInside(X_clicked, Y_clicked, x + o, y - (h / 2) - o + 0.5 * (h + 2 * o), x + o + 0.5 * (h + 2 * o), y - (h / 2) - o + (h + 2 * o))) {
      if (mouseButton == LEFT) {
        newLevel = (level == 0) ? 1 : 0;
      } else if (mouseButton == RIGHT) {
        // Same convention _Spinner()'s own arrows use - right-click jumps
        // straight to an extreme (there, max_v/min_v) rather than
        // stepping - here the only "extreme" a right-click on this
        // single button sets is 1, expanding the row outright regardless
        // of its current level.
        newLevel = 1;
      }
      X_clicked = -1;
      Y_clicked = -1;
    }

    if (newLevel < 0) newLevel = 0;
    if (newLevel > 1) newLevel = 1;

    // Same darker gray _SpinnerText() now uses for this key's own
    // children (when they're showing) rather than the plain 191 every
    // other spinner's own caption/value background uses - so this row
    // and the child rows it reveals below read as one grouped cluster.
    strokeWeight(0);
    if (editingThis) {
      stroke(255, 127, 0);
      fill(255, 127, 0);
    } else {
      stroke(140);
      fill(140);
    }
    rect(x - (w1 + w2) - o, y - (h / 2) - o, (w1 + w2) + 2 * o, h + 2 * o);

    stroke(255);
    fill(255);
    rect(x - w1, y - (h / 2), w1, h);

    // _Spinner()'s own light-green fill bar ("q * w1" wide, q being how
    // far the value sits between min_v and max_v) drawn over the white
    // box before the border goes on - this toggle's own q is just
    // newLevel itself (0 or 1), so the bar is either empty (level 0) or
    // fills the whole box (level 1), same look every other spinner's
    // value box has.
    strokeWeight(0);
    stroke(191, 255, 191);
    fill(191, 255, 191);
    rect(x - w1, y - (h / 2), newLevel * w1, h);

    strokeWeight(2);
    stroke(0);
    noFill();
    rect(x - w1, y - (h / 2), w1, h);

    strokeWeight(0);
    stroke(0);
    fill(0);
    textSize(1.0 * h);
    textAlign(LEFT, CENTER);
    if (editingThis) {
      String textWithCursor = this.editText.substring(0, this.editCursor) + "|" + this.editText.substring(this.editCursor);
      text(textWithCursor, x - w1 + t_oW, y - t_oH);
    } else {
      text(str(newLevel), x - w1 + t_oW, y - t_oH);
    }

    strokeWeight(0);
    stroke(0);
    fill(0);
    textSize(0.85 * h);
    textAlign(LEFT, CENTER);
    text(caption + ":", x - w1 - w2 + t_oW, y - t_oH);

    if (level != newLevel) displayDirective(ACTION_HEAD + caption + " " + newLevel);

    return newLevel;
  }

  // Ephemeral per-row expand/collapse state - key name to level (0 or
  // 1), one entry per top-level JSONObject-valued key only (a level-1
  // child never gets its own level control - see the file-header
  // comment above). Deliberately never written into extraParams itself
  // (would corrupt every exporter's own round-trip and this app's
  // existing tests - see extraParamsPath.pde), and cleared whenever the
  // single-entity selection changes (drawExtraParamsSelectedEntityTab(), below), so
  // selecting a different entity never shows a stale expand state left
  // over from a previous one.
  HashMap<String,Integer> extraParamsRowLevel = new HashMap<String,Integer>();
  String extraParamsLastSelectionSignature = "";

  // CHILD_EXTRA_PARAMS_SELECTED_ENTITY - the single-entity view/edit tab.
  // Bulk editing is the separate CHILD_EXTRA_PARAMS_BULK_EDIT tab
  // (drawExtraParamsBulkEditTab(), below, which also works down to one
  // entity) rather than something this tab auto-switches into - picking
  // which to look at is the person's own choice of tab, not inferred
  // from however many entities happen to be selected right now.
  void drawExtraParamsSelectedEntityTab () {

    ExtraParamsSelectionTarget target = currentExtraParamsSelection();

    String signature = (target == null) ? "" : (target.category + ":" + target.index);
    if (!signature.equals(this.extraParamsLastSelectionSignature)) {
      this.extraParamsRowLevel.clear();
      this.spinnerTextScroll.clear();
      this.extraParamsLastSelectionSignature = signature;
    }

    if (target == null) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(
        "Select exactly one entity\nto view/edit its extra parameters.",
        this.cX + 10 * this.view_S, Y_control + 20 * this.view_S
      );
      Y_control += 50 * this.view_S;
      return;
    }

    JSONObject obj = getExtraParamsObjectForSelection(target);
    boolean changed = false;

    ArrayList<String> topKeys = new ArrayList<String>(obj.keys());
    java.util.Collections.sort(topKeys); // deterministic row order - JSONObject.keys() itself makes no ordering promise

    for (String key : topKeys) {

      Object value = obj.get(key);
      boolean isObject = (value instanceof JSONObject);
      String shownValue = isObject ? ((JSONObject) value).toString() : String.valueOf(value);

      this._SpinnerText(X_control, Y_control, key, shownValue);
      float rowY = this.lastSpinnerTextRowFirstLineY; // where _SpinnerText just landed this row's TOP line - read back after the call since a wrapped multi-line value makes the row's own height variable, so this row's remove button lands on its first line, not wherever a fixed single-line guess would have put it

      if (extraParamsRemoveButtonClicked(X_control, rowY)) {
        X_clicked = -1;
        Y_clicked = -1;
        extraParamsRemoveAtPath(obj, key);
        this.extraParamsRowLevel.remove(key);
        changed = true;
      } else {
        this.drawExtraParamsRemoveButton(X_control, rowY);
      }

      if (this.textEditJustCommitted) {
        extraParamsSetAtPath(obj, key, this.textEditCommittedValue);
        this.textEditJustCommitted = false;
        changed = true;
      }

      if (isObject) {
        int level = this.extraParamsRowLevel.containsKey(key) ? this.extraParamsRowLevel.get(key) : 0;
        int newLevel = this.extraParamsLevelToggle(X_control, Y_control, key + " > Level", level);
        this.extraParamsRowLevel.put(key, newLevel);

        if (newLevel >= 1) {
          JSONObject child = (JSONObject) value;
          ArrayList<String> childKeys = new ArrayList<String>(child.keys());
          java.util.Collections.sort(childKeys);

          for (String childKey : childKeys) {
            String path = key + "." + childKey;
            Object childValue = child.get(childKey);
            String childShown = (childValue instanceof JSONObject) ? ((JSONObject) childValue).toString() : String.valueOf(childValue);
            // A level-1 child is always shown as a leaf row, whatever its
            // own value is - no further level control, even if childValue
            // is itself a JSONObject (extraParamsLevelToggle()'s own fixed
            // 0/1 range is the locked cap).

            this._SpinnerText(X_control, Y_control, path, childShown, true);
            float childRowY = this.lastSpinnerTextRowFirstLineY;

            if (extraParamsRemoveButtonClicked(X_control, childRowY)) {
              X_clicked = -1;
              Y_clicked = -1;
              extraParamsRemoveAtPath(obj, path);
              changed = true;
            } else {
              this.drawExtraParamsRemoveButton(X_control, childRowY);
            }

            if (this.textEditJustCommitted) {
              extraParamsSetAtPath(obj, path, this.textEditCommittedValue);
              this.textEditJustCommitted = false;
              changed = true;
            }
          }
        }
      }
    }

    // Blank "add a new key" row - typing "key": "value" (or bare
    // key: value) and committing. Split on the first ":" here, UI-side,
    // rather than on the first whitespace the way EXTRAPARAMS.SET's own
    // raw command line is split (extraParamsFirstToken/
    // extraParamsRestAfterFirstToken, extraCommands.pde) - a JSON value
    // is frequently going to contain its own spaces, where it'd never
    // contain the ":" this box asks for instead. The key side's own
    // quotes, if typed, are purely cosmetic (matching ordinary JSON
    // object-literal look, per the placeholder below) and are stripped
    // here before use - unlike the value, a key is never run through
    // extraParamsParseCommandValue()'s own JSON decoding, so a key typed
    // AS "ifcShape" with its quotes left in would otherwise become the
    // literal 9-character key `"ifcShape"`, quote marks and all, not
    // the 8-character key ifcShape. Once split and unquoted, the pieces
    // are passed on as that same space-separated
    // "EXTRAPARAMS.SET <key> <value>" command line regardless - key
    // still can't itself contain whitespace, same as it never could, and
    // extraParamsRestAfterFirstToken happily takes a multi-word value
    // from after the first space exactly as before.
    this._SpinnerText(X_control, Y_control, "+ Add", "", false, true, "\"key\": \"value\"");
    if (this.textEditJustCommitted) {
      this.textEditJustCommitted = false;
      String typed = this.textEditCommittedValue;
      int colonIndex = typed.indexOf(':');
      if (colonIndex >= 0) {
        String newKey = typed.substring(0, colonIndex).strip();
        String newValue = typed.substring(colonIndex + 1).strip();
        if (newKey.length() >= 2 && newKey.startsWith("\"") && newKey.endsWith("\"")) {
          newKey = newKey.substring(1, newKey.length() - 1);
        }
        if (!newKey.equals("")) {
          runScriptLine("EXTRAPARAMS.SET " + newKey + " " + newValue);
          // runScriptLine() already wrote the change straight through
          // getExtraParamsObjectForSelection()/setExtraParamsObjectForSelection() -
          // obj (read before this call) is now stale, so this does NOT
          // also set changed=true/write obj back below, which would
          // otherwise clobber the add with whatever obj looked like before it.
        }
      }
    }

    if (changed) {
      // One shared "changed" flag for every row this frame (top-level
      // remove/edit and, for an expanded key, its own children), so
      // wrapping just this one write-back - rather than each row's own
      // extraParamsSetAtPath()/extraParamsRemoveAtPath() call above -
      // already records whatever changed this frame as a single undo
      // step, same reasoning globalFunctions.pde's own beginScene3DChange()
      // comment gives for a composite operation.
      beginScene3DChange();
      setExtraParamsObjectForSelection(target, obj);
      endScene3DChange();
      UI_rollout.revise();
    }
  }

  // CHILD_EXTRA_PARAMS_BULK_EDIT - the bulk-edit tab's own entry point,
  // parallel to drawExtraParamsSelectedEntityTab() above. Works down to
  // a single selected entity too (there's then nothing to disagree with,
  // so every one of that entity's own keys is trivially "common") -
  // the Selected Entity tab stays the one with the Level toggle/child-row
  // expansion, so this is still the simpler, flat alternative even for
  // one entity. Only keys common to every selected entity are shown (an
  // intersection, not a union) - simpler to reason about than a per-
  // entity presence/absence distinction, and matches how other
  // applications already handle a multi-selection's shared properties.
  // No Level toggle/child-row expansion here even for an object-valued
  // common key - v1 scope is flat, top-level keys only; an object value
  // still shows (and is still editable) as its own flat JSON text, same
  // as any top-level row already does before it's expanded in the
  // Selected Entity tab.
  void drawExtraParamsBulkEditTab () {

    ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();

    StringBuilder sigBuilder = new StringBuilder();
    for (ExtraParamsSelectionTarget t : list) {
      if (sigBuilder.length() > 0) sigBuilder.append(",");
      sigBuilder.append(t.category).append(":").append(t.index);
    }
    String signature = sigBuilder.toString();
    if (!signature.equals(this.extraParamsLastSelectionSignature)) {
      this.extraParamsRowLevel.clear();
      this.spinnerTextScroll.clear();
      this.extraParamsLastSelectionSignature = signature;
    }

    if (list.size() < 1) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(
        "Select one or more entities\nto bulk edit their extra parameters.",
        this.cX + 10 * this.view_S, Y_control + 20 * this.view_S
      );
      Y_control += 50 * this.view_S;
      return;
    }

    this.drawExtraParamsBulkEditPanel(list);
  }

  void drawExtraParamsBulkEditPanel (ArrayList<ExtraParamsSelectionTarget> list) {

    fill(127);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text(
      list.size() + " entit" + (list.size() == 1 ? "y" : "ies") + " selected",
      this.cX + 10 * this.view_S, Y_control + 10 * this.view_S
    );
    Y_control += 30 * this.view_S;

    ArrayList<JSONObject> objs = new ArrayList<JSONObject>();
    for (ExtraParamsSelectionTarget t : list) objs.add(getExtraParamsObjectForSelection(t));

    ArrayList<String> commonKeys = extraParamsCommonKeys(objs);
    java.util.Collections.sort(commonKeys); // deterministic row order, same reasoning as the Selected Entity path's own topKeys sort

    for (String key : commonKeys) {

      // "various", placeholder-styled exactly like the "+ Add" row's own
      // "\"key\": \"value\"" hint below - gray, not part of the real
      // value, and editing starts from a blank box rather than any one
      // entity's own value, so a typed edit is never mistaken for "this is
      // what entity N already had".
      String uniformValue = extraParamsUniformValueForKey(objs, key);
      boolean uniform = uniformValue != null;

      this._SpinnerText(X_control, Y_control, key, uniform ? uniformValue : "", false, uniform ? null : "various");
      float rowY = this.lastSpinnerTextRowFirstLineY;

      if (extraParamsRemoveButtonClicked(X_control, rowY)) {
        X_clicked = -1;
        Y_clicked = -1;
        beginScene3DChange(); // one click, one undo step, however many entities this common-key row updates
        for (int i = 0; i < list.size(); i++) {
          extraParamsRemoveAtPath(objs.get(i), key);
          setExtraParamsObjectForSelection(list.get(i), objs.get(i));
        }
        endScene3DChange();
        UI_rollout.revise();
      } else {
        this.drawExtraParamsRemoveButton(X_control, rowY);
      }

      if (this.textEditJustCommitted) {
        String typedValue = this.textEditCommittedValue;
        this.textEditJustCommitted = false;
        beginScene3DChange(); // one commit, one undo step, however many entities this common-key row updates
        for (int i = 0; i < list.size(); i++) {
          extraParamsSetAtPath(objs.get(i), key, typedValue);
          setExtraParamsObjectForSelection(list.get(i), objs.get(i));
        }
        endScene3DChange();
        UI_rollout.revise();
      }
    }

    // Same "+ Add" row/placeholder/colon-split convention as the
    // Selected Entity path, except its commit applies the new key/value
    // to every selected entity rather than just one.
    // EXTRAPARAMS.SET's own command dispatch only ever resolves a single
    // current selection (deliberately - see
    // extraparamsSet_multipleSelected_isTreatedAsNoSelection,
    // test/ExtraParamsCommandTest.java), so this writes each entity's own
    // JSONObject directly rather than going through runScriptLine(). Re-
    // fetches each entity's object fresh here rather than reusing objs[]:
    // only one of this row's own commit or a commonKeys row's own
    // commit/remove above can ever fire in the same frame (one shared
    // textEditJustCommitted flag, one click), so this is never strictly
    // needed to avoid clobbering a same-frame edit - it's just as cheap
    // as reusing objs[] and one less thing to reason about if that ever
    // changes.
    this._SpinnerText(X_control, Y_control, "+ Add", "", false, true, "\"key\": \"value\"");
    if (this.textEditJustCommitted) {
      this.textEditJustCommitted = false;
      String typed = this.textEditCommittedValue;
      int colonIndex = typed.indexOf(':');
      if (colonIndex >= 0) {
        String newKey = typed.substring(0, colonIndex).strip();
        String newValue = typed.substring(colonIndex + 1).strip();
        if (newKey.length() >= 2 && newKey.startsWith("\"") && newKey.endsWith("\"")) {
          newKey = newKey.substring(1, newKey.length() - 1);
        }
        if (!newKey.equals("")) {
          beginScene3DChange(); // one commit, one undo step, for every selected entity this "+ Add" writes to
          for (ExtraParamsSelectionTarget t : list) {
            JSONObject o = getExtraParamsObjectForSelection(t);
            extraParamsSetAtPath(o, newKey, newValue);
            setExtraParamsObjectForSelection(t, o);
          }
          endScene3DChange();
          UI_rollout.revise();
        }
      }
    }
  }

  // CHILD_EXTRA_PARAMS_ASSIGN_MISSING - the third PARENT_EXTRA_PARAMS
  // tab, for topping up a key that most but not every selected entity
  // already carries, without touching the entities that already have
  // it (that's what sets this apart from Bulk Edit's own "+ Add" row,
  // which always writes to every selected entity). Shows every key
  // present on at least one selected entity but absent from at least
  // one other - the complement of Bulk Edit's own common-keys
  // intersection, so a key lands on exactly one of the two tabs (or
  // neither, if it's on none of the selection) - with a running count
  // of how many of the selection are missing it, and commits a typed
  // value only to the entities currently missing that key. Same v1
  // scope as Bulk Edit: flat top-level keys only, no Level toggle/
  // child-row expansion, and no remove button - removing isn't really
  // "filling a gap", so it's left to the Bulk Edit/Selected Entity tabs
  // if it's ever needed here. "Missing" means the key isn't in
  // obj.keys() at all; a key present with a JSON null value already has
  // the key, so it isn't "missing" by this tab's own definition, same
  // as commonKeys' own intersection above never distinguishes "absent"
  // from "present but null" either.
  void drawExtraParamsAssignMissingTab () {

    ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();

    StringBuilder sigBuilder = new StringBuilder();
    for (ExtraParamsSelectionTarget t : list) {
      if (sigBuilder.length() > 0) sigBuilder.append(",");
      sigBuilder.append(t.category).append(":").append(t.index);
    }
    String signature = sigBuilder.toString();
    if (!signature.equals(this.extraParamsLastSelectionSignature)) {
      this.extraParamsRowLevel.clear();
      this.spinnerTextScroll.clear();
      this.extraParamsLastSelectionSignature = signature;
    }

    if (list.size() < 2) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(
        "Select two or more entities\nto see which properties are missing\nfrom some but not all of them.",
        this.cX + 10 * this.view_S, Y_control + 28 * this.view_S
      );
      Y_control += 70 * this.view_S;
      return;
    }

    ArrayList<JSONObject> objs = new ArrayList<JSONObject>();
    for (ExtraParamsSelectionTarget t : list) objs.add(getExtraParamsObjectForSelection(t));

    // Union of every key present on at least one selected entity, minus
    // the ones present on every selected entity (the same intersection
    // drawExtraParamsBulkEditPanel() computes as commonKeys) - what's
    // left is "present on some, absent from others". A LinkedHashSet
    // just to build the union without duplicates; sorted into an
    // ArrayList right after for the same deterministic row order every
    // other tab's own key list already uses.
    ArrayList<String> partialKeys = extraParamsPartialKeys(objs);
    java.util.Collections.sort(partialKeys);

    if (partialKeys.size() == 0) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(
        "Every key is either on all or none of the\n" + list.size() + " selected entities.",
        this.cX + 10 * this.view_S, Y_control + 20 * this.view_S
      );
      Y_control += 50 * this.view_S;
      return;
    }

    for (String key : partialKeys) {

      int missingCount = extraParamsMissingCount(objs, key);

      // The row's own caption doubles as _SpinnerText()'s per-row
      // identity key (editCaption/spinnerTextScroll, uiRollout.pde
      // above) - safe to fold the live "missing N/M" count into it here
      // because that count can only change right after THIS row's own
      // commit below, by which point _SpinnerText() has already cleared
      // editActive/editCaption for it, so there's no frame where a
      // still-being-typed row's identity shifts out from under it.
      this._SpinnerText(
        X_control, Y_control,
        key + " (missing " + missingCount + "/" + list.size() + ")",
        "", false, "value to assign"
      );

      if (this.textEditJustCommitted) {
        String typedValue = this.textEditCommittedValue;
        this.textEditJustCommitted = false;
        beginScene3DChange(); // one commit, one undo step, for however many entities were missing this key
        for (int i = 0; i < objs.size(); i++) {
          if (!objs.get(i).keys().contains(key)) {
            extraParamsSetAtPath(objs.get(i), key, typedValue);
            setExtraParamsObjectForSelection(list.get(i), objs.get(i));
          }
        }
        endScene3DChange();
        UI_rollout.revise();
      }
    }
  }

  // CHILD_PROPERTIES_MODIFY_SELECTED - a typed property editor, parallel
  // to drawExtraParamsSelectedEntityTab()/drawExtraParamsBulkEditPanel()
  // (above) but for an entity's own NATIVE typed fields (its own
  // getter/setter pair - Model1D's getDegreeMax()/setDegreeMax(),
  // model1Ds.pde) rather than its extraParams JSON blob - that gap (a
  // proper bounded Spinner, rather than a free-text JSON row, for a
  // value that's already a plain typed field on the entity itself) is
  // PARENT_PROPERTIES' whole reason to be its own top-level parent,
  // ahead of PARENT_EXTRA_PARAMS, rather than one more child tab folded
  // into it. The Spinner itself is the same bounded shape Figure's own
  // creatorModel1DDegreeMax spinner uses for a NEW entity's default
  // (valueModifier.pde); this one just reads/writes the SELECTED
  // entity's own stored value directly instead.
  //
  // Like drawExtraParamsBulkEditTab(), this now works over the WHOLE
  // current selection (currentExtraParamsSelectionList(), any count,
  // including one) rather than requiring exactly one entity - but
  // unlike Bulk Edit's category-agnostic JSON keys, a typed field is
  // inherently category-specific (Model1D's getDegreeMax() doesn't
  // exist on a Camera), so a mixed-category selection has no single set
  // of fields to show at all; it falls back to the same guidance
  // message as an empty selection, just worded for "pick one category"
  // instead of "select something". Model1D, Model2D, Face, Polyline,
  // Camera, Solid, and Section are covered so far; further categories
  // are each their own `category.equals(...)` branch here, below.
  //
  // The one real design problem multi-selection raises: a BOUNDED
  // numeric Spinner (unlike drawExtraParamsBulkEditPanel()'s own
  // free-text _SpinnerText() boxes) has no blank/placeholder render
  // mode to stand in for "the selection doesn't agree on this value" -
  // it always has to show some concrete number. modifySelectedIntField()/
  // modifySelectedFloatField() (just below) resolve this the same way
  // every other per-field branch here already resolves a "which bounds"
  // question: by mirroring an existing precedent instead of inventing a
  // new mechanism - here, drawExtraParamsBulkEditPanel()'s own "always
  // absolute, never a per-entity delta, one shared undo step" semantics.
  // The Spinner shows the FIRST selected entity's own current value (so
  // a single-entity selection looks and behaves exactly as before), and
  // appends " (various)" to the caption whenever the selection doesn't
  // already agree on that field - a plain label with no other parsing
  // significance anywhere in the codebase, so this is a cheap, safe way
  // to signal the mixed state without any new Spinner plumbing. Any
  // value the user actually commits (arrow, drag, or typed entry)
  // overwrites EVERY selected entity with that same new value, all in
  // one beginScene3DChange()/endScene3DChange() undo step - never a
  // relative delta, since a delta has no obvious meaning for a typed
  // exact-value commit, while "set them all to this" is unambiguous and
  // matches what every entity will show afterward.
  //
  // Model1D's own field list/order/bounds mirrors CHILD_GEOMETRY_FORM's
  // own creatorModel1D* spinners exactly (valueModifier.pde) - same
  // captions (minus the "Creator" prefix, since this edits the entity
  // itself, not a creation default), same min/max/step/round per field -
  // just reading/writing each selected entity's own stored value
  // (allModel1Ds.getXxx()/setXxx(), model1Ds.pde) instead of a
  // User3D.creatorModel1DXxx default. X/Y/Z/Scale/Rotation are
  // deliberately left out - those are the generic position/rotation/
  // scale editor's own job (CHILD_GEOMETRY_TRANSFORM), not a species/
  // shape parameter specific to Model1D.
  //
  // Model2D (model2Ds.pde) only has one such field, FileIndex - which
  // file, within this instance's own Kind's folder (PEOPLE_KIND/
  // TREES_KIND, model2DKind.pde), it's pasted from - mirroring
  // creatorPersonTypeIndex()/creatorPlantTypeIndex() (valueModifier.pde,
  // Figure's own equivalent default-for-a-new-instance spinners), bound
  // the same way they are: 0..that Kind's own live fileCount, not a
  // fixed literal (the folder's own file count can change between
  // sessions). Because that bound is itself per-entity (each instance's
  // own Kind, not a single shared constant), a multi-selection only
  // exposes FileIndex when every selected Model2D shares the same Kind -
  // otherwise the bound itself would differ per entity, and a value
  // valid for one could silently be out of range for another; a mixed-
  // Kind selection falls back to the same "nothing to show" message an
  // unsupported category would. X/Y/Z/S(cale) are Transform's job here
  // too. Kind itself (switching a placed tree into a person or vice
  // versa) and Mirror (left/right flip) are deliberately left out for
  // now - neither has a Form/Figure creator-spinner counterpart to
  // mirror the way FileIndex does, and switching Kind on an
  // already-placed instance is a bigger behavioral change (isScalable()
  // differs between the two, and this instance's current Scale may no
  // longer make sense) than a same-kind "pick a different one of these"
  // tweak. Kind/FileIndex/Mirror are plain public fields on Model2Ds
  // (this.Kind[n]/FileIndex[n]/Mirror[n]) - no getter/setter pair to
  // call, unlike every Model1D field above.

  // IntFieldGetter/IntFieldSetter/FloatFieldGetter/FloatFieldSetter
  // (used just below) are declared at file scope, right above this
  // class - see the comment there for why.

  // Whether every entity in `indices` currently reports the same value
  // for a field, as read through `getter` - the "does the selection
  // agree on this one" check modifySelectedIntField()/
  // modifySelectedFloatField() use to decide their caption. Pulled out
  // as its own pure function (same reasoning as every other pulled-out
  // pure helper in this file, e.g. rolloutNeedsScrollbar() above):
  // modifySelectedIntField()/modifySelectedFloatField() themselves call
  // this.Spinner(), which renders, so they're not unit-testable as-is
  // (test/README.md's own documented limitation) - but the actual
  // uniform-or-not logic they rely on doesn't touch a canvas at all, and
  // is worth testing on its own with nothing more than a fake getter
  // over plain ints/floats.
  boolean isUniformIntField (ArrayList<Integer> indices, IntFieldGetter getter) {
    int first = getter.get(indices.get(0));
    for (int idx : indices) { if (getter.get(idx) != first) return false; }
    return true;
  }

  boolean isUniformFloatField (ArrayList<Integer> indices, FloatFieldGetter getter) {
    float first = getter.get(indices.get(0));
    for (int idx : indices) { if (getter.get(idx) != first) return false; }
    return true;
  }

  // One bounded-int Spinner row, shared across however many entities are
  // in `indices` - see the big comment above drawPropertiesModifySelectedTab()
  // for the "first entity's value, ' (various)' caption, always-absolute-
  // overwrite" design this implements. `afterAllWrites`, when non-null,
  // runs once after every entity has been written (not once per entity) -
  // for a side effect like allSolidImpacts.calculate_ImpactOnSections()
  // that recomputes from the whole scene's state rather than per-entity;
  // a PER-entity side effect (like a Camera's WIN3D re-sync) belongs in
  // the setter lambda itself instead, where it naturally has that
  // entity's own index in scope.
  void modifySelectedIntField (
    ArrayList<Integer> indices, String caption, int min_v, int max_v, int stp_v,
    IntFieldGetter getter, IntFieldSetter setter
  ) {
    this.modifySelectedIntField(indices, caption, min_v, max_v, stp_v, getter, setter, null);
  }

  void modifySelectedIntField (
    ArrayList<Integer> indices, String caption, int min_v, int max_v, int stp_v,
    IntFieldGetter getter, IntFieldSetter setter, Runnable afterAllWrites
  ) {
    int first = getter.get(indices.get(0));
    boolean uniform = this.isUniformIntField(indices, getter);
    int updated = this.Spinner(X_control, Y_control, 0, 0, 0, uniform ? caption : caption + " (various)", first, min_v, max_v, stp_v);
    if (updated != first) {
      beginScene3DChange();
      for (int idx : indices) setter.set(idx, updated);
      if (afterAllWrites != null) afterAllWrites.run();
      endScene3DChange();
      UI_rollout.revise();
    }
  }

  // Same as modifySelectedIntField() just above, but for a float field
  // (Spinner's own float overload, with its extra roundStep argument -
  // uiRollout.pde's Spinner() definitions).
  void modifySelectedFloatField (
    ArrayList<Integer> indices, String caption, float min_v, float max_v, float stp_v, float roundStep,
    FloatFieldGetter getter, FloatFieldSetter setter
  ) {
    this.modifySelectedFloatField(indices, caption, min_v, max_v, stp_v, roundStep, getter, setter, null);
  }

  void modifySelectedFloatField (
    ArrayList<Integer> indices, String caption, float min_v, float max_v, float stp_v, float roundStep,
    FloatFieldGetter getter, FloatFieldSetter setter, Runnable afterAllWrites
  ) {
    float first = getter.get(indices.get(0));
    boolean uniform = this.isUniformFloatField(indices, getter);
    float updated = this.Spinner(X_control, Y_control, 0, 0, 0, uniform ? caption : caption + " (various)", first, min_v, max_v, stp_v, roundStep);
    if (updated != first) {
      beginScene3DChange();
      for (int idx : indices) setter.set(idx, updated);
      if (afterAllWrites != null) afterAllWrites.run();
      endScene3DChange();
      UI_rollout.revise();
    }
  }

  // How many lines `message` wraps to inside a `boxW`-wide box at the
  // current textSize() - a simple greedy word-wrap simulation (same
  // break points Processing's own text(str,x,y,w,h) box form uses
  // internally), run here only so modifySelectedMessage() below can
  // reserve the right amount of vertical space BEFORE drawing, not
  // guess it via a hardcoded yAdvance per call site (several of those
  // guesses were too small for their own message, which is what let
  // long messages like the Critical Path tab's own "Not yet computed..."
  // text overflow past the space reserved for it in the first place).
  int scheduleMessageWrappedLineCount (String message, float boxW) {
    String[] words = split(message, " ");
    int lines = 1;
    float lineW = 0;
    for (String w : words) {
      float wordW = textWidth(w + " ");
      if (lineW > 0 && lineW + wordW > boxW) {
        lines++;
        lineW = wordW;
      } else {
        lineW += wordW;
      }
    }
    return lines;
  }

  // Shared guidance-message renderer for every "nothing to show yet"
  // case below (empty selection, mixed-category selection, mixed-Kind
  // Model2D selection, or an unsupported category) - same fill/align/
  // size every such message already used individually before this was
  // pulled out, just parameterized by the message text and how far it
  // advances Y_control. yAdvance is now a FLOOR rather than the actual
  // height: the message is wrapped (and this.dX itself, not a hardcoded
  // per-call-site guess, decides where it wraps) and the taller of
  // yAdvance or the wrapped text's own real height is what Y_control
  // actually advances by, so a caller's existing yAdvance still holds
  // for short messages that already fit it, while a long message that
  // doesn't (e.g. the Critical Path tab's own multi-sentence "Not yet
  // computed..."/"Cannot compute..." messages) gets the extra room it
  // actually needs instead of being clipped against whatever comes next.
  void modifySelectedMessage (String message, float yAdvance) {
    fill(127);
    textSize(12 * this.view_S); // set before textWidth() below measures against it, and before the box-form text() call further down uses it to actually draw
    float boxW = this.dX - 20 * this.view_S; // panel width minus the usual left+right margin - same dX-20*view_S convention drawScheduleResourcesTab()'s own rowW, etc. already use
    float lineH = 16 * this.view_S; // same per-line spacing this file's other multi-line text blocks (Calendars' Exception Days list, above) already use at this same 12pt-ish text size
    float neededH = this.scheduleMessageWrappedLineCount(message, boxW) * lineH;
    float advance = max(yAdvance, neededH);
    textAlign(LEFT, TOP);
    text(message, this.cX + 10 * this.view_S, Y_control, boxW, advance);
    Y_control += advance;
  }

  // Draws every category present in `indices`' own union (the whole
  // selection, directly selected entities and any selected Groups'
  // members alike - modifySelectedCategoryUnion(), extraParamsSelection.
  // pde) back to back, each with its own existing field block below -
  // unchanged from before this union support was added, just scoped to
  // that one category's own subset of the union instead of the whole
  // selection. A sub-heading (sceneExplorerCategoryCountLabel() -
  // sceneExplorer.pde's own existing "N Face"/"N Faces" label helper,
  // reused as-is) is only drawn when more than one category is present,
  // so a single-category selection - still the overwhelmingly common
  // case - looks exactly as it always did.
  void drawPropertiesModifySelectedTab () {

    ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();

    if (list.size() == 0) {
      this.modifySelectedMessage(
        "Select one or more entities, all of\nthe same category (e.g. trees), to\nedit their properties.",
        70 * this.view_S
      );
      return;
    }

    java.util.LinkedHashMap<String, ArrayList<Integer>> byCategory = modifySelectedCategoryUnion();

    // Only reachable when every selected entity is a "group" with
    // nothing in any of the 5 groupable categories (an empty group, or
    // one whose own members were all deleted elsewhere) - same message
    // as the empty-selection case above, since there's equally nothing
    // to show.
    if (byCategory.size() == 0) {
      this.modifySelectedMessage(
        "Select one or more entities, all of\nthe same category (e.g. trees), to\nedit their properties.",
        70 * this.view_S
      );
      return;
    }

    if (list.size() > 1) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(list.size() + " entities selected", this.cX + 10 * this.view_S, Y_control + 10 * this.view_S);
      Y_control += 30 * this.view_S;
    }

    boolean multipleCategories = byCategory.size() > 1;

    for (String category : byCategory.keySet()) {
      ArrayList<Integer> indices = byCategory.get(category);

      if (multipleCategories) {
        fill(90);
        textAlign(LEFT, CENTER);
        textSize(12 * this.view_S);
        text(sceneExplorerCategoryCountLabel(category, indices.size()), this.cX + 10 * this.view_S, Y_control + 10 * this.view_S);
        Y_control += 24 * this.view_S;
      }

    if (category.equals("face")) {

    // Faces' own creator-spinner precedent (valueModifier.pde's
    // creatorMaterial/creatorTessellation/creatorLayer/creatorWeight)
    // covers four of its six typed fields (options[n][0..4] - see
    // faces.pde's getMaterial/getTessellation/getLayer/getWeight). The
    // bounds below come from adjustFaceProperties() (edit3D.pde)
    // instead of those creator spinners' own start/stop, though: that's
    // the clamp actually enforced on an already-placed face (e.g.
    // Material 0-8, not creatorMaterial's -1-8 - that extra -1 is only
    // ever a "pick a random material at creation time" sentinel, never
    // a valid value for a placed face).
    //
    // The other two typed fields are deliberately excluded:
    //  - Visibility (getVisibility/setVisibility) - unlike every other
    //    category here, Faces' visibility is already a generic,
    //    cross-category concept (extraParamsSelection.pde's own
    //    extraParamsIsVisible()/extraParamsSetVisibility(), the one
    //    Scene Explorer's "show only visible"/isolate mechanism already
    //    drives for every visibility-bearing category - Face, Polyline,
    //    Model1D, Model2D, Solid, Camera, Section alike) - duplicating
    //    it here would just be a second, disconnected way to edit the
    //    same bit.
    //  - Close (getClose/setClose) - has no legitimate edit precedent
    //    to mirror at all: its only existing write site outside
    //    faces.pde itself is mouseClicked.pde's pickOrAssignFaceProperty(),
    //    and that call is documented there as a pre-existing bug (the
    //    Assign(all)/Weight case calls setClose() instead of
    //    setWeight() by mistake), not a real "edit a face's Close flag"
    //    feature to mirror.

    this.modifySelectedIntField(indices, "Material", 0, 8, 1,
      (idx) -> allFaces.getMaterial(idx), (idx, v) -> allFaces.setMaterial(idx, v));
    this.modifySelectedIntField(indices, "Tessellation", 0, 4, 1,
      (idx) -> allFaces.getTessellation(idx), (idx, v) -> allFaces.setTessellation(idx, v));
    this.modifySelectedIntField(indices, "Layer", 0, 16, 1,
      (idx) -> allFaces.getLayer(idx), (idx, v) -> allFaces.setLayer(idx, v));
    this.modifySelectedIntField(indices, "Weight", -20, 20, 1,
      (idx) -> allFaces.getWeight(idx), (idx, v) -> allFaces.setWeight(idx, v));

    // A per-face completion fraction, 0..1 (faces.pde's own getPhaseRatio()/
    // setPhaseRatio() comment explains why this is a dedicated typed field
    // rather than extraParams) - exposed here the same way Material/
    // Tessellation/Layer/Weight already are, not excluded the way
    // Visibility/Close are above, since unlike Visibility this has no
    // existing cross-category editor anywhere else yet.
    this.modifySelectedFloatField(indices, "Phase Ratio", 0, 1, 0.01, 0.01,
      (idx) -> allFaces.getPhaseRatio(idx), (idx, v) -> allFaces.setPhaseRatio(idx, v));

    } else if (category.equals("polyline")) {

    // Polylines are Faces' own sibling class (polylines.pde mirrors
    // faces.pde's options[] layout field-for-field) - Material/
    // Tessellation/Layer/Weight get the same treatment here, same
    // creator-spinner precedent (creatorMaterial/creatorTessellation/
    // creatorLayer/creatorWeight, valueModifier.pde) and the same
    // already-placed-entity bounds from adjustPolylineProperties()
    // (edit3D.pde), for the same reasons given in the "face" branch
    // just above.
    //
    // Visibility is excluded for the same cross-category reason as
    // there (extraParamsSelection.pde's generic extraParamsIsVisible()/
    // extraParamsSetVisibility(), already covering every
    // visibility-bearing category including this one).
    //
    // Close/CurveType/IsArc/ArcParams are excluded too, kept consistent
    // with Close's exclusion on the "face" branch: User3D.creatorClosed
    // (valueModifier.pde) does exist and does feed a handful of
    // creation paths (land3D.pde's Land tool; most importers instead
    // compute their own current_Closed per-geometry, e.g. importDxf.pde/
    // importStl.pde's "clz"), but nothing anywhere edits Close on an
    // already-placed polyline the way adjustPolylineProperties() does
    // for Material/Tessellation/Layer/Weight - same gap as Faces had,
    // so it's left out here too rather than drawing an inconsistent
    // line between two sibling classes that share this exact field.
    // CurveType/IsArc/ArcParams have no creator-spinner precedent at
    // all - they're derived from the polyline's own points by whichever
    // tool built it (the arc tool, curve fitting, etc.), never a value
    // the user picks directly.

    this.modifySelectedIntField(indices, "Material", 0, 8, 1,
      (idx) -> allPolylines.getMaterial(idx), (idx, v) -> allPolylines.setMaterial(idx, v));
    this.modifySelectedIntField(indices, "Tessellation", 0, 4, 1,
      (idx) -> allPolylines.getTessellation(idx), (idx, v) -> allPolylines.setTessellation(idx, v));
    this.modifySelectedIntField(indices, "Layer", 0, 16, 1,
      (idx) -> allPolylines.getLayer(idx), (idx, v) -> allPolylines.setLayer(idx, v));
    this.modifySelectedIntField(indices, "Weight", -20, 20, 1,
      (idx) -> allPolylines.getWeight(idx), (idx, v) -> allPolylines.setWeight(idx, v));

    // Polylines' own mirror of Faces' Phase Ratio field just above - same
    // reasoning (polylines.pde's own getPhaseRatio()/
    // setPhaseRatio() comment).
    this.modifySelectedFloatField(indices, "Phase Ratio", 0, 1, 0.01, 0.01,
      (idx) -> allPolylines.getPhaseRatio(idx), (idx, v) -> allPolylines.setPhaseRatio(idx, v));

    } else if (category.equals("model1d")) {

    // Type Index - same degenerate 0..0 range as creatorModel1DTypeIndex()
    // itself (valueModifier.pde) - there's genuinely only the one type
    // right now, so this isn't a bug to fix on this tab's own account.
    this.modifySelectedIntField(indices, "Type Index", 0, 0, 1,
      (idx) -> allModel1Ds.getType(idx), (idx, v) -> allModel1Ds.setType(idx, v));
    this.modifySelectedIntField(indices, "Degree Max", 0, 12, 1,
      (idx) -> allModel1Ds.getDegreeMax(idx), (idx, v) -> allModel1Ds.setDegreeMax(idx, v));
    this.modifySelectedIntField(indices, "Seed", -1, 32767, 1,
      (idx) -> allModel1Ds.getSeed(idx), (idx, v) -> allModel1Ds.setSeed(idx, v));
    this.modifySelectedFloatField(indices, "Trunk Size", 0, 10, 0.1, 0.1,
      (idx) -> allModel1Ds.getTrunkSize(idx), (idx, v) -> allModel1Ds.setTrunkSize(idx, v));
    this.modifySelectedFloatField(indices, "Leaf Size", 0, 1, 0.01, 0.1,
      (idx) -> allModel1Ds.getLeafSize(idx), (idx, v) -> allModel1Ds.setLeafSize(idx, v));
    this.modifySelectedFloatField(indices, "Branch Tilt", 0, 360, 5, 0.1,
      (idx) -> allModel1Ds.getBranchTilt(idx), (idx, v) -> allModel1Ds.setBranchTilt(idx, v));
    this.modifySelectedFloatField(indices, "Branch Twist", 0, 360, 5, 0.1,
      (idx) -> allModel1Ds.getBranchTwist(idx), (idx, v) -> allModel1Ds.setBranchTwist(idx, v));
    this.modifySelectedFloatField(indices, "Branch Ratio", 0.05, 1, 0.05, 0.01,
      (idx) -> allModel1Ds.getBranchRatio(idx), (idx, v) -> allModel1Ds.setBranchRatio(idx, v));
    this.modifySelectedFloatField(indices, "Tree Base", 0, 4, 0.1, 0.01,
      (idx) -> allModel1Ds.getTreeBase(idx), (idx, v) -> allModel1Ds.setTreeBase(idx, v));

    // A per-tree completion fraction, 0..1 (model1Ds.pde's own
    // getPhaseRatio()/setPhaseRatio() comment) - exposed here the same
    // way Face/Polyline's own Phase Ratio field already is above.
    this.modifySelectedFloatField(indices, "Phase Ratio", 0, 1, 0.01, 0.01,
      (idx) -> allModel1Ds.getPhaseRatio(idx), (idx, v) -> allModel1Ds.setPhaseRatio(idx, v));

    } else if (category.equals("model2d")) {

      // See the big comment above this function for why a mixed-Kind
      // selection has nothing to show: FileIndex's own upper bound is
      // per-entity (each instance's own Kind.fileCount), so it's only
      // safe to expose when every selected entity shares one Kind.
      Model2DKind firstKind = allModel2Ds.Kind[indices.get(0)];
      boolean sameKind = true;
      for (int idx : indices) { if (allModel2Ds.Kind[idx] != firstKind) { sameKind = false; break; } }

      if (sameKind) {
        // 1..fileCount, not 0..fileCount: Model2DKind.Images (model2DKind.
        // pde) is 1-indexed with [0] deliberately left null - that
        // convention is this class's own, not incidental (indexOfFile()
        // there returns 0 as its own "not found" sentinel, and
        // filenameOf() there explicitly treats < 1 as invalid). Allowing
        // 0 through here let this field write that sentinel value into a
        // real, already-placed entity's own FileIndex, which then NPEs
        // the next time anything renders it (model2Ds.pde's own
        // kind.Images[n] lookup finds null at n == 0).
        this.modifySelectedIntField(indices, "File Index", 1, firstKind.fileCount, 1,
          (idx) -> allModel2Ds.FileIndex[idx], (idx, v) -> { allModel2Ds.FileIndex[idx] = v; });
      } else {
        this.modifySelectedMessage(
          "Select Model2D entities of a single\nkind (e.g. only trees, not trees and\npeople together) to edit File Index.",
          90 * this.view_S
        );
      }

      // Unlike File Index above, a per-instance completion fraction
      // (model2Ds.pde's own getPhaseRatio()/setPhaseRatio() comment)
      // has nothing Kind-dependent about it, so it's exposed regardless
      // of whether the selection shares one Kind.
      this.modifySelectedFloatField(indices, "Phase Ratio", 0, 1, 0.01, 0.01,
        (idx) -> allModel2Ds.getPhaseRatio(idx), (idx, v) -> allModel2Ds.setPhaseRatio(idx, v));

    } else if (category.equals("camera")) {

    // Unlike Model1D/Model2D, cameras have no Form/Figure-style creation
    // tool with its own precedent spinners to mirror - "Add Camera"
    // (cameras.pde's add_first()) just snapshots WIN3D's current
    // position/rotation/zoom/step/type, it never lets the user choose
    // starting values via a spinner. So the bounds below come straight
    // from each field's own known valid range instead: Type's 0..1 is
    // the exact clamp edit3D.pde's Seed_Material cycle tool already
    // enforces (there are only two projection types); Zoom/Position
    // Step/Rotation Step have no existing clamp anywhere, so they're
    // given practical ranges around their own declared defaults (zoom
    // 90, positionStep 1.0, rotationStep 5.0 - viewport3D.pde) - X/Y/Z
    // position and generic rotation/scale are excluded, same reasoning
    // as Model1D/Model2D: Transform (CHILD_GEOMETRY_TRANSFORM) already
    // edits those for any selected entity, cameras included (see
    // move3D.pde's/scale3D.pde's own Cameras() methods).
    //
    // Cameras are special in one more way those two categories aren't:
    // WIN3D keeps its own live copy of these same fields for whichever
    // camera is currentCameraIndex (viewport3D.pde's positionX/zoom/
    // projectionTypeIndex/etc., read every frame for rendering). Edit
    // the array here, then re-sync WIN3D's copy the same way move3D.pde/
    // scale3D.pde always do - skip this and record_last3DViewport()
    // would later stomp the edit right back with the stale WIN3D value.
    // This re-sync is a PER-entity side effect (only the one entity that
    // happens to be currentCameraIndex needs it), so it lives in each
    // setter lambda itself, which already has that entity's own idx in
    // scope - not in modifySelectedIntField()/modifySelectedFloatField()'s
    // shared afterAllWrites hook, which only ever runs once per edit.

    this.modifySelectedIntField(indices, "Type", 0, 1, 1,
      (idx) -> allCameras.get_type(idx),
      (idx, v) -> { allCameras.set_type(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); });
    this.modifySelectedFloatField(indices, "Zoom", 1, 170, 1, 0.1,
      (idx) -> allCameras.get_zoom(idx),
      (idx, v) -> { allCameras.set_zoom(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); });
    this.modifySelectedFloatField(indices, "Position Step", 0.01, 100, 0.1, 0.01,
      (idx) -> allCameras.get_posT(idx),
      (idx, v) -> { allCameras.set_posT(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); });
    this.modifySelectedFloatField(indices, "Rotation Step", 0.1, 180, 1, 0.1,
      (idx) -> allCameras.get_rotT(idx),
      (idx, v) -> { allCameras.set_rotT(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); });

    } else if (category.equals("solid")) {

    // Solids' posX/Y/Z, scaleX/Y/Z and rotX/Y/Z (solids.pde's own DEF
    // array) are generic position/scale/rotation - Transform's job,
    // same as every other category above (see move3D.pde's/scale3D.pde's/
    // rotate3D.pde's own Solids() methods). Visibility is the usual
    // cross-category field.
    //
    // "value" (getValue()/setValue(), DEF[n][12]) is excluded too: it
    // has no creator spinner and nothing anywhere edits it on an
    // already-placed solid either - the only places that touch it
    // besides solids.pde itself just read it back (solidImpacts.pde,
    // clone3D.pde, groups.pde's own clone-into-group path) or pass it
    // straight through unchanged when duplicating a solid. Same gap as
    // Close had for Faces/Polylines - no legitimate edit precedent to
    // mirror, so it stays out.
    //
    // What's left is powX/powY/powZ (DEF[n][3..5]) - the superellipsoid
    // exponent along each axis that blends the solid's shape between
    // star/concave and cube-like. No Form/Figure creator spinner here
    // either, but edit3D.pde's own Solids() (the PowerX/PowerY/PowerZ/
    // PowerAll drag-tools) is a direct edit-an-existing-solid
    // precedent: it doubles/halves the value and wraps, not clamps,
    // between StarPower (0.25) and CubePower (16) (globalVariables.pde)
    // - those are the bounds used below. allSolidImpacts.
    // calculate_ImpactOnSections() is the same refresh the drag tool
    // does afterward, since a solid's shape feeds the impact study too -
    // it only needs to run ONCE per edit (it recomputes from the whole
    // scene, not per-entity), so it's passed as afterAllWrites rather
    // than folded into the setter lambda.

    this.modifySelectedFloatField(indices, "Power X", 0.25, 16, 0.25, 0.01,
      (idx) -> allSolids.get_powX(idx), (idx, v) -> allSolids.set_powX(idx, v),
      () -> allSolidImpacts.calculate_ImpactOnSections());
    this.modifySelectedFloatField(indices, "Power Y", 0.25, 16, 0.25, 0.01,
      (idx) -> allSolids.get_powY(idx), (idx, v) -> allSolids.set_powY(idx, v),
      () -> allSolidImpacts.calculate_ImpactOnSections());
    this.modifySelectedFloatField(indices, "Power Z", 0.25, 16, 0.25, 0.01,
      (idx) -> allSolids.get_powZ(idx), (idx, v) -> allSolids.set_powZ(idx, v),
      () -> allSolidImpacts.calculate_ImpactOnSections());

    // A per-solid completion fraction, 0..1 (solids.pde's own
    // getPhaseRatio()/setPhaseRatio() comment) - independent of the
    // powX/Y/Z impact-shape params above, same cross-category field as
    // Face/Polyline/Model1D/Model2D's own.
    this.modifySelectedFloatField(indices, "Phase Ratio", 0, 1, 0.01, 0.01,
      (idx) -> allSolids.getPhaseRatio(idx), (idx, v) -> allSolids.setPhaseRatio(idx, v));

    } else if (category.equals("section")) {

    // Sections have almost nothing left for this tab once the usual
    // exclusions are applied: X/Y/Z/RotX/RotY/RotZ (sections.pde's own
    // f_data) are generic position/rotation, Transform's job just like
    // every other category above; Visibility is the same cross-category
    // field extraParamsSelection.pde already handles for every
    // category; and the section's own corner outline (getCornersXY()/
    // getNumCorners(), corner-by-corner shape data) isn't a bounded
    // scalar param at all, so there's no Spinner to mirror it with.
    //
    // The one field left is resX/resY (sections.pde's i_data) - the
    // raster resolution the solar-impact study renders this section at.
    // There's no Form/Figure-style creator spinner for it (sections
    // aren't built that way - see create3D.pde's own Section tool,
    // which starts every new section at a fixed 200 or 400), but there
    // IS a real edit-an-existing-section precedent: edit3D.pde's own
    // Sections() (the Tessellation drag-tool) doubles/halves resX,
    // mirrors it onto resY right afterward (the two are always kept
    // equal - there's no way to set them independently through any
    // existing tool), clamped to 100-1600, and that's the bounds used
    // below - both writes live in the setter lambda, since they always
    // happen together per-entity. That tool also recalculates the
    // impact data afterward (allSolidImpacts.calculate_ImpactOnSections())
    // since the existing numbers no longer match the new resolution -
    // this does the same, once per edit (afterAllWrites), same
    // reasoning as the "solid" branch just above.

    this.modifySelectedIntField(indices, "Resolution", 100, 1600, 100,
      (idx) -> allSections.get_resX(idx),
      (idx, v) -> { allSections.set_resX(idx, v); allSections.set_resY(idx, v); },
      () -> allSolidImpacts.calculate_ImpactOnSections());

    } else {
      this.modifySelectedMessage("No typed properties yet for this entity's category.", 50 * this.view_S);
    }

    } // end of the byCategory.keySet() loop
  }

  // Registers "Reassign <Field>" command-line equivalents of every field
  // drawPropertiesModifySelectedTab() exposes, so each one is reachable
  // from the command bar (e.g. "Reassign Weight 5") the same way a
  // global setting is through registerSpinnerActions() (above) - closing
  // the gap README.md used to call out ("Properties -> Modify Selected
  // ... is one of two exceptions to every setting being reachable as a
  // named command"). Called once, from build_allActions() (actions.pde),
  // same timing as registerSpinnerActions().
  //
  // "Reassign" rather than the field's own bare name (the way
  // registerSpinnerActions()'s global settings are named, e.g. "Hour"):
  // several bare field names are already taken by unrelated existing
  // commands (bare "Zoom"/"Default Zoom" already dolly the viewport, not
  // a Camera entity's own field-of-view field; "PowerX"/"PowerY"/"PowerZ"
  // are already tool-mode activators - edit3D.pde's drag-tool family,
  // same as "ScaleX"/"RotateX"), so reusing the field's own name outright
  // isn't safe in general. "Reassign" also reads as a distinct verb from
  // the existing Change/Pick/Assign family (UI_setTo_Modify_*,
  // actions.pde) on purpose: those three switch the active TOOL (a drag,
  // a click-to-pick, or a click-to-apply-the-current-creator-default) -
  // none of them take a typed value at all. "Reassign <Field> <value>"
  // is different again: it writes that exact value to the CURRENT
  // SELECTION immediately, no mouse involved, which is exactly what
  // Modify Selected's own spinners already do - this is just that same
  // action reachable from a script/command line instead of a rollout
  // panel.
  //
  // Each entry below mirrors one modifySelectedIntField()/
  // modifySelectedFloatField() call above field-for-field - same
  // caption-turned-command-name, same bounds, same per-entity setter
  // (WIN3D re-sync folded in for Camera) and the same afterAllWrites
  // hook (Solid Power/Section Resolution's allSolidImpacts.
  // calculate_ImpactOnSections() refresh) where that call used one.
  // Material/Tessellation/Layer/Weight are shared by Face and Polyline
  // (same as "Change Layer"/"Assign Layer" already dispatch across
  // either), so those four go through the two-category HashMap form of
  // putSelectedIntValueAction(); every other field only ever applies to
  // one category, so those use the plain single-category overload.
  //
  // Model2D's File Index is the one field left out of this generic
  // machinery entirely: its upper bound is per-entity (each instance's
  // own Kind.fileCount, not a fixed constant), and - exactly as
  // drawPropertiesModifySelectedTab()'s own "model2d" branch requires -
  // it's only valid when every selected Model2D shares one Kind, a check
  // putSelectedIntValueAction() has no way to express. It gets its own
  // small putAction(...) body instead, mirroring that branch's own
  // same-Kind guard directly.

  // --- Properties > Defaults ------------------------------------------
  // Shows just the one Create/Modify menu item last selected (any tab,
  // not only this one) its own relevant User3D.creatorXxx default(s),
  // editable directly - no staging, no confirm button. Every menu item
  // still arms/runs immediately the moment it's clicked, exactly as
  // clicking it in the menu always has; this tab is purely a read/write
  // window onto whichever one ran most recently, so the fields can be
  // dialed in afterwards (or before the next click of the same item)
  // without a detour through Geometry > Entourage (where most of these
  // same fields also live, for the ones that have a natural home
  // there) and back. There used to be a two-stage "select a menu item,
  // stage its fields here, press a confirm button to actually arm it"
  // mechanism; it added a click for the ~44 menu items where the
  // button did nothing the direct click wouldn't already have done,
  // and the one real problem it was covering for -
  // Box/Octahedron/Sphere/Cylinder/Cushion clobbering each other's
  // superellipsoid powers on every click - is now fixed at its actual
  // source (each of those 5 has its own persistent
  // creatorXxxPowerX/Y/Z fields, user3D.pde, rather than all 5 sharing
  // one mutable triple), so nothing is left for staging to buy; and a
  // persistent "show every field for every operation at once" panel
  // (an earlier version of this comment/tab) turned out to be too much
  // all at once, hence dispatching on just the last-selected key below
  // instead.
  //
  // lastSelectedOperationActionKey (set by noteOperationSelected(),
  // called from UI_menuBar.runSelectedItem() right alongside running
  // the action for real - never instead of it) is the lowercase
  // allActions key of whichever Create/Modify menu item with its own
  // curated field set (hasOwnDefaultsFields(), below) ran most
  // recently; null means nothing has been selected yet this session, or
  // the last item selected had nothing of its own to show (a "Copy", a
  // camera command, ...).
  //
  // "Assign *" menu items (Modify's own, pickOrAssignFaceProperty()/
  // pickOrAssignModel1DProperty(), mouseClicked.pde) read back exactly
  // the same User3D.creatorXxx fields their own dispatch branch, below,
  // already shows - "Assign Pivot" is the one exception: its value
  // comes from the current selection's own pivot at click time
  // (Select3D.getPivot()), not from a stored creator default, so there
  // has never been anything of its own to show here, and it has no
  // branch below.
  //
  // A tracked "Pick *" result (trackPickOperation()/notePickCompleted(),
  // below - a separate, older mechanism, never part of the removed
  // staging: picking has always armed immediately, this only ever
  // controlled when its result got echoed back up here) still shows at
  // the very top, same as before, ahead of whatever the dispatch below
  // shows.
  //
  // Shared by every Create menu item whose click-time command takes
  // creatorCommandArgs()'s own 6-field prefix (mouseClicked.pde) -
  // Box/Pyramid/Plane/Surface/Icosahedron/Tetrahedron/Dodecahedron/
  // House1/2/3/Polyline/Spline/Cone/Polygon/Crown/Extrude/Arc all read
  // these same 6 User3D.creatorXxx fields at the moment the armed
  // tool's own click lands in WIN3D, so one shared block covers all of
  // them instead of repeating the same 6 lines per branch below.
  void drawCreatorCommonFields () {
    User3D.creatorMaterial = vm.creatorMaterial(1);
    User3D.creatorTessellation = vm.creatorTessellation(1);
    User3D.creatorLayer = vm.creatorLayer(1);
    User3D.creatorVisibility = vm.creatorVisibility(1);
    User3D.creatorWeight = vm.creatorWeight(1);
    User3D.creatorClosed = vm.creatorClosed(1);
  }

  // Shared by every "F(x,y)" parametric-surface menu item (Torus
  // included) - ParametricTypeIndex itself has no field here since each
  // menu item's own UI_setTo_Create_Parametric(n) call always stamps
  // its own fixed n at arm time regardless of what this tab shows, same
  // as every other Create preset's own fixed choice (e.g. "Box" always
  // arming CREATE.SuperOBJ); a field for it here would just be
  // misleading.
  void drawParametricStepsFields () {
    User3D.creatorParametricStepsU = vm.creatorParametricStepsU(1);
    User3D.creatorParametricStepsV = vm.creatorParametricStepsV(1);
  }

  // The five size-field groupings below all pull from the very same
  // three User3D.creatorLength/Width/Height fields (computeCreateParams(),
  // mouseClicded.pde - the "Creator Length"/"Creator Width"/"Creator
  // Height" spinner captions never change caption per shape), just in
  // the subset each shape's own click-time code actually reads: some
  // shapes read all 3, some read only 1 or 2, and a few read none at
  // all (Person, Surface/Face, Polyline/Spline, every Modify "Assign *"/
  // "Pick *" item never call computeCreateParams() in the first place).
  // Named for which fields they show, not what a given shape uses them
  // for (e.g. not "Diameter" for the length-only group), since the same
  // field means different things in different branches below (a
  // diameter for Icosahedron/Tetrahedron/Dodecahedron/Polygon, a radius
  // for Arc) and the spinner itself is always just "Creator Length".
  void drawCreatorSizeFields () {
    User3D.creatorLength = vm.creatorLength(1);
    User3D.creatorWidth = vm.creatorWidth(1);
    User3D.creatorHeight = vm.creatorHeight(1);
  }

  void drawCreatorLengthOnlyField () {
    User3D.creatorLength = vm.creatorLength(1);
  }

  void drawCreatorLengthWidthFields () {
    User3D.creatorLength = vm.creatorLength(1);
    User3D.creatorWidth = vm.creatorWidth(1);
  }

  void drawCreatorLengthHeightFields () {
    User3D.creatorLength = vm.creatorLength(1);
    User3D.creatorHeight = vm.creatorHeight(1);
  }

  void drawCreatorHeightOnlyField () {
    User3D.creatorHeight = vm.creatorHeight(1);
  }

  void drawPropertiesDefaultsTab () {

    if (this.trackedPickActionKey != null) {
      this.drawTrackedPickField();
      return;
    }

    if (this.lastSelectedOperationActionKey == null) {
      this.modifySelectedMessage(
        "Select a Create or Modify menu item\nto see its own defaults here.",
        50 * this.view_S
      );
      return;
    }

    String key = this.lastSelectedOperationActionKey;

    if (key.equals("assign model1dsprops")) {
      User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
      User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
      User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
    } else if (key.equals("1d-tree")) {
      User3D.creatorModel1DTypeIndex = vm.creatorModel1DTypeIndex(1);
      User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
      User3D.creatorModel1DSeed = vm.creatorModel1DSeed(1);
      User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
      User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
      User3D.creatorModel1DBranchTilt = vm.creatorModel1DBranchTilt(1);
      User3D.creatorModel1DBranchTwist = vm.creatorModel1DBranchTwist(1);
      User3D.creatorModel1DBranchRatio = vm.creatorModel1DBranchRatio(1);
      User3D.creatorModel1DTreeBase = vm.creatorModel1DTreeBase(1);
      // Tree1's own h= parameter (mouseClicked.pde) reads
      // User3D.creatorHeight same as "2D-Tree" above - missing until
      // now, since this branch otherwise only ever showed Model1D's own
      // fields.
      this.drawCreatorHeightOnlyField();

    // Plain creatorCommandArgs()-only Create tools, split by which
    // subset of Length/Width/Height each one's own mouseClicked.pde
    // branch actually reads (computeCreateParams()): Pyramid reads all
    // 3 (a full box-like extent, same as the SuperOBJ presets below);
    // Plane and the three houses read Length+Width only (Plane's own
    // Mesh4 footprint, and each House's rx/ry footprint - ry doubling
    // as height too, but that reuse has no field of its own to show);
    // Icosahedron/Tetrahedron/Dodecahedron read Length alone as a
    // diameter; Surface (confirmed in actions.pde to be a bare alias
    // for UI_setTo_Create_Face()) and Polyline/Spline read none of the
    // three at all - they only ever get the shared 6-field prefix.
    } else if (key.equals("pyramid")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
    } else if (key.equals("plane") ||
               key.equals("house1") || key.equals("house2") || key.equals("house3")) {
      this.drawCreatorCommonFields();
      this.drawCreatorLengthWidthFields();
    } else if (key.equals("icosahedron") ||
               key.equals("tetrahedron") || key.equals("dodecahedron")) {
      this.drawCreatorCommonFields();
      this.drawCreatorLengthOnlyField();
    } else if (key.equals("surface") ||
               key.equals("polyline") || key.equals("spline")) {
      this.drawCreatorCommonFields();

    // Box/Octahedron/Sphere/Cylinder/Cushion - the 5 CREATE.SuperOBJ
    // presets (boxLikeCommandArgs()'s shared 6-field prefix, same as
    // above, plus the superellipsoid powers that actually distinguish
    // one preset from another). Each of the 5 now owns its own
    // persistent creatorXxxPowerX/Y/Z fields (user3D.pde) rather than
    // all 5 sharing one mutable triple that used to get stamped with a
    // fixed literal - and re-stamped right back over any edit - every
    // time its own menu item ran (UI_setTo_Create_Box()/Octahedron()/
    // Sphere()/Cylinder()/Cushion(), uiSetTo.pde), so editing one of
    // the 5 below is exactly as durable as editing any other creator
    // default on this tab, and switching between shapes never loses
    // either one's own edit.
    } else if (key.equals("box")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorBoxPowerX = vm.creatorBoxPowerX(1);
      User3D.creatorBoxPowerY = vm.creatorBoxPowerY(1);
      User3D.creatorBoxPowerZ = vm.creatorBoxPowerZ(1);
    } else if (key.equals("octahedron")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorOctahedronPowerX = vm.creatorOctahedronPowerX(1);
      User3D.creatorOctahedronPowerY = vm.creatorOctahedronPowerY(1);
      User3D.creatorOctahedronPowerZ = vm.creatorOctahedronPowerZ(1);
    } else if (key.equals("sphere")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorSpherePowerX = vm.creatorSpherePowerX(1);
      User3D.creatorSpherePowerY = vm.creatorSpherePowerY(1);
      User3D.creatorSpherePowerZ = vm.creatorSpherePowerZ(1);
    } else if (key.equals("cylinder")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorCylinderPowerX = vm.creatorCylinderPowerX(1);
      User3D.creatorCylinderPowerY = vm.creatorCylinderPowerY(1);
      User3D.creatorCylinderPowerZ = vm.creatorCylinderPowerZ(1);
    } else if (key.equals("cushion")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorCushionPowerX = vm.creatorCushionPowerX(1);
      User3D.creatorCushionPowerY = vm.creatorCushionPowerY(1);
      User3D.creatorCushionPowerZ = vm.creatorCushionPowerZ(1);

    // creatorCommandArgs()'s 6 fields plus one extra degree field -
    // Cone's own creatorConeDegree (plus all 3 size fields, same as
    // Pyramid/the 5 SuperOBJ presets above), or Polygon/Crown/Extrude/
    // Arc's shared creatorPolygonDegree (confirmed in mouseClicked.pde:
    // Arc reuses the Polygon family's own degree field, not a separate
    // one of its own) - Polygon/Arc read Length alone as a diameter/
    // radius, while Crown/Extrude read Length+Height (an extrude
    // height), so this group splits the same way the Pyramid/Plane/
    // Icosahedron group above does.
    } else if (key.equals("cone")) {
      this.drawCreatorCommonFields();
      this.drawCreatorSizeFields();
      User3D.creatorConeDegree = vm.creatorConeDegree(1);
    } else if (key.equals("polygon") || key.equals("arc")) {
      this.drawCreatorCommonFields();
      this.drawCreatorLengthOnlyField();
      User3D.creatorPolygonDegree = vm.creatorPolygonDegree(1);
    } else if (key.equals("crown") || key.equals("extrude")) {
      this.drawCreatorCommonFields();
      this.drawCreatorLengthHeightFields();
      User3D.creatorPolygonDegree = vm.creatorPolygonDegree(1);

    // Person/"2D-Tree" (CREATE.Person/CREATE.Plant) - MODEL2D billboard
    // creators with exactly one creator default each (PersonTypeIndex/
    // PlantTypeIndex), read straight off User3D at click time
    // (mouseClicked.pde), no m/tes/lyr/vsb/wgt/clz prefix at all.
    } else if (key.equals("person")) {
      User3D.creatorPersonTypeIndex = vm.creatorPersonTypeIndex(1);
    } else if (key.equals("2d-tree")) {
      User3D.creatorPlantTypeIndex = vm.creatorPlantTypeIndex(1);
      this.drawCreatorHeightOnlyField();

    // The "F(x,y)" parametric-surface family (PARENT_FX in
    // uiMenuBar.pde) - all 21 menu items arm the same CreateObject.
    // Parametric and share one generic U/V grid-resolution pair
    // (create3D.pde's add_ParametricSurface(): clampedStepsU/V feed
    // the same a/b loop regardless of n, confirmed by reading that
    // loop directly, not assumed from the n=0..7 range an older
    // comment there still names). ParametricTypeIndex itself is NOT
    // shown here - each menu item's own UI_setTo_Create_Parametric(n)
    // call always stamps its own fixed n at arm time regardless of
    // what this tab shows (same reasoning as Octahedron/Sphere/
    // Cylinder/Cushion above used to need, back when they shared one
    // triple), so showing it would be misleading. "Torus" alone also
    // gets TorusOuterRadius/TorusInnerRadius: add_ParametricSurface()'s
    // own comment states plainly that these only mean anything to n==7
    // (Torus) - every other n ignores them outright - so offering them
    // on the other 20 would show fields with no effect.
    } else if (key.equals("torus")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorTorusOuterRadius = vm.creatorTorusOuterRadius(1);
      User3D.creatorTorusInnerRadius = vm.creatorTorusInnerRadius(1);
    } else if (key.equals("torus knot")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorTorusKnotP = vm.creatorTorusKnotP(1);
      User3D.creatorTorusKnotQ = vm.creatorTorusKnotQ(1);
      User3D.creatorTorusKnotOuterRadius = vm.creatorTorusKnotOuterRadius(1);
      User3D.creatorTorusKnotInnerRadius = vm.creatorTorusKnotInnerRadius(1);
      User3D.creatorTorusKnotTubeRadius = vm.creatorTorusKnotTubeRadius(1);
    } else if (key.equals("supertoroid")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorSupertoroidOuterRadius = vm.creatorSupertoroidOuterRadius(1);
      User3D.creatorSupertoroidInnerRadius = vm.creatorSupertoroidInnerRadius(1);
      User3D.creatorSupertoroidTubeRoundness = vm.creatorSupertoroidTubeRoundness(1);
      User3D.creatorSupertoroidRingRoundness = vm.creatorSupertoroidRingRoundness(1);
    } else if (key.equals("enneper surface")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorEnneperExtent = vm.creatorEnneperExtent(1);
    } else if (key.equals("saddle surface") ||
               key.equals("tetra wave surface") ||
               key.equals("tetra sphere") || key.equals("grid sphere") ||
               key.equals("hyperbolic disc")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();

    // These 4 F(x,y) items get their own extra field(s) too - a second
    // tier of the same idea, promoted from bare unnamed inline literals
    // rather than top-of-function named locals (see this function's own
    // comment on them, create3D.pde). Conoid's own lineY/archY are kept
    // as two independent fields rather than one shared "span", so an
    // asymmetric rail/arch separation is possible, not just the old
    // fixed -1/+1 pair.
    } else if (key.equals("dome surface")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorDomeFrequency = vm.creatorDomeFrequency(1);
    } else if (key.equals("egg-crate surface")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorEggCrateAmplitude = vm.creatorEggCrateAmplitude(1);
    } else if (key.equals("monkey saddle")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorMonkeySaddleCoefficient = vm.creatorMonkeySaddleCoefficient(1);
    } else if (key.equals("conoid")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorConoidLineY = vm.creatorConoidLineY(1);
      User3D.creatorConoidArchY = vm.creatorConoidArchY(1);

    // These 8 F(x,y) items also get their own extra field(s), same
    // "Torus alone also gets TorusRatio" idea just above - each one is
    // read by exactly this one item's own add_ParametricSurface branch
    // (Hyperboloid of Revolution/Catenoid and Tractricoid/Dini's Surface
    // used to share one constant apiece; each pair now has its own
    // independent field, so showing one never silently edits the
    // other's default too).
    } else if (key.equals("paraboloid dome")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorParaboloidDomeDepthScale = vm.creatorParaboloidDomeDepthScale(1);
    } else if (key.equals("hyperboloid of revolution")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorHyperboloidHeightScale = vm.creatorHyperboloidHeightScale(1);
    } else if (key.equals("helicoid")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorHelicoidTurns = vm.creatorHelicoidTurns(1);
    } else if (key.equals("catenoid")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorCatenoidHeightScale = vm.creatorCatenoidHeightScale(1);
    } else if (key.equals("tractricoid")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorTractricoidTMax = vm.creatorTractricoidTMax(1);
    } else if (key.equals("scherk's surface")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorScherkHalfWidth = vm.creatorScherkHalfWidth(1);
    } else if (key.equals("dini's surface")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorDiniTMax = vm.creatorDiniTMax(1);
      User3D.creatorDiniTwistPitch = vm.creatorDiniTwistPitch(1);
    } else if (key.equals("seashell")) {
      this.drawParametricStepsFields();
      this.drawCreatorSizeFields();
      User3D.creatorSeashellTurns = vm.creatorSeashellTurns(1);
      User3D.creatorSeashellGrowth = vm.creatorSeashellGrowth(1);
      User3D.creatorSeashellHeightScale = vm.creatorSeashellHeightScale(1);
      User3D.creatorSeashellOuterRadius = vm.creatorSeashellOuterRadius(1);
      User3D.creatorSeashellInnerRadius = vm.creatorSeashellInnerRadius(1);

    // Modify's own "Assign *" menu items (pickOrAssignFaceProperty(),
    // mouseClicked.pde) - each one, on a clicked Face/Polyline/Group,
    // writes exactly one of these same 5 User3D.creatorXxx fields back
    // onto the clicked object; "Assign Pivot" isn't included since its
    // own value comes from the current selection's pivot at click time
    // (Select3D.getPivot()), not from a stored creator default - there
    // is nothing of its own to show.
    } else if (key.equals("assign seed/material")) {
      User3D.creatorMaterial = vm.creatorMaterial(1);
    } else if (key.equals("assign tessellation")) {
      User3D.creatorTessellation = vm.creatorTessellation(1);
    } else if (key.equals("assign layer")) {
      User3D.creatorLayer = vm.creatorLayer(1);
    } else if (key.equals("assign visibility")) {
      User3D.creatorVisibility = vm.creatorVisibility(1);

    // Modify's single-field "Assign *" items for Model1D
    // (pickOrAssignModel1DProperty(), mouseClicked.pde) - the same
    // three fields "Assign Model1DsProps" shows all at once, above,
    // each offered on its own here too since each has its own menu
    // item.
    } else if (key.equals("assign degreemax")) {
      User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
    } else if (key.equals("assign trunksize")) {
      User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
    } else if (key.equals("assign leafsize")) {
      User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
    }
  }

  // The curated set of menu items (allActions' own lowercase keys)
  // UI_menuBar.runSelectedItem() also hands to noteOperationSelected()
  // (below), right alongside running the action for real, so
  // drawPropertiesDefaultsTab()'s own if/else chain above has a
  // matching branch for every key listed here (and vice versa) - a
  // selected operation with no matching branch would show nothing to
  // adjust at all. Kept as a local array + linear search (not a field)
  // since a non-static inner class can't hold a static final array -
  // this runs once per menu click, not per frame, so it costs nothing
  // worth avoiding.
  boolean hasOwnDefaultsFields (String actionKey) {
    String[] keys = {
      "assign model1dsprops", "1d-tree",
      "box", "octahedron", "sphere", "cylinder", "cushion",
      "pyramid", "plane", "surface",
      "icosahedron", "tetrahedron", "dodecahedron",
      "house1", "house2", "house3",
      "polyline", "spline",
      "cone", "polygon", "crown", "extrude", "arc",
      "person", "2d-tree",
      "assign seed/material", "assign tessellation", "assign layer", "assign visibility",
      "assign degreemax", "assign trunksize", "assign leafsize",
      "torus", "torus knot", "supertoroid", "dome surface", "egg-crate surface", "saddle surface", "monkey saddle",
      "scherk's surface", "enneper surface", "tetra wave surface", "tetra sphere", "grid sphere",
      "seashell", "hyperbolic disc", "paraboloid dome", "hyperboloid of revolution",
      "catenoid", "tractricoid", "dini's surface", "helicoid", "conoid"
    };
    for (String key : keys) {
      if (key.equals(actionKey)) return true;
    }
    return false;
  }

  // Called only from UI_menuBar.runSelectedItem(), right alongside
  // running the action for real (never instead of it, unlike the
  // removed staging mechanism) - only when hasOwnDefaultsFields()
  // above already said yes. actionKey is that same lowercase key;
  // drawPropertiesDefaultsTab()'s own if/else chain, above, dispatches
  // on it the next time this tab draws.
  void noteOperationSelected (String actionKey) {
    this.lastSelectedOperationActionKey = actionKey;

    // Selecting a Create/Modify operation re-arms the tool to something
    // else entirely, so any Pick this tab was tracking from before no
    // longer applies - same "silently replace it" reasoning as
    // selecting a second Create/Modify item already follows.
    this.trackedPickActionKey = null;
    this.trackedPickHasHappened = false;

    this.revise();
  }

  // The curated set of "Pick *" menu items UI_menuBar.runSelectedItem()
  // runs immediately - picking reads from whatever the user clicks next,
  // there has never been anything to defer - but also hands to
  // trackPickOperation() so this tab can show the result once it
  // lands. Deliberately the same fields the "Assign *"/Create groups
  // above already cover (Seed/Material, Tessellation, Layer,
  // Visibility, DegreeMax, TrunkSize, LeafSize, Model1DsProps) -
  // confirmed in uiMenuBar.pde to be the only "Pick *" items the menu
  // actually exposes; "Pick Weight"/"Pick BranchTilt"/"Pick
  // BranchTwist"/"Pick BranchRatio"/"Pick TreeBase" have no menu items
  // of their own, same as their "Assign *" counterparts.
  boolean isPickOperation (String actionKey) {
    String[] keys = {
      "pick seed/material", "pick tessellation", "pick layer", "pick visibility",
      "pick degreemax", "pick trunksize", "pick leafsize", "pick model1dsprops"
    };
    for (String key : keys) {
      if (key.equals(actionKey)) return true;
    }
    return false;
  }

  // Called only from UI_menuBar.runSelectedItem(), only when
  // isPickOperation() above already said yes, and only AFTER it has
  // already run the real Pick action (which arms the tool - nothing
  // here arms anything). actionKey is that same lowercase key;
  // drawTrackedPickField(), below, uses it to know which field(s) to
  // show once notePickCompleted() reports a matching pick.
  void trackPickOperation (String actionKey, String label) {
    this.trackedPickActionKey = actionKey;
    this.trackedPickHasHappened = false;

    // Tracking a Pick re-arms away from whatever Create/Modify operation
    // this tab was last showing - same "silently replace it" reasoning
    // as noteOperationSelected()'s own symmetric clear, above.
    this.lastSelectedOperationActionKey = null;

    this.revise();
  }

  // Called from mouseClicked.pde's pickOrAssignFaceProperty()/
  // pickOrAssignModel1DProperty(), once per matched "Pick *" branch,
  // every time a pick actually lands - not just once per arm. Checked
  // against trackedPickActionKey itself (not just "some tracked key is
  // set") so an unrelated pick made some other way (the toolbar, say,
  // while this tab happens to be showing a different tracked key) can
  // never flip the wrong field's "picked" state.
  void notePickCompleted (String actionKey) {
    if (!actionKey.equals(this.trackedPickActionKey)) return;

    this.trackedPickHasHappened = true;
    this.revise();
  }

  // Dispatches on trackedPickActionKey - drawn (and returned from)
  // right at the top of drawPropertiesDefaultsTab() whenever a Pick is
  // being tracked, ahead of (and instead of) its own last-selected
  // Create/Modify dispatch. Shows nothing of the field itself until
  // trackedPickHasHappened is true,
  // per this whole mechanism's own point: a picked value is shown
  // after picking it, never before (a leftover value from whatever was
  // last picked, or never picked at all, would misrepresent what this
  // particular click is about to read).
  void drawTrackedPickField () {

    if (!this.trackedPickHasHappened) {
      this.modifySelectedMessage(
        "Click an object in the viewport\nto pick its value.",
        50 * this.view_S
      );
      return;
    }

    String key = this.trackedPickActionKey;

    if (key.equals("pick seed/material")) {
      User3D.creatorMaterial = vm.creatorMaterial(1);
    } else if (key.equals("pick tessellation")) {
      User3D.creatorTessellation = vm.creatorTessellation(1);
    } else if (key.equals("pick layer")) {
      User3D.creatorLayer = vm.creatorLayer(1);
    } else if (key.equals("pick visibility")) {
      User3D.creatorVisibility = vm.creatorVisibility(1);
    } else if (key.equals("pick degreemax")) {
      User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
    } else if (key.equals("pick trunksize")) {
      User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
    } else if (key.equals("pick leafsize")) {
      User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
    } else if (key.equals("pick model1dsprops")) {
      User3D.creatorModel1DDegreeMax = vm.creatorModel1DDegreeMax(1);
      User3D.creatorModel1DTrunkSize = vm.creatorModel1DTrunkSize(1);
      User3D.creatorModel1DLeafSize = vm.creatorModel1DLeafSize(1);
    }
  }

  void registerReassignActions () {

    { // Material (face/polyline)
      HashMap<String, IntFieldGetter> g = new HashMap<String, IntFieldGetter>();
      g.put("face", (idx) -> allFaces.getMaterial(idx));
      g.put("polyline", (idx) -> allPolylines.getMaterial(idx));
      HashMap<String, IntFieldSetter> s = new HashMap<String, IntFieldSetter>();
      s.put("face", (idx, v) -> allFaces.setMaterial(idx, v));
      s.put("polyline", (idx, v) -> allPolylines.setMaterial(idx, v));
      putSelectedIntValueAction("Reassign Material", g, s, 0, 8, 1, null);
    }

    { // Tessellation (face/polyline)
      HashMap<String, IntFieldGetter> g = new HashMap<String, IntFieldGetter>();
      g.put("face", (idx) -> allFaces.getTessellation(idx));
      g.put("polyline", (idx) -> allPolylines.getTessellation(idx));
      HashMap<String, IntFieldSetter> s = new HashMap<String, IntFieldSetter>();
      s.put("face", (idx, v) -> allFaces.setTessellation(idx, v));
      s.put("polyline", (idx, v) -> allPolylines.setTessellation(idx, v));
      putSelectedIntValueAction("Reassign Tessellation", g, s, 0, 4, 1, null);
    }

    { // Layer (face/polyline)
      HashMap<String, IntFieldGetter> g = new HashMap<String, IntFieldGetter>();
      g.put("face", (idx) -> allFaces.getLayer(idx));
      g.put("polyline", (idx) -> allPolylines.getLayer(idx));
      HashMap<String, IntFieldSetter> s = new HashMap<String, IntFieldSetter>();
      s.put("face", (idx, v) -> allFaces.setLayer(idx, v));
      s.put("polyline", (idx, v) -> allPolylines.setLayer(idx, v));
      putSelectedIntValueAction("Reassign Layer", g, s, 0, 16, 1, null);
    }

    { // Weight (face/polyline)
      HashMap<String, IntFieldGetter> g = new HashMap<String, IntFieldGetter>();
      g.put("face", (idx) -> allFaces.getWeight(idx));
      g.put("polyline", (idx) -> allPolylines.getWeight(idx));
      HashMap<String, IntFieldSetter> s = new HashMap<String, IntFieldSetter>();
      s.put("face", (idx, v) -> allFaces.setWeight(idx, v));
      s.put("polyline", (idx, v) -> allPolylines.setWeight(idx, v));
      putSelectedIntValueAction("Reassign Weight", g, s, -20, 20, 1, null);
    }

    { // Phase Ratio (face/polyline/model1d/model2d/solid) - command-bar
      // counterpart of the "Phase Ratio" Spinner added to
      // drawPropertiesModifySelectedTab()'s own per-category branches
      // (uiRollout.pde's own comment there), same HashMap-of-categories
      // shape as Material/Weight above.
      HashMap<String, FloatFieldGetter> g = new HashMap<String, FloatFieldGetter>();
      g.put("face", (idx) -> allFaces.getPhaseRatio(idx));
      g.put("polyline", (idx) -> allPolylines.getPhaseRatio(idx));
      g.put("model1d", (idx) -> allModel1Ds.getPhaseRatio(idx));
      g.put("model2d", (idx) -> allModel2Ds.getPhaseRatio(idx));
      g.put("solid", (idx) -> allSolids.getPhaseRatio(idx));
      HashMap<String, FloatFieldSetter> s = new HashMap<String, FloatFieldSetter>();
      s.put("face", (idx, v) -> allFaces.setPhaseRatio(idx, v));
      s.put("polyline", (idx, v) -> allPolylines.setPhaseRatio(idx, v));
      s.put("model1d", (idx, v) -> allModel1Ds.setPhaseRatio(idx, v));
      s.put("model2d", (idx, v) -> allModel2Ds.setPhaseRatio(idx, v));
      s.put("solid", (idx, v) -> allSolids.setPhaseRatio(idx, v));
      putSelectedFloatValueAction("Reassign Phase Ratio", g, s, 0, 1, 0.01, null);
    }

    // Model1D
    putSelectedIntValueAction("Reassign Type Index", "model1d",
      (idx) -> allModel1Ds.getType(idx), (idx, v) -> allModel1Ds.setType(idx, v), 0, 0, 1);
    putSelectedIntValueAction("Reassign Degree Max", "model1d",
      (idx) -> allModel1Ds.getDegreeMax(idx), (idx, v) -> allModel1Ds.setDegreeMax(idx, v), 0, 12, 1);
    putSelectedIntValueAction("Reassign Seed", "model1d",
      (idx) -> allModel1Ds.getSeed(idx), (idx, v) -> allModel1Ds.setSeed(idx, v), -1, 32767, 1);
    putSelectedFloatValueAction("Reassign Trunk Size", "model1d",
      (idx) -> allModel1Ds.getTrunkSize(idx), (idx, v) -> allModel1Ds.setTrunkSize(idx, v), 0, 10, 0.1);
    putSelectedFloatValueAction("Reassign Leaf Size", "model1d",
      (idx) -> allModel1Ds.getLeafSize(idx), (idx, v) -> allModel1Ds.setLeafSize(idx, v), 0, 1, 0.01);
    putSelectedFloatValueAction("Reassign Branch Tilt", "model1d",
      (idx) -> allModel1Ds.getBranchTilt(idx), (idx, v) -> allModel1Ds.setBranchTilt(idx, v), 0, 360, 5);
    putSelectedFloatValueAction("Reassign Branch Twist", "model1d",
      (idx) -> allModel1Ds.getBranchTwist(idx), (idx, v) -> allModel1Ds.setBranchTwist(idx, v), 0, 360, 5);
    putSelectedFloatValueAction("Reassign Branch Ratio", "model1d",
      (idx) -> allModel1Ds.getBranchRatio(idx), (idx, v) -> allModel1Ds.setBranchRatio(idx, v), 0.05, 1, 0.05);
    putSelectedFloatValueAction("Reassign Tree Base", "model1d",
      (idx) -> allModel1Ds.getTreeBase(idx), (idx, v) -> allModel1Ds.setTreeBase(idx, v), 0, 4, 0.1);

    // Model2D - File Index, bespoke (see this method's own leading
    // comment above for why): dynamic per-Kind bound, same-Kind guard.
    putAction("Reassign File Index", (args) -> {
      ArrayList<ExtraParamsSelectionTarget> list = currentExtraParamsSelectionList();
      if (list.size() == 0) {
        printError("Reassign File Index: select one or more entities first.");
        return;
      }

      String category = list.get(0).category;
      ArrayList<Integer> indices = new ArrayList<Integer>();
      for (ExtraParamsSelectionTarget t : list) {
        if (!t.category.equals(category)) {
          printError("Reassign File Index: select entities of a single category.");
          return;
        }
        indices.add(t.index);
      }

      if (!category.equals("model2d")) {
        printError("Reassign File Index does not apply to this entity's category.");
        return;
      }

      Model2DKind firstKind = allModel2Ds.Kind[indices.get(0)];
      for (int idx : indices) {
        if (allModel2Ds.Kind[idx] != firstKind) {
          printError("Reassign File Index: select Model2D entities of a single kind.");
          return;
        }
      }

      if (args.length < 2) {
        printError("Reassign File Index 1.." + firstKind.fileCount);
        return;
      }

      int requested;
      try {
        requested = Integer.parseInt(args[1]);
      }
      catch (Exception ex) {
        printError("Invalid value for Reassign File Index: " + args[1]);
        return;
      }

      // 1..fileCount, not 0..fileCount - see drawPropertiesModifySelectedTab()'s
      // own "model2d" branch (this same file, above) for why: index 0 is
      // Model2DKind's own deliberate null placeholder (model2DKind.pde),
      // not a real file, and writing it into an already-placed entity's
      // FileIndex NPEs the next time anything renders it.
      if ((requested < 1) || (requested > firstKind.fileCount)) {
        printError("Reassign File Index must be between 1 and " + firstKind.fileCount);
        return;
      }

      boolean changed = false;
      for (int idx : indices) { if (allModel2Ds.FileIndex[idx] != requested) { changed = true; break; } }

      if (changed) {
        beginScene3DChange();
        for (int idx : indices) allModel2Ds.FileIndex[idx] = requested;
        endScene3DChange();
        UI_rollout.revise();
      }
    });

    // Camera - WIN3D re-sync folded into every setter, same reasoning as
    // the "camera" branch in drawPropertiesModifySelectedTab() above.
    putSelectedIntValueAction("Reassign Type", "camera",
      (idx) -> allCameras.get_type(idx),
      (idx, v) -> { allCameras.set_type(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); },
      0, 1, 1);
    putSelectedFloatValueAction("Reassign Zoom", "camera",
      (idx) -> allCameras.get_zoom(idx),
      (idx, v) -> { allCameras.set_zoom(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); },
      1, 170, 1);
    putSelectedFloatValueAction("Reassign Position Step", "camera",
      (idx) -> allCameras.get_posT(idx),
      (idx, v) -> { allCameras.set_posT(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); },
      0.01, 100, 0.1);
    putSelectedFloatValueAction("Reassign Rotation Step", "camera",
      (idx) -> allCameras.get_rotT(idx),
      (idx, v) -> { allCameras.set_rotT(idx, v); if (idx == WIN3D.currentCameraIndex) WIN3D.apply_currentCameraIndex(); },
      0.1, 180, 1);

    // Solid - Power X/Y/Z, each refreshing the impact study once per
    // edit (afterAllWrites), same as the "solid" branch above.
    putSelectedFloatValueAction("Reassign Power X", "solid",
      (idx) -> allSolids.get_powX(idx), (idx, v) -> allSolids.set_powX(idx, v),
      0.25, 16, 0.25, () -> allSolidImpacts.calculate_ImpactOnSections());
    putSelectedFloatValueAction("Reassign Power Y", "solid",
      (idx) -> allSolids.get_powY(idx), (idx, v) -> allSolids.set_powY(idx, v),
      0.25, 16, 0.25, () -> allSolidImpacts.calculate_ImpactOnSections());
    putSelectedFloatValueAction("Reassign Power Z", "solid",
      (idx) -> allSolids.get_powZ(idx), (idx, v) -> allSolids.set_powZ(idx, v),
      0.25, 16, 0.25, () -> allSolidImpacts.calculate_ImpactOnSections());

    // Section - Resolution, mirroring resX onto resY exactly the way
    // the "section" branch above does.
    putSelectedIntValueAction("Reassign Resolution", "section",
      (idx) -> allSections.get_resX(idx),
      (idx, v) -> { allSections.set_resX(idx, v); allSections.set_resY(idx, v); },
      100, 1600, 100,
      () -> allSolidImpacts.calculate_ImpactOnSections());
  }

  // CHILD_SCENE_EXPLORER_SELECT - the Scene Explorer's own tree view.
  // buildSceneExplorerRows() (sceneExplorer.pde) does all the actual
  // data work (what rows exist, in what order, which entities each one
  // represents) - this just walks its result and draws/clicks each row.
  // Which category-rows are currently expanded persists here, across
  // frames, the same way extraParamsRowLevel does for PARENT_EXTRA_PARAMS,
  // but as a flat set of "currently expanded" keys (a Scene Explorer
  // row's own toggle has only two states, not extraParamsLevelToggle()'s
  // own typeable 0/1 spinner, so a HashSet is all this needs).
  java.util.HashSet<String> sceneExplorerExpandedKeys = new java.util.HashSet<String>();

  // "show only visible" filter state (sceneExplorer.pde's own
  // sceneExplorerFilterVisible()) - persists across frames the same way
  // sceneExplorerExpandedKeys does, and the same way, is purely this
  // tab's own UI state: it narrows which rows buildSceneExplorerRows()
  // returns, it never touches any entity's actual visibility.
  boolean sceneExplorerShowOnlyVisible = false;

  // "filter by phase ratio range" state - sceneExplorer.pde's own
  // sceneExplorerFilterPhaseRatioRange(), same persists-across-frames/
  // purely-this-tab's-own-UI-state treatment as sceneExplorerShowOnlyVisible
  // just above. sceneExplorerFilterByPhaseRatio gates whether the range is
  // even applied (unchecked = every row shows, same as the min/max
  // defaulting to the full 0..1 range would); min/max persist their own
  // last-set values independent of the checkbox so re-checking it
  // doesn't lose them.
  boolean sceneExplorerFilterByPhaseRatio = false;
  float sceneExplorerPhaseRatioMin = 0;
  float sceneExplorerPhaseRatioMax = 1;

  // CHILD_SCHEDULE_ACTIVITIES's own tree state - same "persists across
  // frames, purely this tab's own UI state" treatment as
  // sceneExplorerExpandedKeys above. currentActivityIndex/
  // currentWbsNodeIndex are this tab's own single "current" pointer
  // (deliberately not a Select3D-style array: Activities/WbsNodes are
  // Schedule-history entities, never part of Select3D's own selection
  // system - scheduleLinking.pde's own header comment on why linking an
  // Activity to a scene entity goes through extraParams instead, not
  // through adding Activities to EXTRAPARAMS_CATEGORIES). -1 means
  // nothing is currently chosen. Phase B's own field-editing panel reads
  // currentActivityIndex; nothing writes to either Activity/WbsNodes
  // fields yet in this Phase A.
  java.util.HashSet<String> scheduleExplorerExpandedKeys = new java.util.HashSet<String>();
  int currentActivityIndex = -1;
  int currentWbsNodeIndex = -1;
  // Which of the two a tree click/creation most recently set - "wbs",
  // "activity", or "" (neither yet) - so drawScheduleActivitiesTab()'s
  // own detail panel (Phase C) knows which one to show below the tree:
  // currentActivityIndex/currentWbsNodeIndex are two independent
  // pointers (a WBS and an Activity can each have their own "last
  // chosen" value at once), so neither alone says which was chosen most
  // recently.
  String currentScheduleSelectionKind = "";

  // drawScheduleCalendarsTab()'s own "Add Exception Day" picker state -
  // one shared day-count, not one per Calendar: there's only ever one
  // in-progress "day about to be added" at a time, regardless of which
  // Calendar's own Add Exception Day button eventually commits it, same
  // reason this tab draws the Year/Month/Day picker itself only once
  // rather than once per Calendar row.
  float calendarExceptionDayStaging = 0;

  // drawScheduleCalendarsTab()'s own Season-adding panel state - which
  // Calendar's own "Add Season"/"Generate Climate Season" form (if
  // either is open at all) is currently expanded, and which of the two
  // it is - same "only one in-progress thing at a time, shared rather
  // than per-Calendar" shape calendarExceptionDayStaging just above
  // already uses. AddCalendarSeason's own manual month/day range and
  // GenerateClimateSeason's own layer/stat/threshold rule
  // (scheduleMenuActions.pde; calendars.pde's own CalendarSeason header
  // comment has the full design) share nothing but the trailing name
  // field, so each gets its own staging fields below rather than one
  // shared set with unused members depending on which form is open.
  int calendarSeasonFormOpenFor = -1;
  String calendarSeasonFormKind = ""; // "manual" or "climate" - meaningless while calendarSeasonFormOpenFor is -1
  int calendarSeasonStartMonth = 1;
  int calendarSeasonStartDay = 1;
  int calendarSeasonEndMonth = 1;
  int calendarSeasonEndDay = 1;
  String calendarSeasonNameStaging = "";
  int calendarSeasonLayerId = -1; // -1 = not yet picked - LAYER's own id field (layers.pde), not an index into allLayers
  int calendarSeasonStatId = -1; // -1 = not yet picked - an index into STAT_N_Title (globalVariables.pde)
  boolean calendarSeasonComparisonBelow = true;
  float calendarSeasonThreshold = 0;

  // "Refine with NAEFS Forecast"'s own TwoWay/OneWay mode toggle
  // (RefineCalendarSeasonWithEnsembleForecast's own 3rd argument;
  // CalendarSeason's own header comment, calendars.pde, on what each
  // mode means) - shared across every Calendar/season row rather than
  // per-season, same reasoning as the staging fields just above: at
  // most one meaningful in-progress choice exists at a time.
  boolean calendarSeasonRefineTwoWay = true;

  // drawScheduleSelectedActivityTab()'s own "Parallelize Activity" form state
  // (scheduleParallelizeActivity.pde's own header comment has the full
  // design) - parallelizeActivityFormOpenFor tracks WHICH Activity's own form
  // is open (-1 = none), same shape calendarSeasonFormOpenFor above
  // uses for "at most one in-progress choice at a time"; the other four
  // fields are shared staging values for whichever Activity's form is
  // currently open, reset to these same defaults each time a NEW
  // Activity's form is opened (see drawScheduleSelectedActivityTab()'s
  // own open/close toggle) rather than persisted per-Activity.
  int parallelizeActivityFormOpenFor = -1;
  int parallelizeActivityN = 4;
  float parallelizeActivityStartPercent = 5;
  float parallelizeActivityFinishPercent = 10;
  boolean parallelizeActivityWrapInWbs = false;

  // drawScheduleSelectedActivityTab()'s own "Split Activity" form state
  // (scheduleSplitActivity.pde's own header comment has the full
  // two-branch design) - same shape as the Parallelize fields just
  // above. splitActivityN/Gap are only ever shown/used by the NOT-On-
  // Hold branch - the On Hold branch needs no staged input at all
  // (its own cut point is just the Activity's own suspendDate), so the
  // form only ever draws them when isCurrentlyOnHold() is false.
  int splitActivityFormOpenFor = -1;
  int splitActivityN = 2;
  float splitActivityGap = 0;
  boolean splitActivityWrapInWbs = false;

  // drawScheduleCriticalPathTab()'s own cached result - null until
  // scheduleComputeCriticalPath() (scheduleMenuActions.pde) has run at
  // least once, then held transiently (never saved to the project file)
  // until the next Schedule or Calendar edit discards it via
  // invalidateCriticalPathResult() below - see criticalPath.pde's own
  // header comment for the full "one-shot, recompute on demand" design.
  CriticalPathResult criticalPathResult = null;

  void invalidateCriticalPathResult () {
    this.criticalPathResult = null;
  }

  // drawScheduleResourcesTab()'s own cached result - same "one-shot,
  // recompute on demand, cleared by the next relevant edit" shape
  // criticalPathResult just above already follows; see resources.pde's
  // own header comment for the full design.
  ResourceOverallocationResult resourceOverallocationResult = null;

  void invalidateResourceOverallocationResult () {
    this.resourceOverallocationResult = null;
  }

  // drawScheduleClashDetectionTab()'s own cached result - same
  // "one-shot, recompute on demand, cleared by the next relevant edit"
  // shape criticalPathResult/resourceOverallocationResult above already
  // follow; see attemptClashDetection.pde's own header comment for the
  // full design. Cleared by BOTH endScheduleChange() AND
  // endScene3DChange() (globalFunctions.pde) - unlike those two, this
  // result depends on state from both histories at once (Activity
  // dates from Schedule, Polyline geometry/links/clearance overrides
  // from Scene3D).
  ClashDetectionResult clashDetectionResult = null;

  void invalidateClashDetectionResult () {
    this.clashDetectionResult = null;
  }

  // drawScheduleSelectedActivityTab()'s own "+ Assign Resource" panel
  // state - same role scheduleAddingLink/pendingLinkTargetActivity/...
  // already play for that tab's own "+ Add Link" panel, just below.
  boolean scheduleAssigningResource = false;
  int pendingAssignResourceIndex = -1;
  float pendingAssignResourceUnits = 1;

  // drawScheduleSelectedActivityTab()'s own "+ Add Link" panel state -
  // a Link is created against whatever Activity is currently selected
  // (currentActivityIndex) and a second, separately-chosen target
  // Activity, so these need their own pointer/fields distinct from
  // currentActivityIndex itself. Reset to the defaults below whenever
  // the panel is closed or a Link is actually created, so re-opening it
  // for a different Activity never carries over a stale target/type/lag.
  boolean scheduleAddingLink = false;
  int pendingLinkTargetActivity = -1;
  boolean pendingLinkIsFromCurrent = true; // true: current -> target (current is predecessor); false: target -> current
  String pendingLinkType = "FS"; // cycles FS/SS/FF/SF - see links.pde's own header comment
  float pendingLinkLag = 0;

  // drawScheduleActivitiesTab()'s own WBS "Reparent" panel toggle - the
  // target itself is just this.currentWbsNodeIndex (reparenting is
  // always "move the WBS node currently selected"), so unlike the Add
  // Link panel above this needs only the one toggle, no separate
  // pending-target field of its own.
  boolean scheduleReparentingWbs = false;

  // CHILD_SCENE_EXPLORER_SELECT/_ISOLATE/_LOOK_AT share this one tree
  // view - same rows, same expand/filter state (sceneExplorerExpandedKeys/
  // sceneExplorerShowOnlyVisible just above are deliberately NOT
  // per-tab: it's the same tree, so a Group expanded in one tab stays
  // expanded after switching to another). The three tabs differ only
  // in what a plain row click DOES once it has that row's own targets,
  // which is exactly what onRowClicked (one short lambda per tab,
  // below) decides - same "pass a callback instead of tripling this
  // whole method" shape sceneExplorerAppendGroupLikeRows() already
  // uses for its own idsForCategory (sceneExplorer.pde).
  void drawSceneExplorerTreeTab (java.util.function.Consumer<ArrayList<ExtraParamsSelectionTarget>> onRowClicked) {

    this.drawSceneExplorerShowOnlyVisibleToggle(this.cX + 10 * this.view_S, Y_control);
    this.drawSceneExplorerPhaseRatioRangeFilter(this.cX + 10 * this.view_S, Y_control);

    ArrayList<SceneExplorerRow> rows = buildSceneExplorerRows(
      this.sceneExplorerExpandedKeys, this.sceneExplorerShowOnlyVisible,
      this.sceneExplorerFilterByPhaseRatio, this.sceneExplorerPhaseRatioMin, this.sceneExplorerPhaseRatioMax
    );

    if (rows.size() == 0) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(
        this.sceneExplorerShowOnlyVisible ? "Nothing visible to show." : "Nothing in the scene yet.",
        this.cX + 10 * this.view_S, Y_control + 20 * this.view_S
      );
      Y_control += 50 * this.view_S;
      return;
    }

    for (SceneExplorerRow row : rows) {
      int selectionState = extraParamsSelectionStateFor(row.targets);
      boolean clicked = this.drawSceneExplorerRow(
        this.cX + 10 * this.view_S, Y_control, row.label, row.depth, selectionState,
        row.hasToggle, row.expanded, this.sceneExplorerExpandedKeys, row.expandKey
      );
      if (clicked) {
        onRowClicked.accept(row.targets);
      }
    }
  }

  void drawSceneExplorerSelectTab () {
    this.drawSceneExplorerTreeTab((targets) -> {
      this.selectSceneExplorerTargets(targets);
    });
  }

  // Isolate still selects first (same visual feedback as the Select
  // tab - the 3D viewport highlights whatever just got isolated), then
  // calls Modify3D.isolateTargets(targets) - the row-target-direct
  // isolate (modify3D.pde's own comment there explains why this can't
  // just be Modify3D.isolate_Selection() plus a currentObjectCategory
  // left over from selectSceneExplorerTargets()).
  void drawSceneExplorerIsolateTab () {
    this.drawSceneExplorerTreeTab((targets) -> {
      this.selectSceneExplorerTargets(targets);
      Modify3D.isolateTargets(targets);
    });
  }

  // Look At: selects first (same reasoning as Isolate above), then
  // WIN3D.look_3DViewport_towards_Targets(targets) - the
  // row-target-direct look-at (viewport3D.pde's own comment there) -
  // plus the same "automatically set another choice of interest" +
  // view_changed() wrapping UI_setTo_View_LookAtSelection() itself
  // does around WIN3D.look_3DViewport_towards_Selection() (uiSetTo.pde).
  void drawSceneExplorerLookAtTab () {
    this.drawSceneExplorerTreeTab((targets) -> {
      this.selectSceneExplorerTargets(targets);
      WIN3D.look_3DViewport_towards_Targets(targets);
      UI_setTo_View_CameraDistance(0);
      UI_toolBar.revise();
      view_changed();
    });
  }

  // A small checkbox above the tree itself - same box-plus-click shape
  // as drawSceneExplorerRow()'s own expand toggle just below (reused
  // rather than routed through the numeric Spinner() family, which is
  // built for the rollout's model-mutating parameters, not a plain
  // view-only UI flag like this one), but drawn standalone since it
  // isn't a row of the tree and has no selection highlight of its own.
  // Flips this.sceneExplorerShowOnlyVisible directly on click; advances
  // Y_control by its own height so the tree itself starts just below it.
  void drawSceneExplorerShowOnlyVisibleToggle (float x, float y) {
    float boxW = 14 * this.view_S;
    float h = 18 * this.view_S;

    Y_control += h;

    float boxX0 = x;
    float boxY0 = Y_control - h + (h - boxW) / 2.0;

    strokeWeight(1);
    stroke(0);
    fill(this.sceneExplorerShowOnlyVisible ? 150 : 255);
    rect(boxX0, boxY0, boxW, boxW);

    if (this.sceneExplorerShowOnlyVisible) {
      fill(0);
      textAlign(CENTER, CENTER);
      textSize(11 * this.view_S);
      text("✓", boxX0 + boxW / 2.0, boxY0 + boxW / 2.0 + 1);
    }

    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text("Show only visible", boxX0 + boxW + 6 * this.view_S, Y_control - h / 2.0);

    float rowX1 = x + (this.dX - 20 * this.view_S);
    if (isInside(X_clicked, Y_clicked, boxX0, Y_control - h, rowX1, Y_control)) {
      this.sceneExplorerShowOnlyVisible = !this.sceneExplorerShowOnlyVisible;
      X_clicked = -1;
      Y_clicked = -1;
      UI_rollout.revise();
    }
  }

  // Same checkbox shape as drawSceneExplorerShowOnlyVisibleToggle() just
  // above, flipping this.sceneExplorerFilterByPhaseRatio instead - plus,
  // only while checked, a Min/Max Spinner pair (sceneExplorerPhaseRatioMin/
  // Max) feeding sceneExplorerFilterPhaseRatioRange() (sceneExplorer.pde).
  // Unchecked, the tree shows every row regardless of phase ratio, same as
  // "Show only visible" unchecked does for visibility.
  void drawSceneExplorerPhaseRatioRangeFilter (float x, float y) {
    float boxW = 14 * this.view_S;
    float h = 18 * this.view_S;

    Y_control += h;

    float boxX0 = x;
    float boxY0 = Y_control - h + (h - boxW) / 2.0;

    strokeWeight(1);
    stroke(0);
    fill(this.sceneExplorerFilterByPhaseRatio ? 150 : 255);
    rect(boxX0, boxY0, boxW, boxW);

    if (this.sceneExplorerFilterByPhaseRatio) {
      fill(0);
      textAlign(CENTER, CENTER);
      textSize(11 * this.view_S);
      text("✓", boxX0 + boxW / 2.0, boxY0 + boxW / 2.0 + 1);
    }

    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text("Filter by phase ratio", boxX0 + boxW + 6 * this.view_S, Y_control - h / 2.0);

    float rowX1 = x + (this.dX - 20 * this.view_S);
    if (isInside(X_clicked, Y_clicked, boxX0, Y_control - h, rowX1, Y_control)) {
      this.sceneExplorerFilterByPhaseRatio = !this.sceneExplorerFilterByPhaseRatio;
      X_clicked = -1;
      Y_clicked = -1;
      UI_rollout.revise();
    }

    if (this.sceneExplorerFilterByPhaseRatio) {
      this.sceneExplorerPhaseRatioMin = this.Spinner(X_control, Y_control, 0, 0, 0, "Min", this.sceneExplorerPhaseRatioMin, 0, 1, 0.01, 0.01);
      this.sceneExplorerPhaseRatioMax = this.Spinner(X_control, Y_control, 0, 0, 0, "Max", this.sceneExplorerPhaseRatioMax, 0, 1, 0.01, 0.01);
      // Keep Min<=Max well-formed regardless of which Spinner the user
      // just dragged past the other - same "simplest thing that keeps
      // the range valid" spirit as setPhaseRatio()'s own clamp.
      if (this.sceneExplorerPhaseRatioMin > this.sceneExplorerPhaseRatioMax) {
        this.sceneExplorerPhaseRatioMax = this.sceneExplorerPhaseRatioMin;
      }
    }
  }

  // Lightweight, dedicated row widget for Scene Explorer - unlike every
  // other row in this file (the _Spinner()/_SpinnerText()/
  // extraParamsLevelToggle() family), a Scene Explorer row is never
  // text-edited: it's a label, maybe an expand toggle, and a click
  // target. Reusing that family's own keyboard-edit/Tab-order machinery
  // here would just be unused weight, so this is its own small widget
  // instead. Draws the row's own background (colored by
  // selectionState - green for ALL, yellow for SOME, plain gray
  // otherwise - ExtraParamsSelectionState, extraParamsSelection.pde),
  // the toggle (only when hasToggle) and the label, and returns true
  // exactly once, on the frame a plain click lands anywhere on the row
  // OUTSIDE the toggle's own small hit box - a click on the toggle
  // itself is handled right here, by flipping the caller's own
  // expandedKeys entry directly, since that never also needs to drive
  // selection.
  boolean drawSceneExplorerRow (
    float x, float y, String label, int depth, int selectionState,
    boolean hasToggle, boolean expanded, java.util.HashSet<String> expandedKeys, String expandKey
  ) {

    float rowW = this.dX - 20 * this.view_S;
    float h = 18 * this.view_S;
    float indent = depth * 16 * this.view_S;
    float toggleW = 14 * this.view_S;

    Y_control += h;

    float rowX0 = x;
    float rowY0 = Y_control - h;
    float rowX1 = x + rowW;
    float rowY1 = Y_control;

    strokeWeight(1);
    stroke(120);
    if (selectionState == ExtraParamsSelectionState.ALL) {
      fill(150, 220, 150);
    } else if (selectionState == ExtraParamsSelectionState.SOME) {
      fill(230, 215, 120);
    } else {
      fill(210);
    }
    rect(rowX0, rowY0, rowW, h);

    if (hasToggle) {
      float tX0 = rowX0 + indent;
      float tY0 = rowY0 + (h - toggleW) / 2.0;

      strokeWeight(1);
      stroke(0);
      fill(255);
      rect(tX0, tY0, toggleW, toggleW);

      fill(0);
      textAlign(CENTER, CENTER);
      textSize(11 * this.view_S);
      text(expanded ? "-" : "+", tX0 + toggleW / 2.0, tY0 + toggleW / 2.0 + 1);

      if (isInside(X_clicked, Y_clicked, tX0, tY0, tX0 + toggleW, tY0 + toggleW)) {
        if (expanded) {
          expandedKeys.remove(expandKey);
        } else {
          expandedKeys.add(expandKey);
        }
        X_clicked = -1;
        Y_clicked = -1;
        UI_rollout.revise();
      }
    }

    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text(label, rowX0 + indent + toggleW + 6 * this.view_S, rowY0 + h / 2.0);

    boolean rowClicked = false;
    if (isInside(X_clicked, Y_clicked, rowX0, rowY0, rowX1, rowY1)) {
      rowClicked = true;
      X_clicked = -1;
      Y_clicked = -1;
    }

    return rowClicked;
  }

  // CHILD_SCHEDULE_ACTIVITIES - the WBS/Activities tree (Phase A of the
  // Activities-picker plan - scheduleExplorer.pde's own header comment).
  // buildScheduleExplorerRows() does all the actual data work; this just
  // walks its result and draws/clicks each row, reusing
  // drawSceneExplorerRow() unchanged (that widget has no Scene3D-
  // specific logic of its own - see its own comment) rather than
  // duplicating a second near-identical row widget. A plain click
  // replaces currentActivityIndex/currentWbsNodeIndex with whichever one
  // the clicked row represents (a "bucket" row, i.e. "No WBS" itself,
  // has nothing of its own to select, so a click on it is a no-op - the
  // same "header row with nothing to represent" shape Scene Explorer's
  // own Cameras/Sections header rows already have, just with
  // targets.size()==0 there instead of a dedicated "bucket" kind).
  //
  // Phase C: "New Root WBS"/"New Child WBS"/"New Activity" creation
  // buttons above the tree, and - below it - an editable detail panel
  // for whichever of a WBS node or an Activity was most recently chosen
  // (currentScheduleSelectionKind). Activity tombstone-delete and the
  // separate, explicit Purge action live in drawScheduleSelectedActivityTab()/
  // a later increment instead (not this tree tab) - see those methods'
  // own header comments.
  void drawScheduleActivitiesTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).

    // "New Child WBS" only makes sense once some WBS node is already
    // chosen to be its parent; "New Root WBS"/"New Activity" are always
    // available (a root WBS needs no parent, and an Activity with no
    // WBS at all is a valid, already-supported state - the "No WBS"
    // bucket, scheduleExplorer.pde's own comment).
    // Logic for all three "New ..." buttons now lives in
    // scheduleMenuActions.pde (scheduleCreateRootWbs()/
    // scheduleCreateChildWbsUnderCurrent()/
    // scheduleCreateActivityUnderCurrentSelection()) - shared with the
    // top menu bar's own Schedule tab, so the two entry points can't
    // drift out of sync with each other.
    if (this.drawScheduleTextButton(Y_control, "New Root WBS")) {
      scheduleCreateRootWbs();
    }

    boolean hasCurrentWbs = this.currentWbsNodeIndex >= 0 && this.currentWbsNodeIndex < allWbsNodes.num;
    if (hasCurrentWbs) {
      if (this.drawScheduleTextButton(Y_control, "New Child WBS")) {
        scheduleCreateChildWbsUnderCurrent();
      }
    }

    if (this.drawScheduleTextButton(Y_control, "New Activity")) {
      scheduleCreateActivityUnderCurrentSelection();
    }

    // As-Of Date - globalVariables.pde's own scheduleAsOfDate, the
    // project-wide status date Reschedule (just below) derives
    // completion from. Same Year/Month/Day Spinner layout
    // scheduleModifyActivityDateField() already uses for every
    // per-Activity date field, but written directly rather than
    // through that shared helper - scheduleAsOfDate is a plain global,
    // not an Activities field, and (see its own declaration comment)
    // deliberately isn't wrapped in beginScheduleChange()/
    // endScheduleChange() the way that helper always does.
    {
      int asOfDays = (int) scheduleAsOfDate;
      int[] asOfYmd = new int[3];
      allActivities.ymdFromDays(asOfDays, asOfYmd);

      Y_control += 16 * this.view_S;
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text("As-Of Date" + (asOfDays == 0 ? " (not set)" : ""), panelX0, Y_control - 8 * this.view_S);
      Y_control += 10 * this.view_S; // clears the label just drawn - Spinner()'s own first action is Y_control += 20*view_S, so without this gap its row starts right where the label's own band ends, reading as under/overlapping it rather than below it

      // When not-set (asOfDays == 0, i.e. ymdFromDays(0) == 1970-01-01), show
      // 2027 instead of 1970 as the Year spinner's starting point - 1970 sits
      // below this spinner's own 2000 floor anyway (it would just clamp up to
      // 2000, not the requested 2027), so this has to be fed in explicitly
      // rather than left to Spinner()'s own min-clamp.
      int displayAsOfYear = (asOfDays == 0) ? 2027 : asOfYmd[0];

      int newAsOfYear = this.Spinner(X_control, Y_control, 0, 0, 0, "Year", displayAsOfYear, 2000, 2100, 1);
      int newAsOfMonth = this.Spinner(X_control, Y_control, 0, 0, 0, "Month", asOfYmd[1], 1, 12, 1);
      int newAsOfDay = this.Spinner(X_control, Y_control, 0, 0, 0, "Day", asOfYmd[2], 1, 31, 1);

      if (newAsOfYear != displayAsOfYear || newAsOfMonth != asOfYmd[1] || newAsOfDay != asOfYmd[2]) {
        scheduleAsOfDate = allActivities.daysFromYMD(newAsOfYear, newAsOfMonth, newAsOfDay);
        UI_rollout.revise();
      }

      float asOfClearX0 = panelX0;
      float asOfClearY0 = Y_control + 16 * this.view_S;
      float asOfClearW = 50 * this.view_S;
      float asOfClearH = 16 * this.view_S;
      Y_control = asOfClearY0 + asOfClearH;
      fill(asOfDays == 0 ? 180 : 0);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      text("[Clear]", asOfClearX0, Y_control - asOfClearH / 2.0);
      if (asOfDays != 0 && isInside(X_clicked, Y_clicked, asOfClearX0, asOfClearY0, asOfClearX0 + asOfClearW, asOfClearY0 + asOfClearH)) {
        X_clicked = -1;
        Y_clicked = -1;
        scheduleAsOfDate = 0;
        UI_rollout.revise();
      }
    }

    // Production Rate / Sequential Scheduling - "Draft Schedule From
    // Selected Faces"/"Draft Schedule From Selected Polylines"'s
    // (scheduleMenuActions.pde) own work-rate constants and shared
    // scheduling-mode toggle, all project-wide globals
    // (globalVariables.pde), same "plain global, not an Activities
    // field" reasoning the As-Of Date block just above already uses.
    // The two Production Rate fields are kept separate (m²/day for
    // Faces, m/day for Polylines) since area-rate and length-rate are
    // different units entirely; the Polyline one gets a wider range -
    // roads/tracks can run to tens of kilometers.
    {
      Y_control += 16 * this.view_S;
      float newRate = this.Spinner(X_control, Y_control, 0, 0, 0, "Production Rate (m²/day)", scheduleProductionRateM2PerDay, 0.1, 10000, 1, 0.1);
      if (newRate != scheduleProductionRateM2PerDay) {
        scheduleProductionRateM2PerDay = newRate;
        UI_rollout.revise();
      }

      float newRateForPolylines = this.Spinner(X_control, Y_control, 0, 0, 0, "Production Rate (m/day)", scheduleProductionRateMPerDay, 0.1, 100000, 1, 0.1);
      if (newRateForPolylines != scheduleProductionRateMPerDay) {
        scheduleProductionRateMPerDay = newRateForPolylines;
        UI_rollout.revise();
      }

      boolean newSequential = this.Spinner(X_control, Y_control, 0, 0, 0, "Sequential Scheduling", scheduleDraftScheduleSequential);
      if (newSequential != scheduleDraftScheduleSequential) {
        scheduleDraftScheduleSequential = newSequential;
        UI_rollout.revise();
      }
    }

    // Reschedule - scheduleMenuActions.pde's own scheduleReschedule(),
    // shared with the top menu bar's own Schedule tab. Re-derives every
    // non-deleted Activity's own completion from the As-Of Date just
    // above (completion only - never moves dates, never touches
    // Status, see that function's own header comment).
    if (this.drawScheduleTextButton(Y_control, "Reschedule")) {
      scheduleReschedule();
    }

    // Set Baseline 1 / Set Baseline 2 - scheduleMenuActions.pde's own
    // scheduleSetBaseline1()/scheduleSetBaseline2(), shared with the top
    // menu bar's own Schedule tab. Project-wide snapshots, not tied to
    // any current selection, same reason "New Root WBS"/"Purge Deleted"
    // live on this project-wide Activities tab rather than the
    // per-Activity detail tab.
    if (this.drawScheduleTextButton(Y_control, "Set Baseline 1")) {
      scheduleSetBaseline1();
    }

    if (this.drawScheduleTextButton(Y_control, "Set Baseline 2")) {
      scheduleSetBaseline2();
    }

    // Purge Deleted - the explicit, user-triggered action the "Manual
    // purge" decision called for (activities.pde's own header comment
    // on why tombstone+purge is deliberately two separate steps, the
    // second never automatic). Only shown at all once there's actually
    // something tombstoned to purge, same "nothing to act on" shape as
    // the "New Child WBS" button just above being gated on hasCurrentWbs.
    //
    // No confirmation dialog: every other destructive action already in
    // this app (ungrouping, deleting selected geometry, "Delete Scene
    // Empty Groups" - actions.pde) relies on undo as its own safety net
    // rather than a modal prompt, and purgeDeleted() is no different -
    // it already wraps its own write in beginScheduleChange()/
    // endScheduleChange() (activities.pde), so Ctrl+Z undoes a purge the
    // same as any other Schedule edit, immediately after. The warning
    // text below exists for what undo does NOT cover: once 50 further
    // Schedule edits happen (MAX_UNDO_SCHEDULE, undoRedoSchedule.pde),
    // or the project is saved and reopened, a purge is permanent -
    // stated plainly here rather than behind a dialog, consistent with
    // how the rest of this app treats its own undoable-for-now deletes.
    int deletedCount = 0;
    for (int a = 0; a < allActivities.num; a++) if (allActivities.isDeleted(a)) deletedCount++;
    if (deletedCount > 0) {
      Y_control += 16 * this.view_S;
      fill(150, 60, 60);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      text(
        deletedCount + " deleted " + (deletedCount == 1 ? "Activity" : "Activities") + " not yet purged.\nPurging is undoable right now (Ctrl+Z), but not after further edits or a save/reload.",
        panelX0, Y_control
      );
      Y_control += 24 * this.view_S;
      // schedulePurgeDeletedActivities() (scheduleMenuActions.pde) -
      // shared with the top menu bar's own "Purge Deleted Activities".
      if (this.drawScheduleTextButton(Y_control, "Purge Deleted (" + deletedCount + ")")) {
        schedulePurgeDeletedActivities();
      }
    }

    Y_control += 10 * this.view_S;

    ArrayList<ScheduleExplorerRow> rows = buildScheduleExplorerRows(this.scheduleExplorerExpandedKeys);

    if (rows.size() == 0) {
      this.modifySelectedMessage("No WBS or Activities yet.", 50 * this.view_S);
      return;
    }

    for (ScheduleExplorerRow row : rows) {
      int selectionState =
        (row.kind.equals("activity") && row.index == this.currentActivityIndex) ? ExtraParamsSelectionState.ALL :
        (row.kind.equals("wbs") && row.index == this.currentWbsNodeIndex) ? ExtraParamsSelectionState.ALL :
        ExtraParamsSelectionState.NONE;

      boolean clicked = this.drawSceneExplorerRow(
        this.cX + 10 * this.view_S, Y_control, row.label, row.depth, selectionState,
        row.hasToggle, row.expanded, this.scheduleExplorerExpandedKeys, row.expandKey
      );

      if (clicked) {
        if (row.kind.equals("activity")) {
          this.currentActivityIndex = row.index;
          this.currentScheduleSelectionKind = "activity";
        } else if (row.kind.equals("wbs")) {
          this.currentWbsNodeIndex = row.index;
          this.currentScheduleSelectionKind = "wbs";
        }
        // "bucket" (the "No WBS" header) - nothing of its own to select.
        UI_rollout.revise();
      }
    }

    Y_control += 10 * this.view_S;

    if (this.currentScheduleSelectionKind.equals("activity")
        && this.currentActivityIndex >= 0 && this.currentActivityIndex < allActivities.num
        && !allActivities.isDeleted(this.currentActivityIndex)) {
      // A minimal, read-only look at the current Activity here - full
      // editing lives in CHILD_SCHEDULE_SELECTED_ACTIVITY (Phase B),
      // this is just enough to confirm a click landed on the right row
      // without switching tabs.
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      int n = this.currentActivityIndex;
      String[] lines = {
        "Name: " + allActivities.getName(n),
        "Status: " + allActivities.getStatus(n),
        "Completion: " + round(allActivities.getCompletion(n) * 100) + "%"
      };
      for (String line : lines) {
        Y_control += 16 * this.view_S;
        text(line, this.cX + 10 * this.view_S, Y_control - 8 * this.view_S);
      }
    } else if (this.currentScheduleSelectionKind.equals("wbs") && hasCurrentWbs) {
      // Editable here (unlike the Activity summary just above) - a WBS
      // node has no dedicated detail tab of its own the way Activities
      // does (CHILD_SCHEDULE_SELECTED_ACTIVITY), so Code/Name editing
      // lives right here instead. Not wrapped by WbsNodes.create() the
      // way creation is (wbsNodes.pde's own comment on why) - a plain
      // setter write, so the begin/end pair is this call site's own
      // responsibility, same as scheduleModifyActivityDateField()'s.
      int n = this.currentWbsNodeIndex;

      // scheduleSetWbsCode()/scheduleSetWbsName() (scheduleMenuActions.pde) -
      // shared with the command-line "SetWbsCode"/"SetWbsName" actions.
      this._SpinnerText(X_control, Y_control, "Code", allWbsNodes.getCode(n));
      if (this.textEditJustCommitted) {
        scheduleSetWbsCode(this.textEditCommittedValue);
      }

      this._SpinnerText(X_control, Y_control, "Name", allWbsNodes.getName(n));
      if (this.textEditJustCommitted) {
        scheduleSetWbsName(this.textEditCommittedValue);
      }

      // Reparent - toggles a flat picker of every other WBS node plus a
      // "(root)" option. scheduleReparentCurrentWbs() (scheduleMenuActions.pde,
      // shared with the command-line "ReparentWbs" action) itself calls
      // reparent() (wbsNodes.pde), which refuses a move that would make
      // n its own ancestor, so this panel doesn't need to pre-filter n's
      // own descendants out of the list to stay safe - a refused click
      // just prints why (printError) and leaves the panel open.
      Y_control += 20 * this.view_S;
      if (this.drawScheduleTextButton(Y_control, this.scheduleReparentingWbs ? "- Reparent" : "Reparent")) {
        this.scheduleReparentingWbs = !this.scheduleReparentingWbs;
        UI_rollout.revise();
      }

      if (this.scheduleReparentingWbs) {
        Y_control += 16 * this.view_S;
        int rootSelectionState = (allWbsNodes.getParentIndex(n) == -1) ? ExtraParamsSelectionState.ALL : ExtraParamsSelectionState.NONE;
        if (this.drawSceneExplorerRow(this.cX + 10 * this.view_S, Y_control, "(root)", 0, rootSelectionState, false, false, null, null)) {
          scheduleReparentCurrentWbs(-1);
        }
        for (int w2 = 0; w2 < allWbsNodes.num; w2++) {
          if (w2 == n) continue;
          int selectionState = (allWbsNodes.getParentIndex(n) == w2) ? ExtraParamsSelectionState.ALL : ExtraParamsSelectionState.NONE;
          if (this.drawSceneExplorerRow(this.cX + 10 * this.view_S, Y_control, allWbsNodes.getName(w2), 0, selectionState, false, false, null, null)) {
            scheduleReparentCurrentWbs(w2);
          }
        }
      }

      // Delete WBS - scheduleDeleteCurrentWbs() (scheduleMenuActions.pde),
      // shared with the top menu bar's own "Delete WBS". No confirmation
      // dialog, same established convention as "Purge Deleted"/"Delete
      // Activity" just above.
      Y_control += 20 * this.view_S;
      if (this.drawScheduleTextButton(Y_control, "Delete WBS")) {
        scheduleDeleteCurrentWbs();
      }
    }
  }

  // One date field, drawn as a caption line plus Year/Month/Day
  // Spinners (Activities.daysFromYMD()/ymdFromDays() - activities.pde)
  // and a "Clear" button that resets it back to 0 (this field's own
  // "not set" default - activities.pde's own header comment) - without
  // Clear, 0 could only ever be seen, never returned to once a person
  // had set a real date, since every Spinner drag necessarily lands on
  // SOME valid Y/M/D rather than being able to express "nothing". Only
  // writes (beginScheduleChange()/endScheduleChange(), same as every
  // other Schedule-history field) when a Spinner's own returned value
  // actually differs from what's currently stored - Spinner() itself
  // returns a value every single draw frame regardless of whether the
  // person touched it, so comparing first is what keeps this from
  // recording a no-op undo step on every frame it's merely shown.
  // Takes the current value directly (daysFloat), not a getter lambda -
  // only setter needs to be a callback, since the caller already has the
  // current value in hand (it just read it to decide whether to call
  // this at all); one fewer lambda is one fewer thing for the Processing/
  // Java compiler's own overload-resolution to trip on. daysFloat, not
  // int: Activities' own scheduleStart/scheduleFinish/actualStart/
  // actualFinish fields are float[] (activities.pde), even though every
  // value they ever actually hold is a whole day-count (daysFromYMD()'s
  // own return type is a plain int) - truncated to int here only for
  // ymdFromDays()'s own call, which is itself int-only.
  void scheduleModifyActivityDateField (String caption, float daysFloat, ActivityDateSetter setter) {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this field's own caption/Clear text - NOT X_control, see drawScheduleActivitiesTab()'s own panelX0 comment; this.Spinner() calls below keep using X_control directly.
    int days = (int) daysFloat;
    int[] ymd = new int[3];
    allActivities.ymdFromDays(days, ymd);

    Y_control += 16 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text(caption + (days == 0 ? " (not set)" : ""), panelX0, Y_control - 8 * this.view_S);
    Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap, right above its matching Spinner() trio

    // see drawScheduleActivitiesTab()'s own displayAsOfYear comment - same
    // "show 2027, not 1970, when not-set" reasoning applies to every one of
    // this shared helper's own callers (Start/Finish/Actual Start/Actual
    // Finish date fields).
    int displayYear = (days == 0) ? 2027 : ymd[0];

    int newYear = this.Spinner(X_control, Y_control, 0, 0, 0, "Year", displayYear, 2000, 2100, 1);
    int newMonth = this.Spinner(X_control, Y_control, 0, 0, 0, "Month", ymd[1], 1, 12, 1);
    int newDay = this.Spinner(X_control, Y_control, 0, 0, 0, "Day", ymd[2], 1, 31, 1);

    if (newYear != displayYear || newMonth != ymd[1] || newDay != ymd[2]) {
      int newDays = allActivities.daysFromYMD(newYear, newMonth, newDay);
      beginScheduleChange();
      setter.set(newDays);
      endScheduleChange();
      UI_rollout.revise();
    }

    float clearX0 = panelX0;
    float clearY0 = Y_control;
    float clearW = 50 * this.view_S;
    float clearH = 16 * this.view_S;
    Y_control += clearH;
    fill(days == 0 ? 180 : 0);
    textAlign(LEFT, CENTER);
    textSize(11 * this.view_S);
    text("[Clear]", clearX0, Y_control - clearH / 2.0);
    if (days != 0 && isInside(X_clicked, Y_clicked, clearX0, clearY0, clearX0 + clearW, clearY0 + clearH)) {
      X_clicked = -1;
      Y_clicked = -1;
      beginScheduleChange();
      setter.set(0);
      endScheduleChange();
      UI_rollout.revise();
    }
  }

  // CHILD_SCHEDULE_SELECTED_ACTIVITY - editable Name/Status/Completion/
  // dates for whichever Activity the Activities tab's own tree last
  // selected (this.currentActivityIndex). Every write goes through
  // beginScheduleChange()/endScheduleChange() (Activities is a
  // Schedule-history entity, never a Scene3D one - undoRedoSchedule.pde's
  // own header comment on why these two histories are independent).
  // Relationship (Links) creation is deliberately not here yet - held
  // off per discussion; this tab only shows the current Activity's
  // already-existing Links (e.g. from a P6 XML import) read-only, by
  // name, so an import's own relationships are at least visible before
  // there's a way to add more by hand.
  //
  // Every _SpinnerText() call below resets this.textEditJustCommitted
  // back to false immediately after reading it, not just checks it -
  // _SpinnerText() itself only ever sets that flag true, never clears
  // it, so with two or more text fields drawn per frame, an unconsumed
  // true left over from the field that actually committed would
  // otherwise also be read as true by every text field drawn after it
  // that same frame, misapplying its committed text to them too.
  void drawScheduleSelectedActivityTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).

    int n = this.currentActivityIndex;
    if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
      this.modifySelectedMessage(
        "Select an Activity in the Activities tab first.", 50 * this.view_S
      );
      return;
    }

    // scheduleSetActivityName()/scheduleSetActivityStatus()/
    // scheduleSetActivityCompletion() (scheduleMenuActions.pde) - shared
    // with the command-line "SetActivityName"/"SetActivityStatus"/
    // "SetActivityCompletion" actions.
    this._SpinnerText(X_control, Y_control, "Name", allActivities.getName(n));
    if (this.textEditJustCommitted) {
      this.textEditJustCommitted = false; // consumed - see this method's own header comment on why every _SpinnerText() call site must reset this, not just read it
      scheduleSetActivityName(this.textEditCommittedValue);
    }

    this._SpinnerText(X_control, Y_control, "Status", allActivities.getStatus(n));
    if (this.textEditJustCommitted) {
      this.textEditJustCommitted = false;
      scheduleSetActivityStatus(this.textEditCommittedValue);
    }

    // Not modifySelectedFloatField() (uiRollout.pde, just above) - that
    // helper hard-codes beginScene3DChange()/endScene3DChange() around
    // its own write, which is the WRONG history for a Schedule entity
    // (this tab's own header comment). Compared before writing, same
    // shape scheduleModifyActivityDateField() just above uses, since
    // Spinner() returns a value every draw frame regardless of whether
    // it actually changed.
    float oldCompletion = allActivities.getCompletion(n);
    float newCompletion = this.Spinner(X_control, Y_control, 0, 0, 0, "Completion", oldCompletion, 0, 1, 0.01, 0.01);
    if (newCompletion != oldCompletion) {
      scheduleSetActivityCompletion(newCompletion);
    }

    Y_control += 10 * this.view_S;
    this.scheduleModifyActivityDateField("Planned Start", allActivities.getScheduleStart(n), (d) -> allActivities.setScheduleStart(n, d));
    this.scheduleModifyActivityDateField("Planned Finish", allActivities.getScheduleFinish(n), (d) -> allActivities.setScheduleFinish(n, d));
    this.scheduleModifyActivityDateField("Actual Start", allActivities.getActualStart(n), (d) -> allActivities.setActualStart(n, d));
    this.scheduleModifyActivityDateField("Actual Finish", allActivities.getActualFinish(n), (d) -> allActivities.setActualFinish(n, d));

    // Calendar override (calendars.pde's own calendarIndex field) -
    // -1 (Spinner's own min bound here) means "use the project
    // default" (allDefaultCalendarIndex, globalVariables.pde), same
    // "-1 == unassigned/not overridden" convention wbsNodeIndex's own
    // Spinner-less field already uses. Not wrapped through
    // scheduleModifyActivityDateField()'s own
    // beginScheduleChange()/endScheduleChange() pattern (this isn't a
    // date), but scheduleSetActivityCalendar() itself still wraps the
    // actual write the same way, since calendarIndex IS an Activities
    // field, unlike Calendars itself.
    Y_control += 10 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    Y_control += 16 * this.view_S;
    int effectiveCalendar = allCalendars.effectiveCalendarIndexForActivity(n);
    String effectiveCalendarLabel = (allActivities.getCalendarIndex(n) == -1)
      ? ("default" + ((effectiveCalendar >= 0) ? " = Calendar " + effectiveCalendar : " (none set)"))
      : ("Calendar " + allActivities.getCalendarIndex(n));
    text("Calendar: " + effectiveCalendarLabel, panelX0, Y_control - 8 * this.view_S);
    Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap

    int oldCalendarIndex = allActivities.getCalendarIndex(n);
    int maxCalendarIndex = max(-1, allCalendars.num - 1); // -1..-1 (effectively static) when there are no Calendars yet, rather than a misleading -1..0 range with no Calendar 0 to actually pick
    int newCalendarIndex = this.Spinner(X_control, Y_control, 0, 0, 0, "Calendar Index (-1 = default)", oldCalendarIndex, -1, maxCalendarIndex, 1);
    if (newCalendarIndex != oldCalendarIndex) {
      scheduleSetActivityCalendar(newCalendarIndex);
    }

    // Links list - each row now carries its own "x" Remove affordance
    // (links.pde's own removeAt(), new this step). Removal is deferred
    // until after the loop below (into pendingRemoveLinkIndex) rather
    // than acting mid-iteration, since removeAt() compacts allLinks and
    // would shift every later index the loop hasn't visited yet.
    Y_control += 10 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    Y_control += 16 * this.view_S;
    text("Links:", panelX0, Y_control - 8 * this.view_S);

    int pendingRemoveLinkIndex = -1;
    boolean anyLink = false;
    for (int l = 0; l < allLinks.num; l++) {
      String rowLabel = null;
      if (allLinks.getFromActivity(l) == n) {
        rowLabel = "-> " + allActivities.getName(allLinks.getToActivity(l)) + " (" + allLinks.getType(l) + ")";
      } else if (allLinks.getToActivity(l) == n) {
        rowLabel = "<- " + allActivities.getName(allLinks.getFromActivity(l)) + " (" + allLinks.getType(l) + ")";
      }
      if (rowLabel != null) {
        anyLink = true;
        Y_control += 16 * this.view_S;
        text(rowLabel, panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
        if (this.drawScheduleTextButton(panelX0 + 220 * this.view_S, Y_control - 16 * this.view_S, "x")) {
          pendingRemoveLinkIndex = l;
        }
      }
    }
    if (!anyLink) {
      Y_control += 16 * this.view_S;
      fill(127);
      text("(none)", panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
    }

    // scheduleRemoveLinkAt() (scheduleMenuActions.pde) - shared with the
    // command-line "RemoveLink" action.
    if (pendingRemoveLinkIndex >= 0) {
      scheduleRemoveLinkAt(pendingRemoveLinkIndex);
    }

    // "+ Add Link" toggle panel - creates a new Link between this
    // Activity (n) and a second, separately-picked target Activity.
    // Target list reuses drawSceneExplorerRow() flat (depth 0, no
    // toggle), same reuse already established for this tab's own Links
    // list and the Link Selection tab's object list.
    Y_control += 10 * this.view_S;
    if (this.drawScheduleTextButton(Y_control, this.scheduleAddingLink ? "- Add Link" : "+ Add Link")) {
      this.scheduleAddingLink = !this.scheduleAddingLink;
      if (this.scheduleAddingLink) {
        this.pendingLinkTargetActivity = -1;
        this.pendingLinkIsFromCurrent = true;
        this.pendingLinkType = "FS";
        this.pendingLinkLag = 0;
      }
      UI_rollout.revise();
    }

    if (this.scheduleAddingLink) {

      Y_control += 16 * this.view_S;
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text("Target Activity:", panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);

      for (int a = 0; a < allActivities.num; a++) {
        if (a == n || allActivities.isDeleted(a)) continue;
        int selectionState = (a == this.pendingLinkTargetActivity) ? ExtraParamsSelectionState.ALL : ExtraParamsSelectionState.NONE;
        boolean clicked = this.drawSceneExplorerRow(
          this.cX + 10 * this.view_S, Y_control, allActivities.getName(a), 0, selectionState, false, false, null, null
        );
        if (clicked) {
          this.pendingLinkTargetActivity = a;
          UI_rollout.revise();
        }
      }

      if (this.pendingLinkTargetActivity >= 0 && this.pendingLinkTargetActivity < allActivities.num && !allActivities.isDeleted(this.pendingLinkTargetActivity)) {

        int target = this.pendingLinkTargetActivity;

        Y_control += 20 * this.view_S;
        String directionLabel = this.pendingLinkIsFromCurrent
          ? (allActivities.getName(n) + " -> " + allActivities.getName(target))
          : (allActivities.getName(target) + " -> " + allActivities.getName(n));
        if (this.drawScheduleTextButton(panelX0 + 10 * this.view_S, Y_control, "Direction: " + directionLabel)) {
          this.pendingLinkIsFromCurrent = !this.pendingLinkIsFromCurrent;
          UI_rollout.revise();
        }

        Y_control += 20 * this.view_S;
        if (this.drawScheduleTextButton(panelX0 + 10 * this.view_S, Y_control, "Type: " + this.pendingLinkType)) {
          if (this.pendingLinkType.equals("FS")) this.pendingLinkType = "SS";
          else if (this.pendingLinkType.equals("SS")) this.pendingLinkType = "FF";
          else if (this.pendingLinkType.equals("FF")) this.pendingLinkType = "SF";
          else this.pendingLinkType = "FS";
          UI_rollout.revise();
        }

        this.pendingLinkLag = this.Spinner(X_control + 10 * this.view_S, Y_control, 0, 0, 0, "Lag (days)", this.pendingLinkLag, -3650, 3650, 1, 1);

        // scheduleAddLinkFromCurrentActivity() (scheduleMenuActions.pde) -
        // shared with the command-line "AddLink" action. pendingLinkType
        // is already constrained to FS/SS/FF/SF by the Type button's own
        // cycling just above, so this always succeeds.
        Y_control += 20 * this.view_S;
        if (this.drawScheduleTextButton(panelX0 + 10 * this.view_S, Y_control, "Create Link")) {
          scheduleAddLinkFromCurrentActivity(target, this.pendingLinkIsFromCurrent, this.pendingLinkType, this.pendingLinkLag);
        }
      }
    }

    // Resource Assignments list (resources.pde's own ResourceAssignments) -
    // same "list with an inline x Remove, deferred until after the
    // loop" shape the Links list just above already uses, for the same
    // reason (removeAt() compacts allResourceAssignments and would
    // shift every later index the loop hasn't visited yet).
    Y_control += 10 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    Y_control += 16 * this.view_S;
    text("Resource Assignments:", panelX0, Y_control - 8 * this.view_S);

    int pendingRemoveAssignmentIndex = -1;
    boolean anyAssignment = false;
    for (int asg = 0; asg < allResourceAssignments.num; asg++) {
      if (allResourceAssignments.getActivityIndex(asg) != n) continue;
      anyAssignment = true;
      int r = allResourceAssignments.getResourceIndex(asg);
      String resourceLabel = (r >= 0 && r < allResources.num) ? allResources.getName(r) : ("Resource " + r);
      Y_control += 16 * this.view_S;
      text(resourceLabel + " x " + nf(allResourceAssignments.getUnits(asg), 0, 1), panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
      if (this.drawScheduleTextButton(panelX0 + 220 * this.view_S, Y_control - 16 * this.view_S, "x")) {
        pendingRemoveAssignmentIndex = asg;
      }
    }
    if (!anyAssignment) {
      Y_control += 16 * this.view_S;
      fill(127);
      text("(none)", panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
    }

    // scheduleRemoveResourceAssignment() (scheduleMenuActions.pde).
    if (pendingRemoveAssignmentIndex >= 0) {
      scheduleRemoveResourceAssignment(pendingRemoveAssignmentIndex);
    }

    // "+ Assign Resource" toggle panel - same shape as "+ Add Link"
    // just above, picking one Resource (not another Activity) plus how
    // many units of it this Activity consumes.
    Y_control += 10 * this.view_S;
    if (this.drawScheduleTextButton(Y_control, this.scheduleAssigningResource ? "- Assign Resource" : "+ Assign Resource")) {
      this.scheduleAssigningResource = !this.scheduleAssigningResource;
      if (this.scheduleAssigningResource) {
        this.pendingAssignResourceIndex = -1;
        this.pendingAssignResourceUnits = 1;
      }
      UI_rollout.revise();
    }

    if (this.scheduleAssigningResource) {

      if (allResources.num == 0) {
        Y_control += 16 * this.view_S;
        fill(127);
        text("No Resources yet - create one on the Resources tab first.", panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
      } else {
        int maxResourceIndex = max(0, allResources.num - 1);
        int clampedPending = constrain(this.pendingAssignResourceIndex < 0 ? 0 : this.pendingAssignResourceIndex, 0, maxResourceIndex);
        int newPendingResourceIndex = this.Spinner(X_control + 10 * this.view_S, Y_control, 0, 0, 0, "Resource Index", clampedPending, 0, maxResourceIndex, 1);
        this.pendingAssignResourceIndex = newPendingResourceIndex;

        this.pendingAssignResourceUnits = this.Spinner(X_control + 10 * this.view_S, Y_control, 0, 0, 0, "Units", this.pendingAssignResourceUnits, 0, 1000, 1, 0.5);

        if (this.drawScheduleTextButton(panelX0 + 10 * this.view_S, Y_control, "Assign")) {
          scheduleAssignResourceToCurrentActivity(this.pendingAssignResourceIndex, this.pendingAssignResourceUnits);
        }
      }
    }

    // Linked Objects panel (scheduleLinking.pde) - the friendlier picker
    // this feature area's own header comment ("No new UI is needed for
    // a first cut: an entity can already be linked by hand through the
    // Extra Params panel's Bulk Edit/Assign Missing tabs") always
    // expected as a later step, now built: same "list with an inline x
    // Remove" shape the Links/Resource Assignments lists just above
    // already use, plus one button that links WHATEVER's currently
    // selected in the 3D scene (currentExtraParamsSelectionList(),
    // extraParamsSelection.pde - the exact same selection Bulk
    // Edit/Assign Missing already act on) to this Activity, rather than
    // requiring a person to go find and type out an Activity's own raw
    // persistentId by hand. Unlike Links/Resource Assignments, a link
    // carries no parameter of its own to stage (no direction, type, lag,
    // or unit count) - every category setLinkedActivityForTarget()
    // accepts (scheduleLinking.pde) is linked in the one click, no "+
    // Link..." toggle/staging panel needed at all.
    Y_control += 10 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    Y_control += 16 * this.view_S;
    text("Linked Objects:", panelX0, Y_control - 8 * this.view_S);

    ArrayList<ExtraParamsSelectionTarget> linkedTargets = targetsLinkedToActivity(n);
    ExtraParamsSelectionTarget pendingUnlinkTarget = null;
    if (linkedTargets.size() == 0) {
      Y_control += 16 * this.view_S;
      fill(127);
      text("(none)", panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
    } else {
      for (ExtraParamsSelectionTarget target : linkedTargets) {
        Y_control += 16 * this.view_S;
        fill(0);
        text(target.category + " " + target.index, panelX0 + 10 * this.view_S, Y_control - 8 * this.view_S);
        if (this.drawScheduleTextButton(panelX0 + 220 * this.view_S, Y_control - 16 * this.view_S, "x")) {
          pendingUnlinkTarget = target; // deferred until after the loop - same "removeAt()/setLinkedActivityForTarget() mid-loop would shift or invalidate what the loop hasn't visited yet" caution the Links/Resource Assignments lists above already follow, even though unlinking here never actually resizes anything itself
        }
      }
    }
    if (pendingUnlinkTarget != null) {
      scheduleUnlinkObject(pendingUnlinkTarget.category, pendingUnlinkTarget.index); // scheduleMenuActions.pde - same function UnlinkObject's own command-line dispatch calls
    }

    Y_control += 10 * this.view_S;
    int selectedCount = currentExtraParamsSelectionList().size();
    if (this.drawScheduleTextButton(Y_control, "Link Current Selection (" + selectedCount + ")")) {
      scheduleLinkCurrentSelectionToCurrentActivity(); // scheduleMenuActions.pde - same function "Link Current Selection"'s own menu/command dispatch calls
    }

    // On Hold / Resume (activities.pde's own suspendDate/resumeDate,
    // schedulePutActivityOnHold()/scheduleResumeActivity(),
    // scheduleMenuActions.pde) - one button whose own label and action
    // swap depending on isCurrentlyOnHold(n), rather than drawing two
    // separate buttons and relying on each one's own guard to hide
    // itself (this method's own header comment on the "a rollout button
    // simply doesn't draw itself when its own guard fails" convention -
    // the same idea, just picking between two valid actions instead of
    // one action and a no-op). A short status line underneath echoes
    // back exactly what Resume Activity is about to do, before it does
    // it - same "show the person the number before they commit to it"
    // spirit as the Links list just above showing what's linked before
    // Remove is clicked.
    Y_control += 20 * this.view_S;
    if (allActivities.isCurrentlyOnHold(n)) {
      if (this.drawScheduleTextButton(Y_control, "Resume Activity")) {
        scheduleResumeActivity();
      }
      float heldDays = max(0, scheduleAsOfDate - allActivities.getSuspendDate(n));
      Y_control += 16 * this.view_S;
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text("On hold since day " + nf(allActivities.getSuspendDate(n), 0, 0) + " (" + nf(heldDays, 0, 0) + " days so far - Resume pushes Planned Finish out by that much)", panelX0, Y_control - 8 * this.view_S);
    } else if (allActivities.getActualFinish(n) == 0) {
      // No button at all once actualFinish is set - same "nothing left
      // to pause" guard schedulePutActivityOnHold() itself enforces,
      // just expressed here as "don't draw it" instead of a
      // displayDirective() refusal, matching Delete Activity's own
      // always-drawn-but-Delete-WBS-shaped precedent below for the
      // cases where a button genuinely never applies.
      if (this.drawScheduleTextButton(Y_control, "Put Activity On Hold")) {
        schedulePutActivityOnHold();
      }
    }

    // "Split Activity" - scheduleSplitActivity.pde's own header comment
    // has the full two-branch design. Same open/close toggle shape as
    // "Parallelize Activity" just below, but the form's own fields
    // differ depending on isCurrentlyOnHold(n): On Hold shows no
    // numeric fields at all (the cut point and gap are both derived
    // automatically from the Activity's own suspendDate), while not
    // On Hold shows the generic n/gap fields.
    Y_control += 20 * this.view_S;
    boolean activityOnHoldForSplit = allActivities.isCurrentlyOnHold(n);
    boolean splitFormOpenHere = this.splitActivityFormOpenFor == n;
    if (this.drawScheduleTextButton(Y_control, splitFormOpenHere ? "- Split Activity" : "Split Activity")) {
      if (!splitFormOpenHere) {
        this.splitActivityN = 2;
        this.splitActivityGap = 0;
        this.splitActivityWrapInWbs = false;
      }
      this.splitActivityFormOpenFor = splitFormOpenHere ? -1 : n;
      UI_rollout.revise();
    }

    if (splitFormOpenHere) {
      Y_control += 10 * this.view_S;

      if (activityOnHoldForSplit) {
        this.modifySelectedMessage("This Activity is On Hold - Split will create a new \"Completed\" piece for the work already done (up to day " + nf(allActivities.getSuspendDate(n), 0, 0) + ") and leave this Activity as the remaining On Hold piece, still waiting on Resume Activity.", 20 * this.view_S);
      } else {
        this.splitActivityN = (int) this.Spinner(X_control, Y_control, 0, 0, 0, "Number Of Pieces", this.splitActivityN, 2, 16, 1);
        this.splitActivityGap = this.Spinner(X_control, Y_control, 0, 0, 0, "Gap Between Pieces", this.splitActivityGap, 0, 3650, 1);
      }
      this.splitActivityWrapInWbs = this.Spinner(X_control, Y_control, 0, 0, 0, "Wrap in new WBS node", this.splitActivityWrapInWbs);

      if (this.drawScheduleTextButton(Y_control, "Split Activity")) {
        scheduleSplitActivity(this.splitActivityN, this.splitActivityGap, this.splitActivityWrapInWbs);
        this.splitActivityFormOpenFor = -1;
      }
    }

    // "Parallelize Activity" (Fork/Join) - scheduleParallelizeActivity.pde's own
    // header comment has the full design. Same open/close toggle shape
    // as the Calendars tab's own "Add Season"/"Generate Climate Season"
    // (uiRollout.pde's drawScheduleCalendarsTab()) - opens a small form
    // of staged values, applied only once "Parallelize Activity" inside it is
    // actually clicked.
    Y_control += 20 * this.view_S;
    boolean parallelizeFormOpenHere = this.parallelizeActivityFormOpenFor == n;
    if (this.drawScheduleTextButton(Y_control, parallelizeFormOpenHere ? "- Parallelize Activity" : "Parallelize Activity")) {
      if (!parallelizeFormOpenHere) {
        // Opening fresh for a (possibly different) Activity - reset the
        // shared staging fields back to their own defaults rather than
        // carrying over whatever an earlier Activity's form was left
        // at, same reasoning calendarSeasonFormOpenFor's own open/close
        // toggle uses for its own staging fields.
        this.parallelizeActivityN = 4;
        this.parallelizeActivityStartPercent = 5;
        this.parallelizeActivityFinishPercent = 10;
        this.parallelizeActivityWrapInWbs = false;
      }
      this.parallelizeActivityFormOpenFor = parallelizeFormOpenHere ? -1 : n;
      UI_rollout.revise();
    }

    if (parallelizeFormOpenHere) {
      Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap

      this.parallelizeActivityN = (int) this.Spinner(X_control, Y_control, 0, 0, 0, "Parallel Pieces", this.parallelizeActivityN, 2, 16, 1);
      // Labeled "Setup %"/"Teardown %", not "Start %"/"Finish %" -
      // this tab already has actual "Planned Start"/"Planned Finish"
      // date fields above (scheduleModifyActivityDateField() calls
      // near the top of this function), and these percentages are
      // something different: ADDED-ON-TOP overhead (CI pipeline
      // setup/teardown is the exact shape this was modeled on - this
      // file's own header comment), not points in time.
      this.parallelizeActivityStartPercent = this.Spinner(X_control, Y_control, 0, 0, 0, "Setup %", this.parallelizeActivityStartPercent, 0, 99, 1, 1);
      this.parallelizeActivityFinishPercent = this.Spinner(X_control, Y_control, 0, 0, 0, "Teardown %", this.parallelizeActivityFinishPercent, 0, 99, 1, 1);
      this.parallelizeActivityWrapInWbs = this.Spinner(X_control, Y_control, 0, 0, 0, "Wrap in new WBS node", this.parallelizeActivityWrapInWbs);

      // Informational, not an error (modifySelectedMessage() is the
      // same neutral-grey style Split Activity's own On Hold message,
      // above, uses) - added on top is easy to misread as "sliced from
      // the existing span" without this, especially once Setup/Teardown
      // get into double digits.
      this.modifySelectedMessage("Setup and Teardown are ADDED ON TOP of this Activity's own duration - the " + this.parallelizeActivityN + " parallel pieces keep the Activity's full span, and the overall finish moves later by Setup % + Teardown % worth of that duration.", 20 * this.view_S);

      if (this.drawScheduleTextButton(Y_control, "Parallelize Activity")) {
        scheduleParallelizeActivityForkJoin(this.parallelizeActivityN, this.parallelizeActivityStartPercent, this.parallelizeActivityFinishPercent, this.parallelizeActivityWrapInWbs);
        this.parallelizeActivityFormOpenFor = -1;
      }
    }

    // Tombstone-delete (Activities.markDeleted(), activities.pde) - NOT
    // Purge: this only hides n from the Activities tab's own tree
    // (scheduleExplorer.pde's own "deleted Activity is left out of the
    // tree" comment); any existing Link or object<->Activity extraParams
    // link that still points at n keeps resolving correctly right up
    // until an explicit, separate Purge actually compacts the array -
    // activities.pde's own header comment on why tombstone+manual-purge
    // is two steps, not one. scheduleDeleteCurrentActivity()
    // (scheduleMenuActions.pde) - shared with the top menu bar's own
    // "Delete Activity".
    Y_control += 20 * this.view_S;
    if (this.drawScheduleTextButton(Y_control, "Delete Activity")) {
      scheduleDeleteCurrentActivity();
    }
  }

  // CHILD_SCHEDULE_LINK_SELECTION - links/unlinks whatever's currently
  // selected in the 3D viewport (any of the 8 EXTRAPARAMS_CATEGORIES,
  // via ordinary selection - no dedicated pick-tool needed, since
  // linking is just an extraParams write - scheduleLinking.pde's own
  // header comment on why) to this.currentActivityIndex, and shows
  // what's already linked. Clicking an already-linked row re-selects
  // just that object in the 3D view (selectSceneExplorerTargets(),
  // below - reused unchanged, same as Scene Explorer's own row clicks).
  void drawScheduleLinkSelectionTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).

    int n = this.currentActivityIndex;
    if (n < 0 || n >= allActivities.num || allActivities.isDeleted(n)) {
      this.modifySelectedMessage(
        "Select an Activity in the Activities tab first.", 50 * this.view_S
      );
      return;
    }

    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    Y_control += 20 * this.view_S;
    text("Linked to: " + allActivities.getName(n), panelX0, Y_control - 10 * this.view_S);

    ArrayList<ExtraParamsSelectionTarget> linked = targetsLinkedToActivity(n);

    if (linked.size() == 0) {
      Y_control += 16 * this.view_S;
      fill(127);
      text("(nothing linked yet)", panelX0, Y_control - 8 * this.view_S);
    } else {
      for (ExtraParamsSelectionTarget target : linked) {
        String displayName = sceneExplorerDisplayName(target.category, target.index, sceneExplorerCategorySingular(target.category) + " " + target.index);
        ArrayList<ExtraParamsSelectionTarget> single = new ArrayList<ExtraParamsSelectionTarget>();
        single.add(target);
        int selectionState = extraParamsSelectionStateFor(single);
        boolean clicked = this.drawSceneExplorerRow(
          this.cX + 10 * this.view_S, Y_control, displayName, 0, selectionState, false, false, null, null
        );
        if (clicked) {
          this.selectSceneExplorerTargets(single);
        }
      }

      Y_control += 20 * this.view_S;
      if (this.drawScheduleTextButton(Y_control, "Unlink All")) {
        for (ExtraParamsSelectionTarget target : linked) {
          setLinkedActivityForTarget(target, -1);
        }
        UI_rollout.revise();
      }
    }

    Y_control += 10 * this.view_S;
    ArrayList<ExtraParamsSelectionTarget> currentSelection = currentExtraParamsSelectionList();
    if (currentSelection.size() == 0) {
      fill(127);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      Y_control += 16 * this.view_S;
      text("Select objects in the viewport, then:", panelX0, Y_control - 8 * this.view_S);
      Y_control += 20 * this.view_S;
      this.drawScheduleTextButton(Y_control, "Link Selected Objects"); // drawn disabled-looking but inert - nothing selected to link
    } else {
      Y_control += 16 * this.view_S;
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      text(currentSelection.size() + " object(s) currently selected", panelX0, Y_control - 8 * this.view_S);
      Y_control += 20 * this.view_S;
      if (this.drawScheduleTextButton(Y_control, "Link Selected Objects")) {
        for (ExtraParamsSelectionTarget target : currentSelection) {
          setLinkedActivityForTarget(target, n);
        }
        UI_rollout.revise();
      }
    }
  }

  // CHILD_SCHEDULE_CALENDARS - create/rename/toggle working days/manage
  // exception days for every Calendar (calendars.pde), and pick the
  // project's own default. Project-wide, not tied to any Activity
  // selection, same reason "New Root WBS"/"Set Baseline 1"/"Reschedule"
  // live on the Activities tab rather than the per-Activity detail
  // tab. None of the writes here go through beginScheduleChange()/
  // endScheduleChange() - Calendars sits outside the Schedule
  // undo-history's own snapshot (calendars.pde's own header comment),
  // same reasoning the Activities tab's own As-Of Date field already
  // follows.
  // Every drawScheduleTextButton() call in drawScheduleCalendarsTab()
  // passes this same forced width (the (y, label, forcedWidth) overload
  // just above), so the whole tab's buttons - "New Calendar", "Make
  // Default", "Add Exception Day", the Season list's own "Refine w/
  // Forecast" buttons, "Add Season"/"Generate Climate Season" and their
  // own "Create Season", "Comparison: ..." - all line up on one common
  // left/right edge instead of each auto-sizing (and re-centering) to
  // its own label the way the shared default (scheduleTextButtonWidth())
  // does everywhere else in the app. Computed from the widest label any
  // of those buttons can show (including both toggle states, e.g.
  // "Refine w/ Forecast (Two-Way)" vs "...(One-Way)"), not just whichever
  // happens to be on screen right now, so the width never jumps around
  // as the user toggles between them.
  float calendarsTabButtonWidth () {
    String[] labels = {
      "New Calendar", "Make Default", "Add Exception Day",
      "Refine w/ Forecast (Two-Way)", "Refine w/ Forecast (One-Way)",
      "Add Season", "- Add Season", "Create Season",
      "Generate Climate Season", "- Generate Climate Season",
      "Comparison: Below Threshold", "Comparison: Above Threshold"
    };
    float w = 0;
    for (String label : labels) w = max(w, this.scheduleTextButtonWidth(label));
    return w;
  }

  void drawScheduleCalendarsTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).
    float btnW = this.calendarsTabButtonWidth();

    if (this.drawScheduleTextButton(Y_control, "New Calendar", btnW)) {
      scheduleCreateCalendar();
    }

    if (allCalendars.num == 0) {
      this.modifySelectedMessage(
        "No Calendars yet - click New Calendar above.", 30 * this.view_S
      );
      return;
    }

    // One shared "day about to be added" picker, drawn once here rather
    // than once per Calendar row below - see calendarExceptionDayStaging's
    // own declaration comment for why.
    int[] stagingYmd = new int[3];
    allActivities.ymdFromDays((int) this.calendarExceptionDayStaging, stagingYmd);

    // 26, not the usual 16 (see drawScheduleActivitiesTab()'s own "As-Of
    // Date" single-line gap), because text()'s own CENTER vertical
    // alignment centers on the WHOLE block for a multi-line (\n) string -
    // this label's first line sits visibly higher above its anchor point
    // than a single-line label's only line would, so the gap above it (not
    // just below, see the doubled gap further down) needs the extra ~10 to
    // actually clear the "New Calendar" button directly above it.
    Y_control += 26 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text("Exception day to add (pick, then use a Calendar's own\nAdd Exception Day button below)", panelX0, Y_control - 8 * this.view_S);
    Y_control += 20 * this.view_S; // double the usual single-line gap (see drawScheduleActivitiesTab()'s own "As-Of Date" comment) - this label is now two lines tall, so the row below needs twice the clearance or it collides with the label's second line

    // see drawScheduleActivitiesTab()'s own displayAsOfYear comment - same
    // "show 2027, not 1970, when not-set" reasoning: calendarExceptionDayStaging
    // defaults to 0 (1970-01-01, see its own declaration comment) until the
    // user actually picks a day here.
    int displayStagingYear = (this.calendarExceptionDayStaging == 0) ? 2027 : stagingYmd[0];

    int newYear = this.Spinner(X_control, Y_control, 0, 0, 0, "Exception Day Year", displayStagingYear, 2000, 2100, 1);
    int newMonth = this.Spinner(X_control, Y_control, 0, 0, 0, "Exception Day Month", stagingYmd[1], 1, 12, 1);
    int newDay = this.Spinner(X_control, Y_control, 0, 0, 0, "Exception Day Day", stagingYmd[2], 1, 31, 1);
    if (newYear != displayStagingYear || newMonth != stagingYmd[1] || newDay != stagingYmd[2]) {
      this.calendarExceptionDayStaging = allActivities.daysFromYMD(newYear, newMonth, newDay);
      UI_rollout.revise();
    }
    String stagedDateText = nf(newYear, 4) + "-" + nf(newMonth, 2) + "-" + nf(newDay, 2);

    String[] dayLabels = { "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat" };

    for (int c = 0; c < allCalendars.num; c++) {

      Y_control += 14 * this.view_S;
      strokeWeight(1);
      stroke(150);
      line(panelX0, Y_control, panelX0 + this.dX - 20 * this.view_S, Y_control);

      boolean isDefault = (c == allDefaultCalendarIndex);

      fill(0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      Y_control += 16 * this.view_S;
      text("Calendar " + c + (isDefault ? " (project default)" : ""), panelX0, Y_control - 8 * this.view_S);
      Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap

      this._SpinnerText(X_control, Y_control, "Calendar " + c + " Name", allCalendars.getName(c));
      if (this.textEditJustCommitted) {
        this.textEditJustCommitted = false; // consumed - see drawScheduleSelectedActivityTab()'s own header comment on why every _SpinnerText() call site must reset this
        scheduleSetCalendarName(c, this.textEditCommittedValue);
      }

      // 7 weekday toggles, Sunday..Saturday - same 0..6 indexing as
      // Calendars.dayOfWeek() itself (calendars.pde's own header
      // comment). Same checkbox shape as
      // drawSceneExplorerShowOnlyVisibleToggle() above, laid out in a
      // row rather than stacked since there are 7 of them.
      int mask = allCalendars.getWorkingDaysMask(c);
      float dayBoxW = 14 * this.view_S;
      float dayRowH = 18 * this.view_S;
      float dayX = panelX0;
      Y_control += dayRowH;
      for (int d = 0; d < 7; d++) {
        boolean working = ((mask >> d) & 1) != 0;
        float boxX0 = dayX;
        float boxY0 = Y_control - dayRowH + (dayRowH - dayBoxW) / 2.0;

        strokeWeight(1);
        stroke(0);
        fill(working ? 150 : 255);
        rect(boxX0, boxY0, dayBoxW, dayBoxW);
        if (working) {
          fill(0);
          textAlign(CENTER, CENTER);
          textSize(10 * this.view_S);
          text("✓", boxX0 + dayBoxW / 2.0, boxY0 + dayBoxW / 2.0 + 1);
        }

        fill(0);
        textAlign(LEFT, CENTER);
        textSize(10 * this.view_S);
        text(dayLabels[d], boxX0 + dayBoxW + 2 * this.view_S, Y_control - dayRowH / 2.0);

        float labelW = textWidth(dayLabels[d]) + 6 * this.view_S;
        if (isInside(X_clicked, Y_clicked, boxX0, Y_control - dayRowH, boxX0 + dayBoxW + labelW, Y_control)) {
          X_clicked = -1;
          Y_clicked = -1;
          scheduleToggleCalendarWorkingDay(c, d);
        }

        dayX += dayBoxW + labelW + 10 * this.view_S;
      }

      if (!isDefault) {
        if (this.drawScheduleTextButton(Y_control, "Make Default", btnW)) {
          scheduleSetDefaultCalendar(c);
        }
      }

      java.util.ArrayList<Integer> exceptions = allCalendars.getExceptionDaysSorted(c);
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      Y_control += 16 * this.view_S;
      text("Exception days (" + exceptions.size() + "):", panelX0, Y_control - 8 * this.view_S);

      for (int e = 0; e < exceptions.size(); e++) {
        int[] ymd = new int[3];
        allActivities.ymdFromDays(exceptions.get(e), ymd);
        String label = nf(ymd[0], 4) + "-" + nf(ymd[1], 2) + "-" + nf(ymd[2], 2);

        Y_control += 16 * this.view_S;
        fill(0);
        textAlign(LEFT, CENTER);
        textSize(11 * this.view_S);
        text(label, panelX0, Y_control - 8 * this.view_S);

        float removeX0 = panelX0 + 80 * this.view_S;
        float removeY0 = Y_control - 16 * this.view_S;
        float removeW = 60 * this.view_S;
        float removeH = 16 * this.view_S;
        text("[Remove]", removeX0, Y_control - 8 * this.view_S);
        if (isInside(X_clicked, Y_clicked, removeX0, removeY0, removeX0 + removeW, removeY0 + removeH)) {
          X_clicked = -1;
          Y_clicked = -1;
          scheduleRemoveCalendarExceptionDay(c, label);
        }
      }

      if (this.drawScheduleTextButton(Y_control, "Add Exception Day", btnW)) {
        scheduleAddCalendarExceptionDay(c, stagedDateText);
      }

      // Seasons - this tab's first UI surface for CalendarSeason
      // (calendars.pde's own header comment has the full design);
      // AddCalendarSeason/GenerateClimateSeason/
      // RefineCalendarSeasonWithEnsembleForecast/RemoveCalendarSeason
      // (scheduleMenuActions.pde) were command-line-only until now.
      int seasonCount = allCalendars.getSeasonCount(c);
      Y_control += 16 * this.view_S;
      fill(0);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      text("Seasons (" + seasonCount + "):", panelX0, Y_control - 8 * this.view_S);

      for (int s = 0; s < seasonCount; s++) {
        CalendarSeason season = allCalendars.getSeason(c, s);

        int maskDays = 0;
        for (boolean onDay : season.mask) if (onDay) maskDays++;

        // A manual season (AddCalendarSeason) has no layer/stat/
        // threshold rule to describe (CalendarSeason's own header
        // comment on why layerId stays -1 there) - a climate-generated
        // one (GenerateClimateSeason) reconstructs its own rule
        // straight back from layerId/statId/comparisonBelow/threshold,
        // the same fields RefineCalendarSeasonWithEnsembleForecast
        // later re-evaluates against live forecast data, rather than
        // re-deriving a month/day range from the mask (which a
        // climate-thresholded mask generally has no clean one of -
        // this same file's own header comment).
        String kindLabel;
        if (season.isManual) {
          kindLabel = "manual";
        } else {
          String layerName = "?";
          for (LAYER layer : allLayers) {
            if (layer.id == season.layerId) { layerName = layer.descriptions[Language_EN]; break; }
          }
          String statName = (season.statId >= 0 && season.statId < STAT_N_Title.length) ? STAT_N_Title[season.statId] : "?";
          kindLabel = layerName + " " + statName + " " + (season.comparisonBelow ? "below " : "above ") +
            activityNameNumberDot(season.threshold, 0, 2) +
            (season.forecastOverride.isEmpty() ? "" : ", forecast-refined");
        }
        String seasonName = season.name.length() > 0 ? season.name : "(unnamed)";

        Y_control += 16 * this.view_S;
        fill(0);
        textAlign(LEFT, CENTER);
        textSize(11 * this.view_S);
        text(seasonName + " - " + kindLabel + " (" + maskDays + " day(s)/yr)", panelX0, Y_control - 8 * this.view_S);

        // Same inline "[Remove]" click-target shape the Exception Days
        // list just above already uses, just further right to leave
        // room for a season's own (generally longer) label.
        float removeX0 = panelX0 + 320 * this.view_S;
        float removeY0 = Y_control - 16 * this.view_S;
        float removeW = 60 * this.view_S;
        float removeH = 16 * this.view_S;
        text("[Remove]", removeX0, Y_control - 8 * this.view_S);
        if (isInside(X_clicked, Y_clicked, removeX0, removeY0, removeX0 + removeW, removeY0 + removeH)) {
          X_clicked = -1;
          Y_clicked = -1;
          scheduleRemoveCalendarSeason(c, s);
        }

        // Only a climate-generated season has a layer/stat rule to
        // re-evaluate - RefineCalendarSeasonWithEnsembleForecast itself
        // already refuses a manual one (scheduleMenuActions.pde's own
        // printError on that), this just keeps a button that could
        // never succeed off the panel entirely.
        if (!season.isManual) {
          if (this.drawScheduleTextButton(Y_control, this.calendarSeasonRefineTwoWay ? "Refine w/ Forecast (Two-Way)" : "Refine w/ Forecast (One-Way)", btnW)) {
            scheduleRefineCalendarSeasonWithEnsembleForecast(c, s, this.calendarSeasonRefineTwoWay);
          }
        }
      }

      // "Add Season" (AddCalendarSeason) - a hand-typed recurring
      // month/day range. Toggles calendarSeasonFormOpenFor/Kind the
      // same way drawScheduleActivitiesTab()'s own "Reparent" toggle
      // does (this file's own scheduleReparentingWbs comment) - open
      // for Calendar c and kind "manual", or close if that's already
      // what's open.
      boolean manualFormOpenHere = this.calendarSeasonFormOpenFor == c && this.calendarSeasonFormKind.equals("manual");
      if (this.drawScheduleTextButton(Y_control, manualFormOpenHere ? "- Add Season" : "Add Season", btnW)) {
        this.calendarSeasonFormOpenFor = manualFormOpenHere ? -1 : c;
        this.calendarSeasonFormKind = manualFormOpenHere ? "" : "manual";
        UI_rollout.revise();
      }

      if (manualFormOpenHere) {
        Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap

        this.calendarSeasonStartMonth = this.Spinner(X_control, Y_control, 0, 0, 0, "Season Start Month", this.calendarSeasonStartMonth, 1, 12, 1);
        this.calendarSeasonStartDay = this.Spinner(X_control, Y_control, 0, 0, 0, "Season Start Day", this.calendarSeasonStartDay, 1, 31, 1);
        this.calendarSeasonEndMonth = this.Spinner(X_control, Y_control, 0, 0, 0, "Season End Month", this.calendarSeasonEndMonth, 1, 12, 1);
        this.calendarSeasonEndDay = this.Spinner(X_control, Y_control, 0, 0, 0, "Season End Day", this.calendarSeasonEndDay, 1, 31, 1);

        this._SpinnerText(X_control, Y_control, "Season Name", this.calendarSeasonNameStaging);
        if (this.textEditJustCommitted) {
          this.textEditJustCommitted = false; // consumed - see drawScheduleSelectedActivityTab()'s own header comment on why every _SpinnerText() call site must reset this
          this.calendarSeasonNameStaging = this.textEditCommittedValue;
        }

        if (this.drawScheduleTextButton(Y_control, "Create Season", btnW)) {
          scheduleAddCalendarSeason(c, this.calendarSeasonStartMonth, this.calendarSeasonStartDay, this.calendarSeasonEndMonth, this.calendarSeasonEndDay, this.calendarSeasonNameStaging);
          this.calendarSeasonFormOpenFor = -1;
          this.calendarSeasonFormKind = "";
          this.calendarSeasonNameStaging = "";
        }
      }

      // "Generate Climate Season" (GenerateClimateSeason) - a
      // layer/stat threshold rule instead of a hand-typed range. Same
      // open/close toggle shape as "Add Season" just above, kind
      // "climate" instead of "manual".
      boolean climateFormOpenHere = this.calendarSeasonFormOpenFor == c && this.calendarSeasonFormKind.equals("climate");
      if (this.drawScheduleTextButton(Y_control, climateFormOpenHere ? "- Generate Climate Season" : "Generate Climate Season", btnW)) {
        this.calendarSeasonFormOpenFor = climateFormOpenHere ? -1 : c;
        this.calendarSeasonFormKind = climateFormOpenHere ? "" : "climate";
        UI_rollout.revise();
      }

      if (climateFormOpenHere) {
        Y_control += 16 * this.view_S;
        fill(0);
        textAlign(LEFT, CENTER);
        textSize(11 * this.view_S);
        text("Layer:", panelX0, Y_control - 8 * this.view_S);

        // Flat clickable list, same drawSceneExplorerRow() widget/
        // ExtraParamsSelectionState.ALL-vs-NONE highlighting
        // drawScheduleActivitiesTab()'s own WBS "Reparent" picker
        // already uses for "pick exactly one of these" - a Layer or a
        // Stat is never hierarchical, so depth is always 0 and no
        // expand toggle is needed (hasToggle false, expandedKeys/
        // expandKey null).
        for (LAYER layer : allLayers) {
          Y_control += 16 * this.view_S;
          int selectionState = (this.calendarSeasonLayerId == layer.id) ? ExtraParamsSelectionState.ALL : ExtraParamsSelectionState.NONE;
          if (this.drawSceneExplorerRow(this.cX + 10 * this.view_S, Y_control, layer.descriptions[Language_EN], 0, selectionState, false, false, null, null)) {
            this.calendarSeasonLayerId = layer.id;
            UI_rollout.revise();
          }
        }

        Y_control += 16 * this.view_S;
        fill(0);
        textAlign(LEFT, CENTER);
        textSize(11 * this.view_S);
        text("Statistic:", panelX0, Y_control - 8 * this.view_S);

        for (int si = 0; si < STAT_N_Title.length; si++) {
          Y_control += 16 * this.view_S;
          int selectionState = (this.calendarSeasonStatId == si) ? ExtraParamsSelectionState.ALL : ExtraParamsSelectionState.NONE;
          if (this.drawSceneExplorerRow(this.cX + 10 * this.view_S, Y_control, STAT_N_Title[si], 0, selectionState, false, false, null, null)) {
            this.calendarSeasonStatId = si;
            UI_rollout.revise();
          }
        }

        // Explicit gap above - the Statistic list loop just above ends
        // flush (drawSceneExplorerRow() leaves no trailing gap below
        // itself, unlike drawScheduleTextButton()'s own +4*view_S), so
        // without this the button sat right on top of the last
        // Statistic row ("Maximum").
        Y_control += 10 * this.view_S;

        if (this.drawScheduleTextButton(Y_control, this.calendarSeasonComparisonBelow ? "Comparison: Below Threshold" : "Comparison: Above Threshold", btnW)) {
          this.calendarSeasonComparisonBelow = !this.calendarSeasonComparisonBelow;
        }

        // Explicit gap below too, beyond drawScheduleTextButton()'s own
        // default +4*view_S trailing gap - the Threshold Spinner right
        // after it otherwise sat almost flush against this button.
        Y_control += 10 * this.view_S;

        this.calendarSeasonThreshold = this.Spinner(X_control, Y_control, 0, 0, 0, "Threshold", this.calendarSeasonThreshold, -1000, 1000, 1, 0.1);

        this._SpinnerText(X_control, Y_control, "Climate Season Name", this.calendarSeasonNameStaging);
        if (this.textEditJustCommitted) {
          this.textEditJustCommitted = false; // consumed - see drawScheduleSelectedActivityTab()'s own header comment on why every _SpinnerText() call site must reset this
          this.calendarSeasonNameStaging = this.textEditCommittedValue;
        }

        if (this.calendarSeasonLayerId < 0 || this.calendarSeasonStatId < 0) {
          this.modifySelectedMessage("Pick a Layer and a Statistic above before creating.", 20 * this.view_S);
        } else if (this.drawScheduleTextButton(Y_control, "Create Season", btnW)) {
          scheduleGenerateClimateSeason(c, this.calendarSeasonLayerId, this.calendarSeasonStatId, this.calendarSeasonComparisonBelow, this.calendarSeasonThreshold, this.calendarSeasonNameStaging);
          this.calendarSeasonFormOpenFor = -1;
          this.calendarSeasonFormKind = "";
          this.calendarSeasonNameStaging = "";
          this.calendarSeasonLayerId = -1;
          this.calendarSeasonStatId = -1;
        }
      }
    }
  }

  // "Calendars -> Critical Path -> Resource Overallocation" step 2 -
  // one "Compute Critical Path" trigger (scheduleComputeCriticalPath(),
  // scheduleMenuActions.pde) plus, once this.criticalPathResult is
  // non-null, a read-only results list - Early/Late Start/Finish, Total
  // Float, and which Activities came out Critical. Never edits anything
  // itself (criticalPath.pde's own header comment: the whole feature is
  // non-mutating) - every row here is plain text, no Spinners/_SpinnerText.
  void drawScheduleCriticalPathTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).

    if (this.drawScheduleTextButton(Y_control, "Compute Critical Path")) {
      scheduleComputeCriticalPath();
    }

    CriticalPathResult result = this.criticalPathResult;
    if (result == null) {
      this.modifySelectedMessage(
        "Not yet computed this session - click Compute Critical Path above. " +
        "Results are never saved and are cleared by the next Schedule or Calendar edit.",
        30 * this.view_S
      );
      return;
    }

    if (result.hasCycle) {
      StringBuilder names = new StringBuilder();
      for (int a : result.cycleActivities) {
        if (names.length() > 0) names.append(", ");
        names.append(allActivities.getName(a).length() > 0 ? allActivities.getName(a) : ("Activity " + a));
      }
      this.modifySelectedMessage(
        "Cannot compute - a cycle exists among: " + names.toString(),
        30 * this.view_S
      );
      return;
    }

    Y_control += 16 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    int[] pfYmd = new int[3];
    allActivities.ymdFromDays((int) result.projectFinish, pfYmd);
    text("Project Finish: " + nf(pfYmd[0], 4) + "-" + nf(pfYmd[1], 2) + "-" + nf(pfYmd[2], 2), panelX0, Y_control - 8 * this.view_S);

    for (int a = 0; a < result.num; a++) {
      if (allActivities.isDeleted(a)) continue;

      Y_control += 14 * this.view_S;
      strokeWeight(1);
      stroke(150);
      line(panelX0, Y_control, panelX0 + this.dX - 20 * this.view_S, Y_control);

      String name = allActivities.getName(a).length() > 0 ? allActivities.getName(a) : ("Activity " + a);

      fill(result.critical[a] ? color(180, 0, 0) : 0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      Y_control += 16 * this.view_S;
      text(name + (result.critical[a] ? " (Critical)" : ""), panelX0, Y_control - 8 * this.view_S);

      int[] esYmd = new int[3]; allActivities.ymdFromDays((int) result.earlyStart[a], esYmd);
      int[] efYmd = new int[3]; allActivities.ymdFromDays((int) result.earlyFinish[a], efYmd);
      int[] lsYmd = new int[3]; allActivities.ymdFromDays((int) result.lateStart[a], lsYmd);
      int[] lfYmd = new int[3]; allActivities.ymdFromDays((int) result.lateFinish[a], lfYmd);

      fill(0);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      Y_control += 14 * this.view_S;
      text("ES " + nf(esYmd[0], 4) + "-" + nf(esYmd[1], 2) + "-" + nf(esYmd[2], 2) +
        "   EF " + nf(efYmd[0], 4) + "-" + nf(efYmd[1], 2) + "-" + nf(efYmd[2], 2), panelX0, Y_control - 7 * this.view_S);

      Y_control += 14 * this.view_S;
      text("LS " + nf(lsYmd[0], 4) + "-" + nf(lsYmd[1], 2) + "-" + nf(lsYmd[2], 2) +
        "   LF " + nf(lfYmd[0], 4) + "-" + nf(lfYmd[1], 2) + "-" + nf(lfYmd[2], 2), panelX0, Y_control - 7 * this.view_S);

      Y_control += 14 * this.view_S;
      text("Total Float: " + nf(result.totalFloat[a], 0, 0) + " day(s)", panelX0, Y_control - 7 * this.view_S);
    }
  }

  // Alongside Critical Path just above - one "Select Likely
  // Spatio-Temporal Clashes" trigger
  // (scheduleSelectLikelySpatioTemporalClashes(), scheduleMenuActions.pde),
  // the project-wide default clearance Spinner, plus, once
  // this.clashDetectionResult is non-null, a read-only results list -
  // attemptClashDetection.pde's own header comment has the full design.
  // Never edits any Polyline/Activity itself (that file's own header
  // comment: the whole feature is non-mutating) - every row here is
  // plain text, no Spinners/_SpinnerText, except the clearance default
  // itself (a plain global, same "write directly, no begin/end wrapper"
  // treatment drawScheduleActivitiesTab()'s own As-Of Date field
  // already gives scheduleAsOfDate, for the same reason: neither is a
  // WbsNodes/Activities/Links field, nor a Scene3D one, of its own).
  // The trigger button's own name is literally true - running it
  // replaces the current 3D selection with every clashing Polyline
  // found (scheduleSelectLikelySpatioTemporalClashes()'s own comment)
  // - so a zero-hit run visibly clears whatever was selected before,
  // rather than leaving a stale selection on screen.
  void drawScheduleClashDetectionTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows - see drawScheduleCriticalPathTab()'s own identical comment on this same panelX0 vs X_control distinction

    Y_control += 16 * this.view_S;
    float newClashClearanceDefault = this.Spinner(X_control, Y_control, 0, 0, 0, "Default Horizontal Clearance (m)", clashClearanceDefault, 0, 1000, 0.1, 2);
    if (newClashClearanceDefault != clashClearanceDefault) {
      clashClearanceDefault = newClashClearanceDefault;
      UI_rollout.revise();
    }

    this.modifySelectedMessage(
      "Applies to any linked Polyline with no horizontal-clearance override of its own. " +
      "Set an override by typing a \"" + CLASH_CLEARANCE_KEY + "\" value into that Polyline's own Extra Params - same way an Activity link is set (scheduleLinking.pde's own header comment).",
      30 * this.view_S
    );

    Y_control += 16 * this.view_S;
    float newClashVerticalClearanceDefault = this.Spinner(X_control, Y_control, 0, 0, 0, "Default Vertical Clearance (m)", clashVerticalClearanceDefault, 0, 1000, 0.1, 2);
    if (newClashVerticalClearanceDefault != clashVerticalClearanceDefault) {
      clashVerticalClearanceDefault = newClashVerticalClearanceDefault;
      UI_rollout.revise();
    }

    this.modifySelectedMessage(
      "Applies to any linked Polyline with no vertical-clearance override of its own. " +
      "A clash needs BOTH the horizontal AND the vertical gap to be under their own required clearance - e.g. a road passing over a track on a bridge is " +
      "fine however tight the plan-view gap is, as long as the vertical (soffit-to-track) gap clears this value. " +
      "Set an override by typing a \"" + CLASH_VERTICAL_CLEARANCE_KEY + "\" value into that Polyline's own Extra Params - same mechanism as the horizontal override just above.",
      40 * this.view_S
    );

    boolean newClashUseTessellatedCurves = this.Spinner(X_control, Y_control, 0, 0, 0, "Use Tessellated Curves (Spline/Arc)", clashUseTessellatedCurves);
    if (newClashUseTessellatedCurves != clashUseTessellatedCurves) {
      clashUseTessellatedCurves = newClashUseTessellatedCurves;
      UI_rollout.revise();
    }

    this.modifySelectedMessage(
      "Off (default): a CURVE_SPLINE or Arc Polyline is tested on its straight control polygon, same as this feature originally shipped with - cheaper, " +
      "but can diverge slightly from the true curve right near a vertex. On: tests that Polyline's own true tessellated curve instead - more accurate, " +
      "but real extra work for a curvy scene. Leaves a plain straight Polyline's own separate weight-bulge alone either way.",
      40 * this.view_S
    );

    if (this.drawScheduleTextButton(Y_control, "Select Likely Spatio-Temporal Clashes")) {
      scheduleSelectLikelySpatioTemporalClashes();
    }

    ClashDetectionResult result = this.clashDetectionResult;
    if (result == null) {
      this.modifySelectedMessage(
        "Not yet run this session - click Select Likely Spatio-Temporal Clashes above. " +
        "Results are never saved and are cleared by the next Schedule or Scene edit.",
        30 * this.view_S
      );
      return;
    }

    if (result.hits.isEmpty()) {
      this.modifySelectedMessage("No clashes found among the currently linked Polylines.", 20 * this.view_S);
      return;
    }

    Y_control += 16 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(12 * this.view_S);
    text(result.hits.size() + " clash(es) found (worst gap first):", panelX0, Y_control - 8 * this.view_S);

    for (ClashDetectionHit h : result.hits) {

      Y_control += 14 * this.view_S;
      strokeWeight(1);
      stroke(150);
      line(panelX0, Y_control, panelX0 + this.dX - 20 * this.view_S, Y_control);

      String nameA = allActivities.getName(h.activityA).length() > 0 ? allActivities.getName(h.activityA) : ("Activity " + h.activityA);
      String nameB = allActivities.getName(h.activityB).length() > 0 ? allActivities.getName(h.activityB) : ("Activity " + h.activityB);

      fill(180, 0, 0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      Y_control += 16 * this.view_S;
      text("Polyline " + h.polylineA + " (" + nameA + ")  ×  Polyline " + h.polylineB + " (" + nameB + ")", panelX0, Y_control - 8 * this.view_S);

      int[] startYmd = new int[3];
      allActivities.ymdFromDays((int) h.overlapStart, startYmd);
      int[] finishYmd = new int[3];
      allActivities.ymdFromDays((int) h.overlapFinish, finishYmd);

      fill(0);
      textAlign(LEFT, CENTER);
      textSize(11 * this.view_S);
      Y_control += 14 * this.view_S;
      text("Overlapping: " + nf(startYmd[0], 4) + "-" + nf(startYmd[1], 2) + "-" + nf(startYmd[2], 2) +
        "   to   " + nf(finishYmd[0], 4) + "-" + nf(finishYmd[1], 2) + "-" + nf(finishYmd[2], 2), panelX0, Y_control - 7 * this.view_S);

      Y_control += 14 * this.view_S;
      text("Horizontal gap: " + nf(h.horizontalGap, 0, 2) + "m (needs " + nf(h.requiredHorizontalClearance, 0, 2) + "m)", panelX0, Y_control - 7 * this.view_S);

      Y_control += 14 * this.view_S;
      text("Vertical gap: " + nf(h.verticalGap, 0, 2) + "m (needs " + nf(h.requiredVerticalClearance, 0, 2) + "m)", panelX0, Y_control - 7 * this.view_S);
    }
  }

  // "Calendars -> Critical Path -> Resource Overallocation" step 3 -
  // Resources master list plus the one-shot "Check Resource
  // Overallocation" trigger/results. Assigning a Resource to a specific
  // Activity happens on the Selected Activity tab instead (this file's
  // own CHILD_SCHEDULE_RESOURCES push comment on why).
  void drawScheduleResourcesTab () {
    float panelX0 = this.cX + 10 * this.view_S; // left margin for this tab's own full-width rows (buttons, headers, separator lines) - NOT X_control, which is the right edge of a label+Spinner-box's own 300px-wide column (this.Spinner()/this._SpinnerText() calls below keep using X_control directly - see drawScheduleGanttTab()'s own comment on this same X_control vs left-margin distinction).

    if (this.drawScheduleTextButton(Y_control, "New Resource")) {
      scheduleCreateResource();
    }

    if (allResources.num == 0) {
      this.modifySelectedMessage(
        "No Resources yet - click New Resource above.", 30 * this.view_S
      );
    } else {
      for (int r = 0; r < allResources.num; r++) {

        Y_control += 14 * this.view_S;
        strokeWeight(1);
        stroke(150);
        line(panelX0, Y_control, panelX0 + this.dX - 20 * this.view_S, Y_control);

        fill(0);
        textAlign(LEFT, CENTER);
        textSize(12 * this.view_S);
        Y_control += 16 * this.view_S;
        text("Resource " + r, panelX0, Y_control - 8 * this.view_S);
        Y_control += 10 * this.view_S; // see drawScheduleActivitiesTab()'s own "As-Of Date" comment on this same gap

        this._SpinnerText(X_control, Y_control, "Resource " + r + " Name", allResources.getName(r));
        if (this.textEditJustCommitted) {
          this.textEditJustCommitted = false; // consumed - see drawScheduleSelectedActivityTab()'s own header comment on why every _SpinnerText() call site must reset this
          scheduleSetResourceName(r, this.textEditCommittedValue);
        }

        float oldMax = allResources.getMaxAvailability(r);
        float newMax = this.Spinner(X_control, Y_control, 0, 0, 0, "Max Availability", oldMax, 0, 1000, 1, 0.5);
        if (newMax != oldMax) {
          scheduleSetResourceMaxAvailability(r, newMax);
        }
      }
    }

    Y_control += 20 * this.view_S;
    if (this.drawScheduleTextButton(Y_control, "Check Resource Overallocation")) {
      scheduleCheckResourceOverallocation();
    }

    ResourceOverallocationResult result = this.resourceOverallocationResult;
    if (result == null) {
      this.modifySelectedMessage(
        "Not yet checked this session - click Check Resource Overallocation above. " +
        "Results are never saved and are cleared by the next Schedule, Calendar, or Resource edit.",
        30 * this.view_S
      );
      return;
    }

    for (int r = 0; r < result.numResources; r++) {
      Y_control += 16 * this.view_S;
      fill(result.overallocated[r] ? color(180, 0, 0) : 0);
      textAlign(LEFT, CENTER);
      textSize(12 * this.view_S);
      String name = allResources.getName(r).length() > 0 ? allResources.getName(r) : ("Resource " + r);
      String status = result.overallocated[r]
        ? (" - OVERALLOCATED on " + result.overallocatedDays.get(r).size() + " day(s), peak demand " + nf(result.peakDemand[r], 0, 1))
        : (" - OK, peak demand " + nf(result.peakDemand[r], 0, 1));
      text(name + status, panelX0, Y_control - 8 * this.view_S);
    }
  }

  // CHILD_SCHEDULE_GANTT - one shared date axis across every non-deleted
  // Activity, grouped by WBS (scheduleGantt.pde's own buildGanttRows()),
  // with a live-schedule bar per Activity, thin baseline bars behind it,
  // Critical Path coloring and Link dependency arrows layered on top
  // when those results are available (criticalPathResult/
  // resourceOverallocationResult - same transient, cleared-by-edit
  // fields drawScheduleCriticalPathTab()/drawScheduleResourcesTab()
  // already read), and Resource Overallocation day-ticks on the axis
  // itself. All pure row/range/fraction math lives in scheduleGantt.pde -
  // this function is purely rect()/line()/text() calls over whatever
  // that returns, the same split every other tab in this file already
  // keeps between its own drawXxxTab() and its sibling pure-data file.
  void drawScheduleGanttTab () {

    float[] range = ganttDateRangeDays();
    if (range == null) {
      this.modifySelectedMessage(
        "No Activities have Planned Start/Finish set yet - set them from the Selected Activity tab.",
        40 * this.view_S
      );
      return;
    }

    ArrayList<ScheduleExplorerRow> rows = buildGanttRows();
    if (rows.size() == 0) {
      this.modifySelectedMessage("No WBS or Activities yet.", 40 * this.view_S);
      return;
    }

    // Layout: a fixed-width label column on the left (indented by WBS
    // depth, same 16*view_S-per-depth convention drawSceneExplorerRow()
    // itself uses), the rest of the panel's own width is the bar/axis
    // area. Anchored on this.cX (the panel's own LEFT edge) with the
    // same "this.cX + 10*view_S" left margin drawSceneExplorer's own
    // full-width rows (drawSceneExplorerRow()) and modifySelectedMessage()
    // already use for a row that spans the whole panel - NOT X_control,
    // which this tab's first version wrongly used here: X_control is
    // this panel's own SPINNER-COLUMN anchor (cX + 307.5*view_S, see
    // this file's own top-of-draw() comment), positioned close to the
    // panel's own RIGHT edge for a "label left of X_control, small
    // control box starting at X_control" row - exactly backwards from
    // what a wide, left-to-right Gantt row needs. Caught by this tab's
    // own first image-regression test (command/test/schedule_gantt.svs):
    // every row's label rendered almost entirely off the right edge of
    // the screen, 25px of panel left before running out of room.
    float panelX0 = this.cX + 10 * this.view_S;
    float panelW = this.dX - 20 * this.view_S;
    float labelW = 150 * this.view_S;
    float axisX0 = panelX0 + labelW;
    float axisX1 = panelX0 + panelW;
    float axisW = axisX1 - axisX0;
    if (axisW < 10 * this.view_S) axisW = 10 * this.view_S; // degenerate-narrow-panel guard, same spirit as ganttXFraction()'s own span<=0 guard

    int[] minYmd = new int[3]; allActivities.ymdFromDays((int) range[0], minYmd);
    int[] maxYmd = new int[3]; allActivities.ymdFromDays((int) range[1], maxYmd);

    Y_control += 16 * this.view_S;
    fill(0);
    textAlign(LEFT, CENTER);
    textSize(11 * this.view_S);
    text(nf(minYmd[0], 4) + "-" + nf(minYmd[1], 2) + "-" + nf(minYmd[2], 2), axisX0, Y_control - 8 * this.view_S);
    textAlign(RIGHT, CENTER);
    text(nf(maxYmd[0], 4) + "-" + nf(maxYmd[1], 2) + "-" + nf(maxYmd[2], 2), axisX1, Y_control - 8 * this.view_S);

    strokeWeight(1);
    stroke(120);
    line(axisX0, Y_control, axisX1, Y_control);

    // Calendar/weather-reason strip - backported from viewport2D.pde's
    // own plotGantt() (that board's own header comment has the full
    // reasoning): one shared band, the project default Calendar's own
    // classifyDayForDisplay() verdict for every whole calendar day
    // spanning the axis range, drawn as one filled rect per contiguous
    // same-reason run rather than one rect per day. A day classified
    // DISPLAY_WORKING draws nothing at all. scheduleDisplayColor()/
    // scheduleDisplayLabel() are STUDY methods but read no STUDY state
    // of their own (pure reason->color/reason->String lookups, this
    // file's own header comment on the handful of other STUDY/
    // Calendars members this tab already reads), so they're called
    // through the STUDY global the same way any other STUDY method
    // would be from outside that class.
    int dayFirst = (int) floor(range[0]);
    int dayLast = max(dayFirst, (int) ceil(range[1]) - 1);
    float stripY0 = Y_control + 3 * this.view_S;
    float stripH = 6 * this.view_S;
    float stripLabelY = stripY0 + stripH + 7 * this.view_S;
    textSize(9 * this.view_S);
    textAlign(CENTER, CENTER);
    int runStart = dayFirst;
    int runReason = allCalendars.classifyDayForDisplay(allDefaultCalendarIndex, dayFirst);
    // Two label-placement passes, same reason viewport2D's own strip
    // gives: WEEKEND recurs far more often than every other reason, so
    // a single greedy left-to-right sweep lets it crowd out the rarer,
    // more informative labels (Climate Season/Holiday/etc.) - non-
    // WEEKEND runs claim their own label first, WEEKEND fills in
    // whatever gaps that leaves.
    ArrayList<float[]> weekendRunX = new ArrayList<float[]>();
    ArrayList<float[]> otherRunX = new ArrayList<float[]>();
    ArrayList<String> otherRunLabel = new ArrayList<String>();
    for (int d = dayFirst + 1; d <= dayLast + 1; d++) {
      int reason = (d <= dayLast) ? allCalendars.classifyDayForDisplay(allDefaultCalendarIndex, d) : (runReason + 1);
      if (reason != runReason) {
        if (runReason != Calendars.DISPLAY_WORKING) {
          float x0 = axisX0 + ganttXFraction(runStart, range) * axisW;
          float x1 = axisX0 + ganttXFraction(d, range) * axisW;
          noStroke();
          fill(STUDY.scheduleDisplayColor(runReason));
          rect(x0, stripY0, max(x1 - x0, 1), stripH);
          if (runReason == Calendars.DISPLAY_WEEKEND) {
            weekendRunX.add(new float[]{x0, x1});
          } else {
            otherRunX.add(new float[]{x0, x1});
            otherRunLabel.add(STUDY.scheduleDisplayLabel(runReason));
          }
        }
        runStart = d;
        runReason = reason;
      }
    }
    fill(0);
    float lastLabelRightX = Float.NEGATIVE_INFINITY;
    ArrayList<float[]> claimedX = new ArrayList<float[]>();
    for (int i = 0; i < otherRunX.size(); i++) {
      float[] xs = otherRunX.get(i);
      float labelCenterX = (xs[0] + xs[1]) / 2.0;
      float labelHalfW = textWidth(otherRunLabel.get(i)) / 2.0;
      if (labelCenterX - labelHalfW > lastLabelRightX) {
        text(otherRunLabel.get(i), labelCenterX, stripLabelY);
        lastLabelRightX = labelCenterX + labelHalfW;
        claimedX.add(new float[]{labelCenterX - labelHalfW, lastLabelRightX});
      }
    }
    String weekendLabel = STUDY.scheduleDisplayLabel(Calendars.DISPLAY_WEEKEND);
    float weekendHalfW = textWidth(weekendLabel) / 2.0;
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
      text(weekendLabel, labelCenterX, stripLabelY);
      lastLabelRightX = right;
    }
    Y_control = stripLabelY + 6 * this.view_S;

    // As-Of Date line, when the project has one set (globalVariables.pde's
    // own scheduleAsOfDate, 0 = not set, same convention as every other
    // day-count field in this codebase) - the same vertical reference
    // scheduleReschedule() derives completion against, so it's worth
    // seeing on the timeline itself.
    if (scheduleAsOfDate != 0) {
      float asOfX = axisX0 + ganttXFraction(scheduleAsOfDate, range) * axisW;
      strokeWeight(1);
      stroke(0, 0, 200);
      line(asOfX, Y_control, asOfX, Y_control + 6 * this.view_S);
      fill(0, 0, 200);
      textAlign(CENTER, CENTER);
      textSize(9 * this.view_S);
      text("As-Of", asOfX, Y_control + 10 * this.view_S);
      Y_control += 14 * this.view_S;
    }

    // Resource Overallocation day-ticks, when that result is available
    // this session (scheduleGantt.pde's own ganttOverallocatedDaysFlat() -
    // an empty list, not an error, when resourceOverallocationResult is
    // still null, same "nothing to show yet" shape as range==null above).
    ArrayList<Integer> overDays = ganttOverallocatedDaysFlat(this.resourceOverallocationResult);
    for (int d : overDays) {
      if (d < range[0] || d > range[1]) continue; // outside the live/baseline-derived axis range entirely - nothing to draw
      float tickX = axisX0 + ganttXFraction(d, range) * axisW;
      strokeWeight(2);
      stroke(200, 120, 0);
      line(tickX, Y_control, tickX, Y_control + 5 * this.view_S);
    }
    if (overDays.size() > 0) Y_control += 9 * this.view_S;

    Y_control += 6 * this.view_S;

    // Row y-centers, keyed by Activity index - filled in during the row
    // pass below, read back afterward by the dependency-arrow pass so
    // arrows can be drawn in one later, on-top layer rather than
    // interleaved with (and so drawn under) later rows' own bars.
    float[] rowCenterY = new float[allActivities.num];
    boolean[] rowHasBar = new boolean[allActivities.num];
    float barH = 10 * this.view_S;
    float rowH = 18 * this.view_S;

    CriticalPathResult cp = this.criticalPathResult;

    for (ScheduleExplorerRow row : rows) {
      float rowY0 = Y_control;
      Y_control += rowH;
      float rowYc = rowY0 + rowH / 2.0;

      float indent = row.depth * 16 * this.view_S;
      fill(row.kind.equals("activity") ? 0 : color(90));
      textAlign(LEFT, CENTER);
      textSize(row.kind.equals("activity") ? 11 * this.view_S : 12 * this.view_S);
      // Truncated (truncateToWidth(), below) rather than drawn at full
      // width - backported from viewport2D.pde's own plotGantt(), which
      // hit this exact overflow with long WBS/Activity names (that
      // board's own truncateToWidth() header comment); this column is a
      // fixed labelW wide regardless of how long row.label gets.
      String shownLabel = truncateToWidth(row.label, labelW - indent - 4 * this.view_S);
      text(shownLabel, panelX0 + indent, rowYc);

      if (!row.kind.equals("activity")) continue;

      int a = row.index;
      boolean selected = (a == this.currentActivityIndex);
      if (isInside(X_clicked, Y_clicked, panelX0, rowY0, axisX1, rowY0 + rowH)) {
        this.currentActivityIndex = a;
        this.currentScheduleSelectionKind = "activity";
        X_clicked = -1;
        Y_clicked = -1;
        UI_rollout.revise();
        selected = true;
      }
      if (selected) {
        noStroke();
        fill(220, 235, 255);
        rect(panelX0, rowY0, panelW, rowH);
        fill(0);
        textAlign(LEFT, CENTER);
        textSize(11 * this.view_S);
        text(shownLabel, panelX0 + indent, rowYc);
      }

      // Baseline bars - thin, unfilled outlines behind the live bar, one
      // per slot, each only drawn when that slot's own pair is actually
      // set (same "0 on both ends" convention ganttDateRangeDays() above
      // already relies on). Repositioned (Baseline 1 directly UNDER its
      // own row's live bar, Baseline 2 directly OVER it) and paired with
      // a divergence "variance" line once the live bar itself is drawn
      // below - backported from viewport2D.pde's own plotGantt(), whose
      // header comment explains both: baseline reference lines read
      // more naturally directly beneath/above the activity they belong
      // to than the old fixed above/below-by-a-few-pixels placement,
      // and a thin line bridging a slipped edge over to its live
      // counterpart is the same "staple" convention most Gantt tools
      // use to flag baseline slip at a glance, rather than requiring a
      // side-by-side pixel comparison of two outline boxes to notice it.
      boolean b1HasBar = false;
      float b1x0 = 0, b1x1 = 0, b1y = 0;
      float b1s = allActivities.getBaseline1Start(a), b1f = allActivities.getBaseline1Finish(a);
      if (!(b1s == 0 && b1f == 0)) {
        b1x0 = axisX0 + ganttXFraction(min(b1s, b1f), range) * axisW;
        b1x1 = axisX0 + ganttXFraction(max(b1s, b1f), range) * axisW;
        b1y = rowYc + barH / 2.0 + 1 * this.view_S; // the baseline rect's own TOP edge - right under the live bar above
        b1HasBar = true;
        strokeWeight(1);
        stroke(150, 150, 220);
        noFill();
        rect(b1x0, b1y, max(b1x1 - b1x0, 1), barH * 0.6);
      }
      boolean b2HasBar = false;
      float b2x0 = 0, b2x1 = 0, b2y = 0;
      float b2s = allActivities.getBaseline2Start(a), b2f = allActivities.getBaseline2Finish(a);
      if (!(b2s == 0 && b2f == 0)) {
        b2x0 = axisX0 + ganttXFraction(min(b2s, b2f), range) * axisW;
        b2x1 = axisX0 + ganttXFraction(max(b2s, b2f), range) * axisW;
        b2y = rowYc - barH / 2.0 - 1 * this.view_S; // the baseline2 rect's own BOTTOM edge - right above the live bar below
        b2HasBar = true;
        strokeWeight(1);
        stroke(150, 200, 150);
        noFill();
        rect(b2x0, b2y - barH * 0.6, max(b2x1 - b2x0, 1), barH * 0.6);
      }

      // Live schedule bar - the main bar, filled; red when Critical Path
      // has been computed this session and flags this Activity, blue
      // otherwise. Skipped entirely (no bar, label only) when Planned
      // Start/Finish aren't set, same as every other "0 on both ends"
      // skip in this codebase.
      float ss = allActivities.getScheduleStart(a), sf = allActivities.getScheduleFinish(a);
      if (!(ss == 0 && sf == 0)) {
        float x0 = axisX0 + ganttXFraction(min(ss, sf), range) * axisW;
        float x1 = axisX0 + ganttXFraction(max(ss, sf), range) * axisW;
        float w = max(x1 - x0, 2 * this.view_S);

        boolean critical = (cp != null && !cp.hasCycle && a < cp.num && cp.critical[a]);
        strokeWeight(1);
        stroke(0);
        fill(critical ? color(200, 60, 60) : color(90, 140, 210));
        rect(x0, rowYc - barH / 2.0, w, barH);

        float completion = constrain(allActivities.getCompletion(a), 0, 1);
        if (completion > 0) {
          noStroke();
          fill(critical ? color(120, 0, 0) : color(40, 80, 150));
          rect(x0, rowYc - barH / 2.0, w * completion, barH);
        }

        // Baseline variance lines - a single thin horizontal line, at
        // the baseline bar's own height, from whichever of its own
        // edges (start, finish) has actually slipped, over to directly
        // above/below the live bar's corresponding edge. Drawn only
        // where the two edges actually differ (by at least half a
        // day's own pixel width - two edges within that are the same
        // date, just carrying ordinary floating-point noise).
        float slipTol = 0.3 * axisW / max(range[1] - range[0], 1);
        if (b1HasBar) {
          strokeWeight(2);
          stroke(80, 80, 200);
          if (abs(b1x0 - x0) > slipTol) line(b1x0, b1y, x0, b1y);
          if (abs(b1x1 - x1) > slipTol) line(b1x1, b1y, x1, b1y);
        }
        if (b2HasBar) {
          strokeWeight(2);
          stroke(60, 150, 60);
          if (abs(b2x0 - x0) > slipTol) line(b2x0, b2y, x0, b2y);
          if (abs(b2x1 - x1) > slipTol) line(b2x1, b2y, x1, b2y);
        }

        rowCenterY[a] = rowYc;
        rowHasBar[a] = true;
      }
    }

    // Dependency arrows - backported from viewport2D.pde's own
    // plotGantt() (that board's own header comment above its matching
    // block has the full reasoning): a plain straight line read as a
    // diagonal cutting across whatever rows sat between predecessor and
    // successor, and - for a backward-running link, where the
    // successor's own Start sits before the predecessor's own Finish -
    // could run straight back THROUGH a bar sitting in that span rather
    // than around it. Replaced with the same "leaves its row
    // horizontally, bends through the rows between, arrives at the next
    // row horizontally" S-curve connector, with a 180-degree loop around
    // each bar's own edge first on a backward link so the S-curve itself
    // always runs gap-point to gap-point, never through a bar's own row
    // height. Same stub/curve/loop/arrowhead math as that board's own,
    // just drawn with the plain (non-this.graphics) calls this tab's own
    // direct-canvas convention already uses everywhere else here, and
    // this tab's own barH/rowH (10*view_S / 18*view_S here, vs
    // 10*view_S / 24*view_S there) in place of that board's own
    // vS-scaled versions - this tab has no fixed camera frame to
    // compress into, so its own view_S stands in for vS directly.
    for (int l = 0; l < allLinks.num; l++) {
      // Not named `from` - a newer Processing preprocessor's grammar
      // treats a bare `from` (and `to`) as a reserved token outside a
      // plain identifier position; see scheduleLinking.pde's own
      // header note on the same fix applied there. The compound names
      // below (fromSs, fromX, fromY, ...) are unaffected - only the
      // bare word itself is reserved.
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
      // computeGanttLinkPath() - shared with viewport2D.pde's plotGantt(),
      // which draws the identical shape to its own offscreen buffer. ah
      // is the arrowhead size, also the length of both straight stubs;
      // 6*view_S is this tab's own loop radius, scaled down from
      // viewport2D's 8*view_S by this tab's own tighter rowH (18 vs
      // 24*view_S there).
      float ah = 10 * this.view_S;
      GanttLinkPath linkPath = computeGanttLinkPath(fromX, fromY, toX, toY, ah, 6 * this.view_S);

      // One continuous beginShape()/endShape() path, not several
      // separate line()/bezier() calls - Processing's default
      // strokeCap() is ROUND, so each separately-stroked call would get
      // its own round cap at both of its own endpoints, putting one of
      // those caps at every internal joint too, even where the joints
      // already match position and tangent exactly; a single path has
      // only its own two true end caps, at the bar edges themselves.
      noFill();
      strokeWeight(1);
      stroke(100);
      beginShape();
      vertex(linkPath.startX, linkPath.startY);
      for (GanttLinkSegment seg : linkPath.segments) {
        if (seg.isBezier) {
          bezierVertex(seg.cx1, seg.cy1, seg.cx2, seg.cy2, seg.x, seg.y);
        } else {
          vertex(seg.x, seg.y);
        }
      }
      endShape();
      float ang = linkPath.arrowAngle;

      noStroke();
      fill(100);
      triangle(
        toX, toY,
        toX - ah * cos(ang - PI / 6), toY - ah * sin(ang - PI / 6),
        toX - ah * cos(ang + PI / 6), toY - ah * sin(ang + PI / 6)
      );
    }
  }

  // Truncates a row label (with a trailing "…") to fit within maxW
  // pixels at the CURRENT textSize() - backported from viewport2D.pde's
  // own STUDY.truncateToWidth(), which hit this exact overflow with
  // long WBS/Activity names on that board's own (differently-shaped)
  // label column; this tab's own labelW column is fixed-width too, so
  // the same fix applies here. Plain textWidth(), not
  // this.graphics.textWidth() - this tab draws straight onto the main
  // canvas, the same convention every other measurement in this file
  // (scheduleTextButtonWidth(), just below) already uses, not STUDY's
  // own offscreen board buffer. Removes one character at a time rather
  // than computing a split position directly, since textWidth() is
  // itself irregular per character (kerning, variable-width glyphs) -
  // cheap enough for a row count this tab's own scale actually reaches.
  String truncateToWidth (String s, float maxW) {
    if (textWidth(s) <= maxW) return s;
    String ellipsis = "…";
    for (int n = s.length() - 1; n > 0; n--) {
      String candidate = s.substring(0, n) + ellipsis;
      if (textWidth(candidate) <= maxW) return candidate;
    }
    return ellipsis;
  }

  // Shared width calculation for drawScheduleTextButton() and its
  // centered overload just below - auto-sizes to the label instead of a
  // single fixed 160*view_S width, which was too narrow for longer
  // labels (e.g. "Check Resource Overallocation" on the Resources tab),
  // overflowing past the button's own right edge, while still being
  // wider than it needed to be for short labels (e.g. the "x" link/
  // assignment-row remove buttons). 160 stays as the floor so every
  // short-label button keeps its old size. Pulled out on its own since
  // the centered overload needs this same width BEFORE it can compute
  // where the button's own left edge (x0) goes, not just to draw it.
  float scheduleTextButtonWidth (String label) {
    textSize(12 * this.view_S); // must match the actual draw call's own textSize() below - measured here only to size the button, not to draw anything
    return max(160 * this.view_S, textWidth(label) + 24 * this.view_S);
  }

  // Centered convenience overload - most of this tab's own buttons are
  // the sole content of their row (no sibling element sharing it, unlike
  // the "x" remove buttons or the Direction/Type/Create Link trio, which
  // stay on the 3-arg form below with their own explicit x), so centering
  // them within the panel reads better than left-anchoring every one of
  // them at panelX0, now that each button's own width varies with its
  // label instead of a fixed 160*view_S.
  boolean drawScheduleTextButton (float y, String label) {
    float w = this.scheduleTextButtonWidth(label);
    float centeredX = this.cX + (this.dX - w) / 2.0;
    return this.drawScheduleTextButton(centeredX, y, label);
  }

  // Same centering as the overload just above, but with an explicit
  // width instead of auto-sizing to the label - drawScheduleCalendarsTab()
  // (its own calendarsTabButtonWidth() comment) uses this on every button
  // it draws so that whole tab's buttons share one common width/left-right
  // edge instead of each one auto-sizing (and re-centering) on its own.
  boolean drawScheduleTextButton (float y, String label, float forcedWidth) {
    float centeredX = this.cX + (this.dX - forcedWidth) / 2.0;
    return this.drawScheduleTextButton(centeredX, y, label, forcedWidth);
  }

  // Small, plain clickable text button, shared by drawScheduleLinkSelectionTab()'s
  // own two actions - this tab has no real "primary action" button
  // elsewhere in uiRollout.pde to reuse (every existing button-like
  // control is either a checkbox - drawSceneExplorerShowOnlyVisibleToggle()'s
  // own shape - or a full Spinner), so this is its own minimal widget:
  // a bordered label, clicked the same isInside()-against-X_clicked/
  // Y_clicked way every other click target in this file already is.
  boolean drawScheduleTextButton (float x, float y, String label) {
    return this.drawScheduleTextButton(x, y, label, this.scheduleTextButtonWidth(label));
  }

  // Explicit-width counterpart of the 3-arg overload just above - see
  // the (y, label, forcedWidth) overload's own comment for why this
  // exists (drawScheduleCalendarsTab()'s uniform button width).
  boolean drawScheduleTextButton (float x, float y, String label, float forcedWidth) {
    float h = 20 * this.view_S;
    float w = forcedWidth;
    Y_control += h;

    float x0 = x;
    float y0 = Y_control - h;

    strokeWeight(1);
    stroke(0);
    fill(220);
    rect(x0, y0, w, h);

    fill(0);
    textAlign(CENTER, CENTER);
    textSize(12 * this.view_S);
    text(label, x0 + w / 2.0, y0 + h / 2.0);

    boolean clicked = false;
    if (isInside(X_clicked, Y_clicked, x0, y0, x0 + w, y0 + h)) {
      clicked = true;
      X_clicked = -1;
      Y_clicked = -1;
    }

    // Leaves a small gap below every button this draws - whatever comes
    // next (another stacked button, e.g. "New Root WBS"/"New Child WBS"/
    // "New Activity", which used to sit flush against each other with
    // their own borders touching; or a label/Spinner right after a
    // single standalone button) otherwise starts right at this button's
    // own bottom edge, since Y_control only advances by this button's
    // own height (h) above and nothing else.
    Y_control += 4 * this.view_S;

    return clicked;
  }

  // A plain click on a Scene Explorer row (drawSceneExplorerSelectTab(),
  // above) replaces the whole current selection with that row's own
  // entity set - this is deliberately v1-scoped to "replace"; there's no
  // Shift/Ctrl-to-add-or-toggle here yet, since nothing elsewhere in this
  // app currently tracks which modifier key is held at the moment a UI
  // widget (as opposed to the 3D viewport itself) is clicked. Builds the
  // replacement per category via setExtraParamsSelectionArrayFor()
  // (extraParamsSelection.pde) - a row's own targets can span more than
  // one category at once (a Group header's targets, say), so every
  // category gets its own fresh array here, empty for any category this
  // row doesn't touch at all (clearing whatever was selected there
  // before).
  void selectSceneExplorerTargets (ArrayList<ExtraParamsSelectionTarget> targets) {

    HashMap<String,ArrayList<Integer>> byCategory = new HashMap<String,ArrayList<Integer>>();
    for (String category : EXTRAPARAMS_CATEGORIES) byCategory.put(category, new ArrayList<Integer>());
    for (ExtraParamsSelectionTarget t : targets) byCategory.get(t.category).add(t.index);

    for (String category : EXTRAPARAMS_CATEGORIES) {
      ArrayList<Integer> list = byCategory.get(category);
      int[] ids = new int[list.size()];
      for (int i = 0; i < ids.length; i++) ids[i] = list.get(i);
      setExtraParamsSelectionArrayFor(category, ids);
    }

    if (targets.size() > 0) {
      // currentObjectCategory is whichever category the 3D viewport's
      // own tools/handles currently act on - a plain 3D click already
      // keeps it in step with whatever got (re)selected via
      // switch_category() (globalFunctions.pde), so a row click follows
      // the same rule: match the LAST entity in this row's own target
      // list (a Group header's targets can span more than one
      // category). switch_category() also covers every other bit of
      // post-selection bookkeeping a direct Select3D array assignment
      // would otherwise need calling by hand here (UI_toolBar.revise(),
      // then selection_changed() -> Select3D.revise_BoundingBox() +
      // view_changed() -> WIN3D.revise() and, since view_changed() now
      // checks for it too, this tab's own row highlighting).
      ExtraParamsSelectionTarget last = targets.get(targets.size() - 1);
      switch_category(extraParamsObjectTypeForCategory(last.category));
    } else {
      selection_changed();
    }
  }

  void revise () {
    this.update = true;
  }
  void updated () {
    this.update = false;
  }

  boolean isEditingSpinner () {
    return this.editActive;
  }

  // --- Continuous key-hold repeat (see viewport3D.pde) -----------------------
  // Processing does not forward OS key-repeat events while a key stays
  // held, so Left/Right/Backspace/Delete are re-run from draw(), via
  // processHeldKey(), for as long as they remain held. Delay-then-repeat,
  // like an OS key-repeat setting, at frameRate(24): ~0.25s before the
  // first repeat, then one step every frame (~24/s).
  static final int NAV_KEY_INITIAL_DELAY_FRAMES = 6;
  static final int NAV_KEY_REPEAT_FRAMES = 1;
  boolean navKeyHeld = false;
  boolean navKeyCoded = false;
  char navKeyChar = 0;
  int navKeyCode = 0;
  int navKeyFrameCounter = 0;
  boolean navKeyRepeating = false;

  void keyPressed (KeyEvent e) {

    if (!this.editActive) return;
    if (e.isAltDown() || e.isControlDown()) return;

    boolean isCoded = (key == CODED);
    char keyChar = key;
    int code = keyCode;

    boolean isRepeatableArrow = isCoded && ((code == LEFT) || (code == RIGHT) || (code == UP) || (code == DOWN));
    boolean isRepeatableEdit = !isCoded && ((keyChar == BACKSPACE) || (keyChar == DELETE));

    if (isRepeatableArrow || isRepeatableEdit) {
      this.navKeyHeld = true;
      this.navKeyCoded = isCoded;
      this.navKeyChar = keyChar;
      this.navKeyCode = code;
      this.navKeyFrameCounter = 0;
      this.navKeyRepeating = false;

      this.dispatchEditKey(isCoded, code, keyChar);
      return;
    }

    if (isCoded) return;

    switch (key) {

      case ENTER:
        this.editCommit = true;
        this.revise();
        break;

      case ESC:
        // Cancel editing: drop the typed text and leave the spinner's
        // actual value untouched (it was never applied during editing).
        this.editActive = false;
        this.editCaption = "";
        this.editText = "";
        this.editCursor = 0;
        this.editCommit = false;
        this.editPendingCaption = null;
        this.revise();
        break;

      case TAB:
        // Cancel the current edit (typed text is dropped, same as Esc) and
        // move to editing the next (Tab) or previous (Shift+Tab) spinner
        // displayed on this page, wrapping around at the ends. The actual
        // switch is deferred to that spinner's own _Spinner() call, since
        // only there is its live value known to seed the typed text.
        {
          int n = this.spinnerOrderThisPass.size();

          if (n > 1) {
            int idx = this.spinnerOrderThisPass.indexOf(this.editCaption);
            if (idx == -1) idx = 0;

            int nextIdx = e.isShiftDown() ? ((idx - 1 + n) % n) : ((idx + 1) % n);

            this.editPendingCaption = this.spinnerOrderThisPass.get(nextIdx);
            this.revise();
          }
        }
        break;

      case '-':
        if (this.editIsText) {
          // A text row has no numeric sign to restrict - '-' is just an
          // ordinary character here, same as any letter below.
          this.editText = this.editText.substring(0, this.editCursor) + key + this.editText.substring(this.editCursor);
          this.editCursor++;
          this.revise();
        } else if ((this.editCursor == 0) && ((this.editText.length() == 0) || (this.editText.charAt(0) != '-'))) {
          // A minus sign is only meaningful as the very first character.
          this.editText = "-" + this.editText;
          this.editCursor++;
          this.revise();
        }
        break;

      default:
        if (this.editIsText) {
          // Any printable character is valid JSON-value text (letters,
          // spaces, punctuation, quotes, braces, ...) - unlike the
          // numeric spinners below, a text row's own commit
          // (_SpinnerText()'s editCommit handling) takes editText
          // verbatim rather than Float.parseFloat()'ing it, so nothing
          // here needs restricting beyond excluding control characters.
          if (!Character.isISOControl(key)) {
            this.editText = this.editText.substring(0, this.editCursor) + key + this.editText.substring(this.editCursor);
            this.editCursor++;
            this.revise();
          }
        } else if ((key >= '0') && (key <= '9')) {
          this.editText = this.editText.substring(0, this.editCursor) + key + this.editText.substring(this.editCursor);
          this.editCursor++;
          this.revise();
        } else if ((key == '.') && (this.editText.indexOf('.') == -1)) {
          this.editText = this.editText.substring(0, this.editCursor) + key + this.editText.substring(this.editCursor);
          this.editCursor++;
          this.revise();
        }
        break;
    }

  }

  // Applies one Left/Right/Up/Down cursor move or Backspace/Delete edit.
  // Shared by keyPressed() (first press) and processHeldKey() (repeat).
  void dispatchEditKey (boolean isCoded, int code, char keyChar) {
    if (isCoded) {
      switch (code) {

        case LEFT:
          if (this.editCursor > 0) {
            this.editCursor--;
            this.revise();
          }
          break;

        case RIGHT:
          if (this.editCursor < this.editText.length()) {
            this.editCursor++;
            this.revise();
          }
          break;

        case UP:
        case DOWN:
          // Only a text row's value can wrap across multiple lines in
          // the first place, so only there does Up/Down mean anything.
          // The wrap is re-derived here from this.editText itself, not
          // read from anything _SpinnerText() cached on an earlier
          // frame: this runs from a raw key event, which can land
          // between frames (most obviously, the very frame a click
          // first puts a row into edit mode - _SpinnerText() handles
          // that click after it would otherwise have cached the wrap,
          // so nothing valid exists yet for the row now being edited).
          // Recomputing here instead means Up/Down can never move the
          // cursor using another row's, or no row's, offsets.
          if (this.editIsText) {
            textSize(1.0 * spinnerTextLineHeight());
            ArrayList<String> lines = new ArrayList<String>();
            ArrayList<Integer> lineStarts = new ArrayList<Integer>();
            wrapTextLines(this.editText, spinnerTextWrapWidth(), lines, lineStarts);

            int li = spinnerTextLineIndexForCursor(lineStarts, lines, this.editCursor);
            int col = this.editCursor - lineStarts.get(li);
            int targetLi = (code == UP) ? (li - 1) : (li + 1);

            if ((targetLi >= 0) && (targetLi < lines.size())) {
              int targetStart = lineStarts.get(targetLi);
              int targetLen = lines.get(targetLi).length();
              this.editCursor = targetStart + min(col, targetLen);
              this.revise();
            }
          }
          break;
      }
    } else {
      switch (keyChar) {

        case BACKSPACE:
          if (this.editCursor > 0) {
            this.editText = this.editText.substring(0, this.editCursor - 1) + this.editText.substring(this.editCursor);
            this.editCursor--;
            this.revise();
          }
          break;

        case DELETE:
          if (this.editCursor < this.editText.length()) {
            this.editText = this.editText.substring(0, this.editCursor) + this.editText.substring(this.editCursor + 1);
            this.revise();
          }
          break;
      }
    }
  }

  // Called once per frame from the sketch's draw(); re-fires the held
  // key's action for as long as it remains held and the spinner is still
  // being edited.
  void processHeldKey () {
    if (this.navKeyHeld && this.editActive) {
      this.navKeyFrameCounter++;
      int threshold = this.navKeyRepeating ? NAV_KEY_REPEAT_FRAMES : NAV_KEY_INITIAL_DELAY_FRAMES;
      if (this.navKeyFrameCounter >= threshold) {
        this.navKeyFrameCounter = 0;
        this.navKeyRepeating = true;
        this.dispatchEditKey(this.navKeyCoded, this.navKeyCode, this.navKeyChar);
      }
    }
  }

  // Matches the global keyReleased() convention (no KeyEvent overload
  // needed): uses the sketch's global key/keyCode.
  void keyReleased () {
    if (!this.navKeyHeld) return;

    boolean releasedCoded = (key == CODED);
    if (releasedCoded != this.navKeyCoded) return;

    if (releasedCoded) {
      if (keyCode == this.navKeyCode) this.navKeyHeld = false;
    } else {
      if (key == this.navKeyChar) this.navKeyHeld = false;
    }
  }
}

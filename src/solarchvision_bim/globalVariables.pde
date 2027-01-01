String RunStamp = nf(year(), 4) + nf(month(), 2) + nf(day(), 2) + "_" + nf(hour(), 2);
String ProjectName = "Revision_" + RunStamp;
String HoldStamp = "";

// The Schedule's own status/data date - a project-wide day-count
// (activities.pde's own daysFromYMD() representation, same "0 == not
// set" convention as every per-Activity date field), read by
// scheduleReschedule() (scheduleMenuActions.pde) as "as of" when
// deriving completion. Persisted in saveProject.pde/parseXmlVariables.pde's
// own "schedule" XML group, alongside WbsNodes/Activities/Links, but
// kept as a plain global rather than a field on any one of those three
// classes - it's a property of the whole schedule, not of any single
// WBS node/Activity/Link. Deliberately NOT wrapped in beginScheduleChange()/
// endScheduleChange() when changed (uiRollout.pde's own As-Of Date
// field) - that pair drives the separate Schedule undo/redo history
// (undoRedoSchedule.pde), which only ever snapshots WbsNodes/Activities/
// Links; wrapping a change to this alone would push a spurious history
// entry whose own snapshot is identical to the one before it, wasting
// one of that history's 50 slots for an "undo" that visibly does
// nothing.
float scheduleAsOfDate = 0;

// "Draft Schedule From Selected Faces" (scheduleMenuActions.pde) own
// work-rate constant - how many m² of face area a single crew can
// complete in one day. Project-wide, like scheduleAsOfDate just above,
// not a per-Activity field - every Activity that command schedules uses
// this same rate. Persisted (saveProject.pde/parseXmlVariables.pde) the
// same way. 10 is an arbitrary, easily-overridden starting point, not a
// derived or "correct" default - there's no real-world constant this
// command could derive it from.
float scheduleProductionRateM2PerDay = 10;

// "Draft Schedule From Selected Polylines" (scheduleMenuActions.pde) own
// work-rate constant - how many meters of polyline length a single crew
// can complete in one day. Kept as a SEPARATE constant from
// scheduleProductionRateM2PerDay just above rather than reused - an
// area-rate (m²/day) and a length-rate (m/day) are different units
// entirely, so sharing one number between a roof and a road network
// would silently produce nonsense durations whichever one the user
// forgot to change for the task at hand. Stays in plain meters -
// this app has no km/m (or other) unit-toggle system anywhere (every
// importer normalizes to meters at import time); the Spinner for this
// field (uiRollout.pde) instead uses a wider range than the m²/day one,
// since roads/tracks can run to tens of kilometers. 50 is likewise an
// arbitrary, easily-overridden starting point, not a derived default.
float scheduleProductionRateMPerDay = 50;

// attemptClashDetection.pde's own project-wide default clash clearance,
// in plain meters (this app's one and only unit - scheduleProductionRateMPerDay's
// own comment just above on why). Project-wide, like scheduleAsOfDate/
// scheduleProductionRateM2PerDay/scheduleProductionRateMPerDay above,
// not a per-Polyline field of its own - the fallback any linked
// Polyline uses when it carries no "clashClearance" override of its own
// in its extraParams (attemptClashDetection.pde's own
// CLASH_CLEARANCE_KEY, same opaque-JSON-key mechanism scheduleLinking.pde's
// own ACTIVITY_LINK_KEY already uses - no new UI needed for an override,
// same reasoning that file's own header comment gives). Persisted
// (saveProject.pde/parseXmlVariables.pde) the same way as the three
// globals just above. 1 (meter) is an arbitrary, easily-overridden
// starting point, not a derived or "correct" default - there's no
// single real-world clearance distance that fits every road/track.
//
// This is the HORIZONTAL (XY-plane) clearance - kept under its
// original, pre-existing name, from before clash detection split a
// single isotropic clearance into independent horizontal/vertical
// ones (attemptClashDetection.pde's own header comment on why: a
// bridge needs a modest vertical clearance regardless of how close it
// sits horizontally, while two roads at the same grade need generous
// horizontal clearance regardless of vertical alignment - a single
// scalar can't represent both).
float clashClearanceDefault = 1;

// The VERTICAL (Z-axis) counterpart to clashClearanceDefault just
// above - same fallback-default shape, same persistence, own separate
// per-Polyline override key (attemptClashDetection.pde's own
// CLASH_VERTICAL_CLEARANCE_KEY). Same arbitrary-but-reasonable 1-meter
// starting point - a vertical clearance requirement (e.g. a bridge
// soffit to the track below it) is every bit as real-world-specific as
// the horizontal one, so this is just as easily overridden, not a
// derived "correct" value either.
float clashVerticalClearanceDefault = 1;

// Whether attemptClashDetection() (attemptClashDetection.pde) tests a
// CURVE_SPLINE or Arc Polyline (allPolylines.getCurveType()/getIsArc())
// on its true tessellated curve (Polylines.tessellatedVertices(), with
// a bulgeWeightOverride of 0 - the plain centerline/true-arc shape,
// not the separate CURVE_STRAIGHT-with-weight bulge documented on
// Polylines' own header comment) instead of its raw, straight control
// polygon (this.nodes directly). Scoped to CURVE_SPLINE/Arc only -
// deliberately NOT extended to a plain CURVE_STRAIGHT Polyline's own
// weight-bulge, a separate (if related) mechanism this toggle leaves
// alone either way. Default false - the straight-control-polygon
// approximation this feature originally shipped with (cheaper, and the
// known, accepted tradeoff attemptClashDetection.pde's own header
// comment already documents); turning this on trades that cost for
// accuracy right near a curved Polyline's own vertices. Project-wide, like
// clashClearanceDefault just above - persisted
// (saveProject.pde/parseXmlVariables.pde) the same way.
boolean clashUseTessellatedCurves = false;

// Whether "Draft Schedule From Selected Faces"/"Draft Schedule From
// Selected Polylines" schedule their own Activities one after another
// (true, a single crew working through them in sequence - the default)
// or all starting on the same day, scheduled independently (false, as
// if every face/polyline had its own crew). Deliberately SHARED between
// both commands rather than split in two - "one crew back-to-back, or
// everything starting together" is a scheduling-mode preference that
// applies the same way regardless of what geometry is being scheduled.
// See either function's own header comment for exactly what each mode
// does.
boolean scheduleDraftScheduleSequential = true;

String Subfolder_exportMaps = "maps/";

STATION STATION = new STATION(
  //"", "EPFL", "", "", 46.51835, 6.56825, 0, 0, "", "", "", "", ""
  //"", "Ramsar", "", "IR", 36.9268, 50.6431, 52.5, 0, "", "", "", "", ""
  //"", "National University of Iran", "", "IR", 35.7968, 51.3945, 52.5, 1530, "", "", "", "", ""
  //"", "Montreal", "QC", "CA", 45.47, -73.75, -75, 36, "", "CAN_PQ_Montreal.Intl.AP.716270_CWEC", "CAN_QC_MONTREAL-INTL-A_7025251_CWEEDS2011_1998-2017", "MONTREAL_DORVAL_QC_CA", ""
  "", "Toronto", "ON", "CA", 43.67, -79.63, -75, 173, "", "CAN_ON_Toronto.716240_CWEC", "CAN_ON_TORONTO-INTL-A_6158731_CWEEDS2011_1998-2017", "TORONTO_PEARSON_INTL_ON_CA", "CYYZ-MAN"
  //"", "Vancouver", "BC", "CA", 49.18, -123.17, -120, 2, "", "CAN_BC_Vancouver.718920_CWEC", "CAN_BC_VANCOUVER-INTL-A_1108395_CWEEDS2011_1998-2017", "VANCOUVER_INTL_BC_CA", ""
);

OBJECTTYPE ObjectCategory = new OBJECTTYPE();

WINDOWTYPE TypeWindow = new WINDOWTYPE();

CREATE CREATE = new CREATE();

int CreateObject = CREATE.Nothing;

int currentObjectCategory = ObjectCategory.GROUP;

int current_Material = 7;
int current_Tessellation = 0;
int current_Layer = 0;
int current_Visibility = 1;
int current_Weight = 0;
int current_Closed = 0;
int current_CurveType = 0; // Polylines.CURVE_STRAIGHT; see polylines.pde
int current_IsArc = 0;
float[] current_ArcParams = {0, 0, 0, 0, 0, 0, 0}; // cx, cy, cz, r, rot, totalAngle, segments - only meaningful when current_IsArc==1; see polylines.pde

// Opaque, caller-defined JSON metadata for the NEXT new Face/Polyline
// Faces.create()/Polylines.create() builds - same ambient-global
// pattern as current_Material/current_Tessellation/etc. above, which
// those two create() methods already read instead of taking parameters
// directly (see their own call sites across create3D.pde's add_*_Core
// primitive builders and every importXxx.pde file, which already set
// current_Material = m; etc. right before calling create()).
//
// Unlike current_Material and its siblings, this one is NOT meant to
// persist as "the active setting" across unrelated calls - there's no
// UI concept of "the currently selected extraParams" the way there is
// for material/layer/weight/etc. Every call site that sets this to
// something real must reset it back to "" (this field's own "nothing
// here" default, same as extraParams everywhere else in this project)
// immediately after its own create() call(s), so it never silently
// leaks into the next, unrelated piece of geometry someone creates.
String current_ExtraParams = "";

// Same ambient-global pattern as current_ExtraParams directly above, for
// the NEXT new Face's own phaseRatio (Faces.create()/createBatch() -
// faces.pde's own comment on why those two read an ambient value here,
// the same way current_Material already does). 1 (complete) is
// this field's own default/"nothing here" value - the exact same default
// a brand-new Face with no particular source already gets - so every
// existing call site that never touches this field keeps creating faces
// at phaseRatio 1, unchanged. Set only by an importer that found a
// "phaseRatio" property/attribute to restore (the GIS shared import core -
// importGeojson.pde's own geojsonEmitPolygonFromRings(), covering
// GeoJSON/TopoJSON/KML/CityGML/Shapefile import alike - and importDxf.pde's
// own dxfHandleEntity()), immediately before the create() call(s) that
// should inherit it, and reset back to 1 right after - same "must never
// leak into the next, unrelated piece of geometry" discipline current_
// ExtraParams's own comment already requires.
float current_PhaseRatio = 1;

final String[] STR_SHD = {"F", "T"};

class DATATYPE {

  final static String CLASS_STAMP = "dataType";

  final static int SATELLITE_GOES = 0;
  final static int FORECAST_HRDPS = 1;
  final static int FORECAST_RDPS  = 2;
  final static int FORECAST_GDPS  = 3;

}

DATATYPE DataType = new DATATYPE();

int WMS_type = DataType.FORECAST_HRDPS; // <<<<<<<<<<<<<

int TROPO_deltaTime = 1;
int TROPO_timeSteps = 24;

float interpolationWeight = 0.5;// 0 = linear distance interpolation, 1 = square distance interpolation, 5 = nearest

final int Impact_ACTIVE = 0; // internal
final int Impact_PASSIVE = 1; // internal
final int numberOfImpactVariations = 2; // internal

final int impactGraphIndex_CYCLES_ACTIVE = 0;
final int impactGraphIndex_CYCLES_PASSIVE = 1;
final int impactGraphIndex_SUNPATH_ACTIVE = 2;
final int impactGraphIndex_SUNPATH_PASSIVE = 3;
final int impactGraphIndex_GLOBAL_ACTIVE = 4;
final int impactGraphIndex_GLOBAL_PASSIVE = 5;
final int impactGraphIndex_WIND_ACTIVE = 6;
final int impactGraphIndex_WIND_PASSIVE = 7;
final int impactGraphIndex_URBAN_ACTIVE = 8;
final int impactGraphIndex_URBAN_PASSIVE = 9;

float CubePower = 16; //8;
float StarPower = 0.25;

final float FLOAT_e = 2.7182818284;

final double DOUBLE_r_Earth = 6367470.0; //6373000.0;
final float FLOAT_r_Earth = (float) DOUBLE_r_Earth;

float CrustDepth = 1000; // 1000m .The actual crust ranges from 5–70 km

float EyeLevel = 1.5; // 1.5 abouve ground - applied for setting cameras - intrenal!

float globalAlbedo = 0; // 0-100

float celestialMagnification = 16.0; // <<<<<<<<<<

// Whether preBakeViewport() (preBakeViewport3D.pde) draws and presents a
// progress bar above the "SOLARCHVISION current viewport" button (uiRollout.pde)
// while it bakes, instead of leaving the screen frozen for the whole
// bake the way it otherwise would - see awaitAllWithProgress()'s own
// comment for why a bake this synchronous needs a manual mid-call
// present trick to show anything at all. Off: zero change from the
// existing, already-proven awaitAll() wait path.
boolean showPrebakeProgress = true;

// Same idea as showPrebakeProgress just above, but for calculate_
// VertexSolar_array() (calculateVertexSolarArray.pde) - the per-face
// computation behind the "Skin Potential" graph (uiRollout.pde's own
// render button), named for that since that's the single-threaded,
// synchronous call most likely to actually show it long enough to
// matter, even though the same function also runs for the live
// viewport's own Vertex_Solar shading mode.
boolean showSkinPotentialProgress = true;

// Same idea again, for allSolarImpacts.calculate_Impact_CurrentPreBaked()
// (solarImpacts.pde) - a second, separate step in the same "Skin
// Potential" flow (called from STUDY.plotImpact_urban() whenever
// updateImpactGraph is set), with its own day/hour/RAD_TYPE-nested
// parallel work, not something showSkinPotentialProgress above already
// covers. One window spans that function's own 3 real steps (day
// accumulation, a summary-palette pass over every pixel, then a small
// per-variation finishing/save pass) - see where it's created, that
// function's own comment, for why each one matters.
boolean showCalcImpactProgress = true;

// Same idea again, for import_objects_OBJ() (importObj.pde) and
// import_objects_IFC() (importIfc.pde) - both already track
// their own Progress/console bar the same shape as the three above, over
// a plain single-threaded loop (import_objects_IFC() has two, one per
// pass - see that file's own comment).
boolean showImportProgress = true;

// Same idea again, for castShadows_CurrentSection() (castShadowsCurrent
// Section.pde) - "Prebake Selected Sections" (actions.pde). Plain
// single-threaded iteration on the calling thread itself, same shape as
// import_objects_OBJ()'s own (importObj.pde) above: one console bar/
// ProgressWindow spanning both of that function's own phases (the
// Direct loop's own 24 DATE_ANGLEs x 17 HOUR_ANGLEs x 2 SHD values, then
// the Diffuse loop's own 2 SHD values x DiffuseVectors.length sky
// patches), not a separate one per phase, since each phase's own
// renderShadowFrame() call is that function's one real, comparably-
// sized unit of work either way.
boolean showSectionBakeProgress = true;

// Same idea again, for Tropo3D.download_images() (tropo3D.pde) - "Load
// Troposphere" (actions.pde). Plain single-threaded loop over
// TROPO_timeSteps (24) network downloads on the calling thread itself,
// same shape as import_objects_OBJ()'s own (importObj.pde) above.
boolean showTropoDownloadProgress = true;

// Same idea again, for downloadClimateArchive() (downloadClimateArchive.
// pde) - "Download Climate Archive" (actions.pde). Plain single-threaded
// nested loop (year x month) of network downloads on the calling thread
// itself, same shape as import_objects_OBJ()'s own (importObj.pde) above.
boolean showClimateArchiveDownloadProgress = true;

// Same idea again, for download_NAEFS() (downloadEnsemble
// Forecast.pde) - "Download NAEFS Forecast" (actions.pde). Plain
// single-threaded loop over allLayers of network downloads on the calling
// thread itself, same shape as import_objects_OBJ()'s own (importObj.pde)
// above.
boolean showNaefsForecastDownloadProgress = true;

// Same idea again, for download_ensembleObservation() (downloadEnsemble
// Observation.pde) - "Download Ensemble Observation" (actions.pde). Plain
// single-threaded nested loop (hour x nearby weather station) of network
// downloads on the calling thread itself, same shape as import_objects_
// OBJ()'s own (importObj.pde) above.
boolean showEnsembleObservationDownloadProgress = true;

// Same idea again, for Terrain.download_mesh() (land3D.pde) - "Download
// Terrain Mesh" (actions.pde). Plain single-threaded loop over rowCount
// (20) network downloads on the calling thread itself, same shape as
// import_objects_OBJ()'s own (importObj.pde) above.
boolean showTerrainMeshDownloadProgress = true;

// Same idea again, for Terrain.download_textures() (land3D.pde) -
// "Download Terrain Texture" (actions.pde). Plain single-threaded loop
// over a fixed set of zoom-ring widths (9 tiles) of network downloads on
// the calling thread itself, same shape as import_objects_OBJ()'s own
// (importObj.pde) above.
boolean showTerrainTextureDownloadProgress = true;

boolean FRAME_record_AUTO = false;
boolean FRAME_record_IMG = false;
boolean FRAME_click_IMG = false;
boolean FRAME_drag_IMG = false;

//-------------------------------

int climateBasedSolarForecast = 0; //                                   Used for solar radiation only
int climateBasedWeatherForecast = 0; // 0:linear 1:average 2:sky-based. Used for some parameters namely: air temperature, humidity

static final int USER_GUI = 0;
static final int USER_AUTO = 1;

int control = USER_GUI;

String[] skyScenarioSetting_Title = {
  "", "All", "Cloudy\nPattern", "Partly\nCloudy\nPattern", "Sunny\nPattern"
};
String[] skyScenarioSetting_FileTXT = {
  "", "", "Overcast sky", "Scattered sky", "Clear sky"
};

final int filter_HOURLY = 0;
final int filter_DAILY = 1;

int impactDisplayDay = 0; // 0:total 1:day-1 2:day-2 etc.

final int numberOfLanguages = 2;
final int Language_EN = 0;
final int Language_FR = 1;
int activeLanguage = Language_EN;

PrintWriter[] FILE_outputRaw;
PrintWriter[] FILE_outputNorms;
PrintWriter[] FILE_outputProbs;



OperatingSystem OPESYS = new OperatingSystem();
int terminalWidth = OPESYS.getTerminalWidth();

TIME TIME = new TIME();

Functions funcs = new Functions();

UITASK UITASK = new UITASK();


int ensembleForecastMaxDays = 16; // Constant
int ensembleObservationMaxDays = 3; // Variable

int climateTypicalYearStart = 1;
int climateTypicalYearEnd = 1;

int climateEngineeringStart = 1970;
int climateEngineeringEnd = 2017;

int climateArchiveStart = 2000;
int climateArchiveEnd = year();

int ensembleForecastStart = 1;
int ensembleForecastEnd = 43; // NAEFS:1-43,

int nearestWeatherStationCount = 1; //3;

int ensembleObservationStart = 1;
int ensembleObservationEnd = nearestWeatherStationCount;

int[] ensembleObservationNearestStationIndex = new int [nearestWeatherStationCount];
float[] ensembleObservationNearestStationDist = new float [nearestWeatherStationCount];

int climateArchiveNearestStationIndex = -1;
float climateArchiveNearestStationDist = FLOAT_undefined;

int sampleYearStart = 1980;
int sampleYearEnd = year();

int sampleMemberStart = 1;
int sampleMemberEnd = 43;

int sampleStationStart = 1;
int sampleStationEnd = nearestWeatherStationCount;

float[][][][] climateTypicalYearValues;
boolean[][][][] climateTypicalYearFlags;

float[][][][] climateEngineeringValues;
boolean[][][][] climateEngineeringFlags;

float[][][][] climateArchiveValues;
boolean[][][][] climateArchiveFlags;

float[][][][] ensembleForecastValues;
boolean[][][][] ensembleForecastFlags;

float[][][][] ensembleObservationValues;
boolean[][][][] ensembleObservationFlags;

boolean climateTypicalYearShouldLoad = true;
boolean climateEngineeringShouldLoad = false;
boolean climateArchiveShouldLoad = false;
boolean naefsForecastShouldLoad = false;
boolean ensembleObservationShouldLoad = false;

// grib2_solarchvision ("Collection of Forecasts") - one combined flag
// covering every domain in the loaded file (HRDPS/HRRR/RDPS/REPS/GDPS/GEPS/
// GFS/...), same shape as naefsForecastShouldLoad above, but it also needs
// to remember *which* exported XML file to reload, since - unlike NAEFS's
// fixed per-station filenames - "Use Collection of Forecasts" is handed an
// explicit filename argument rather than deriving the path from the date.
boolean gribForecastShouldLoad = false;
String gribForecastFilename = "";

final int DEV_WindPower = 0;
final int DEV_RadiationOnTracker = 1;
final int DEV_RadiationOnSurface = 2;
final int DEV_RadiationOnSouth = 3;
final int DEV_RadiationOnEast = 4;
final int DEV_RadiationOnNorth = 5;
final int DEV_RadiationOnWest = 6;
final int DEV_RadiationOnSE = 7;
final int DEV_RadiationOnNE = 8;
final int DEV_RadiationOnNW = 9;
final int DEV_RadiationOnSW = 10;
int numberOfDevelopedLayers = 11;

int developLayerOption = DEV_WindPower;
int developLayerInterval = 0; //0:accumulative 1:daily(24h) 2:per12h 3:per6h <should be zero to work well with current menues>

boolean developDataUpdate = true;

float developLayerAngleInclination = 45; // 90 = horizontal surface, 0 = Vertical surface
float developLayerAngleOrientation = 0; // 0 = South, 90 = East

SHADE SHADE = new SHADE();


class MESSAGE {

  String CLASS_STAMP = "message";

  int cX = 0;
  int cY = height / 2;
  int dX = width;
  int dY = int(2 * MessageSize);
}

// pixel_A/B/C/D/H/W (and nothing above setup() ever computes a real
// value for them) must be declared before MESSAGE/STUDY/WORLD/WIN3D/
// UI_rollout right below - each of those reads one or more of these in
// its own field initializer (cX/cY/dX/dY), and Java runs field
// initializers in textual declaration order, so moving this block any
// later would silently go back to every one of those classes reading
// these back as 0 at construction time, regardless of what's declared
// here. pixel_H/pixel_W default to 2, not 0, specifically so WIN3D's
// own dX/dY (which feed exportRad.pde's own "-vh" argument via
// WIN3D.dX / float(WIN3D.dY)) aren't 0 / 0.0 - a literal NaN - on a
// bare, never-setup()'d instance (exportRadiance() run without a
// window ever having been shown). setup() still recomputes all six of
// these from the real window size and then reconstructs every one of
// these same classes a second time (solarchvision_bim.pde's own
// setup()), so a real run is entirely unaffected by whatever these
// default to here - this block only matters for whichever one of them
// gets read first, before setup() ever runs.
int pixel_A = 0;
int pixel_B = 0;
int pixel_C = 0;
int pixel_D = 0;
int pixel_H = 2;
int pixel_W = 2;

MESSAGE MESSAGE = new MESSAGE();

STUDY STUDY = new STUDY();

WORLD WORLD = new WORLD();

WIN3D WIN3D = new WIN3D();

Overlay3D Overlay3D = new Overlay3D();

UI_rollout UI_rollout = new UI_rollout();
react react = new react();
ValueModifier vm = new ValueModifier();

float[][]   VertexSolar_XYZ;
float[][][] VertexSolar_amounts;

boolean VertexSolar_rebuild_array = true;
boolean GlobalSolar_rebuild_array = true;

// When true, calculate_VertexSolar_array() (calculateVertexSolarArray.pde)
// forces every face's own sample-point tessellation to 0 for that one
// run, regardless of the face's own allFaces.getTessellation(f) or the
// global allFaces.displayTessellation - making every sample point land
// exactly on that face's own real corner vertices instead of a
// subdivided grid. Set true immediately before, and false immediately
// after, a direct calculate_VertexSolar_array() call that needs its
// results keyed to real mesh vertices (passiveSolarTouchVertices_Selection(),
// modify3D.pde); nothing else reads or sets this, and it is never left
// true across frames, so it has no effect on the normal Vertex_Solar
// shading pass (shade.pde), which still samples at the usual
// display-tessellated resolution.
boolean VertexSolar_forceNoTessellation = false;

float[][][][] GlobalSolar;



float HeightAboveGround = 0; //2.5; // <<<<<<<<<

double locationLatitude = 0.0;
double locationLongitude = 0.0;
float LocationELE = 0.0;

int save_frame_number = 0;

int currentColorStyle = 0;
int colorStyleCount = 20; //6;

final int dataID_ensembleObservation = 0;
final int dataID_ensembleForecast = 1;
final int dataID_climateEngineering = 2;
final int dataID_climateArchive = 3;
final int dataID_climateTypicalYear = 4;
final int MAXIMUM_dataID = dataID_climateTypicalYear;

int currentDataSource = dataID_climateTypicalYear;

final String[] databaseString = {
  "Ensemble Observation", "NAEFS Forecast", "Climate Engineering", "Climate Archive", "Climate Typical Year"
};

int drawnFrame = 0;

int X_clicked = -1;
int Y_clicked = -1;

int X_click1 = -1;
int Y_click1 = -1;
int X_click2 = -1;
int Y_click2 = -1;

// Set by normalizeClickRegion() (mouseReleased.pde) from the drag's real,
// still-unsorted X_click1/X_click2 the instant before it sorts them into
// the min/max order isInside() (globalFunctions.pde) requires - the only
// moment that original left-to-right/right-to-left ordering still
// survives anywhere. performRectSelect()'s own comment covers why this
// is what it reads to pick window vs crossing.
boolean rectSelectDraggedRightToLeft = false;

int cameraIndex = 0; // 1;

Materials allMaterials = new Materials();

Faces allFaces = new Faces();

Polylines allPolylines = new Polylines();

Groups allGroups = new Groups();

WbsNodes allWbsNodes = new WbsNodes();

Activities allActivities = new Activities();

Links allLinks = new Links();

// "Calendars -> Critical Path -> Resource Overallocation" step 3's own
// cross-reference class (resources.pde's own header comment on why it
// lives inside the Schedule undo history, next to allLinks, unlike
// allResources just below).
ResourceAssignments allResourceAssignments = new ResourceAssignments();

Calendars allCalendars = new Calendars();

// "Calendars -> Critical Path -> Resource Overallocation" step 3's own
// master-data class - resources.pde's own header comment on why this
// sits outside the Schedule undo history, same reasoning allCalendars
// just above already follows.
Resources allResources = new Resources();

// Names which entry of allCalendars (calendars.pde) is the project's
// own default working calendar - -1 means "none chosen yet" (a
// project with no Calendars created at all, or none picked as
// default), in which case Calendars.isWorkingDay()/
// effectiveCalendarIndexForActivity() both fall back to a baked-in
// Monday-Friday default rather than treating every day as working.
// Deliberately NOT wrapped in beginScheduleChange()/endScheduleChange()
// when changed, same reasoning as this file's own scheduleAsOfDate -
// Calendars themselves sit outside the Schedule undo-history's own
// snapshot (undoRedoSchedule.pde's own buildScheduleSnapshot() only
// ever captures WbsNodes/Activities/Links), so wrapping a change here
// would push a spurious "undo does nothing visible" entry the same way
// wrapping scheduleAsOfDate's own changes would.
int allDefaultCalendarIndex = -1;

SolidImpacts allSolidImpacts = new SolidImpacts();

SolarImpacts allSolarImpacts = new SolarImpacts();

Edit3D Edit3D = new Edit3D();

Scale3D Scale3D = new Scale3D();

Rotate3D Rotate3D = new Rotate3D();

Move3D Move3D = new Move3D();

Drop3D Drop3D = new Drop3D();

Clone3D Clone3D = new Clone3D();

Delete3D Delete3D = new Delete3D();

Select3D Select3D = new Select3D();

PolygonHoles PolygonHoles = new PolygonHoles();

float[][] saved_BoundingBox = Select3D.BoundingBox;

int saved_pivotAlignmentX = Select3D.pivotAlignmentX;
int saved_pivotAlignmentY = Select3D.pivotAlignmentY;
int saved_pivotAlignmentZ = Select3D.pivotAlignmentZ;

int addNewSelectionToPreviousSelection = 0; // internal

// Remembers what addNewSelectionToPreviousSelection was set to right
// before Ctrl/Alt overrode it, so keyReleased() can restore that value
// instead of always resetting to 0. Guarded by the boolean below so key
// repeat events (which keep firing keyPressed while a key is held) don't
// keep overwriting the backup with the already-overridden value.
int addNewSelectionToPreviousSelection_beforeModifierKey = 0;
boolean addNewSelectionToPreviousSelection_isOverridden = false;

boolean addToLastGroup = false; // internal


PAINT PAINT = new PAINT();

int STAT_N_MidLow = 0;
int STAT_N_Middle = 1;
int STAT_N_MidHigh = 2;

int STAT_N_M25 = 3;
int STAT_N_M50 = 4;
int STAT_N_M75 = 5;

int STAT_N_Min = 6;
int STAT_N_Ave = 7;
int STAT_N_Max = 8;

String[] STAT_N_Title = {
  "Leaning Low",
  "Well-tempered",
  "Leaning High",

  "25th Percentile",
  "50th P.(Median)",
  "75th Percentile",

  "Minimum",
  "Average",
  "Maximum"
};

PrintWriter mtlOutput;
PrintWriter objOutput;

int obj_lastVertexNumber;
int obj_lastVtextureNumber;
int obj_lastFaceNumber;
int obj_lastGroupNumber;

int num_vertices_added = 0;


String importedObjectName = "";


float overallScale = 1.0;

int SKY2D_X_View = 50;
int SKY2D_Y_View = 50;
float SKY2D_ZOOM = 5;
PGraphics SKY2D_graphics;


Tropo3D Tropo3D = new Tropo3D();

Sky3D Sky3D = new Sky3D();

Sun3D Sun3D = new Sun3D();

Moon3D Moon3D = new Moon3D();

// Five separate Planet3D instances (one body each, independently
// configurable - fitInSkyDome/displayTexture/displayShadow all live
// per-instance), real physical radii in meters (Mercury 2,439,700;
// Venus 6,051,800; Mars 3,389,500; Jupiter 69,911,000 equatorial;
// Saturn 58,232,000 equatorial) and a flat fallback color each, shown
// whenever displayTexture is off. AllPlanets3D itself (below) is just
// a thin shared-"Display"-spinner manager - see planet3D.pde's own
// header comment.
//
// Saturn alone also passes its ring system's own inner/outer radii,
// meters - roughly the C ring's own inner edge (74,500 km) out to the
// F ring's own outer edge (140,220 km); every other instance passes
// 0,0, which Planet3D's own constructor reads as hasRing=false.
Planet3D Mercury3D = new Planet3D("planet3D_mercury", "Mercury", 0, 2439700.0, 168, 162, 158, 0, 0);
Planet3D Venus3D   = new Planet3D("planet3D_venus",   "Venus",   1, 6051800.0, 235, 225, 180, 0, 0);
Planet3D Mars3D     = new Planet3D("planet3D_mars",     "Mars",     2, 3389500.0, 226, 123, 88, 0, 0);
Planet3D Jupiter3D = new Planet3D("planet3D_jupiter", "Jupiter", 3, 69911000.0, 223, 207, 178, 0, 0);
Planet3D Saturn3D   = new Planet3D("planet3D_saturn",   "Saturn",   4, 58232000.0, 206, 184, 120, 74500000.0, 140220000.0);

// The array is passed straight into the constructor rather than
// assigned afterward, so AllPlanets3D.all is never null - see
// planet3D.pde's own comment on that field.
AllPlanets3D AllPlanets3D = new AllPlanets3D(new Planet3D[]{ Mercury3D, Venus3D, Mars3D, Jupiter3D, Saturn3D });

Earth3D Earth3D = new Earth3D();

Terrain Terrain = new Terrain();

Model1Ds allModel1Ds = new Model1Ds();

Model2Ds allModel2Ds = new Model2Ds();

Solids allSolids = new Solids();

float[][] allVertices = new float[0][3];
// to increase performance we defined vertices array outside Points class
Points allPoints = new Points();

User3D User3D = new User3D();

Modify3D Modify3D = new Modify3D();

Create3D Create3D = new Create3D();

Cameras allCameras = new Cameras();

Sections allSections = new Sections();

WindRose allWindRoses = new WindRose();

WindFlow allWindFlows = new WindFlow();

float[][] skyVertices = new float [0][3];
int[][] skyFaces = new int [0][1];

int POINTER_TempObjectVertices = 0;
int POINTER_TempObjectFaces = 0;

float[][] TempObjectVertices = new float [0][3];
int[][] TempObjectFaces = new int [0][1];

int mouseWheelConsume = 0;
int dragging_started = 0;

// Which viewport's own drag handler (mouseDragged.pde's handleWin3DDrag()/
// handleWorldDrag()/handleStudyDrag()) actually claimed the CURRENT drag
// gesture - those three handlers are deliberately "not mutually
// exclusive" against each other by rectangle alone (each one's own
// wasInside/isNowInside check only asks "is the mouse in MY rectangle
// right now", not "did this gesture start in my rectangle"), so without
// this, dragging the mouse out of one viewport's rectangle and letting it
// sit inside a different one for two consecutive frames was enough to
// make that second viewport start panning too, mid-gesture, even though
// the drag was never pressed down inside it. Sibling viewports can sit
// immediately next to each other on screen (3D + map, or 3D + a study
// graph), so a drag crossing from one straight into another is an
// ordinary, expected mouse motion - not a corner case. Set once, by
// whichever handler first sees dragging_started go from 0 to 1 (the
// same "first frame of this gesture" moment each handler already
// detects), and read by the other two handlers to bail out immediately,
// the same "first claim wins" pattern handlePickListScrollDrag()/
// UI_rollout.handleScrollDrag() already use against each other and
// against these three. Reset back to DRAG_OWNER_NONE wherever
// dragging_started itself is reset to 0 (mouseReleased.pde), so the next
// gesture starts with a clean slate.
final int DRAG_OWNER_NONE = 0;
final int DRAG_OWNER_WIN3D = 1;
final int DRAG_OWNER_WORLD = 2;
final int DRAG_OWNER_STUDY = 3;
int draggingViewportOwner = DRAG_OWNER_NONE;

int UI_X_moved = -1;
int UI_Y_moved = -1;

float[][] DiffuseVectors;

float X_control;
float Y_control;

UI_menuBar UI_menuBar = new UI_menuBar();

UI_toolBar UI_toolBar = new UI_toolBar();

UI_consoleBar UI_consoleBar = new UI_consoleBar();

UI_caseBar UI_caseBar = new UI_caseBar();

UI_keyboardMap UI_keyboardMap = new UI_keyboardMap();

UI_mouseGuide UI_mouseGuide = new UI_mouseGuide();

int typeUserCommand = 0;

float userPointSize = 0.0;

float MessageSize = 15; // this would be recomputed in setup

int screenWidth = 0;
int screenHeight = 0;


PGraphics TREES_graphics;

PGraphics SHADOW_graphics;

float Shades_scaleX;
float Shades_scaleY;

float Shades_offsetX;
float Shades_offsetY;

// Shared lunar-cycle constants - used by Functions.MoonPosition()
// (functions.pde, where REFERENCE_NEW_MOON_EPOCH_DAY's own derivation
// is documented) for its phaseAngle calibration, and by
// Calendars.generateSpringTideExceptionDays() (calendars.pde,
// GenerateSpringTideExceptionDays command) to locate the same syzygies
// (new/full moon) directly from an EpochDay/absolute-day-count, without
// going through MoonPosition()'s own Altitude/Azimuth machinery. Kept
// here, as plain globals, rather than duplicated as local constants in
// each - one real-world reference value, one place to revisit it.
//
// SYNODIC_MONTH_DAYS carries one extra digit of the standard mean
// synodic month (29.530588853 days, vs. the previous 29.53) - free
// precision, same well-known constant, no formula change - which
// slows, but does not eliminate, how fast this model's single-anchor,
// constant-rate approximation drifts away from the real (non-uniform -
// individual synodic months vary roughly 29.18-29.93 days, due to
// orbital eccentricity) lunar cycle as time passes from whichever date
// REFERENCE_NEW_MOON_EPOCH_DAY is anchored to.
//
// REFERENCE_NEW_MOON_EPOCH_DAY itself is re-anchored from 2000-01-06
// 18:13:42 UTC to 2026-12-09 00:51:00 UTC (moongiant.com's lunar-phase
// calendar for December 2026; corroborated to the minute by
// almanac.com's own New Moon time for the same date) - the 2000 anchor
// had drifted to an ~11.7 degree (~1-day-equivalent) phase lag,
// consistent with ~26 years and 320+ cycles of exactly this kind of
// unavoidable fixed-rate drift having accumulated since that anchor.
// Re-anchoring here near the dates this
// app is actually being used against brings that drift back close to
// zero for the foreseeable future, at the cost of the model starting
// to drift again, the same way, as further years pass from this new
// anchor - a deliberate trade for near-term accuracy now, not a fix to
// the underlying constant-rate approximation itself (which would need
// actual lunar perturbation terms - out of scope here).
final float SYNODIC_MONTH_DAYS = 29.530588853;
final float REFERENCE_NEW_MOON_EPOCH_DAY = 20796.0 + (0.0 + 51.0 / 60.0 + 0.0 / 3600.0) / 24.0;

float[] SunR_Rotated;

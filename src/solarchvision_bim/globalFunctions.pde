final float FLOAT_huge = 1000000000;
final float FLOAT_tiny = 0.001; // don't use very tiny values that could result is shading problems

final String STRING_undefined = "N/A";
final float FLOAT_undefined = Float.MAX_VALUE; // it must be a positive big number that is not included in any data

boolean is_defined (float a) {
  if (a < FLOAT_undefined) {
    return true;
  }
  return false;
}

boolean is_undefined (float a) {
  return !is_defined(a);
}


boolean isInside (float x, float y, float x1, float y1, float x2, float y2) {
  if ((x1 < x) && (x < x2) && (y1 < y) && (y < y2)) {
    return true;
  }
  return false;
}

// The 3D (world-space AABB) counterpart to isInside() just above - for
// BoxSelect (select3D.pde's own boxTest_vertex()/selectBox()), not a
// screen-space marquee like RectSelect's own isInside() call. Same
// strict-inequality "on the boundary doesn't count" convention, but
// DELIBERATELY NOT the same "caller must already have corner1 < corner2"
// assumption isInside() leans on (RectSelect's own screen corners always
// arrive pre-sorted - mouseReleased.pde's own normalizeClickRegion()
// swaps them before ever building the command string). BoxSelect's own
// two corners are typed by hand into a command/script, with no
// equivalent normalizing step upstream, so getting the order "wrong" is
// the easy, expected case, not a rare one - sorting each axis
// independently right here, rather than requiring min-then-max input,
// is what makes "BoxSelect x1:10 x2:0 ..." behave identically to
// "BoxSelect x1:0 x2:10 ...".
boolean isInsideBox (float x, float y, float z, float x1, float y1, float z1, float x2, float y2, float z2) {
  float minX = min(x1, x2);
  float maxX = max(x1, x2);
  float minY = min(y1, y2);
  float maxY = max(y1, y2);
  float minZ = min(z1, z2);
  float maxZ = max(z1, z2);
  return (minX < x) && (x < maxX) && (minY < y) && (y < maxY) && (minZ < z) && (z < maxZ);
}


// Called from "New" (actions.pde), after holdProject() but before the
// person has even picked the new project's name/location (selectFile_New()
// only arms the async file dialog - this runs synchronously right after,
// not after that dialog resolves). Needs its own beginScene3DChange()/
// endScene3DChange() pair around the whole sequence, the same reasoning as
// Delete3D.selection()'s own comment: each of the nine makeEmpty() calls
// below is now its own complete begin/end pair (see those classes' own
// comments), and without this outer wrapping each would independently
// record its own history entry - nine spurious entries for what's one
// "start a new project" action, rather than one.
void deleteAll () {
  beginScene3DChange();

  allModel1Ds.makeEmpty(0);
  allModel2Ds.makeEmpty(0);

  allPolylines.makeEmpty(0);
  allFaces.makeEmpty(0);

  allPoints.makeEmpty(0);

  allSolids.makeEmpty(0);
  allSections.makeEmpty(0);
  allCameras.makeEmpty(0);

  allGroups.makeEmpty(0);

  endScene3DChange();

  // A genuinely fresh project has no schedule either - same "New means
  // start over" reasoning as every class above, just under its own
  // separate begin/end pair (beginScheduleChange()/endScheduleChange(),
  // not beginScene3DChange()/endScene3DChange()) since this is a
  // separate history - see undoRedoSchedule.pde's own header comment.
  beginScheduleChange();
  allWbsNodes.makeEmpty(0);
  allActivities.makeEmpty(0);
  allLinks.makeEmpty(0);
  endScheduleChange();

  // Resolves undoRedo.pde's own previously-open question for this path
  // too (load_project()'s own comment covers the Open/Fetch side of the
  // same question) - "New" means a genuinely fresh project, so the undo
  // history should start fresh from exactly this emptied-out state, not
  // keep referring to whatever was open before it.
  seedScene3DHistory();

  // Same reasoning, Viewport3D's own side - see
  // undoRedoViewport3D.pde's own comment on seedViewport3DHistory().
  seedViewport3DHistory();

  // Same reasoning, the Schedule's own side - see undoRedoSchedule.pde's
  // own comment on seedScheduleHistory().
  seedScheduleHistory();
}

void model_added () {

  Select3D.selectLast();

  selection_changed();
}

volatile boolean should_rebuildFaceGrid = true;

// Centralizes every "is some multi-threaded bake currently reading
// shared state that draw()/keyPressed()/keyReleased() etc. must not
// touch right now" check into one place, rather than each guard site
// listing every bake's own flag by hand. Any future bake that spawns its
// own worker threads over shared state should add its own flag here too,
// rather than inventing a new guard pattern.
//
// isImportingInProgress/isFileOperationInProgress (below) belong here
// for the same reason: selectInput()'s/selectOutput()'s own callback (so
// whichever import_objects_X(), load_project(), saveProject(), etc. it
// calls) runs on its own thread, separate from the main Processing
// animation thread that draw()/mouseClicked()/mouseDragged()/
// mouseMoved()/keyPressed()/UI_menuBar.runSelectedItem() all run on - so
// any of those actively writing into allPoints/allFaces/allGroups (or
// project state generally) is exactly the same "shared state a worker
// thread is touching right now" hazard this function exists to guard
// against.
boolean isInProgress () {
  return isShadingViewport || allSolarImpacts.isCalculatingImpact || isImportingInProgress || isFileOperationInProgress;
}

// True for as long as ANY importer (import_objects_OBJ()/_PLY()/_STL()/
// _DXF()/_IFC()/_GBXML()/_GLB()/_DAE()/_LAS(), one at a time - imports
// aren't reentrant) is actively running, on its own selectInput()-
// callback thread. Also set true for the native file chooser's own
// open/pick/cancel window that comes BEFORE that - each
// selectFile_ImportX() (fileSelected.pde) sets this right before its own
// selectInput() call, so the UI stays disabled for the whole gesture,
// not just the part that touches allPoints/allFaces/allGroups. Set true
// again, redundantly but harmlessly, at the top of each
// _fileSelected_ImportX() callback itself too - that covers a
// console/script command (extraCommands.pde) that calls one of those
// directly, bypassing selectFile_ImportX()'s own dialog entirely.
// Cleared on BOTH of a dialog's own outcomes (a file picked or the
// dialog cancelled), each _fileSelected_ImportX()'s own two branches -
// safe even when called more than once, since setting an already-false
// boolean false again is a harmless no-op. volatile for the same reason
// isShadingViewport/allSolarImpacts.isCalculatingImpact already are:
// written on one thread, read on another, and a plain (non-volatile)
// boolean gives the reading thread no guarantee of ever seeing that
// write promptly.
volatile boolean isImportingInProgress = false;

// True for as long as New/Open/Save/Save As/Hold/Fetch/Import Commands/
// any "Export" action (actions.pde) is actively running - set and
// cleared entirely inside whichever function actually does that one's
// real work (load_project()/saveProject()/exportObj()/etc., and
// _fileSelected_New()/_fileSelected_Open()/_fileSelected_SaveAs()/
// _fileSelected_RunScript() for New/Open/Save As/Import Commands
// specifically), rather than at each menu action's own call site in
// actions.pde: that keeps every one of these working the same way
// regardless of how it's reached (a menu click, the Enter key, or a
// console/script command bypassing actions.pde entirely).
//
// New/Open/Save As/Import Commands specifically are also set true a
// second, earlier time: selectFile_New()/selectFile_Open()/
// selectFile_SaveAs()/selectFile_RunScript() (fileSelected.pde) each set
// this right before their own selectInput()/selectOutput() call, not
// just once that resolves - otherwise the UI would stay fully
// interactive for the native file chooser's own open/pick/cancel window.
// Cleared on BOTH of a dialog's own outcomes in each callback, same
// two-branch clearing as isImportingInProgress.
//
// Saving and loading nest harmlessly here (Save As's own
// _fileSelected_SaveAs() calls saveProject(), which also sets/clears
// this; Open's own _fileSelected_Open() likewise calls load_project()) -
// both still end up false once the outer call returns. volatile for the
// exact same reason isImportingInProgress is.
volatile boolean isFileOperationInProgress = false;

// A lat/lon an importer has computed but not yet ACTED on - set at the
// very end of whichever import_objects_X() actually found one (so far:
// import_objects_IFC()/_GBXML()/_LAS() - the 3 formats with their own
// "navigate to the file's own location" option) and consumed
// (__SETLATLON__() actually called, and this cleared back to null) by
// draw() itself, on the main thread, the next time it runs. Deliberately
// NOT called directly from an importer: __SETLATLON__() calls
// update_station(), which calls WORLD.FindGoodViewport() - very likely
// real network I/O (fetching imagery for the new location) - and running
// that synchronously, on an importer's OWN thread, would leave that
// import's own try/finally (which clears isImportingInProgress and
// restores the cursor) unable to run until the call finally returned, if
// it ever did - the whole UI stuck, not just the station. Queuing the
// request here instead, and letting draw() perform it once the import
// that queued it has already fully finished and returned control, means
// a slow/stuck network fetch only ever delays the STATION's own move,
// never the import itself or the rest of the UI.
volatile float[] pendingGotoLatLon = null;

// Any structural/material edit invalidates the WIN3D retained-mode
// caches (see faces.pde's / model1Ds.pde's / land3D.pde's "WIN3D
// retained-mode cache" blocks). Pulled out of endScene3DChange() into its
// own function so undoRedo.pde's restoreProjectScene3DSnapshot() can call it
// too, without going through the rest of endScene3DChange() (specifically
// commitUndoableScene3DEdit() - a restore isn't a new edit to record, it's
// replaying an old one). Without this, a plain view_changed() redraw
// after writing new face/model1D/terrain data straight into those
// classes' own arrays (which is exactly what parse_XML_variables()'s
// from_XML() calls do, same as import_objects_OBJ() in fileSelected.pde
// does for an OBJ import - see that file's own near-identical comment)
// would just replay the stale, pre-change cached PShape instead of
// rebuilding it - the actual bug behind "undo doesn't remove the house
// I just added": the data was already being reverted correctly, but
// WIN3D kept drawing the old cached geometry over top of it.
void invalidateWin3DRetainedCaches () {
  should_rebuildFaceGrid = true;

  if (allFaces != null) allFaces.winCacheGeneration++;
  if (allModel1Ds != null) allModel1Ds.winCacheGeneration++;
  if (Terrain != null) Terrain.winCacheGeneration++;
}

// Nesting depth for beginScene3DChange()/endScene3DChange() pairs - see
// beginScene3DChange()'s own comment for why this exists at all (it's
// what lets a composite action like Delete3D.selection(), which calls
// several of its own begin/end-wrapped sub-steps, record as ONE undo
// step instead of one per sub-step).
int scene3DChangeDepth = 0;

// Called at the very start of any block that's about to structurally or
// materially edit the model - every create/edit/move/delete/import site
// for Faces/Model1Ds/Model2Ds/Solids/Polylines/Points/Cameras/Sections/
// Groups/Terrain's mesh, paired with a matching endScene3DChange() (below)
// at that same block's end. This is the undo/redo pipeline's own hook
// (undoRedo.pde's beginUndoableScene3DEdit()), specifically because it's
// guaranteed to run BEFORE the edit it's about to make - unlike
// endScene3DChange() (always after). Nestable: calling this while
// already inside another begin/end pair (scene3DChangeDepth > 0) just
// increments the depth and does nothing else - only the OUTERMOST (0 ->
// 1) transition actually touches the undo history, so a composite
// function that wraps its own call to several already-wrapped sub-steps
// (Delete3D.selection() calling faceSelection() then, separately,
// isolatedVertices_Selection()) correctly records the whole thing as one
// step, as long as the composite itself also calls
// beginScene3DChange()/endScene3DChange() around the full sequence.
void beginScene3DChange () {
  if (scene3DChangeDepth == 0) {
    beginUndoableScene3DEdit();
  }
  scene3DChangeDepth++;
}

// WIN3D cache invalidation and the redraw signal below run here, AFTER
// the edit, once the new state actually exists to invalidate/redraw
// against - undo/redo recording itself lives in beginScene3DChange()
// instead, which runs before the edit.
void endScene3DChange () {
  scene3DChangeDepth--;
  if (scene3DChangeDepth < 0) scene3DChangeDepth = 0; // a stray call with no matching begin - don't let it go negative and throw off every later pairing

  // This piggybacks on endScene3DChange() rather than adding a new hook,
  // since it's already called from every create/edit/move/delete/import
  // site for all three classes - including move3D.pde/scale3D.pde/
  // rotate3D.pde's TerrainVertices() functions, which edit Terrain.Mesh
  // directly through the normal selection/move system (separately from
  // Terrain.update_mesh()'s own full-reload bump).
  invalidateWin3DRetainedCaches();

  // Invalidates any cached Select Likely Spatio-Temporal Clashes result
  // (attemptClashDetection.pde) - that result depends on Polyline
  // geometry, each one's own Activity link, and each one's own
  // clashClearance extraParams override just as much as it depends on
  // Activity dates, so a Scene3D edit invalidates it the same
  // unconditional way invalidateWin3DRetainedCaches() just above does -
  // see endScheduleChange()'s own matching call below for the
  // Schedule-side half of this same invalidation.
  UI_rollout.invalidateClashDetectionResult();

  if (scene3DChangeDepth == 0) {
    commitUndoableScene3DEdit();
  }

  view_changed();
}

// Nesting depth for beginScheduleChange()/endScheduleChange() pairs -
// same role scene3DChangeDepth plays for beginScene3DChange()/
// endScene3DChange() above, kept as an entirely separate counter because
// this is a separate, independently-undoable history
// (undoRedoSchedule.pde) - a WbsNodes/Activities/Links edit must never
// coalesce with, or be mistaken for depth-tracking purposes as, a
// Scene3D edit, and vice versa.
int scheduleChangeDepth = 0;

// Called at the start of any block that's about to edit WbsNodes/
// Activities/Links (wbsNodes.pde/activities.pde/links.pde) - every one
// of those three classes' own makeEmpty()/create()/mutator methods
// wraps itself in this and a matching endScheduleChange() (below),
// exactly the same begin/end-around-every-mutation-site discipline
// beginScene3DChange() established for Scene3D, applied to this
// separate history instead. Nestable the same way too: only the
// outermost (0 -> 1) transition actually touches the undo history, so
// a composite Schedule operation that calls several of these classes'
// own already-wrapped methods (Activities.purgeDeleted() calling into
// Links.removeLinksTouchingActivity()/reindexActivities(), in
// particular) still records as one step, not three.
void beginScheduleChange () {
  if (scheduleChangeDepth == 0) {
    beginUndoableScheduleEdit();
  }
  scheduleChangeDepth++;
}

void endScheduleChange () {
  scheduleChangeDepth--;
  if (scheduleChangeDepth < 0) scheduleChangeDepth = 0; // a stray call with no matching begin - don't let it go negative and throw off every later pairing

  if (scheduleChangeDepth == 0) {
    commitUndoableScheduleEdit();

    // Invalidates any cached Critical Path result (criticalPath.pde) -
    // same "piggyback on the one place every mutation already funnels
    // through" idiom endScene3DChange() above uses for its own
    // invalidateWin3DRetainedCaches() call. Deliberately unconditional -
    // on EVERY top-level WbsNodes/Activities/Links edit, not narrowed to
    // only "structural" ones: a plain date or lag edit changes the
    // critical-path numbers just as much as a structural one does, and
    // distinguishing the two here would need every one of this file's
    // many call sites to say which kind of edit it just made. Cheap to
    // recompute and the result is already "recompute on demand" by
    // design, so there's no real cost to erring toward invalidating too
    // often rather than too rarely.
    UI_rollout.invalidateCriticalPathResult();

    // Same reasoning, same call site, for Resource Overallocation
    // (resources.pde) - ResourceAssignments itself lives inside this
    // same Schedule undo history (unlike Resources, resources.pde's own
    // header comment), so any Activity/Link/ResourceAssignment edit can
    // change a Resource's own computed demand just as much as it can
    // change Critical Path's own numbers.
    UI_rollout.invalidateResourceOverallocationResult();

    // Same reasoning, for Select Likely Spatio-Temporal Clashes
    // (attemptClashDetection.pde) - its result depends on Activity dates
    // too, via each linked Polyline's own temporal-overlap test, so any
    // Activity edit can open or close a clash just as much as it can
    // change Critical Path's own numbers. See endScene3DChange() above
    // for the Scene3D-side half of this same invalidation.
    UI_rollout.invalidateClashDetectionResult();
  }
}

void reviseAll () {
  // only when we need to redraw these due to gl context lost
  WORLD.revise();
  WIN3D.revise();
  STUDY.revise();
  UI_rollout.revise();
  UI_menuBar.revise();
  UI_toolBar.revise();
  UI_caseBar.revise();
  UI_consoleBar.revise();
}

void view_changed () {
  WIN3D.revise();

  // endScene3DChange() (above) always calls this at its own end, so this one
  // check covers both triggers the sticky shaded-viewport overlay needs
  // to refresh for - a camera move (view_changed() called directly, e.g.
  // from a drag/rotate) and a model edit (endScene3DChange() -> here) alike.
  // Only worth flagging while that overlay is actually showing -
  // WIN3D.shadingNeedsRebuild's own comment (viewport3D.pde) covers where this
  // gets consumed and cleared again.
  if (WIN3D.showShading) WIN3D.shadingNeedsRebuild = true;

  // PARENT_EXTRA_PARAMS, PARENT_SCENE_EXPLORER and PARENT_PROPERTIES
  // (uiRollout.pde) each just show whatever Select3D currently has
  // selected - PARENT_EXTRA_PARAMS's own Selected Entity/Bulk Edit tabs,
  // PARENT_SCENE_EXPLORER's own row highlighting (green/yellow
  // background, drawSceneExplorerRow()), and PARENT_PROPERTIES' own
  // Modify Selected tab (drawPropertiesModifySelectedTab()) and each
  // selected entity's own live field values. All three are stale
  // otherwise, since UI_rollout.draw() only runs when UI_rollout.update
  // is set (applyRolloutUpdate.pde's own guard), and nothing before this
  // routed a plain selection/model change into that. view_changed() is
  // the one place both selection_changed() (a new/changed selection,
  // below) and endScene3DChange() (every create/edit/move/delete/import
  // site) already funnel through, so hooking it here - rather than each
  // of those call sites individually - covers a new selection, a new
  // addition, and a deletion alike, for all three tabs, in one place.
  // Scoped to only fire while one of these three is actually the panel
  // showing, so every other, unrelated view_changed() call (most of
  // them) still costs nothing extra.
  if ((UI_rollout.parent == UI_rollout.PARENT_EXTRA_PARAMS) ||
      (UI_rollout.parent == UI_rollout.PARENT_SCENE_EXPLORER) ||
      (UI_rollout.parent == UI_rollout.PARENT_PROPERTIES)) {
    UI_rollout.revise();
  }
}

void selection_changed () {

  Select3D.reset_selectedRefValues();

  Select3D.revise_BoundingBox();

  view_changed();
}

void switch_category (int a) {

  currentObjectCategory = a;

  UI_toolBar.revise();

  selection_changed();
}

void modify_Viewport_Title () {

  String s = "Cam" + nf(WIN3D.currentCameraIndex, 2);

  UI_toolBar.Items[0][11] = s; // <<<<< Note: 3DViewPoint is the first index on BAR_b
  UI_toolBar.highlight(s);

  UI_toolBar.revise();
}

float applyPalDirection (float u, int PAL_direction) {
  if (PAL_direction == -1) return 1 - u;
  if (PAL_direction == -2) return 0.5 - 0.5 * u;
  if (PAL_direction == 2)  return 0.5 * u;
  return u;
}

void OBJprintVertex (float x, float y, float z) {

  float a = x * User3D.exporterScale;
  float b = y * User3D.exporterScale;
  float c = z * User3D.exporterScale;

  if (User3D.exporterYaxisUp == 0) {

    objOutput.println("v " + nf(a, 0, User3D.exporterPrecisionVertex) + " " +  nf(b, 0, User3D.exporterPrecisionVertex) + " " +  nf(c, 0, User3D.exporterPrecisionVertex));
  } else {

    objOutput.println("v " + nf(-a, 0, User3D.exporterPrecisionVertex) + " " +  nf(c, 0, User3D.exporterPrecisionVertex) + " " +  nf(b, 0, User3D.exporterPrecisionVertex));
  }
}

void OBJprintVtexture (float u, float v, float w) {

  objOutput.println("vt " + nf(u, 0, User3D.exporterPrecisionVertexTexture) + " " + nf(v, 0, User3D.exporterPrecisionVertexTexture) + " " + nf(w, 0, User3D.exporterPrecisionVertexTexture));
}

void HTMLprintVtexture (float u, float v) {

  htmlOutput.print(nf(u, 0, User3D.exporterPrecisionVertexTexture) + " " + nf(v, 0, User3D.exporterPrecisionVertexTexture));
}

void find_which_bakings_to_regenerate () {

  if (WIN3D.shadingMode == SHADE.Global_Solar) {
    GlobalSolar_rebuild_array = true;
  }

  if (WIN3D.shadingMode == SHADE.Vertex_Solar) {
    VertexSolar_rebuild_array = true;
    GlobalSolar_rebuild_array = true; // also update global to render the sky
  }

  allSolarImpacts.rebuild_Image_array = true;
  allWindRoses.rebuild_Image_array = true;
}

void regenerate_desired_bakings () {

  if (VertexSolar_rebuild_array) {
    if (WIN3D.shadingMode == SHADE.Vertex_Solar) {
      calculate_VertexSolar_array();
    }
  }

  if (GlobalSolar_rebuild_array) {
    calculate_GlobalSolar_array();
  }

}

void VertexSolar_resize_array () { // called when STUDY.endDay changes

  VertexSolar_XYZ     = new float [0][3];
  VertexSolar_amounts = new float [2][1 + STUDY.endDay - STUDY.startDay][0];

  VertexSolar_rebuild_array = false;
}

void showWaitCursor () {
  if (this.surface != null) cursor(WAIT);
}

void showArrowCursor () {
  if (this.surface != null) cursor(ARROW);
}

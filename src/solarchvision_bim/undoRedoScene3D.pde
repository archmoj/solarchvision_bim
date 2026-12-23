// Undo/Redo pipeline for 3D-modeling content: wired to beginScene3DChange()/
// endScene3DChange() (globalFunctions.pde) - every create, delete,
// import, and batch move/rotate/scale of Faces, Model1Ds, Model2Ds,
// Solids, Polylines, Points, Cameras, Sections, Groups, and Terrain's
// mesh. NOT wired to pure view/navigation actions (camera orbit/pan/
// zoom, toggling what's displayed, switching tools) - those don't call
// either function and don't record a step. Restoring a step leaves the
// viewport alone too - a snapshot (buildScene3DSnapshot() below) never
// includes WIN3D's own state.
//
// THE MODEL: a single chronological list, scene3DHistory[0..n], with
// scene3DHistoryIndex marking the current live entry.
// beginUndoableScene3DEdit()/commitUndoableScene3DEdit() only fire on
// the OUTERMOST begin/end transition (scene3DChangeDepth 0->1 / 1->0 -
// see beginScene3DChange()'s own comment), so a composite action like
// Delete3D.selection() (several sub-steps, each already wrapped
// themselves, inside one more begin/end pair around the whole thing)
// coalesces into one history entry by construction.
// beginUndoableScene3DEdit() REPLACES scene3DHistory[scene3DHistoryIndex]
// with a fresh buildScene3DSnapshot() of whatever is live right this
// instant, immediately before the edit that's about to start mutates
// anything.
//
// scene3DHistory[0], seeded once by seedScene3DHistory()
// (drawInitialFrames.pde) right as the app finishes loading, is the one
// baseline entry that isn't itself refreshed by a
// beginUndoableScene3DEdit() call (there's no "edit before the first
// edit") - it's what makes the very first edit of a session undoable at
// all, and beginUndoableScene3DEdit() still keeps it current with
// whatever's selected right up until that first edit actually starts.
//
// STORAGE: each scene3DHistory entry (a Scene3DSnapshot, below) is NOT
// its own private copy of the whole scene graph - it's eleven object
// references, one per class buildScene3DSnapshot() covers, and
// buildOrReuseSubtree() (below) hands back the SAME subtree object
// already sitting in the entry this one is superseding for every class
// whose state didn't actually change since then, instead of paying for
// a fresh duplicate. A typical edit (move one face, add one camera,
// change a material) touches at most one or two of the eleven classes,
// so MAX_UNDO_MODEL3D steps of such edits cost roughly "one full scene
// graph plus a handful of small per-edit deltas", not up to sixteen
// full copies of it. Every entry, shared subtrees and all, is still a
// complete, directly restorable snapshot on its own - what's shared is
// only the underlying storage, never the restore logic. The one case
// this doesn't help: an edit that touches most of the eleven classes
// every time (Terrain's own update_mesh(), or a full reimport) still
// pays close to the old per-entry cost - buildOrReuseSubtree()'s own
// XML.toString() diff only compares like-for-like within one class at
// a time, no field/vertex-level patching within a class's own subtree.
//
// New/Open/Fetch clear and reseed scene3DHistory (deleteAll()/
// load_project() each wrap their own whole sequence in one
// beginScene3DChange()/endScene3DChange() pair, same reasoning as
// Delete3D.selection(), so neither records several spurious entries for
// one "New"/"Open") - a different project's content, or a freshly
// emptied one, means the undo history needs to start fresh from exactly
// that state.

final int MAX_UNDO_MODEL3D = 16; // bounds memory growth - see this file's own header comment on STORAGE for why each entry no longer means "one more full scene-graph XML tree" the way this bound used to imply

// One class's own to_XML(XML) (or, for Terrain, the equivalent this
// file always calls with copyTexturesAlongside=false - see
// buildScene3DSnapshot()'s own comment) - just enough of a shape for
// buildOrReuseSubtree() below to call any of the eleven without its own
// per-class special case. allPoints::to_XML, allFaces::to_XML,
// Select3D::to_XML, etc. all already match this directly as method
// references; Terrain's own two-argument form is wrapped in a one-line
// lambda at its own call site instead.
interface Scene3DSubtreeWriter {
  void to_XML (XML xml);
}

// One scene3DHistory entry - eleven small wrapper roots, one per class
// buildScene3DSnapshot() below covers, in the same order
// restoreScene3DSnapshot() reads them back in. A field here is not
// necessarily THIS entry's own object - buildOrReuseSubtree() may have
// pointed it at the exact same XML object an earlier entry's own field
// already points to, whenever that class's state hadn't changed since
// (see this file's own header comment on STORAGE).
class Scene3DSnapshot {
  XML points;
  XML polylines;
  XML faces;
  XML cameras;
  XML solids;
  XML sections;
  XML model1Ds;
  XML model2Ds;
  XML groups;
  XML terrain;
  XML select3D;
  int currentObjectCategory; // uiToolBar.pde's "Layer Type" switch - see buildScene3DSnapshot()'s own comment on why this one plain field rides alongside the eleven XML subtrees above instead of getting a twelfth Scene3DSubtreeWriter of its own
}

ArrayList<Scene3DSnapshot> scene3DHistory = new ArrayList<Scene3DSnapshot>();
int scene3DHistoryIndex = -1; // -1 until seedScene3DHistory() runs once at startup

// Guards beginUndoableScene3DEdit()/commitUndoableScene3DEdit() against
// firing WHILE a restore is already in progress - necessary, not just
// defensive: makeEmpty() (Faces/Model1Ds/Model2Ds/Solids/Polylines/
// Points/Cameras/Sections/Groups all follow the same pattern)
// unconditionally calls endScene3DChange() at its own end, and
// from_XML() calls makeEmpty() as its first step to reset the class to
// the right size before refilling it - so restoreScene3DSnapshot() alone
// fires several begin/end pairs per restore, each operating on whatever
// is STILL only half-restored at that exact point, and stomping on
// scene3DHistoryIndex along the way, without this guard.
boolean isRestoringScene3DSnapshot = false;

// The undo/redo stack's own snapshot format - deliberately narrower than
// buildProjectSnapshot() (saveProject.pde), which is Save/Hold/Fetch's
// "everything that makes up a project" tree (settings, climate/weather
// configuration, the celestial/sky/viewport objects, WORLD/STUDY, wind
// roses, impacts, layers...). Undo/redo only ever follows
// beginScene3DChange()/endScene3DChange(), and that pair only ever wraps
// edits to Points/Polylines/Faces/Cameras/Solids/Sections/Model1Ds/
// Model2Ds/Groups/Terrain's mesh, so those are the only classes a
// model-change undo/redo step can ever need to recreate. Select3D is
// the one addition: it's not itself touched by beginScene3DChange()/
// endScene3DChange(), but landing on the right SELECTION after an
// undo/redo, not just the right geometry, needs the selection captured
// in the same snapshot as the geometry it refers to.
//
// copyTexturesAlongside is always false here: undo/redo snapshots live
// purely in memory and never touch disk, so Terrain.to_XML()'s own
// texture-copying side effect is never wanted here.
//
// "previous" is whatever entry this snapshot is about to supersede -
// scene3DHistory[scene3DHistoryIndex] at the moment this runs (both
// beginUndoableScene3DEdit() and commitUndoableScene3DEdit() call this
// right before overwriting/appending that entry), or null when there's
// nothing yet to diff against (seedScene3DHistory(), the first call of a
// session) - the bounds check below then finds no entry at
// scene3DHistoryIndex and every subtree is built fresh.
XML buildOrReuseSubtree (Scene3DSubtreeWriter writer, XML previous) {
  // "wrapper" itself - not one particular child plucked out of it - is
  // what gets kept below: most of the eleven classes' own to_XML() adds
  // exactly one child here, but Sections and Terrain each add more than
  // one sibling at this same level (Sections: its own CLASS_STAMP, plus
  // "...SolidImpact" and "...SolarImpact"; Terrain: its own CLASS_STAMP,
  // plus "...Texture") - from_XML() for both needs every one back, not
  // just the first. Keeping the whole wrapper means buildOrReuseSubtree()
  // needs no per-class knowledge of how many children any given writer
  // adds.
  XML wrapper = new XML("wrapper");
  writer.to_XML(wrapper);

  if ((previous != null) && previous.toString().equals(wrapper.toString())) {
    return previous; // unchanged since the entry this is superseding - share that object instead of paying for a duplicate; see this file's own header comment on STORAGE
  }
  return wrapper;
}

Scene3DSnapshot buildScene3DSnapshot () {

  Scene3DSnapshot previous = ((scene3DHistory != null) && (scene3DHistoryIndex >= 0) && (scene3DHistoryIndex < scene3DHistory.size()))
    ? scene3DHistory.get(scene3DHistoryIndex)
    : null;

  Scene3DSnapshot snapshot = new Scene3DSnapshot();

  snapshot.points    = buildOrReuseSubtree(allPoints::to_XML,    (previous == null) ? null : previous.points);
  snapshot.polylines = buildOrReuseSubtree(allPolylines::to_XML, (previous == null) ? null : previous.polylines);
  snapshot.faces     = buildOrReuseSubtree(allFaces::to_XML,     (previous == null) ? null : previous.faces);
  snapshot.cameras   = buildOrReuseSubtree(allCameras::to_XML,   (previous == null) ? null : previous.cameras);
  snapshot.solids    = buildOrReuseSubtree(allSolids::to_XML,    (previous == null) ? null : previous.solids);
  snapshot.sections  = buildOrReuseSubtree(allSections::to_XML,  (previous == null) ? null : previous.sections);
  snapshot.model1Ds  = buildOrReuseSubtree(allModel1Ds::to_XML,  (previous == null) ? null : previous.model1Ds);
  snapshot.model2Ds  = buildOrReuseSubtree(allModel2Ds::to_XML,  (previous == null) ? null : previous.model2Ds);
  snapshot.groups    = buildOrReuseSubtree(allGroups::to_XML,    (previous == null) ? null : previous.groups);
  snapshot.terrain   = buildOrReuseSubtree((xml) -> Terrain.to_XML(xml, false), (previous == null) ? null : previous.terrain);
  snapshot.select3D  = buildOrReuseSubtree(Select3D::to_XML,     (previous == null) ? null : previous.select3D);

  // currentObjectCategory (globalVariables.pde) isn't one of the eleven
  // classes buildOrReuseSubtree() above shares/dedupes - it's a single
  // global int, not a class with its own to_XML()/from_XML() - but it's
  // exactly the thing Select3D's own selection is scoped to (Group/
  // Face/Vertex/Soft/Solid/Section/Camera/Polyline/Terrain/1D/2D - see
  // uiToolBar.pde's "Layer Type" switch and ObjectCategory), so landing
  // on the right SELECTION after an undo/redo needs this restored right
  // alongside it, or a restored Face selection could end up read back
  // while still in Vertex mode.
  snapshot.currentObjectCategory = currentObjectCategory;

  return snapshot;
}

// The one baseline entry that isn't "state after an edit" - called once,
// from drawInitialFrames.pde, right before the app starts accepting
// input.
void seedScene3DHistory () {
  if (scene3DHistory == null) scene3DHistory = new ArrayList<Scene3DSnapshot>(); // see beginUndoableScene3DEdit()'s own comment on why this can't be assumed
  scene3DHistory.clear();
  scene3DHistory.add(buildScene3DSnapshot());
  scene3DHistoryIndex = 0;
}

// Called from beginScene3DChange() itself, only on the outermost (depth
// 0 -> 1) transition. This is what makes undo land on the right
// SELECTION (not just the right geometry) after a later edit: a pure
// selection change (clicking a different face) never gets its own
// scene3DHistory step on purpose, but replacing the CURRENT entry with a
// fresh snapshot right here means whatever was selected right up until
// the moment an edit actually starts is what that entry ends up holding.
void beginUndoableScene3DEdit () {
  if (isRestoringScene3DSnapshot) return;

  // beginScene3DChange() can fire before this file's own field
  // initializers above (scene3DHistory/scene3DHistoryIndex) have run at
  // all: Processing/Java initializes a class's fields in
  // tab-concatenation order, and several of the "all<Thing>" container
  // classes (Faces, Model1Ds, Model2Ds, Solids, ...) call makeEmpty() ->
  // beginScene3DChange()+endScene3DChange() from their OWN constructor -
  // which fires the moment the sketch's own `allFaces = new Faces();`-
  // style field initializer runs, possibly before scene3DHistory/
  // scene3DHistoryIndex further up this file have been assigned. At that
  // point scene3DHistory is still null and scene3DHistoryIndex is still
  // Java's bare default int value of 0 (not yet its explicit = -1
  // either) - so a "scene3DHistoryIndex < 0" check alone can't tell "too
  // early" apart from "ready", hence the null check here instead.
  if ((scene3DHistory == null) || (scene3DHistoryIndex < 0)) return;

  scene3DHistory.set(scene3DHistoryIndex, buildScene3DSnapshot());
}

// Called from endScene3DChange() itself, only on the outermost (depth
// 1 -> 0) transition.
void commitUndoableScene3DEdit () {
  if (isRestoringScene3DSnapshot) return;
  if ((scene3DHistory == null) || (scene3DHistoryIndex < 0)) return;

  // Discard any redo branch sitting beyond the current position: a
  // fresh edit after one or more undos means that uncovered "future" can
  // never be reached again (the standard rule).
  while (scene3DHistory.size() > scene3DHistoryIndex + 1) {
    scene3DHistory.remove(scene3DHistory.size() - 1);
  }

  scene3DHistory.add(buildScene3DSnapshot());
  scene3DHistoryIndex = scene3DHistory.size() - 1;

  while (scene3DHistory.size() > MAX_UNDO_MODEL3D) {
    scene3DHistory.remove(0);
    scene3DHistoryIndex -= 1;
  }
}

void undoScene3DChange () {
  if (scene3DHistoryIndex <= 0) {
    displayDirective("Undo: no model change to undo.");
    return;
  }

  scene3DHistoryIndex -= 1;
  restoreProjectScene3DSnapshot(scene3DHistory.get(scene3DHistoryIndex));
}

void redoScene3DChange () {
  if (scene3DHistoryIndex >= scene3DHistory.size() - 1) {
    displayDirective("Redo: no model change to redo.");
    return;
  }

  scene3DHistoryIndex += 1;
  restoreProjectScene3DSnapshot(scene3DHistory.get(scene3DHistoryIndex));
}

// The from_XML() counterpart to buildScene3DSnapshot() above - same
// eleven classes, same order (Groups after Faces/Polylines/Model1Ds/
// Model2Ds, same as parseXmlVariables.pde's own dispatch and for the
// same reason; Select3D last, since its own from_XML() just reads back
// index lists with no further ordering requirement). Deliberately not
// parse_XML_variables() (saveProject.pde/parseXmlVariables.pde's Save/
// Open/Hold/Fetch dispatch): that function also reads several other
// classes' own children (STATION, Earth3D, Sky3D, WORLD, ...) that a
// buildScene3DSnapshot() tree never has, and would throw reaching for
// them.
//
// Each class's own from_XML(XML) expects to be handed the PARENT it can
// call xml.getChild(this.CLASS_STAMP) (and, for Sections/Terrain, its
// other sibling children too) on - exactly the shape each
// Scene3DSnapshot field already is, so each field is handed to its
// matching class's own from_XML() directly below with no rewrapping
// needed. from_XML() only ever reads from what it's given, never
// mutates it, so handing out the same shared wrapper to from_XML()
// calls across several different restores over time is exactly as safe
// as reading it just once.
void restoreScene3DSnapshot (Scene3DSnapshot snapshot) {

  allPoints.from_XML(snapshot.points);

  allPolylines.from_XML(snapshot.polylines);

  allFaces.from_XML(snapshot.faces);

  allCameras.from_XML(snapshot.cameras);

  allSolids.from_XML(snapshot.solids);

  allSections.from_XML(snapshot.sections);

  allModel1Ds.from_XML(snapshot.model1Ds);

  allModel2Ds.from_XML(snapshot.model2Ds);

  allGroups.from_XML(snapshot.groups); // Note: Groups should be inputted after Faces, Polylines, Model1Ds, Model2Ds, etc.

  Terrain.from_XML(snapshot.terrain);

  Select3D.from_XML(snapshot.select3D);

  // Nothing else re-derives currentObjectCategory, so without this line
  // an undo/redo would keep whatever Layer Type was active right up
  // until the undo/redo itself, not the one actually in effect at the
  // snapshot being restored.
  currentObjectCategory = snapshot.currentObjectCategory;
}

// A restored snapshot's own selection state is internally consistent at
// the moment it was captured, but a long tail of code elsewhere reads a
// selection lazily (sometimes a whole frame later) and indexes straight
// into the restored data with no bounds check.
// Select3D.clampSelectionsToCurrentData(), called below right after
// restoreScene3DSnapshot(), closes that off at the source - see its own
// comment for the full reasoning.
//
// The lean counterpart to load_project(): runs restoreScene3DSnapshot()
// above (undo/redo's own narrower from_XML() dispatch, not
// parse_XML_variables()'s full one) plus only the cheap, state-size-
// dependent refresh that has to happen whenever the scene graph's shape
// changes (vertex/face/day-range counts feeding into the solar arrays'
// dimensions, stale bake/impact-image flags, invalidating the viewport's
// retained render cache) - never the file-open-specific work
// load_project() does (re-reading climate/weather files and
// reallocating their arrays, resetting the viewport to "find a good
// view", resetting the active creation tool), nor the UI-panel/menu
// refresh load_project() also does on top of that: an undo/redo step
// changes neither WORLD/STUDY settings nor anything menu/toolbar-level,
// so there is nothing stale in them for a revise()/modify_Viewport_Title()
// call to fix - the one thing an undo/redo step changes beyond the
// geometry itself is the selection, and that already has its own
// dedicated refresh path (clampSelectionsToCurrentData() below).
// Safe to call from undo()/redo() only because of
// isRestoringScene3DSnapshot below - see its own comment:
// restoreScene3DSnapshot() does reach beginScene3DChange()/
// endScene3DChange() repeatedly (via several classes' from_XML() ->
// makeEmpty()), and without that guard each would recursively record
// itself as a new step.
void restoreProjectScene3DSnapshot (Scene3DSnapshot snapshot) {
  // isRestoringScene3DSnapshot (set for the entire call, including every
  // from_XML() restoreScene3DSnapshot() below reaches) is what makes
  // this safe to call at all. try/finally so it can't get stuck "true"
  // and silently disable all future undo/redo recording if something
  // throws partway through a restore.
  isRestoringScene3DSnapshot = true;
  try {
    restoreScene3DSnapshot(snapshot);

    // Drops any selected index that doesn't exist in what was just
    // restored, before anything else below (or on a later frame) reads
    // the selection against the new data.
    Select3D.clampSelectionsToCurrentData();

    // Without this, WIN3D's retained-mode viewport cache would keep
    // rendering whatever it had built before this restore - from_XML()
    // writes straight into allFaces/allModel1Ds/Terrain's own arrays the
    // same way an OBJ import does, and neither bumps the cache's own
    // generation counter by itself. See globalFunctions.pde's own
    // comment on invalidateWin3DRetainedCaches() for the bug this exact
    // gap caused: undo correctly reverting the data but the view still
    // showing the undone edit. Deliberately calling this directly rather
    // than endScene3DChange() itself - a restore isn't a new edit to
    // record, so it must not also go through commitUndoableScene3DEdit().
    invalidateWin3DRetainedCaches();

    // restoreScene3DSnapshot() above just wrote a possibly-different
    // currentObjectCategory straight into the global int, but the
    // rollout panel showing Face/Vertex/Soft/Solid/... properties for
    // the current Layer Type only rebuilds when UI_rollout.update is set
    // (applyRolloutUpdate.pde bails out immediately otherwise) - without
    // this, an undo/redo across a Layer Type change still correctly
    // restores currentObjectCategory and Select3D together, but LOOKS
    // like nothing happened until some other, unrelated revise() call
    // happens to fire first.
    UI_rollout.revise();

    find_which_bakings_to_regenerate();
    VertexSolar_resize_array();
    GlobalSolar_resize_array();
  } finally {
    isRestoringScene3DSnapshot = false;
  }
}
